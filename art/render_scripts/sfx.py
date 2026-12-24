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


def chimes(sequence, step, seconds, decay):
    return mix(*[(i * step, 0.5, ring(f, seconds, decay)) for i, f in enumerate(sequence)])


def crackle(seconds, count):
    """Dry snaps scattered over time, for fire and breaking things."""
    return mix((0, 1, np.zeros(int(RATE * seconds))), *[(rng.random() * seconds * 0.85, 0.3 + 0.6 * rng.random(), noise(0.03, 1500, 7000, 90, 0.0005)) for _ in range(count)])


def rubble(seconds, count):
    return mix((0, 1, np.zeros(int(RATE * seconds))), *[(rng.random() * seconds * 0.8, 0.3 + 0.6 * rng.random(), noise(0.08, 200, 1300, 40, 0.001)) for _ in range(count)])


def buzz(seconds, freq, decay):
    x = t(seconds)
    jitter = np.repeat(rng.random(len(x) // 220 + 1), 220)[:len(x)]
    return np.sign(np.sin(2 * np.pi * np.cumsum(freq * (0.6 + jitter)) / RATE)) * (0.35 + 0.65 * jitter) * env(x, 0.001, decay) * 0.6


def growl(freq, seconds):
    x = t(seconds)
    phase = 2 * np.pi * np.cumsum(freq * (1.25 - 0.5 * x / seconds)) / RATE
    return np.tanh(2.5 * np.sin(phase) + 1.2 * np.sin(phase * 1.5)) * (0.65 + 0.35 * np.sin(2 * np.pi * 27 * x)) * env(x, 0.07, 3.5) * 0.7


def voice(freq, seconds):
    """A soft sung 'ah': a few harmonics with slow vibrato."""
    return mix(*[(0, gain, tone(freq * n, freq * n, seconds, "sine", 2.0, 0.12, 0.006)) for n, gain in ((1, 0.6), (2, 0.3), (3, 0.16), (4, 0.06))])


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
    "parry": lambda: mix((0, 0.8, noise(0.05, 2500, 9500, 50, 0.0008)), (0, 0.6, ring(1980, 0.8, 5)), (0.012, 0.45, ring(2960, 0.7, 6)), (0, 0.5, tone(320, 120, 0.12, "tri", 22, 0.001))),
    "war_cry": lambda: mix((0, 0.5, tone(196, 294, 0.6, "square", 3.2, 0.06, 0.012)), (0.02, 0.45, tone(294, 440, 0.6, "square", 3.4, 0.06, 0.012)), (0.12, 0.35, notes((587, 740, 880), 0.07, 0.4, "tri", 6))),
    "oath": lambda: mix((0, 0.45, ring(660, 1.1, 3.2)), (0.1, 0.4, ring(990, 1.0, 3.6)), (0.2, 0.4, ring(1320, 0.9, 4)), (0.05, 0.15, noise(0.8, 3500, 9000, 4, 0.2))),
    # Fire
    "fire": lambda: mix((0, 0.9, noise(0.4, 300, 2200, 8, 0.03, 0.6)), (0, 0.4, crackle(0.4, 16))),
    "fire_big": lambda: mix((0, 0.9, noise(0.8, 120, 1400, 4.5, 0.04, 0.6)), (0, 0.6, tone(130, 50, 0.5, "sine", 6, 0.01)), (0.05, 0.4, crackle(0.7, 28))),
    "meteor": lambda: mix((0, 0.7, tone(900, 160, 0.6, "sine", 1.5, 0.05, 0.03)), (0, 0.6, noise(0.6, 2500, 7000, 1.5, 0.2, 0.2))),
    "nova": lambda: mix((0, 0.6, tone(80, 420, 0.9, "sine", 0.8, 0.4)), (0, 0.4, tone(120, 640, 0.9, "tri", 0.8, 0.5, 0.02)), (0, 0.5, noise(0.9, 300, 2000, 0.8, 0.6, 3))),
    "nova_burst": lambda: mix((0, 1.0, noise(1.4, 60, 900, 3, 0.002, 0.5)), (0, 0.9, tone(110, 28, 1.1, "sine", 3, 0.002)), (0.03, 0.4, crackle(1.2, 60)), (0.02, 0.3, ring(660, 1.2, 3))),
    "phoenix": lambda: mix((0, 0.6, tone(900, 1800, 0.35, "tri", 4, 0.05, 0.03)), (0.25, 0.6, tone(1800, 1100, 0.45, "tri", 4, 0.03, 0.04)), (0, 0.6, noise(0.7, 300, 2200, 5, 0.05, 0.6))),
    "fuse": lambda: mix((0, 0.7, noise(0.35, 4000, 9000, 4, 0.02, 0.8)), (0.02, 0.6, tone(220, 140, 0.1, "tri", 30))),
    "impact_fire": lambda: mix((0, 0.9, noise(0.22, 300, 2600, 16, 0.001, 0.5)), (0, 0.5, tone(200, 80, 0.16, "sine", 18, 0.001)), (0.02, 0.4, crackle(0.2, 9))),
    # Ice
    "ice": lambda: mix((0, 0.5, chimes((2093, 2637, 3136), 0.04, 0.35, 11)), (0, 0.5, noise(0.3, 3500, 9000, 11, 0.01))),
    "ice_big": lambda: mix((0, 0.6, chimes((1568, 2093, 2793, 3520), 0.05, 0.6, 7)), (0, 0.6, noise(0.5, 2000, 8000, 8, 0.01, 0.6)), (0.1, 0.6, crackle(0.35, 14))),
    "blizzard": lambda: mix((0, 0.9, noise(1.2, 500, 2500, 2.2, 0.25, 1.8)), (0.1, 0.35, chimes((2349, 2793, 2093, 3136, 2637), 0.13, 0.4, 9))),
    "impact_ice": lambda: mix((0, 0.8, noise(0.12, 2500, 9000, 26, 0.001)), (0, 0.45, chimes((2637, 3520), 0.02, 0.22, 16)), (0, 0.4, tone(320, 160, 0.08, "tri", 30, 0.001))),
    # Lightning
    "zap": lambda: mix((0, 0.8, buzz(0.22, 130, 14)), (0, 0.6, noise(0.12, 3000, 9000, 24, 0.001))),
    "thunder": lambda: mix((0, 0.9, noise(0.1, 1500, 9000, 24, 0.001)), (0, 0.5, buzz(0.3, 90, 10)), (0.04, 1.0, noise(1.1, 60, 500, 3.6, 0.01, 0.5))),
    "sky_split": lambda: mix((0, 1.0, noise(0.2, 1200, 9000, 13, 0.001)), (0, 0.7, buzz(0.5, 60, 6)), (0.03, 1.0, noise(1.8, 40, 420, 2.2, 0.01, 0.5)), (0.12, 0.6, noise(0.2, 1200, 8000, 13, 0.001)), (0, 0.6, tone(95, 30, 1.0, "sine", 3))),
    "impact_zap": lambda: mix((0, 0.9, buzz(0.12, 180, 26)), (0, 0.6, noise(0.07, 3000, 9500, 40, 0.001))),
    # Light
    "holy": lambda: mix((0, 0.5, chimes((1047, 1568), 0.03, 0.5, 7)), (0, 0.4, tone(700, 1700, 0.25, "sine", 8, 0.01))),
    "holy_big": lambda: mix((0, 0.5, chimes((784, 1047, 1319, 1568), 0.04, 0.9, 4)), (0, 0.6, noise(0.5, 200, 1600, 7, 0.01, 2)), (0, 0.5, tone(196, 196, 0.7, "sine", 4, 0.02))),
    "chime": lambda: chimes((1175, 1480, 1760), 0.09, 0.8, 5),
    "choir": lambda: mix((0, 0.5, voice(392, 1.2)), (0.06, 0.45, voice(494, 1.15)), (0.12, 0.45, voice(587, 1.1)), (0.2, 0.3, voice(784, 1.0))),
    "dawn_burst": lambda: mix((0, 0.6, voice(523, 1.7)), (0, 0.5, voice(659, 1.7)), (0, 0.5, voice(784, 1.7)), (0, 0.8, noise(0.9, 150, 1500, 5, 0.002)), (0, 0.4, chimes((1047, 1319, 1568, 2093), 0.05, 1.3, 3))),
    "impact_holy": lambda: mix((0, 0.5, chimes((1568, 2349), 0.015, 0.3, 13)), (0, 0.6, noise(0.09, 800, 4000, 30, 0.001))),
    # Shadow
    "shadow": lambda: mix((0, 0.8, noise(0.35, 200, 1200, 7, 0.1, 2.2)), (0, 0.4, tone(300, 130, 0.35, "sine", 6, 0.05, 0.04))),
    "shadow_big": lambda: mix((0, 0.8, noise(0.8, 120, 900, 3.6, 0.2, 2)), (0, 0.6, tone(150, 75, 0.8, "tri", 3, 0.1, 0.05)), (0.2, 0.3, tone(227, 160, 0.6, "sine", 4, 0.1, 0.05))),
    "moon": lambda: mix((0, 0.5, tone(440, 415, 0.9, "sine", 3, 0.08, 0.012)), (0.05, 0.4, tone(659, 622, 0.9, "sine", 3, 0.08, 0.012)), (0.1, 0.3, chimes((1865, 1397), 0.14, 0.7, 5))),
    "eclipse": lambda: mix((0, 0.9, tone(120, 34, 1.4, "sine", 2.4, 0.004)), (0, 0.8, noise(0.9, 120, 1000, 4, 0.002, 0.5)), (0.02, 0.4, ring(1245, 1.3, 3)), (0.1, 0.35, tone(466, 233, 1.0, "tri", 3, 0.02, 0.03))),
    "puff": lambda: noise(0.45, 250, 1600, 7, 0.03, 0.5),
    "impact_shadow": lambda: mix((0, 0.8, noise(0.14, 250, 1700, 20, 0.001, 0.5)), (0, 0.6, tone(260, 90, 0.16, "tri", 17, 0.001))),
    # Poison
    "poison": lambda: mix(*[(i * 0.05, 0.5, tone(260 + 90 * (i * 3 % 5), 620 + 120 * (i * 2 % 5), 0.09, "sine", 22, 0.006)) for i in range(7)], (0, 0.4, noise(0.4, 1500, 5000, 7, 0.05))),
    "impact_poison": lambda: mix((0, 0.7, tone(240, 520, 0.09, "sine", 24, 0.004)), (0.04, 0.6, tone(330, 720, 0.08, "sine", 26, 0.004)), (0, 0.6, noise(0.1, 600, 2600, 24, 0.001))),
    # Bows, crossbows, thrown stars
    "bow": lambda: mix((0, 0.7, tone(320, 150, 0.14, "tri", 20, 0.001)), (0.01, 0.7, noise(0.14, 2200, 7000, 20, 0.004, 0.6))),
    "bow_heavy": lambda: mix((0, 0.9, tone(190, 75, 0.24, "tri", 13, 0.001)), (0.01, 0.8, noise(0.3, 1200, 5000, 11, 0.004, 0.5))),
    "arrow_rain": lambda: mix(*[(i * 0.055, 0.5, noise(0.16, 1800 + 200 * (i % 4), 7000, 18, 0.03, 0.6)) for i in range(12)], *[(0.18 + i * 0.07, 0.4, tone(200, 110, 0.06, "tri", 34, 0.001)) for i in range(9)]),
    "crossbow": lambda: mix((0, 0.8, noise(0.05, 1200, 5000, 50, 0.001)), (0, 0.8, tone(260, 110, 0.12, "tri", 24, 0.001)), (0.02, 0.4, noise(0.12, 3000, 8000, 20))),
    "crossbow_big": lambda: mix((0, 0.9, noise(0.08, 900, 5000, 34, 0.001)), (0, 0.9, tone(180, 60, 0.26, "sine", 13, 0.001)), (0.02, 0.6, noise(0.4, 2500, 8000, 9, 0.004, 0.5))),
    "volley": lambda: mix(*[(i * 0.06, 0.75, mix((0, 0.8, noise(0.05, 1200, 5000, 50, 0.001)), (0, 0.7, tone(270 - 20 * i, 110, 0.1, "tri", 26, 0.001)))) for i in range(4)]),
    "cannon": lambda: mix((0, 1.0, noise(0.7, 80, 1100, 7, 0.001, 0.4)), (0, 1.0, tone(130, 36, 0.6, "sine", 6, 0.001)), (0.05, 0.5, tone(1400, 500, 0.5, "sine", 6, 0.02))),
    "throw": lambda: mix((0, 0.7, noise(0.13, 2500, 8000, 20, 0.02, 1.5)), (0.02, 0.14, ring(3300, 0.16, 20))),
    "throw_many": lambda: mix(*[(i * 0.055, 0.65, mix((0, 0.7, noise(0.13, 2500, 8000, 20, 0.02, 1.5)), (0.02, 0.16, ring(3000 + 250 * i, 0.2, 16)))) for i in range(4)]),
    # Daggers and glass
    "dagger": lambda: mix((0, 0.8, noise(0.09, 3000, 9000, 28, 0.012, 0.7)), (0.01, 0.12, ring(3900, 0.12, 26))),
    "dagger_many": lambda: mix(*[(i * 0.055, 0.6 + 0.05 * i, mix((0, 0.8, noise(0.09, 2800 + 250 * i, 9000, 28, 0.012, 0.7)), (0.01, 0.14, ring(3500 + 200 * i, 0.14, 22)))) for i in range(6)]),
    "glass": lambda: mix((0, 0.5, chimes((2489, 3322, 2960, 3951), 0.05, 0.6, 7)), (0, 0.3, noise(0.4, 5000, 10000, 8, 0.05))),
    "glass_burst": lambda: mix((0, 0.9, noise(0.5, 2500, 10000, 8, 0.001)), (0, 0.6, chimes((3322, 2794, 3951, 2489, 4186, 3136), 0.035, 0.7, 6)), (0, 0.7, tone(150, 50, 0.4, "sine", 8, 0.001)), (0.05, 0.4, crackle(0.6, 30))),
    "waltz": lambda: mix((0, 0.6, chimes((988,), 0, 0.5, 7)), (0.17, 0.4, chimes((1319, 1568), 0, 0.35, 9)), (0.34, 0.4, chimes((1319, 1568), 0, 0.35, 9)), (0, 0.6, noise(0.5, 900, 4500, 6, 0.1, 1.6))),
    # Earth
    "quake": lambda: mix((0, 1.0, noise(0.6, 50, 600, 7, 0.002, 0.6)), (0, 0.8, tone(110, 38, 0.45, "sine", 7, 0.002)), (0.06, 0.5, rubble(0.45, 9))),
    "quake_big": lambda: mix((0, 1.0, noise(1.4, 40, 700, 3.2, 0.002, 0.5)), (0, 1.0, tone(100, 26, 1.1, "sine", 3, 0.002)), (0.05, 0.6, rubble(1.1, 26)), (0, 0.4, noise(0.12, 1500, 7000, 24, 0.001))),
    "stone": lambda: mix((0, 0.7, rubble(0.5, 11)), (0.1, 0.8, tone(150, 85, 0.25, "tri", 13, 0.002)), (0.1, 0.5, noise(0.2, 300, 1500, 15, 0.002))),
    "charge": lambda: mix((0, 0.8, noise(0.45, 200, 1500, 4, 0.2, 1.8)), (0, 0.5, tone(90, 200, 0.4, "tri", 4, 0.15))),
    # Creatures and wind
    "dragon": lambda: mix((0, 0.7, growl(120, 0.75)), (0.02, 0.6, noise(0.8, 300, 2200, 4.5, 0.08, 0.6))),
    "wolf": lambda: mix((0, 0.6, tone(330, 620, 0.35, "tri", 1.5, 0.08, 0.01)), (0.3, 0.6, tone(620, 480, 0.6, "tri", 3, 0.03, 0.015)), (0, 0.25, growl(150, 0.4))),
    "bite": lambda: mix((0, 0.5, growl(210, 0.22)), (0.05, 0.9, noise(0.06, 700, 3800, 40, 0.001)), (0.05, 0.5, tone(280, 110, 0.09, "tri", 28, 0.001))),
    "howl": lambda: mix((0, 0.7, tone(300, 640, 0.5, "tri", 0.6, 0.12, 0.008)), (0.45, 0.7, tone(640, 610, 0.7, "tri", 1.2, 0.02, 0.014)), (1.1, 0.5, tone(600, 380, 0.5, "tri", 4, 0.02, 0.01)), (0.06, 0.3, tone(446, 950, 0.5, "sine", 0.8, 0.14, 0.008)), (0.5, 0.3, tone(950, 910, 0.7, "sine", 2, 0.02, 0.012))),
    "owl": lambda: mix((0, 0.7, tone(400, 350, 0.18, "sine", 6, 0.04, 0.01)), (0.24, 0.8, tone(430, 340, 0.4, "sine", 5, 0.05, 0.02)), (0.1, 0.4, noise(0.5, 600, 2500, 6, 0.1))),
    "hawk": lambda: mix((0, 0.5, tone(2600, 1900, 0.4, "tri", 4, 0.02, 0.02)), (0, 0.3, noise(0.35, 3000, 7000, 7, 0.02)), (0.02, 0.2, ring(1760, 0.6, 6))),
    "wild_hunt": lambda: mix((0, 0.6, tone(294, 588, 0.5, "square", 2, 0.05, 0.01)), (0, 0.5, tone(440, 880, 0.5, "square", 2, 0.05, 0.01)), (0.08, 0.9, noise(0.9, 80, 900, 4, 0.005)), (0.05, 0.8, noise(0.4, 1800, 7000, 8, 0.005))),
    "wing": lambda: mix((0, 0.8, noise(0.22, 400, 2200, 12, 0.05, 1.6)), (0.16, 0.6, noise(0.22, 400, 2000, 12, 0.05, 1.6))),
    "rustle": lambda: mix(*[(i * 0.045, 0.45, noise(0.1, 2200, 8000, 24, 0.012)) for i in range(8)]),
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
