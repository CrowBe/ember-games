# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Synthesize Animal Sounds effects as 22.05 kHz mono 16-bit WAV files.

Run: uv run tools/sounds_animals.py   (writes Resources/Sounds/sfx_animals_*.wav)

Animal calls use additive source-filter synthesis: a harmonic voice whose pitch follows a
contour, shaped by moving formant peaks (vowel-like resonances). Every call is cartoon-style
and gentle, and nothing is sampled.
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")
rng = np.random.default_rng(7)


def curve(points, n):
    """Piecewise-linear contour through (time_fraction, value) points, n samples."""
    xs, ys = zip(*points)
    return np.interp(np.linspace(0, 1, n), xs, ys)


def env(n, attack=0.02, release=0.08):
    x = np.arange(n) / SR
    total = n / SR
    return np.clip(x / attack, 0, 1) * np.clip((total - x) / release, 0, 1)


def voice(dur, f0, formants, vibrato=(0, 0), breath=0.0, harmonics=40, rough=0.0):
    """f0: contour points; formants: list of (freq contour points, bandwidth, gain)."""
    n = int(SR * dur)
    pitch = curve(f0, n)
    if vibrato[1]:
        pitch = pitch * (1 + vibrato[1] * np.sin(2 * np.pi * vibrato[0] * np.arange(n) / SR))
    phase = 2 * np.pi * np.cumsum(pitch) / SR
    fcurves = [(curve(f, n), bw, g) for f, bw, g in formants]
    out = np.zeros(n)
    for k in range(1, harmonics + 1):
        fk = pitch * k
        amp = np.zeros(n)
        for fc, bw, g in fcurves:
            amp += g / (1 + ((fk - fc) / (bw / 2)) ** 2)
        amp *= (fk < SR / 2 - 500) / k ** 0.6
        out += amp * np.sin(k * phase)
    if rough:
        out *= 1 + rough * np.sin(2 * np.pi * 32 * np.arange(n) / SR)
    if breath:
        out += breath * noise_band(n, 2500, 1500) * np.abs(out).max()
    return out * env(n)


def noise_band(n, center, width):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= np.exp(-(((f - center) / width) ** 2))
    sig = np.fft.irfft(spec, n)
    return sig / (np.abs(sig).max() + 1e-9)


def seq(*parts):
    """Concatenate (offset_seconds, signal) parts into one buffer."""
    n = max(int(o * SR) + len(p) for o, p in parts)
    out = np.zeros(n)
    for o, p in parts:
        i = int(o * SR)
        out[i:i + len(p)] += p
    return out


