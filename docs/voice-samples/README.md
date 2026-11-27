# Voice samples

The same ten lines (`lines.txt`) spoken by each candidate voice, through the same pipeline
the game uses (`tools/gen_voice.sh`): sentences are synthesized separately and joined with a
short pause, then silence is trimmed, loudness is matched, and the ending is faded. Every file
is 22.05 kHz mono 16-bit WAV, as shipped in the app.

Listen to the same file across folders, for example `*/vo_c_cow.wav` or `*/vo_letters.wav`.

| Folder | Engine and voice | Time per line here (CPU) | Licence | Notes |
|---|---|---|---|---|
| `kokoro-af_heart/` **(default)** | Kokoro-82M, `af_heart` | about 1 s | Apache-2.0 | Kokoro's top-rated US voice, widely described as warm and natural. All ten lines transcribe word for word. |
| `kokoro-af_bella/` | Kokoro-82M, `af_bella` | about 1 s | Apache-2.0 | Kokoro's second-rated US voice, usually described as brighter. About 5% quicker than `af_heart`. All lines transcribe word for word. |
| `piper-amy/` | Piper, `en_US-amy-medium` | under 0.5 s | Piper is GPL-3.0; voice data from Mycroft mimic3 | The original voice, with its 6% pitch-up. Older VITS model with flatter prosody. Whisper heard "cow" as "Cal". |
| `piper-hfc_female/` | Piper, `en_US-hfc_female-medium` | under 0.5 s | CC BY-NC-SA 4.0 voice data (fine for a private family app) | About 25% slower than the others. Whisper heard "Hooray" as "Hori" and "O" as "L". |
| `chatterbox/` | Chatterbox (Resemble AI, 0.5B), built-in voice | 15 s to 2 min | MIT | Expressive LLM-style model with an exaggeration control. Too slow on a CPU, and unreliable on very short lines: `vo_letters.wav` ("A! I! O!") came out as six seconds of babble. Not recommended without a GPU. |

The notes come from measurements and Whisper transcripts, not from listening. Listen before
choosing.

## Why Kokoro af_heart is the default

- It transcribes perfectly, including lone letters and 11 to 20.
- Its timing suits a toddler: about 0.55 s for a number and 1.2 s for "Feed the red fish!",
  with a clear pause between "C!" and "C is for cow."
- It is Apache-2.0, needs no GPU, and regenerates about 40 lines in under a minute.

## How the candidates were picked

This machine has no GPU (Intel i7-1355U, 32 GB), so each engine must run on a CPU and be
predictable enough to regenerate about 250 lines without listening to each one.

- **Kokoro-82M** is the strongest small open model: Apache-2.0, fast on a CPU, and its
  dictionary-based G2P (misaki) produces correct phonemes for letter names and teen numbers.
- **Piper** is the previous engine. Its voices are fast but older and flatter.
- **Chatterbox** (MIT) stands in for the newer expressive LLM-style models. Orpheus (3B) is
  slower still on a CPU, and the F5-TTS and XTTS weights have non-commercial licences, so they
  were not sampled.

## Kokoro's short-utterance fix

Kokoro garbles the first sound of a very short utterance: on its own, "A!" was heard as "nay"
and "E!" as "Lee", in both voices and with any leading punctuation. The pipeline has Kokoro say
a throwaway "Hmm." first and cuts the audio where the real text starts, using Kokoro's word
timestamps. After that fix, "A!", "E!", "I!", "O!" and "C!" all transcribe correctly.

## Regenerating a folder

```sh
VOICE=kokoro:af_heart OUT=docs/voice-samples/kokoro-af_heart tools/gen_voice.sh docs/voice-samples/lines.txt
```
