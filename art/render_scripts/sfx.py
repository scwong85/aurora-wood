"""Synthesises every sound effect. Usage: python sfx.py OUT_DIR"""
import math
import os
import sys
import wave

import numpy as np

RATE = 32000
rng = np.random.default_rng(12)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def env(x, attack=0.005, decay=8.0):
    return np.minimum(1, x / attack) * np.exp(-x * decay)


def tone(start, end, seconds, shape="sine", decay=8.0, attack=0.005, vibrato=0.0):
    x = t(seconds)
    freq = start * (end / start) ** (x / seconds) * (1 + vibrato * np.sin(x * 40))
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    wave_ = {"sine": np.sin(phase), "tri": 2 / np.pi * np.arcsin(np.sin(phase)), "square": np.tanh(3 * np.sin(phase)) * 0.6}[shape]
    return wave_ * env(x, attack, decay)


def noise(seconds, low, high, decay=10.0, attack=0.004, sweep=1.0):
    """Band-limited noise. `sweep` scales the band over time by crossfading two filters."""
    count = int(RATE * seconds)
    def band(lo, hi):
        spectrum = np.fft.rfft(rng.standard_normal(count))
        freq = np.fft.rfftfreq(count, 1 / RATE)
        spectrum *= np.exp(-((np.log2(np.maximum(freq, 1)) - math.log2((lo * hi) ** 0.5)) / max(0.3, math.log2(hi / lo) / 2)) ** 2)
        out = np.fft.irfft(spectrum, count)
        return out / np.abs(out).max()
    k = np.linspace(0, 1, count)
    return (band(low, high) * (1 - k) + band(low * sweep, high * sweep) * k) * env(t(seconds), attack, decay)


def mix(*parts):
    """parts: (offset seconds, gain, samples)"""
    size = max(int(o * RATE) + len(s) for o, _, s in parts)
    out = np.zeros(size)
    for offset, gain, samples in parts:
        start = int(offset * RATE)
        out[start:start + len(samples)] += samples * gain
    return out


def ring(freq, seconds, decay):
    """Struck metal: partials that do not line up, the high ones dying first."""
    return mix(*[(0, gain, tone(freq * ratio, freq * ratio, seconds, "sine", decay * (1 + 0.5 * i), 0.002))
                 for i, (ratio, gain) in enumerate(((1, 0.6), (1.51, 0.4), (2.27, 0.35), (3.16, 0.2)))])


def notes(sequence, step, seconds=0.35, shape="tri", decay=7.0):
    return mix(*[(i * step, 0.6, tone(f, f, seconds, shape, decay)) for i, f in enumerate(sequence)])


