"""Synthesize voice lines with one TTS engine and post-process them into game-ready WAVs.

Run by tools/gen_voice.sh inside the chosen engine's venv. Reads lines on stdin:

    name|text            -> uses the engine defaults
    name|text|key=value  -> per-line tweaks, comma separated: speed, pitch, gap, exag, cfg

and writes <out>/vo_<name>.wav as 22.05 kHz mono 16-bit PCM with silence trimmed,
consistent loudness, a short fade-in/out and a little tail padding.
"""
import argparse
import os
import re
import subprocess
import sys
import wave

import numpy as np

OUT_RATE = 22050

# Engine defaults. speed > 1 is faster; pitch shifts pitch and tempo together (tape-style),
# tempo then corrects speed without changing pitch; gap is the pause between sentences.
DEFAULTS = {
	"kokoro": dict(speed=0.88, pitch=1.0, tempo=1.0, gap=0.28),
	"piper": dict(speed=1 / 1.12, pitch=1.06, tempo=0.95, gap=0.25),
	"chatterbox": dict(speed=1.0, pitch=1.0, tempo=0.95, gap=0.28, exag=0.6, cfg=0.4),
}


class Kokoro:
	def __init__(self, voice):
		from kokoro import KPipeline
		self.voice = voice or "af_heart"
		lang = self.voice[0]  # a = American, b = British
		self.pipe = KPipeline(lang_code=lang, repo_id="hexgrad/Kokoro-82M")
		self.rate = 24000

	def say(self, text, o):
		# Kokoro garbles the first sound of a short utterance ("A!" comes out as "nay").
		# Speak a throwaway "Hmm." first and cut the audio where the real text starts.
		r = next(iter(self.pipe("Hmm. " + text, voice=self.voice, speed=o["speed"], split_pattern=None)))
		audio = r.audio.numpy()
		toks = r.tokens or []
		cut = next((i + 1 for i, t in enumerate(toks) if t.text == "."), None)
		if cut is None or cut >= len(toks) or toks[cut].start_ts is None:
			return audio
		return audio[int(max(0.0, toks[cut].start_ts - 0.02) * self.rate):]


class Piper:
	def __init__(self, voice):
		from piper import PiperVoice
		cache = os.environ["VOICE_CACHE"]
		self.voice = PiperVoice.load(os.path.join(cache, (voice or "en_US-amy-medium") + ".onnx"))
		self.rate = self.voice.config.sample_rate

	def say(self, text, o):
		from piper import SynthesisConfig
		cfg = SynthesisConfig(length_scale=1 / o["speed"])
		return np.concatenate([c.audio_float_array for c in self.voice.synthesize(text, cfg)])


class Chatterbox:
	def __init__(self, voice):
		import perth  # its watermarker needs pkg_resources; not wanted for a private app anyway
		perth.PerthImplicitWatermarker = perth.DummyWatermarker
		import torch
		from chatterbox.tts import ChatterboxTTS
		torch.manual_seed(1)
		self.model = ChatterboxTTS.from_pretrained(device="cpu")
		self.prompt = voice or None  # optional path to a reference WAV to clone
		self.rate = self.model.sr

	def say(self, text, o):
		import torch
		torch.manual_seed(1)  # same text -> same take
		w = self.model.generate(text, audio_prompt_path=self.prompt, exaggeration=o["exag"], cfg_weight=o["cfg"])
		return w.squeeze(0).numpy()


ENGINES = {"kokoro": Kokoro, "piper": Piper, "chatterbox": Chatterbox}


def load_lexicon(path, engine):
	"""Lines of `engine|Word|Replacement` (engine may be *). Whole-word, case-sensitive."""
	rules = []
	if path and os.path.exists(path):
		for line in open(path, encoding="utf-8"):
			line = line.strip()
			if not line or line.startswith("#"):
				continue
			eng, word, repl = line.split("|", 2)
			if eng in ("*", engine):
				rules.append((re.compile(r"(?<![\w'])" + re.escape(word) + r"(?![\w'])"), repl))
	return rules


def sentences(text):
	"""Split after ! ? . so each sentence gets its own clean ending and a clear pause."""
	return [s for s in re.split(r"(?<=[!?.])\s+", text.strip()) if s]


