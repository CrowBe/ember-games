# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Make Ember's Shop voice clips level and evenly padded so composed sentences flow.

Run after tools/gen_voice.sh play/shop:  uv run tools/level_shop_voice.py

- Level. tools/voice_synth.py sets every clip to the same speech level but never lets a peak pass
  -1.5 dB, so clips with a hard first sound ("apple", "pear", "cookie") stay a few dB quieter than their
  neighbours. Those clips are lifted to the same level with a soft limiter on the peaks.
- Padding. A clip that ends on a fading vowel ("two", "blue") carries more trailing quiet than one that
  ends on a consonant, so the pause between pieces of a sentence would vary by a tenth of a second or
  more. Every clip is cut or padded to 0.02 s of quiet before the voice and 0.10 s after it
  (kClipLead and kClipTail in Sources/Play/EGShopSpeech.h), which is what the speech queue assumes.

Clips that are already within tolerance are left alone, so running it twice changes nothing.
"""
import glob
import os
import wave

import numpy as np

TARGET_DB = -18.0
CEILING = 0.89  # about -1 dBFS
HERE = os.path.dirname(__file__)
SOUNDS = os.path.join(HERE, "..", "play", "Resources", "Sounds")


def level_db(x):
    frame = 441  # 20 ms
    n = len(x) // frame
    rms = np.sqrt(np.mean(x[: n * frame].reshape(n, frame) ** 2, axis=1))
    active = rms[rms > rms.max() * 0.1]
    return 20 * np.log10(np.sqrt(np.mean(active**2)) + 1e-9)


FRAME = 110  # 5 ms
LEAD, TAIL = 441, 2205  # 0.02 s and 0.10 s of quiet


def audible(x):
    """First and last 5 ms frame within 30 dB of the loudest one."""
    n = len(x) // FRAME
    rms = np.sqrt(np.mean(x[: n * FRAME].reshape(n, FRAME) ** 2, axis=1))
    loud = np.where(rms > 0.03 * rms.max())[0]
    return loud[0] * FRAME, (loud[-1] + 1) * FRAME


def pad(x):
    """Cut or pad so the clip has LEAD quiet samples before the voice and TAIL after it."""
    a, b = audible(x)
    if abs(a - LEAD) <= 55 and abs(len(x) - b - TAIL) <= 220:
        return x, False
    body = x[a:b]
    tail = x[b : b + TAIL]
    tail = np.concatenate([tail, np.zeros(TAIL - len(tail))])
    fade = 882  # 40 ms: whatever was cut off at the end fades out instead of clicking
    tail[-fade:] *= np.linspace(1, 0, fade)
    return np.concatenate([np.zeros(LEAD), body, tail]), True


def soft_limit(x):
    """Pass everything under the knee unchanged; squeeze what is above it toward the ceiling."""
    knee = 0.5
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (CEILING - knee) * np.tanh((a[over] - knee) / (CEILING - knee)))
    return y


def main():
    changed = 0
    for path in sorted(glob.glob(os.path.join(SOUNDS, "vo_shop_*.wav"))):
        if path.endswith("vo_menu_shop.wav"):
            continue
        with wave.open(path) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768
        x, padded = pad(x)
        db = level_db(x)
        if abs(db - TARGET_DB) <= 0.5 and not padded:
            continue
        for _ in range(4 if abs(db - TARGET_DB) > 0.5 else 0):  # the limiter takes some of the gain back, so close in on the target
            x = soft_limit(x * 10 ** ((TARGET_DB - level_db(x)) / 20))
            if abs(level_db(x) - TARGET_DB) <= 0.3:
                break
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(22050)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        changed += 1
        print(f"{os.path.basename(path)}: {db:.1f} -> {level_db(x):.1f} dB")
    print(f"{changed} clips leveled")


if __name__ == "__main__":
    main()