def write(name, sig, gain=0.8):
    sig = np.concatenate([sig, np.zeros(int(SR * 0.03))])
    sig = sig / (np.abs(sig).max() + 1e-9) * gain
    data = (np.clip(sig, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, f"sfx_animals_{name}.wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print(os.path.basename(path))


def main():
    os.makedirs(OUT, exist_ok=True)
    # Cat: "mee-ow", formants open from i to a then close to u.
    write("cat", voice(0.75, [(0, 520), (0.35, 720), (1, 430)],
                       [([(0, 400), (0.4, 950), (1, 420)], 250, 1.0),
                        ([(0, 2300), (0.4, 1500), (1, 850)], 350, 0.7)], vibrato=(6, 0.015)), 0.7)
    # Dog: two friendly woofs.
    woof = lambda: voice(0.2, [(0, 330), (0.3, 360), (1, 200)],
                         [([(0, 500), (1, 650)], 300, 1.0), ([(0, 1100), (1, 900)], 400, 0.6)], breath=0.15)
    write("dog", seq((0, woof()), (0.28, woof())), 0.75)
    # Cow: a long low moo, mmm opening to ooo.
    write("cow", voice(1.2, [(0, 115), (0.3, 140), (0.8, 125), (1, 95)],
                       [([(0, 250), (0.2, 380), (1, 330)], 150, 1.0),
                        ([(0, 900), (0.2, 750), (1, 650)], 200, 0.5)], vibrato=(4, 0.01), harmonics=60), 0.8)
    # Pig: two nasal grunts.
    oink = lambda: voice(0.18, [(0, 190), (1, 130)], [([(0, 350), (1, 450)], 200, 1.0), ([(0, 1300), (1, 1100)], 300, 0.6)],
                         rough=0.6, breath=0.2, harmonics=50)
    write("pig", seq((0, oink()), (0.24, oink())), 0.7)
    # Duck: buzzy nasal quack, twice.
    quack = lambda: voice(0.2, [(0, 300), (0.5, 280), (1, 220)],
                          [([(0, 700), (1, 600)], 160, 1.0), ([(0, 1800), (1, 1600)], 220, 0.9)], harmonics=60)
    write("duck", seq((0, quack()), (0.27, quack())), 0.7)
    # Owl: soft hoo hoo.
    hoo = lambda d: voice(d, [(0, 360), (0.3, 390), (1, 340)], [([(0, 380), (1, 380)], 120, 1.0)], harmonics=4, breath=0.08)
    write("owl", seq((0, hoo(0.32)), (0.42, hoo(0.5))), 0.6)
    # Bear: a small, friendly growl.
    write("bear", voice(0.7, [(0, 95), (0.5, 110), (1, 85)],
                        [([(0, 450), (1, 550)], 300, 1.0), ([(0, 1000), (1, 900)], 300, 0.5)],
                        rough=0.8, breath=0.25, harmonics=70), 0.65)
    # Elephant: brassy trumpet rising then falling.
    write("elephant", voice(0.8, [(0, 420), (0.25, 760), (0.7, 700), (1, 560)],
                            [([(0, 1100), (1, 1300)], 600, 1.0), ([(0, 2400), (1, 2200)], 700, 0.7)],
                            vibrato=(9, 0.03), harmonics=30), 0.7)
    # Frog: "rib-bit", pulsed croaks.
    def croak(d, f):
        sig = voice(d, [(0, f), (1, f * 0.9)], [([(0, 500), (1, 400)], 300, 1.0), ([(0, 1400), (1, 1200)], 300, 0.4)])
        pulses = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 28 * np.arange(len(sig)) / SR))
        return sig * pulses
    write("frog", seq((0, croak(0.13, 230)), (0.2, croak(0.11, 260))), 0.7)
    # Horse: a whinny, high and trembling, falling.
    write("horse", voice(0.9, [(0, 900), (0.2, 1000), (1, 480)],
                         [([(0, 800), (1, 700)], 400, 1.0), ([(0, 1700), (1, 1400)], 500, 0.6)],
                         vibrato=(13, 0.08), harmonics=14), 0.6)
    # Mouse: three tiny squeaks.
    sq = lambda: voice(0.07, [(0, 2600), (1, 3300)], [([(0, 3000), (1, 3000)], 2000, 1.0)], harmonics=2)
    write("mouse", seq((0, sq()), (0.11, sq()), (0.22, sq())), 0.5)
    # Penguin: two honky squawks.
    honk = lambda: voice(0.22, [(0, 420), (0.4, 460), (1, 380)],
                         [([(0, 750), (1, 700)], 250, 1.0), ([(0, 1500), (1, 1300)], 300, 0.8)], rough=0.4, harmonics=40)
    write("penguin", seq((0, honk()), (0.3, honk())), 0.65)
    # Sheep: a wobbly baa.
    write("sheep", voice(0.75, [(0, 330), (0.2, 360), (1, 300)],
                         [([(0, 600), (0.2, 850), (1, 800)], 300, 1.0), ([(0, 1500), (1, 1250)], 350, 0.6)],
                         vibrato=(7.5, 0.05), harmonics=40), 0.7)
    # Seal: arf arf arf.
    arf = lambda: voice(0.14, [(0, 520), (1, 360)], [([(0, 800), (1, 700)], 300, 1.0), ([(0, 1300), (1, 1100)], 300, 0.6)], breath=0.15)
    write("seal", seq((0, arf()), (0.2, arf()), (0.4, arf())), 0.7)
    # Whale: slow gliding song with a soft echo.
    song = voice(1.6, [(0, 220), (0.35, 440), (0.7, 330), (1, 260)], [([(0, 400), (1, 600)], 500, 1.0)], harmonics=5)
    write("whale", seq((0, song), (0.25, 0.35 * song), (0.5, 0.15 * song)), 0.6)

    # Sign flip-in: soft wooden tock.
    n = int(SR * 0.12)
    x = np.arange(n) / SR
    tock = np.sin(2 * np.pi * 620 * x) * np.exp(-x * 45) + 0.4 * noise_band(n, 1800, 600) * np.exp(-x * 80)
    write("sign", tock, 0.5)
    # Hint glow: a gentle rising shimmer.
    parts = []
    for i, f in enumerate([1047, 1319, 1568, 2093]):
        m = int(SR * 0.5)
        xx = np.arange(m) / SR
        parts.append((i * 0.07, np.sin(2 * np.pi * f * xx) * np.exp(-xx * 7) * env(m, 0.005, 0.05)))
    write("glow", seq(*parts), 0.4)

    # Rabbit: rabbits are quiet, so two soft hops (a low thump with a little sniff after).
    def thump():
        m = int(SR * 0.16)
        xx = np.arange(m) / SR
        f = 140 * np.exp(-xx * 9) + 60
        return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-xx * 22)
    m = int(SR * 0.09)
    sniff = noise_band(m, 3500, 1500) * env(m, 0.01, 0.05) * 0.25
    write("rabbit", seq((0, thump()), (0.22, thump()), (0.48, sniff), (0.6, sniff)), 0.7)
    # Sleigh bells for the sled: a shimmer of small bright bells.
    parts = []
    for i in range(14):
        m = int(SR * 0.35)
        xx = np.arange(m) / SR
        f = rng.uniform(2600, 3400)
        bell = (np.sin(2 * np.pi * f * xx) + 0.5 * np.sin(2 * np.pi * f * 2.76 * xx)) * np.exp(-xx * 14)
        parts.append((i * 0.075 + rng.uniform(0, 0.03), bell * env(m, 0.002, 0.05) * rng.uniform(0.5, 1.0)))
    write("bells", seq(*parts), 0.45)


if __name__ == "__main__":
    main()