SOUNDS = {
    "jump": lambda: tone(260, 620, 0.16, "tri", 12),
    "swing": lambda: noise(0.2, 900, 3600, 14, 0.03, 0.5),
    "shoot": lambda: mix((0, 0.8, noise(0.16, 1500, 5000, 22, 0.002, 0.6)), (0, 0.5, tone(420, 180, 0.12, "tri", 20))),
    "cast": lambda: mix((0, 0.5, tone(500, 1300, 0.28, "sine", 8, 0.02, 0.03)), (0.03, 0.3, tone(760, 1900, 0.24, "sine", 9, 0.02)), (0, 0.15, noise(0.25, 3000, 8000, 12, 0.03))),
    "burst": lambda: mix((0, 0.9, noise(0.5, 120, 900, 7, 0.005, 0.5)), (0, 0.6, tone(150, 50, 0.4, "sine", 7)), (0.02, 0.3, noise(0.3, 1500, 5000, 12))),
    "hit": lambda: mix((0, 0.7, noise(0.09, 400, 2400, 40, 0.001)), (0, 0.8, tone(240, 90, 0.11, "tri", 24, 0.001))),
    "crit": lambda: mix((0, 0.8, noise(0.14, 500, 3500, 26, 0.001)), (0, 0.8, tone(330, 80, 0.18, "tri", 16, 0.001)), (0.02, 0.35, tone(1500, 2200, 0.16, "sine", 16))),
    "hurt": lambda: mix((0, 0.8, tone(420, 160, 0.2, "square", 11)), (0, 0.4, noise(0.1, 300, 1500, 26))),
    "death": lambda: notes((392, 330, 277, 196), 0.16, 0.5, "tri", 5),
    "monster_die": lambda: mix((0, 0.6, tone(500, 110, 0.24, "tri", 9)), (0.05, 0.4, noise(0.22, 600, 2500, 13, 0.01, 0.4))),
    "coin": lambda: mix((0, 0.5, tone(1320, 1320, 0.1, "tri", 20)), (0.06, 0.6, tone(1760, 1760, 0.28, "tri", 11))),
    "pickup": lambda: notes((660, 990), 0.06, 0.16, "tri", 15),
    "potion": lambda: mix(*[(i * 0.055, 0.6, tone(320 + i * 70, 520 + i * 90, 0.08, "sine", 18)) for i in range(4)]),
    "heal": lambda: notes((523, 659, 784, 1047), 0.07, 0.4, "sine", 7),
    "buff": lambda: mix((0, 0.8, notes((440, 554, 659), 0.06, 0.35, "tri", 8)), (0, 0.2, noise(0.4, 3000, 8000, 7, 0.1))),
    "dash": lambda: noise(0.28, 500, 2200, 10, 0.03, 2.2),
    "level_up": lambda: mix((0, 0.8, notes((523, 659, 784, 1047, 1319), 0.09, 0.5, "tri", 5)), (0.36, 0.5, notes((1047, 1319, 1568), 0.0, 0.8, "sine", 3.5)), (0.3, 0.12, noise(0.7, 4000, 9000, 5, 0.1))),
    "quest": lambda: notes((587, 740, 880, 1175), 0.1, 0.45, "tri", 6),
    "portal": lambda: mix((0, 0.5, tone(220, 880, 0.55, "sine", 4, 0.08, 0.04)), (0.05, 0.4, tone(330, 1320, 0.5, "sine", 5, 0.08, 0.05)), (0, 0.2, noise(0.5, 1500, 5000, 5, 0.15, 1.8))),
    "equip": lambda: mix((0, 0.7, noise(0.08, 1500, 5000, 36, 0.001)), (0.05, 0.6, tone(900, 700, 0.12, "tri", 24))),
    "click": lambda: mix((0, 0.6, tone(720, 540, 0.05, "tri", 50, 0.001)), (0, 0.25, noise(0.03, 1500, 5000, 90, 0.001))),
    "upgrade": lambda: mix((0, 0.7, notes((784, 988, 1175, 1568), 0.06, 0.5, "sine", 6)), (0, 0.2, noise(0.6, 4000, 9000, 6, 0.05))),
    "fail": lambda: mix((0, 0.6, tone(300, 130, 0.35, "square", 7)), (0, 0.4, noise(0.3, 400, 1800, 9, 0.01, 0.4))),
    "roar": lambda: mix((0, 0.9, tone(110, 62, 1.1, "square", 2.6, 0.08, 0.06)), (0, 0.7, noise(1.0, 90, 500, 3.2, 0.08, 0.7))),
    "root": lambda: mix((0, 0.9, noise(0.4, 80, 600, 8, 0.002, 0.6)), (0, 0.7, tone(120, 45, 0.35, "sine", 8))),
    "drop": lambda: tone(900, 300, 0.4, "sine", 6, 0.03),
    # Blades. Metal rings on inharmonic partials; heavier swings are lower and slower.
    "blade": lambda: mix((0, 0.8, noise(0.16, 1800, 6500, 18, 0.02, 0.5)), (0.03, 0.12, ring(2600, 0.22, 16))),
    "blade_wide": lambda: mix((0, 0.9, noise(0.3, 900, 4500, 9, 0.05, 0.45)), (0.05, 0.12, ring(1900, 0.3, 11))),
    "blade_heavy": lambda: mix((0, 0.9, noise(0.3, 350, 1700, 10, 0.07, 0.5)), (0.05, 0.4, tone(170, 70, 0.25, "sine", 10, 0.04))),
    "blade_rise": lambda: mix((0, 0.8, noise(0.2, 900, 3500, 13, 0.02, 2.4)), (0.09, 0.8, noise(0.24, 1400, 5000, 12, 0.02, 2.0)), (0.1, 0.18, ring(2300, 0.4, 9))),
    "blade_thrust": lambda: mix((0, 0.9, noise(0.24, 2200, 8000, 12, 0.08, 0.5)), (0.08, 0.3, ring(3100, 0.3, 14)), (0.08, 0.4, tone(300, 90, 0.14, "tri", 18))),
    "blade_spin": lambda: mix(*[(i * 0.11, 0.6 + 0.12 * i, noise(0.2, 700, 3600, 12, 0.05, 1.5)) for i in range(4)], (0.33, 0.15, ring(2100, 0.4, 9))),
    "blade_wave": lambda: mix((0, 0.8, noise(0.5, 700, 3800, 5, 0.05, 1.9)), (0.04, 0.35, tone(420, 980, 0.45, "sine", 5, 0.04, 0.02)), (0.04, 0.14, ring(1700, 0.6, 6))),
    "sheathe": lambda: mix((0, 0.35, noise(0.22, 3000, 9000, 6, 0.12, 1.5)), (0.24, 0.9, noise(0.16, 2500, 9000, 20, 0.003, 0.5)), (0.24, 0.35, ring(3400, 0.7, 5))),
    "blade_finish": lambda: mix((0, 0.9, noise(0.5, 200, 1500, 7, 0.002, 0.4)), (0, 0.8, tone(140, 42, 0.5, "sine", 6, 0.002)), (0, 0.4, ring(1500, 1.1, 3.6)), (0.04, 0.3, ring(2250, 1.0, 4.2)), (0.03, 0.25, noise(0.6, 4000, 10000, 6, 0.01, 0.7))),
    "blade_rain": lambda: mix(*[(i * 0.05, 0.5, mix((0, 0.7, noise(0.1, 500, 3000, 30, 0.002)), (0, 0.35, ring(1800 + 170 * (i * 5 % 7), 0.35, 11)))) for i in range(9)]),
    "impact_blade": lambda: mix((0, 0.8, noise(0.1, 1500, 7000, 32, 0.001)), (0, 0.25, ring(2900, 0.2, 18)), (0, 0.4, tone(260, 110, 0.09, "tri", 28, 0.001))),
    "impact_heavy": lambda: mix((0, 0.9, noise(0.28, 120, 1100, 13, 0.001, 0.5)), (0, 0.9, tone(150, 45, 0.32, "sine", 9, 0.001)), (0, 0.3, noise(0.08, 2000, 6000, 40, 0.001))),
    # Voices of steel and courage.
    "guard": lambda: mix((0, 0.6, noise(0.08, 900, 4000, 34, 0.001)), (0, 0.5, ring(880, 0.6, 6)), (0.05, 0.4, ring(1320, 0.5, 7))),
    "war_cry": lambda: mix((0, 0.5, tone(196, 294, 0.6, "square", 3.2, 0.06, 0.012)), (0.02, 0.45, tone(294, 440, 0.6, "square", 3.4, 0.06, 0.012)), (0.12, 0.35, notes((587, 740, 880), 0.07, 0.4, "tri", 6))),
    "oath": lambda: mix((0, 0.45, ring(660, 1.1, 3.2)), (0.1, 0.4, ring(990, 1.0, 3.6)), (0.2, 0.4, ring(1320, 0.9, 4)), (0.05, 0.15, noise(0.8, 3500, 9000, 4, 0.2))),
}

if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for name, make in SOUNDS.items():
        samples = make()
        samples = samples / np.abs(samples).max() * 0.7
        fade = min(len(samples), 400)
        samples[-fade:] *= np.linspace(1, 0, fade)
        with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(np.int16(samples * 32767).tobytes())
