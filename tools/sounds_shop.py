# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Ember's Shop sound effects, 22.05 kHz mono 16-bit WAV.

Run: EG_SOUNDS_OUT=play/Resources/Sounds uv run tools/sounds_shop.py
     (without EG_SOUNDS_OUT it writes Resources/Sounds, the Ember Games folder)

- shop_bell: the door bell, two bright dings
- shop_beep: the scanner's single beep
- shop_kaching: the till opening, a clack and a ring
- shop_clink / shop_drop: a coin touched, a coin dropped into the drawer
- shop_thud: goods set down on the wooden counter
- shop_rustle: a paper bag
- shop_step: one soft footstep
- shop_boop: a till key
- shop_drawer: the drawer sliding open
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


def ring(f, dur, decay):
    """A struck metal bell: a few inharmonic partials with their own decays."""
    x = t(dur)
    s = (np.sin(2 * np.pi * f * x)
         + 0.55 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x * decay * 1.6)
         + 0.35 * np.sin(2 * np.pi * f * 5.4 * x) * np.exp(-x * decay * 2.6))
    return s * np.exp(-x * decay) * env(len(x), 0.001, 0.02)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(23)

    # Door bell: two quick dings, the second a little lower, with a small shimmer.
    write("shop_bell", mix((0, ring(2093, 0.9, 4.5)), (0.17, 0.8 * ring(1760, 1.0, 4.2)), (0.02, 0.3 * ring(4186, 0.4, 9))), 0.6)

    # Scanner: a clean, short beep (square-ish through a lowpass so it is not harsh).
    x = t(0.11)
    beep = np.sign(np.sin(2 * np.pi * 1850 * x)) * 0.5 + 0.5 * np.sin(2 * np.pi * 1850 * x)
    write("shop_beep", lowpass(beep, 4200) * env(len(x), 0.004, 0.03), 0.5)

    # Till: a mechanical clack, then the bell ring "ka-ching".
    clack = lowpass(rng.normal(0, 1, int(SR * 0.05)), 2500) * np.exp(-t(0.05) * 70)
    clack2 = lowpass(rng.normal(0, 1, int(SR * 0.05)), 1800) * np.exp(-t(0.05) * 60)
    write("shop_kaching", mix((0, clack), (0.07, 0.7 * clack2), (0.16, ring(1568, 1.2, 3.2)), (0.16, 0.6 * ring(2349, 0.9, 4))), 0.7)

    # Coin touched: a short bright clink.
    write("shop_clink", mix((0, ring(3300, 0.35, 12)), (0.025, 0.6 * ring(4700, 0.25, 16))), 0.55)
    # Coin dropped into the drawer: a clink then a duller clatter.
    write("shop_drop", mix((0, ring(2700, 0.3, 14)), (0.06, 0.7 * ring(3500, 0.3, 14)),
                           (0.09, 0.5 * lowpass(rng.normal(0, 1, int(SR * 0.08)), 1500) * np.exp(-t(0.08) * 40))), 0.6)

    # Goods set down on wood: a soft knock.
    x = t(0.12)
    knock = np.sin(2 * np.pi * 190 * x) * np.exp(-x * 38) + 0.6 * np.sin(2 * np.pi * 330 * x) * np.exp(-x * 55)
    knock += lowpass(rng.normal(0, 1, len(x)), 1500) * np.exp(-x * 90) * 0.4
    write("shop_thud", knock, 0.6)

    # Paper bag: crinkly noise bursts.
    n = rng.normal(0, 1, int(SR * 0.5))
    n = (n - lowpass(n, 1800)) * (0.5 + 0.5 * np.abs(np.sin(np.linspace(0, 30, len(n)) ** 1.1)))
    n *= np.sin(np.linspace(0, np.pi, len(n))) ** 0.7
    write("shop_rustle", n, 0.45)

    # One soft footstep.
    x = t(0.09)
    step = lowpass(rng.normal(0, 1, len(x)), 700) * np.exp(-x * 55) + 0.5 * np.sin(2 * np.pi * 110 * x) * np.exp(-x * 45)
    write("shop_step", step, 0.35)

    # Till key: a round, friendly boop.
    x = t(0.09)
    write("shop_boop", (np.sin(2 * np.pi * 560 * x) + 0.3 * np.sin(2 * np.pi * 1120 * x)) * np.exp(-x * 30), 0.5)

    # Drawer sliding open: a rough rush then a thunk.
    n = lowpass(rng.normal(0, 1, int(SR * 0.28)), 1300) * np.sin(np.linspace(0, np.pi, int(SR * 0.28))) ** 1.5
    x = t(0.1)
    thunk = np.sin(2 * np.pi * 120 * x) * np.exp(-x * 40)
    write("shop_drawer", mix((0, n), (0.26, thunk)), 0.6)


if __name__ == "__main__":
    main()
