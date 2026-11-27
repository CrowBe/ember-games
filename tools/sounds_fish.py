# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Feed the Fish sound effects, 22.05 kHz mono 16-bit WAV.

Run: uv run tools/sounds_fish.py   (writes Resources/Sounds/sfx_fish_*.wav)
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")
rng = np.random.default_rng(11)


def t(dur):
    return np.arange(int(SR * dur)) / SR


def fade(sig, attack=0.005, release=0.05):
    n = len(sig)
    x = np.arange(n) / SR
    return sig * np.clip(x / attack, 0, 1) * np.clip((n / SR - x) / release, 0, 1)


def bell(freq, dur, decay=5.0):
    x = t(dur)
    s = np.sin(2 * np.pi * freq * x) + 0.3 * np.sin(2 * np.pi * freq * 2.01 * x) * np.exp(-x * decay)
    return fade(s * np.exp(-x * decay), 0.003, 0.03)


def mix(*parts):
    n = max(int(o * SR) + len(p) for o, p in parts)
    out = np.zeros(n)
    for o, p in parts:
        out[int(o * SR):int(o * SR) + len(p)] += p
    return out


def write(name, sig, gain=0.7):
    sig = sig / (np.max(np.abs(sig)) or 1) * gain
    with wave.open(os.path.join(OUT, f"sfx_fish_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)

    # Glow: soft rising shimmer that points at the right answer without sounding like an error.
    write("glow", mix(*[(i * 0.06, bell(f, 0.5, 6)) for i, f in enumerate([660, 880, 1046, 1318])]), 0.35)

    # Home: a fish slips into its shell, a watery plip and a two-note "ta-da".
    x = t(0.12)
    plip = np.sin(2 * np.pi * np.cumsum(np.geomspace(500, 1400, len(x))) / SR) * np.exp(-x * 25)
    write("home", mix((0, plip), (0.1, bell(784, 0.35)), (0.2, bell(1175, 0.45))), 0.55)

    # Swirl: two colours stirring together, a wobbling upward glide.
    x = t(1.1)
    f = np.geomspace(300, 900, len(x)) * (1 + 0.08 * np.sin(2 * np.pi * 7 * x))
    swirl = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * x / x[-1]) ** 2
    write("swirl", mix((0, swirl * 0.6), (1.0, bell(1046, 0.6)), (1.08, bell(1568, 0.6))), 0.5)

    # Chest: a wooden creak then a twinkle of treasure.
    x = t(0.4)
    creak = rng.normal(0, 1, len(x)) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (40 + 60 * x) * x)))
    creak = np.convolve(creak, np.ones(12) / 12, mode="same") * np.exp(-x * 4)
    sparkle = mix(*[(0.35 + i * 0.07, bell(f, 0.4, 8)) for i, f in
                    enumerate([1318, 1568, 1760, 2093, 2637])])
    write("chest", mix((0, fade(creak, 0.02, 0.1) * 0.8), (0, sparkle)), 0.6)


if __name__ == "__main__":
    main()
