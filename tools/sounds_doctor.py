# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Ember Play Doctor sound effects, 22.05 kHz mono 16-bit WAV.

Run: EG_SOUNDS_OUT=play/Resources/Sounds uv run tools/sounds_doctor.py
(writes sfx_doctor_*.wav; without EG_SOUNDS_OUT it writes to Resources/Sounds like the other games)

The patients' sneezes and giggles are made, not recorded: a sneeze is two rising "ah"s and a
noise burst, a giggle is four little gliding chirps. Everything is soft and short so a toddler
tapping fast does not get a wall of noise.

  knock door hop              arriving
  heart thermo steam          stethoscope, thermometer (rising beeps, then a ding)
  plaster plip gulp cream     plaster peel and pat, a drip, medicine, cream
  scan found                  x-ray hum (replayed while she drags) and the "I found it" chime
  ladybird tick               the ear game
  sneeze honk giggle rumble   the patient
  wrap warm                   cast wrapping, a cosy chime for the warm bottle
  pop bloop sticker           tools appearing and going home, the sticker stamp
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.environ.get("EG_SOUNDS_OUT") or os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")
RNG = np.random.default_rng(7)


def t(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, attack=0.005, release=0.1):
    x = np.arange(n) / SR
    total = n / SR
    return np.clip(x / max(attack, 1e-4), 0, 1) * np.clip((total - x) / max(release, 1e-4), 0, 1)