def trim(x, rate, floor_db=-40.0, keep=0.02):
	"""Cut leading/trailing audio quieter than floor_db relative to the peak (10 ms frames)."""
	frame = int(rate * 0.01)
	n = len(x) // frame
	if n == 0:
		return x
	rms = np.sqrt(np.mean(x[: n * frame].reshape(n, frame) ** 2, axis=1) + 1e-12)
	loud = np.where(20 * np.log10(rms / (rms.max() + 1e-12)) > floor_db)[0]
	if len(loud) == 0:
		return x
	pad = int(rate * keep)
	return x[max(0, loud[0] * frame - pad): min(len(x), (loud[-1] + 1) * frame + pad)]


def ffmpeg(x, rate, o):
	"""Pitch/tempo change and resample to OUT_RATE (float32 in, float32 out)."""
	filters = []
	if abs(o["pitch"] - 1) > 1e-3:
		filters.append(f"asetrate={rate}*{o['pitch']}")
	filters.append(f"aresample={OUT_RATE}")
	if abs(o["tempo"] - 1) > 1e-3:
		filters.append(f"atempo={o['tempo']}")
	cmd = ["ffmpeg", "-loglevel", "error", "-f", "f32le", "-ar", str(rate), "-ac", "1", "-i", "-",
		"-af", ",".join(filters), "-f", "f32le", "-ar", str(OUT_RATE), "-ac", "1", "-"]
	out = subprocess.run(cmd, input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
	return np.frombuffer(out, dtype=np.float32)


def finish(x, rate, target_db=-18.0, peak_db=-1.5):
	"""Set speech loudness (RMS of the louder frames) to target_db, never exceeding peak_db."""
	frame = int(rate * 0.02)
	n = max(1, len(x) // frame)
	rms = np.sqrt(np.mean(np.resize(x, n * frame).reshape(n, frame) ** 2, axis=1))
	active = rms[rms > rms.max() * 0.1]
	level = np.sqrt(np.mean(active ** 2)) if len(active) else rms.max()
	gain = 10 ** (target_db / 20) / (level + 1e-9)
	gain = min(gain, 10 ** (peak_db / 20) / (np.abs(x).max() + 1e-9))
	x = x * gain
	fade_in, fade_out = int(rate * 0.008), int(rate * 0.06)
	x[:fade_in] *= np.linspace(0, 1, fade_in)
	x[-fade_out:] *= np.linspace(1, 0, fade_out) ** 2
	return np.concatenate([x, np.zeros(int(rate * 0.06), dtype=x.dtype)])


def write_wav(path, x):
	pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
	with wave.open(path, "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(OUT_RATE)
		w.writeframes(pcm.tobytes())


def parse_opts(field):
	o = {}
	for kv in filter(None, (s.strip() for s in field.split(","))):
		k, v = kv.split("=", 1)
		o[k.strip()] = float(v)
	return o


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--engine", required=True, choices=ENGINES)
	ap.add_argument("--voice", default="")
	ap.add_argument("--out", required=True)
	ap.add_argument("--lexicon")
	args = ap.parse_args()

	tts = ENGINES[args.engine](args.voice)
	rules = load_lexicon(args.lexicon, args.engine)
	os.makedirs(args.out, exist_ok=True)
	for line in sys.stdin:
		line = line.strip()
		if not line or line.startswith("#"):
			continue
		fields = line.split("|")
		name, text = fields[0].strip(), fields[1].strip()
		o = dict(DEFAULTS[args.engine])
		if len(fields) > 2:
			o.update(parse_opts(fields[2]))
		for pat, repl in rules:
			text = pat.sub(repl, text)
		gap = np.zeros(int(OUT_RATE * o["gap"]), dtype=np.float32)
		pieces = []
		for s in sentences(text):
			pieces += [trim(ffmpeg(trim(tts.say(s, o), tts.rate), tts.rate, o), OUT_RATE), gap]
		write_wav(os.path.join(args.out, f"vo_{name}.wav"), finish(np.concatenate(pieces[:-1]), OUT_RATE))
		print(f"vo_{name}.wav", flush=True)


if __name__ == "__main__":
	main()
