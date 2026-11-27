# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Snowflake Count sound effects, 22.05 kHz mono 16-bit WAV.

Run: uv run tools/sounds_snow.py   (writes Resources/Sounds/sfx_snow_*.wav)
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")


def t(dur):
    return np.arange(int(SR * dur)) / SR


def bell(freq, dur, decay=4.0):
    x = t(dur)
    tone = (np.sin(2 * np.pi * freq * x)
            + 0.45 * np.sin(2 * np.pi * freq * 2.0 * x) * np.exp(-x * decay * 1.5)
            + 0.2 * np.sin(2 * np.pi * freq * 3.01 * x) * np.exp(-x * decay * 2.5))
    attack = np.clip(x / 0.003, 0, 1)
    release = np.clip((dur - x) / 0.04, 0, 1)
    return tone * np.exp(-x * decay) * attack * release


def mix(*parts):
    n = max(int(o * SR) + len(p) for o, p in parts)
    out = np.zeros(n)
    for offset, p in parts:
        o = int(offset * SR)
        out[o:o + len(p)] += p
    return out


def write(name, sig, gain=0.8):
    peak = np.max(np.abs(sig)) or 1.0
    data = (sig / peak * gain * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, f"sfx_snow_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(11)

    # Counting notes: a rising C-major scale from C4, one note per count (1..20),
    # so a bigger number always sounds higher (C4 .. A6).
    steps = [0, 2, 4, 5, 7, 9, 11]
    for i in range(20):
        semis = 12 * (i // 7) + steps[i % 7]
        f = 261.63 * 2 ** (semis / 12)
        sig = mix((0, bell(f, 0.55, 6)), (0, 0.35 * bell(f * 2, 0.3, 9)))
        write(f"n{i + 1}", sig, 0.6)

    # Hint: a soft, curious two-note "hmm?" (never a buzzer).
    write("hint", mix((0, bell(784, 0.35, 7)), (0.16, bell(659, 0.45, 6))), 0.4)

    # Right answer: gentle rising triad.
    write("ding", mix((0, bell(1046.5, 0.4, 7)), (0.09, bell(1318.5, 0.4, 7)),
                      (0.18, bell(1568, 0.6, 5))), 0.55)

    # Sleigh bells for the sleds.
    parts = []
    for k in range(10):
        f = rng.uniform(2600, 3600)
        x = t(0.12)
        b = (np.sin(2 * np.pi * f * x) + 0.6 * np.sin(2 * np.pi * f * 1.48 * x)) * np.exp(-x * 30)
        parts.append((k * 0.05 + rng.uniform(0, 0.02), b))
    write("jingle", mix(*parts), 0.45)

    # Tracing: a bright two-note chime when a stroke is finished...
    write("chime", mix((0, bell(1568, 0.5, 6)), (0.07, bell(2093, 0.6, 5)),
                       (0.07, 0.3 * bell(3136, 0.3, 9))), 0.5)

    # ...and a glittering run up the scale when the whole numeral is written.
    run = [(k * 0.06, bell(1046.5 * 2 ** (s / 12), 0.5, 6))
           for k, s in enumerate([0, 4, 7, 12, 16, 19, 24])]
    glitter = []
    for k in range(14):
        f = rng.uniform(3000, 5200)
        x = t(0.08)
        glitter.append((0.15 + k * 0.035 + rng.uniform(0, 0.02),
                        0.25 * np.sin(2 * np.pi * f * x) * np.exp(-x * 40)))
    write("traced", mix(*run, *glitter), 0.55)


if __name__ == "__main__":
    main()