def lowpass(sig, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    out = np.empty_like(sig)
    acc = 0.0
    for i, v in enumerate(sig):
        acc = (1 - a) * v + a * acc
        out[i] = acc
    return out


def highpass(sig, cutoff):
    return sig - lowpass(sig, cutoff)


def mix(*parts):
    n = max(int(o * SR) + len(p) for o, p in parts)
    out = np.zeros(n)
    for offset, p in parts:
        o = int(offset * SR)
        out[o:o + len(p)] += p
    return out


def plus(*sigs):
    return mix(*[(0, g) for g in sigs])


def write(name, sig, gain=0.6):
    sig = sig / (np.max(np.abs(sig)) or 1.0) * gain
    with wave.open(os.path.join(OUT, f"sfx_doctor_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())


def glide(f0, f1, dur, wave_="sine", vib=0.0, vib_hz=6.0):
    x = t(dur)
    f = np.geomspace(f0, f1, len(x)) * (1 + vib * np.sin(2 * np.pi * vib_hz * x))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if wave_ == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if wave_ == "square":
        return np.sign(np.sin(ph)) * 0.6
    return np.sin(ph)


def bell(freq, dur, decay=5.0):
    x = t(dur)
    tone = (np.sin(2 * np.pi * freq * x) + 0.4 * np.sin(2 * np.pi * freq * 2.0 * x) * np.exp(-x * 8)
            + 0.2 * np.sin(2 * np.pi * freq * 3.01 * x) * np.exp(-x * 12))
    return tone * np.exp(-x * decay) * env(len(x), 0.002, 0.03)


def thump(f, dur=0.12, decay=30.0):
    x = t(dur)
    return np.sin(2 * np.pi * f * x * (1 - 0.3 * x / dur)) * np.exp(-x * decay) * env(len(x), 0.002, 0.02)


def noise(dur):
    return RNG.standard_normal(int(SR * dur))


def main():
    os.makedirs(OUT, exist_ok=True)

    # Knock, knock, knock: wood thumps with a little tap on top.
    def knock1():
        x = t(0.09)
        body = plus(thump(190, 0.09, 45), 0.5 * thump(380, 0.09, 60))
        click = highpass(noise(0.09), 1500) * np.exp(-x * 120) * 0.5
        return body + click
    write("knock", mix((0, knock1()), (0.2, knock1()), (0.4, 0.9 * knock1())), 0.7)

    # A soft latch and a short creak.
    creak = lowpass(glide(150, 260, 0.35, "saw", vib=0.04, vib_hz=18), 900) * env(int(SR * 0.35), 0.05, 0.12) * 0.35
    latch = thump(300, 0.06, 60) * 0.8
    write("door", mix((0, creak), (0.33, latch)), 0.5)

    # A hop: a soft boing.
    write("hop", glide(240, 420, 0.16) * np.exp(-t(0.16) * 9) * env(int(SR * 0.16), 0.004, 0.05), 0.5)

    # Heartbeat: lub, dub.
    write("heart", mix((0, plus(thump(62, 0.2, 18), 0.4 * thump(124, 0.1, 40))), (0.24, 0.8 * thump(74, 0.18, 22))), 0.8)

    # Thermometer: climbing beeps, then a happy ding.
    beeps = []
    for i in range(6):
        f = 880 * (1.09 ** (i * 2))
        b = np.sin(2 * np.pi * f * t(0.07)) * env(int(SR * 0.07), 0.004, 0.02)
        beeps.append((i * 0.16, b * (0.6 + i * 0.07)))
    write("thermo", mix(*beeps, (1.05, bell(1760, 0.6, 4.0) * 0.9)), 0.6)

    # Steam: a soft "pssht".
    s = lowpass(highpass(noise(0.55), 900), 4200) * env(int(SR * 0.55), 0.08, 0.35)
    write("steam", s, 0.35)

    # Plaster: peel, then a pat.
    x = t(0.16)
    peel = highpass(noise(0.16), 1800) * (0.6 + 0.4 * np.sin(2 * np.pi * 55 * x)) * env(len(x), 0.01, 0.05)
    pat = plus(thump(130, 0.1, 40), 0.3 * lowpass(noise(0.1), 900) * np.exp(-t(0.1) * 50))
    write("plaster", mix((0, peel * 0.6), (0.17, pat)), 0.7)

    # A drip (plip), a gulp (glug glug), cream (splorp).
    write("plip", glide(1500, 650, 0.1) * np.exp(-t(0.1) * 25) * env(int(SR * 0.1), 0.002, 0.03), 0.5)
    glug = lambda f0, f1: lowpass(glide(f0, f1, 0.13, "square"), 800) * env(int(SR * 0.13), 0.01, 0.04)
    write("gulp", mix((0, glug(330, 150)), (0.17, 0.85 * glug(280, 120)), (0.33, 0.7 * thump(140, 0.12, 25))), 0.6)
    bub = lowpass(noise(0.3), 700) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t(0.3))) * env(int(SR * 0.3), 0.02, 0.18)
    write("cream", bub + 0.2 * glide(220, 520, 0.3) * np.exp(-t(0.3) * 7), 0.55)

    # X-ray scanner hum: steady with a gentle pulse, so repeating it while she drags sounds continuous.
    x = t(0.62)
    hum = (np.sin(2 * np.pi * 150 * x) + 0.5 * np.sin(2 * np.pi * 301 * x) + 0.25 * np.sin(2 * np.pi * 452 * x))
    hum *= 0.8 + 0.2 * np.sin(2 * np.pi * 9 * x)
    write("scan", hum * env(len(x), 0.06, 0.1), 0.35)
    write("found", mix((0, bell(1568, 0.5, 5)), (0.16, bell(2093, 0.7, 4.5)), (0.34, bell(2637, 0.7, 4))), 0.65)

    # Ladybird buzz and a tweezers click.
    x = t(0.85)
    lad = lowpass(glide(185, 230, 0.85, "saw", vib=0.05, vib_hz=7), 1500) * (0.55 + 0.45 * np.sin(2 * np.pi * 48 * x))
    write("ladybird", lad * env(len(x), 0.08, 0.3), 0.4)
    tick = highpass(noise(0.025), 2500) * np.exp(-t(0.025) * 150)
    write("tick", mix((0, tick), (0.12, 0.8 * tick)), 0.5)

    # Sneeze: ah ... ah ... CHOO.
    def ah(f0, f1, d):
        return lowpass(glide(f0, f1, d, "saw", vib=0.02), 1700) * env(int(SR * d), 0.04, 0.08)
    x = t(0.22)
    choo = lowpass(highpass(noise(0.22), 500), 3800) * np.exp(-x * 11) * env(len(x), 0.004, 0.05)
    write("sneeze", mix((0, ah(260, 360, 0.25)), (0.32, ah(300, 430, 0.27)), (0.72, plus(choo * 1.2, thump(110, 0.2, 14) * 0.7))), 0.8)

    # Nose-blowing honk (twice), a nasal buzz.
    def honk(d=0.3):
        return lowpass(glide(230, 190, d, "square", vib=0.03, vib_hz=9), 1300) * env(int(SR * d), 0.02, 0.1)
    write("honk", mix((0, honk(0.32)), (0.42, 0.85 * honk(0.26)), (0.72, lowpass(noise(0.12), 2500) * np.exp(-t(0.12) * 25) * 0.4)), 0.65)

    # Giggle: four chirps.
    ch = []
    for i in range(4):
        d = 0.09
        c = glide(520 + i * 30, 900 + i * 20, d, vib=0.04, vib_hz=25) * env(int(SR * d), 0.008, 0.04) * (1 - i * 0.12)
        ch.append((i * 0.14, c))
    write("giggle", mix(*ch), 0.5)

    # Tummy rumble: low gurgles.
    x = t(0.75)
    rb = lowpass(noise(0.75), 260) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * x)) * env(len(x), 0.08, 0.25)
    gl = lowpass(glide(160, 70, 0.22, "square"), 500) * env(int(SR * 0.22), 0.02, 0.08)
    write("rumble", mix((0, rb * 1.3), (0.1, 0.6 * gl), (0.46, 0.5 * gl)), 0.7)

    # Cast wrapping: a ripple of velcro-like noise and a thump.
    x = t(0.5)
    wr = highpass(noise(0.5), 1200) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 22 * x))) * env(len(x), 0.02, 0.15)
    write("wrap", mix((0, wr * 0.5), (0.46, thump(120, 0.1, 35))), 0.6)
    # Warm bottle: a cosy two-note chime.
    write("warm", mix((0, bell(392, 0.9, 3.0)), (0.12, bell(494, 0.9, 3.0)), (0.24, 0.8 * bell(587, 0.9, 3.2))), 0.5)

    # Pop (a tool appears), bloop (it goes home), sticker stamp.
    write("pop", glide(500, 1100, 0.09) * env(int(SR * 0.09), 0.003, 0.04), 0.5)
    write("bloop", glide(560, 330, 0.16) * np.exp(-t(0.16) * 8) * env(int(SR * 0.16), 0.003, 0.05), 0.5)
    write("sticker", mix((0, plus(thump(150, 0.1, 30), 0.3 * highpass(noise(0.05), 2000) * np.exp(-t(0.05) * 90))),
                         (0.08, bell(1319, 0.5, 6)), (0.2, bell(1568, 0.5, 6)), (0.32, bell(2093, 0.7, 5))), 0.65)


if __name__ == "__main__":
    main()
