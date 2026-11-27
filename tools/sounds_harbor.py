# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Ship Harbor sound effects, 22.05 kHz mono 16-bit WAV.

Run: uv run tools/sounds_harbor.py   (writes Resources/Sounds/sfx_harbor_*.wav)

- harbor_horn0..4: single short toots on a pentatonic ladder (0 lowest). The parade plays
  its pattern with them, and the size game gives small boats high toots, big boats low ones.
- harbor_gull: a soft, friendly two-note seagull call.
- harbor_flap: a quick wing flutter.
- harbor_ding: a gentle bell for "look here" hints.
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")


def t(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, attack, release):
    x = np.arange(n) / SR
    total = n / SR
    return np.clip(x / attack, 0, 1) * np.clip((total - x) / release, 0, 1)


def lowpass(sig, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    out = np.empty_like(sig)
    acc = 0.0
    for i, v in enumerate(sig):
        acc = (1 - a) * v + a * acc
        out[i] = acc
    return out


def mix(*parts):
    n = max(int(o * SR) + len(p) for o, p in parts)
    out = np.zeros(n)
    for offset, p in parts:
        o = int(offset * SR)
        out[o:o + len(p)] += p
    return out


def write(name, sig, gain):
    sig = sig / (np.max(np.abs(sig)) or 1.0) * gain
    with wave.open(os.path.join(OUT, f"sfx_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())


def toot(f, d=0.3):
    x = t(d)
    s = (np.sign(np.sin(2 * np.pi * f * x)) * 0.5
         + 0.45 * np.sin(2 * np.pi * f * 1.5 * x)
         + 0.35 * np.sin(2 * np.pi * f * 0.5 * x))
    s *= 1 + 0.02 * np.sin(2 * np.pi * 5 * x)
    return lowpass(s, 1400) * env(len(x), 0.025, 0.09)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(11)

    for i, f in enumerate((165, 196, 220, 262, 330)):
        write(f"harbor_horn{i}", toot(f), 0.65)

    # Seagull: two falling "kee-ow" calls, nasal but soft.
    def call(f0, f1, d):
        x = t(d)
        f = np.geomspace(f0, f1, len(x)) * (1 + 0.03 * np.sin(2 * np.pi * 28 * x))
        ph = 2 * np.pi * np.cumsum(f) / SR
        s = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
        return lowpass(s, 3000) * env(len(x), 0.02, 0.08)
    write("harbor_gull", mix((0, call(1500, 950, 0.22)), (0.27, call(1400, 850, 0.3))), 0.45)

    # Wing flutter: four soft noise puffs.
    def puff():
        x = t(0.07)
        return lowpass(rng.normal(0, 1, len(x)), 900) * np.sin(np.linspace(0, np.pi, len(x)))
    write("harbor_flap", mix(*[(i * 0.075, puff()) for i in range(4)]), 0.5)

    # Hint bell: one round, quiet tone.
    x = t(0.7)
    ding = (np.sin(2 * np.pi * 1047 * x) + 0.3 * np.sin(2 * np.pi * 2094 * x) * np.exp(-x * 6)) * np.exp(-x * 4.5)
    write("harbor_ding", ding * env(len(x), 0.004, 0.05), 0.4)


if __name__ == "__main__":
    main()
