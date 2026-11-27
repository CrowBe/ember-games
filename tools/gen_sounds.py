# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Synthesize the app's sound effects as 22.05 kHz mono 16-bit WAV files.

Run: uv run tools/gen_sounds.py   (writes Resources/Sounds/sfx_*.wav)
     EG_SOUNDS_OUT=play/Resources/Sounds uv run tools/gen_sounds.py tap whoosh ...
     writes only the named effects, into another app's folder. With no names, writes all of them.
     Every tools/sounds_*.py honours EG_SOUNDS_OUT too.
"""
import sys
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")


def t(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, attack=0.005, release=0.1, dur=None):
    """Attack/exponential-decay envelope over n samples."""
    x = np.arange(n) / SR
    total = n / SR
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    r = np.clip((total - x) / max(release, 1e-4), 0, 1)
    return a * r


def bell(freq, dur, decay=4.0):
    x = t(dur)
    tone = (np.sin(2 * np.pi * freq * x)
            + 0.5 * np.sin(2 * np.pi * freq * 2.0 * x) * np.exp(-x * decay * 1.5)
            + 0.25 * np.sin(2 * np.pi * freq * 3.01 * x) * np.exp(-x * decay * 2.5))
    return tone * np.exp(-x * decay) * env(len(x), 0.002, 0.03)


def sweep(f0, f1, dur, shape="sine"):
    x = t(dur)
    f = np.geomspace(f0, f1, len(x))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return np.sign(np.sin(ph)) * 0.5
    return np.sin(ph)


def lowpass(sig, cutoff):
    # Simple one-pole lowpass.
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


def pad(sig, dur):
    return np.concatenate([sig, np.zeros(int(SR * dur))])


ONLY = set(sys.argv[1:])


def write(name, sig, gain=0.8):
    if ONLY and name not in ONLY:
        return
    peak = np.max(np.abs(sig)) or 1.0
    sig = sig / peak * gain
    data = (sig * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, f"sfx_{name}.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(7)

    # Counting chimes: a rising C-major pentatonic, one note per count.
    penta = [523.25, 587.33, 659.25, 783.99, 880.00,
             1046.5, 1174.66, 1318.51, 1567.98, 1760.0]
    for i, f in enumerate(penta, 1):
        write(f"chime{i}", mix((0, bell(f, 0.9)), (0, 0.3 * bell(f * 2, 0.5, 6))), 0.7)

    # Pop: short downward blip with a click of noise.
    x = t(0.12)
    pop = sweep(900, 250, 0.12) * np.exp(-x * 30)
    pop[:200] += rng.normal(0, 0.4, 200) * np.linspace(1, 0, 200)
    write("pop", pop, 0.75)

    # Sparkle: cluster of high random bell tinkles.
    parts = [(i * 0.045, 0.5 * bell(rng.uniform(2000, 4200), 0.35, 9)) for i in range(8)]
    write("sparkle", mix(*parts), 0.5)

    # Soft tap blip for "nothing here" taps.
    write("tap", bell(1400, 0.18, 18), 0.4)

    # Whoosh: band-limited noise with swell.
    n = rng.normal(0, 1, int(SR * 0.5))
    n = lowpass(n, 1800) * np.sin(np.linspace(0, np.pi, len(n))) ** 2
    write("whoosh", n, 0.5)

    # Fanfare: C-E-G-C arpeggio then chord.
    notes = [523.25, 659.25, 783.99, 1046.5]
    parts = [(i * 0.13, bell(f, 0.6, 4)) for i, f in enumerate(notes)]
    parts += [(0.55, 0.7 * bell(f, 1.2, 2.5)) for f in notes]
    write("fanfare", mix(*parts), 0.75)

    # Ship horns: two toots, warm square through lowpass, three pitches.
    for name, f in (("horn_low", 147), ("horn_mid", 196), ("horn_high", 262)):
        def toot(d):
            x = t(d)
            s = (np.sign(np.sin(2 * np.pi * f * x)) * 0.6
                 + 0.4 * np.sin(2 * np.pi * f * 1.5 * x)
                 + 0.3 * np.sin(2 * np.pi * f * 0.5 * x))
            vib = 1 + 0.02 * np.sin(2 * np.pi * 5 * x)
            return lowpass(s * vib, 1200) * env(len(x), 0.03, 0.08)
        write(name, mix((0, toot(0.28)), (0.36, toot(0.5))), 0.7)

    # Bubble / splash: rising blips.
    parts = [(i * 0.07, sweep(rng.uniform(300, 500), rng.uniform(900, 1500), 0.08)
              * np.exp(-t(0.08) * 25)) for i in range(4)]
    write("bubble", mix(*parts), 0.6)

    # Munch: three noisy chomps.
    def chomp():
        x = t(0.09)
        c = rng.normal(0, 1, len(x)) * np.exp(-x * 45)
        return lowpass(c, 900) + 0.4 * sweep(220, 120, 0.09) * np.exp(-x * 30)
    write("munch", mix((0, chomp()), (0.14, chomp()), (0.28, chomp())), 0.7)

    # Bloop: gentle "float back" descending sine.
    write("bloop", sweep(700, 350, 0.25) * env(int(SR * 0.25), 0.01, 0.15), 0.5)

    # Boing: springy wobble for silly taps.
    x = t(0.45)
    f = 300 + 120 * np.sin(2 * np.pi * 9 * x) * np.exp(-x * 5)
    boing = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 5)
    write("boing", boing, 0.6)

    # Rustle: leafy noise bursts.
    n = rng.normal(0, 1, int(SR * 0.45))
    n = (n - lowpass(n, 2500)) * (0.6 + 0.4 * np.sin(np.linspace(0, 18, len(n))) ** 2)
    n *= np.sin(np.linspace(0, np.pi, len(n)))
    write("rustle", n, 0.45)

    # Slide-whistle up (peek / pop-out).
    write("slide", sweep(400, 1300, 0.3) * env(int(SR * 0.3), 0.01, 0.06), 0.45)

    # Giggle: quick bouncy triplet.
    parts = [(i * 0.09, bell(f, 0.15, 14)) for i, f in enumerate([880, 1100, 990, 1320])]
    write("giggle", mix(*parts), 0.5)


if __name__ == "__main__":
    main()
