"""Renders map props and item icons. Usage: python props.py props|icons OUT_DIR [name ...]"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from toon import ball, box, cone, curve, empty, extrude, render, reset, torus, tube  # noqa: E402

WOOD, DARK, STONE = "a8763f", "6e4a32", "a7adb8"


# ---- Props: origin at ground level, 1 unit = 32 world px ------------------------------------------

def tree():
    curve("8a5a3c", [(0, 0, -0.1), (0.06, 0, 0.9), (-0.04, 0, 1.9)], 0.26, [1.3, 0.8, 0.7], outline=0.05)
    curve("8a5a3c", [(0, 0, 1.2), (0.4, 0, 1.6), (0.6, 0, 2.0)], 0.13, [1, 0.8, 0.5], outline=0.05)
    for x, y, z, r, c in ((0, 0.2, 3.0, 1.0, "5fa845"), (-0.8, 0, 2.5, 0.75, "6cb84e"), (0.85, 0, 2.55, 0.75, "5fa845"), (-0.4, -0.3, 2.9, 0.75, "7cc957"), (0.35, -0.4, 2.7, 0.7, "8ad662"), (0.1, -0.2, 3.5, 0.65, "7cc957")):
        ball(c, (x, y, z), (r, r, r * 0.82), outline=0.055)
    for x, z in ((-0.7, 2.4), (0.5, 2.45), (0.05, 3.3), (0.95, 2.8)):
        ball("e8574a", (x, -1.0, z), 0.11, outline=0.03)
    return 4.6, 4.6


def bush():
    for x, y, z, r, c in ((-0.45, 0, 0.32, 0.42, "5fa845"), (0.45, 0, 0.3, 0.4, "5fa845"), (0, -0.1, 0.45, 0.5, "7cc957")):
        ball(c, (x, y, z), (r, r, r * 0.85), outline=0.045)
    for x, z in ((-0.4, 0.4), (0.1, 0.62), (0.42, 0.34)):
        ball("ffd1dc", (x, -0.55, z), 0.07, outline=0.02)
    return 2.0, 1.4


def flowers():
    random.seed(4)
    for i in range(11):
        x = -0.95 + i * 0.19
        h = 0.18 + random.random() * 0.26
        curve("5fa845", [(x, 0, -0.05), (x + 0.03, 0, h)], 0.022, outline=0.015)
        color = ("ff8fa3", "fff3dc", "ffd257", "b59bff")[i % 4]
        for a in range(5):
            t = math.radians(a * 72)
            ball(color, (x + 0.03 + math.cos(t) * 0.055, -0.04, h + math.sin(t) * 0.055), (0.042, 0.025, 0.042), outline=0.014, segments=12)
        ball("ffb52e", (x + 0.03, -0.08, h), 0.032, outline=0, flat=True, segments=12)
    return 2.3, 0.8


def house(wall, roof):
    box(wall, (0, 0, 0.95), (2.6, 1.6, 1.9), bevel=0.05, outline=0.055)
    for x in (-1.25, 1.25):
        box(DARK, (x, -0.8, 0.95), (0.16, 0.12, 1.9), bevel=0.02, outline=0.03)
    box(DARK, (0, -0.8, 1.86), (2.66, 0.12, 0.14), bevel=0.02, outline=0.03)
    box(STONE, (0, -0.02, 0.12), (2.8, 1.72, 0.26), bevel=0.05, outline=0.045)
    # Roof: two rows of rounded shingles over a prism
    extrude(roof, [(-1.65, 0), (1.65, 0), (1.05, 1.35), (-1.05, 1.35)], 0.3, (0, -0.85, 1.85), bevel=0.05, outline=0.055)
    for row in range(4):
        z = 1.95 + row * 0.33
        w = 1.55 - row * 0.15
        n = 8 - row
        for i in range(n):
            x = -w + (i + 0.5) * 2 * w / n
            ball(roof, (x, -1.0 - 0.02 * (4 - row), z), (w / n * 1.03, 0.08, 0.21), outline=0.028, segments=16)
    box("b06a4a", (0.8, 0.1, 3.2), (0.36, 0.36, 0.8), bevel=0.04, outline=0.045)
    box(STONE, (0.8, 0.1, 3.6), (0.46, 0.46, 0.12), bevel=0.03, outline=0.04)
    # Door and window
    box(DARK, (-0.55, -0.86, 0.72), (0.74, 0.1, 1.24), bevel=0.04, outline=0.04)
    box("c98a4b", (-0.55, -0.92, 0.70), (0.58, 0.08, 1.1), bevel=0.04, outline=0.02)
    ball("ffd257", (-0.36, -1.0, 0.68), 0.045, outline=0.015)
    box(DARK, (0.6, -0.86, 1.08), (0.78, 0.1, 0.74), bevel=0.03, outline=0.035)
    box("fff0a8", (0.6, -0.92, 1.08), (0.6, 0.06, 0.56), bevel=0.02, outline=0, flat=True)
    box(DARK, (0.6, -0.96, 1.08), (0.05, 0.05, 0.58), bevel=0, outline=0)
    box(DARK, (0.6, -0.96, 1.08), (0.62, 0.05, 0.05), bevel=0, outline=0)
    box(WOOD, (0.6, -1.0, 0.62), (0.9, 0.24, 0.16), bevel=0.03, outline=0.03)
    for i in range(5):
        ball(("ff8fa3", "ffd257", "ff8fa3", "fff3dc", "ffd257")[i], (0.26 + i * 0.17, -1.08, 0.76), 0.09, outline=0.02)
    return 3.9, 4.2


def windmill():
    cone("f3e3c3", (0, 0, 1.9), 1.05, 0.7, 3.8, bevel=0.05, outline=0.055)
    tube(STONE, (0, 0, 0.18), 1.12, 0.36, bevel=0.06, outline=0.05)
    cone("d9604a", (0, 0, 4.3), 0.95, 0.05, 1.1, outline=0.055)
    box(DARK, (0, -1.0, 0.75), (0.74, 0.16, 1.3), bevel=0.05, outline=0.04)
    for z in (2.1, 2.95):
        box("fff0a8", (0, -0.92 + z * 0.03, z), (0.36, 0.14, 0.42), bevel=0.04, outline=0.045, flat=True)
    hub = empty("hub", (0, -1.0, 3.75))
    hub.rotation_euler = (0, math.radians(22), 0)
    for a in range(4):
        blade = empty("blade", (0, 0, 0), hub)
        blade.rotation_euler = (0, math.radians(90 * a), 0)
        box(DARK, (0, 0, 1.0), (0.1, 0.08, 2.0), parent=blade, bevel=0.02, outline=0.035)
        box("fff6e0", (0.24, 0.02, 1.2), (0.42, 0.04, 1.4), parent=blade, bevel=0.01, outline=0.035)
        for z in (0.7, 1.1, 1.5):
            box(DARK, (0.24, -0.02, z), (0.44, 0.04, 0.05), parent=blade, bevel=0, outline=0)
    ball("ffd257", (0, -1.12, 3.75), 0.17, outline=0.04)
    return 5.2, 6.4


def well():
    tube(STONE, (0, 0, 0.36), 0.68, 0.72, bevel=0.06, outline=0.045)
    for i in range(7):
        a = math.radians(-160 + i * 23)
        box("8d939f", (math.cos(a) * 0.68, math.sin(a) * 0.68, 0.24 + 0.22 * (i % 2)), (0.2, 0.08, 0.14), (0, 0, math.degrees(a) + 90), bevel=0.02, outline=0)
    for x in (-0.58, 0.58):
        box(DARK, (x, 0, 1.2), (0.13, 0.13, 1.1), bevel=0.02, outline=0.04)
    extrude("d9604a", [(-0.95, 0), (0.95, 0), (0, 0.62)], 0.95, (0, 0, 1.7), bevel=0.04, outline=0.045)
    tube(WOOD, (0, 0, 1.45), 0.07, 1.1, (0, 90, 0), outline=0.03)
    curve("e8d9b8", [(0.1, -0.05, 1.45), (0.1, -0.05, 1.0)], 0.022, outline=0.015)
    tube(WOOD, (0.1, -0.05, 0.9), 0.15, 0.24, bevel=0.02, outline=0.03)
    return 2.3, 2.6


def lamp():
    tube("4f5563", (0, 0, 0.95), 0.055, 1.9, outline=0.035)
    tube("4f5563", (0, 0, 0.08), 0.18, 0.16, bevel=0.03, outline=0.035)
    curve("4f5563", [(0, 0, 1.8), (0.05, 0, 2.15), (0.3, 0, 2.15), (0.36, 0, 1.98)], 0.04, outline=0.03)
    tube("fff2a8", (0.36, 0, 1.72), 0.13, 0.28, outline=0.03, flat=True)
    cone("4f5563", (0.36, 0, 1.93), 0.2, 0.05, 0.14, outline=0.03)
    tube("4f5563", (0.36, 0, 1.55), 0.15, 0.06, outline=0.03)
    return 1.3, 2.5


def fence():
    for i in range(6):
        x = -1.25 + i * 0.5
        extrude("d9b48a", [(-0.12, -0.05), (0.12, -0.05), (0.12, 0.72), (0, 0.88), (-0.12, 0.72)], 0.1, (x, 0, 0), bevel=0.02, outline=0.035)
    for z in (0.24, 0.56):
        box("c49a6c", (0, 0.08, z), (2.9, 0.08, 0.12), bevel=0.02, outline=0.03)
    return 3.1, 1.2


def sign():
    box(DARK, (0, 0, 0.5), (0.13, 0.12, 1.1), bevel=0.02, outline=0.035)
    extrude("d9b48a", [(-0.55, -0.22), (0.45, -0.22), (0.72, 0), (0.45, 0.22), (-0.55, 0.22)], 0.12, (0.05, -0.08, 0.98), bevel=0.03, outline=0.04)
    for z in (1.05, 0.92):
        box(DARK, (-0.02, -0.16, z), (0.62, 0.02, 0.04), bevel=0, outline=0)
    return 1.7, 1.5


def barrel():
    tube(WOOD, (0, 0, 0.45), 0.40, 0.84, bevel=0.1, outline=0.045)
    for z in (0.18, 0.72):
        tube("5b6070", (0, 0, z), 0.415, 0.09, outline=0.02)
    return 1.2, 1.1


def mushroom_big():
    cone("f7e6cc", (0, 0, 0.75), 0.4, 0.28, 1.6, bevel=0.1, outline=0.05)
    ball("b07bd9", (0, 0, 1.65), (1.15, 1.0, 0.66), outline=0.055)
    ball("ecd9f7", (0, 0, 1.5), (0.95, 0.85, 0.2), outline=0)
    for x, z, r in ((-0.5, 1.95, 0.18), (0.15, 2.05, 0.22), (0.68, 1.8, 0.15), (-0.12, 1.72, 0.13)):
        ball("f4e6ff", (x, -0.74 - (2.1 - z) * 0.3, z), (r, 0.08, r * 0.8), outline=0)
    for x, h in ((-0.62, 0.42), (0.6, 0.52)):
        cone("f7e6cc", (x, -0.2, h / 2), 0.1, 0.07, h, outline=0.035)
        ball("b07bd9", (x, -0.2, h), (0.24, 0.22, 0.16), outline=0.04)
    return 2.7, 2.6


def mushroom_small():
    for x, h, r, c in ((-0.3, 0.32, 0.22, "ee6a5a"), (0.08, 0.52, 0.28, "ee6a5a"), (0.42, 0.26, 0.17, "f2ad4e")):
        cone("f7e6cc", (x, 0, h / 2), r * 0.45, r * 0.34, h, outline=0.032)
        ball(c, (x, 0, h), (r, r, r * 0.7), outline=0.036)
        ball("fff3dc", (x - r * 0.3, -r * 0.8, h + r * 0.25), (r * 0.22, 0.03, r * 0.18), outline=0)
    return 1.5, 1.1


def sunflower():
    curve("5fa845", [(0, 0, -0.05), (0.06, 0, 0.7), (0, 0, 1.45)], 0.055, outline=0.035)
    for s in (-1, 1):
        ball("6cb84e", (0.24 * s, 0, 0.55 + 0.1 * s), (0.22, 0.05, 0.11), (0, -30 * s, 0), outline=0.03)
    for a in range(12):
        t = math.radians(a * 30)
        ball("ffc53d", (math.cos(t) * 0.33, -0.05, 1.5 + math.sin(t) * 0.33), (0.17, 0.04, 0.085), (0, -a * 30, 0), outline=0.03)
    ball("7a4a2e", (0, -0.1, 1.5), (0.25, 0.1, 0.25), outline=0.03)
    return 1.3, 2.1


def hive():
    curve(DARK, [(-0.2, 0.2, -0.05), (-0.15, 0.2, 1.5), (0.1, 0.1, 2.2), (0.55, 0, 2.3)], 0.09, outline=0.04)
    for i, (z, r) in enumerate(((1.0, 0.36), (1.24, 0.5), (1.5, 0.52), (1.75, 0.42), (1.96, 0.26))):
        torus("f2b33d" if i % 2 else "ffc857", (0.5, 0, z), r * 0.72, 0.16, outline=0.04)
        ball("e09a2e", (0.5, 0, z), (r * 0.8, r * 0.8, 0.14), outline=0)
    ball("5a3a2a", (0.5, -0.5, 1.3), (0.13, 0.08, 0.13), outline=0.025, flat=True)
    return 2.0, 2.6


def tent():
    extrude("d9a35e", [(-1.35, 0), (1.35, 0), (0.1, 1.75), (-0.1, 1.75)], 1.6, (0, 0.3, 0), bevel=0.05, outline=0.055)
    extrude("5a4238", [(-0.5, 0), (0.5, 0), (0.0, 1.2)], 0.06, (0, -0.52, 0), bevel=0.02, outline=0.03)
    extrude("f0c98a", [(0, 1.3), (-0.5, 0), (-0.85, 0)], 0.08, (0, -0.56, 0), bevel=0.01, outline=0.03)
    extrude("f0c98a", [(0, 1.3), (0.85, 0), (0.5, 0)], 0.08, (0, -0.56, 0), bevel=0.01, outline=0.03)
    tube(DARK, (0, 0, 1.85), 0.045, 0.3, outline=0.03)
    extrude("e8574a", [(0, 0), (0.42, 0.12), (0, 0.24)], 0.04, (0.04, 0, 1.8), bevel=0.01, outline=0.03)
    return 3.0, 2.3


def campfire():
    for a in (0, 60, 120):
        tube(WOOD, (0, 0, 0.12), 0.09, 0.95, (78, 0, a), outline=0.035)
    for a in range(0, 360, 40):
        ball(STONE, (math.cos(math.radians(a)) * 0.6, math.sin(math.radians(a)) * 0.5, 0.07), (0.15, 0.13, 0.11), outline=0.032)
    curve("ff8a3c", [(0, 0, 0.1), (-0.08, 0, 0.5), (0.05, 0, 0.98)], 0.27, [1.1, 0.8, 0.05], outline=0.04)
    curve("ffd36b", [(0.03, -0.25, 0.1), (0.0, -0.25, 0.38), (0.04, -0.2, 0.66)], 0.15, [1.1, 0.8, 0.05], outline=0, flat=True)
    return 1.7, 1.4


def minecart():
    extrude("6d7486", [(-0.62, 0), (0.62, 0), (0.8, 0.72), (-0.8, 0.72)], 0.8, (0, 0, 0.3), bevel=0.04, outline=0.05)
    box("4f5563", (0, 0, 1.02), (1.7, 0.9, 0.12), bevel=0.03, outline=0.04)
    for x in (-0.42, 0.42):
        tube("4f5563", (x, -0.45, 0.2), 0.2, 0.1, (90, 0, 0), bevel=0.02, outline=0.04)
        ball("a7adb8", (x, -0.52, 0.2), (0.07, 0.03, 0.07), outline=0)
    for x, c in ((-0.45, "8feaff"), (0.05, "a7adb8"), (0.42, "8feaff"), (-0.15, "a7adb8")):
        box(c, (x, 0, 1.14 + abs(x) * 0.1), (0.36, 0.36, 0.34), (25, 35, x * 90), bevel=0.05, outline=0.04)
    return 2.0, 1.7


def crystal():
    for x, h, r, tilt, c in ((0, 1.3, 0.25, 0, "7fe3ff"), (-0.34, 0.85, 0.19, -20, "a5b4ff"), (0.36, 0.95, 0.2, 18, "8ff0e0"), (0.62, 0.5, 0.13, 32, "7fe3ff"), (-0.6, 0.45, 0.13, -34, "8ff0e0")):
        node = empty("c", (x * 0.7, 0, -0.05))
        node.rotation_euler = (0, math.radians(tilt), math.radians(20))
        cone(c, (0, 0, h * 0.38), r * 0.8, r, h * 0.78, vertices=6, parent=node, outline=0.04, smooth=False)
        cone(c, (0, 0, h * 0.88), r, 0.0, h * 0.24, vertices=6, parent=node, outline=0.04, smooth=False)
    for x in (-0.4, 0.1, 0.5):
        ball("5d6377", (x, -0.2, 0.03), (0.28, 0.2, 0.13), outline=0.035)
    return 1.9, 1.6


def rock():
    for x, y, z, sx, sz, r in ((0, 0, 0.36, 1.0, 0.8, 12), (0.52, -0.15, 0.2, 0.56, 0.44, -14), (-0.5, -0.1, 0.18, 0.46, 0.4, 24)):
        box("6d7486", (x, y, z), (sx, 0.8, sz), (8, r, r), bevel=0.14, outline=0.05)
    return 1.9, 1.2


def beam():
    for x in (-1.25, 1.25):
        box("8a6242", (x, 0, 1.6), (0.3, 0.3, 3.3), bevel=0.04, outline=0.05)
        box("6e4a32", (x * 0.78, 0, 2.75), (0.18, 0.2, 0.95), (0, 42 if x > 0 else -42, 0), bevel=0.03, outline=0.04)
    box("9a6f4b", (0, 0, 3.3), (3.3, 0.36, 0.34), bevel=0.05, outline=0.05)
    return 3.6, 3.9


def roots():
    for pts, r in (([(-1.1, 0, -0.1), (-0.8, 0, 0.9), (-0.2, 0, 1.0), (0.15, 0, -0.1)], 0.16), ([(-0.4, 0.2, -0.1), (0.1, 0.2, 1.5), (0.7, 0.2, 1.3), (1.1, 0.2, -0.1)], 0.2), ([(0.3, -0.2, -0.1), (0.5, -0.2, 0.6), (0.85, -0.2, 0.55), (1.25, -0.2, -0.1)], 0.12)):
        curve("7a5340", pts, r, [1.2, 1, 0.9, 1.1], outline=0.045)
    for x, z in ((-0.62, 1.08), (0.4, 1.62)):
        ball("ffb84d", (x, -0.15, z), 0.09, outline=0.025, flat=True)
    return 2.9, 2.0


def bones():
    for x, z, a in ((-0.25, 0.1, 6), (0.25, 0.14, -20)):
        node = empty("b", (x, 0, z))
        node.rotation_euler = (0, math.radians(a), 0)
        tube("f4ead2", (0, 0, 0), 0.055, 0.6, (0, 90, 0), parent=node, outline=0.03)
        for e in (-0.32, 0.32):
            for d in (-0.06, 0.06):
                ball("f4ead2", (e, 0, d), 0.085, parent=node, outline=0.03)
    ball("f4ead2", (0.05, -0.1, 0.36), (0.26, 0.24, 0.22), outline=0.035)
    for s in (-0.09, 0.11):
        ball("4a3a3a", (0.05 + s, -0.33, 0.36), (0.055, 0.03, 0.07), outline=0, flat=True)
    return 1.6, 0.9


def willow():
    curve("6b5a45", [(0.1, 0, -0.1), (-0.1, 0, 0.9), (0.12, 0, 1.9), (0.0, 0, 2.6)], 0.28, [1.5, 0.9, 0.8, 0.6], outline=0.05)
    for x, y, z, r, c in ((0, 0.2, 3.1, 0.95, "5f8f4a"), (-0.95, 0, 2.75, 0.7, "6fa354"), (0.95, 0, 2.75, 0.7, "5f8f4a"), (0, -0.2, 3.5, 0.7, "85b85f")):
        ball(c, (x, y, z), (r, r, r * 0.7), outline=0.055)
    random.seed(8)
    for i in range(13):
        x = -1.6 + i * 0.267
        top = 3.1 - abs(x) * 0.35
        curve(("6fa354", "85b85f", "5f8f4a")[i % 3], [(x * 0.92, -0.45, top), (x * 1.03, -0.6, top - 0.8), (x * 1.0, -0.6, top - 1.35 - random.random() * 0.7)], 0.13, [1, 1, 0.1], outline=0.04)
    return 4.0, 4.4


def lilypads():
    for x, y, r in ((-0.75, 0, 0.42), (0.1, -0.2, 0.5), (0.85, 0.05, 0.36)):
        ball("6fae5a", (x, y, 0.05), (r, r, 0.055), outline=0.03)
    for a in range(0, 360, 45):
        t = math.radians(a)
        ball("ffd3e2", (0.12 + math.cos(t) * 0.15, -0.2 + math.sin(t) * 0.12, 0.2), (0.1, 0.05, 0.15), (0, math.degrees(math.cos(t)) * 0.6, 0), outline=0.02)
    ball("ffd257", (0.12, -0.24, 0.22), 0.09, outline=0.018)
    return 2.6, 0.7


def cattails():
    for x, h, t in ((-0.5, 1.15, -8), (-0.2, 1.6, -3), (0.12, 1.3, 3), (0.42, 1.7, 6), (0.62, 1.0, 14)):
        node = empty("i", (x, 0, -0.05))
        node.rotation_euler = (0, math.radians(t), 0)
        tube("7f9a55", (0, 0, h * 0.5), 0.032, h, parent=node, outline=0.024)
        ball("8a5a3c", (0, 0, h), (0.08, 0.08, 0.22), parent=node, outline=0.03)
        curve("8fb05f", [(0.03, 0, 0), (0.16, 0, h * 0.4), (0.3, 0, h * 0.62)], 0.05, [1, 0.8, 0.1], parent=node, outline=0.022)
    return 2.0, 2.0


def stilt_hut():
    for x in (-1.2, -0.4, 0.4, 1.2):
        tube("6b5442", (x, -0.4, 0.5), 0.09, 1.1, outline=0.04)
    box("8a6f52", (0, 0, 1.06), (3.1, 1.5, 0.18), bevel=0.04, outline=0.045)
    box("b89a72", (0, 0.05, 1.9), (2.3, 1.2, 1.6), bevel=0.05, outline=0.05)
    for z in (1.45, 1.8, 2.15):
        box("9a7f5c", (0, -0.57, z), (2.24, 0.03, 0.045), bevel=0, outline=0)
    for i, (z, w) in enumerate(((2.65, 1.75), (3.0, 1.35), (3.35, 0.92), (3.65, 0.45))):
        for k in range(7):
            x = -w + (k + 0.5) * 2 * w / 7
            ball(("c9a85a", "d9ba6c")[(i + k) % 2], (x, -0.55, z), (w / 5.2, 0.32, 0.27), outline=0.04)
    box(DARK, (-0.45, -0.6, 1.72), (0.66, 0.08, 1.1), bevel=0.04, outline=0.035)
    extrude("5f9a8a", [(-0.3, 0.52), (0.3, 0.52), (0.26, -0.3), (0.02, -0.18), (-0.24, -0.36)], 0.06, (-0.45, -0.68, 1.72), bevel=0.02, outline=0.025)
    box("fff0a8", (0.58, -0.6, 1.9), (0.5, 0.08, 0.5), bevel=0.03, outline=0.04, flat=True)
    curve("4f5563", [(1.35, -0.6, 2.5), (1.5, -0.6, 2.5), (1.5, -0.6, 2.25)], 0.025, outline=0.02)
    tube("ffd98a", (1.5, -0.6, 2.1), 0.11, 0.24, outline=0.03, flat=True)
    for i in range(4):
        box("8a6f52", (-1.62 - i * 0.02, -0.5, 0.2 + i * 0.25), (0.42, 0.5, 0.07), bevel=0.02, outline=0.03)
    return 4.1, 4.1


def glowcap():
    for x, h, r, tilt in ((-0.42, 0.75, 0.32, -10), (0.12, 1.25, 0.46, 4), (0.62, 0.55, 0.26, 14)):
        node = empty("i", (x, 0, -0.03))
        node.rotation_euler = (0, math.radians(tilt), 0)
        cone("dff2e6", (0, 0, h / 2), r * 0.3, r * 0.2, h, parent=node, outline=0.035)
        ball("5fe0c0", (0, 0, h), (r, r, r * 0.62), parent=node, outline=0.042)
        ball("c9fff0", (0, 0, h - r * 0.12), (r * 0.84, r * 0.84, r * 0.2), parent=node, outline=0, flat=True)
        for k in (-0.45, 0.05, 0.5):
            ball("d6fff2", (k * r, -r * 0.8, h + r * 0.22), (r * 0.13, 0.03, r * 0.11), parent=node, outline=0, flat=True)
    return 1.8, 1.8


def snow_pine():
    tube("7a5a46", (0, 0, 0.3), 0.17, 0.7, outline=0.045)
    for i, (z, r) in enumerate(((0.95, 1.05), (1.65, 0.88), (2.3, 0.68), (2.9, 0.46))):
        cone("4f8a86", (0, 0, z), r, r * 0.25, 0.95, outline=0.055, bevel=0.06)
        cone("f4faff", (0, -0.02, z + 0.2), r * 0.82, r * 0.18, 0.66, outline=0.03, bevel=0.08)
    ball("ffffff", (0, 0, 3.45), (0.16, 0.16, 0.2), outline=0.04)
    return 2.8, 3.9


def snowdrift():
    for x, r in ((-0.75, 0.5), (0.05, 0.72), (0.85, 0.46)):
        ball("f4faff", (x, 0, 0.0), (r * 1.15, 0.5, r * 0.62), outline=0.042)
    return 2.7, 0.8


def snowman():
    ball("f4faff", (0, 0, 0.42), (0.52, 0.5, 0.46), outline=0.045)
    ball("f4faff", (0, 0, 1.1), (0.38, 0.37, 0.35), outline=0.042)
    for x in (-0.12, 0.14):
        ball("3b2a3a", (x, -0.35, 1.18), 0.045, outline=0, flat=True)
    cone("ff9a4d", (0.05, -0.45, 1.07), 0.06, 0.0, 0.3, (75, 0, 20), outline=0.022)
    torus("d9604a", (0, 0, 0.82), 0.3, 0.09, outline=0.03)
    box("d9604a", (0.22, -0.36, 0.62), (0.15, 0.07, 0.4), (0, -8, 0), outline=0.026, bevel=0.02)
    tube("4a5a86", (0, 0, 1.42), 0.36, 0.07, outline=0.03)
    tube("4a5a86", (0, 0, 1.58), 0.24, 0.32, outline=0.035, bevel=0.03)
    for s in (-1, 1):
        curve(DARK, [(s * 0.42, 0, 0.72), (s * 0.72, 0, 0.98), (s * 0.95, 0, 0.94)], 0.035, [1, 0.8, 0.5], outline=0.022)
    return 2.1, 1.9


def lodge():
    for i in range(6):
        for s in (0, 1):
            tube("a87850" if (i + s) % 2 else "966843", (0, -0.75 + s * 0.0, 0.32 + i * 0.32), 0.17, 3.3, (0, 90, 0), outline=0.035, bevel=0.03) if s == 0 else None
    for x in (-1.55, 1.55):
        for i in range(6):
            tube("d9b48a", (x, -0.86, 0.32 + i * 0.32), 0.13, 0.16, (90, 0, 0), outline=0.026)
    extrude("7a5a46", [(-2.1, 0), (2.1, 0), (0, 1.75)], 1.5, (0, 0.1, 2.02), bevel=0.05, outline=0.055)
    extrude("b88a5f", [(-1.5, 0), (1.5, 0), (0, 1.25)], 0.08, (0, -0.72, 2.06), bevel=0.02, outline=0.03)
    for s in (-1, 1):
        curve("ffffff", [(s * 2.2, -0.7, 2.06), (s * 1.1, -0.7, 2.98), (0, -0.7, 3.9)], 0.2, [0.9, 1.1, 1.2], outline=0.045)
    for x, l in ((-1.8, 0.26), (-1.45, 0.4), (1.5, 0.36), (1.85, 0.24)):
        cone("bfeaff", (x, -0.8, 2.2 + (2.1 - abs(x)) * 0.8 - 0.3 - l * 0.4), 0.06, 0.0, l, (180, 0, 0), outline=0.02)
    box(DARK, (-0.65, -0.95, 0.84), (0.86, 0.1, 1.4), bevel=0.04, outline=0.04)
    box("c98a4b", (-0.65, -1.01, 0.82), (0.68, 0.08, 1.24), bevel=0.04, outline=0.02)
    ball("ffd257", (-0.43, -1.09, 0.8), 0.05, outline=0.015)
    for x, z in ((0.75, 1.22), (0, 2.6)):
        box(DARK, (x, -0.95 if z < 2 else -0.82, z), (0.8, 0.1, 0.72) if z < 2 else (0.5, 0.1, 0.5), bevel=0.04, outline=0.035)
        box("ffe08a", (x, -1.01 if z < 2 else -0.88, z), (0.62, 0.06, 0.54) if z < 2 else (0.34, 0.06, 0.34), bevel=0.02, outline=0, flat=True)
        box(DARK, (x, -1.05 if z < 2 else -0.92, z), (0.05, 0.05, 0.56 if z < 2 else 0.36), bevel=0, outline=0)
    box("8a8f9f", (1.15, 0.3, 3.35), (0.46, 0.46, 1.2), bevel=0.04, outline=0.045)
    ball("ffffff", (1.15, 0.2, 3.98), (0.34, 0.34, 0.16), outline=0.04)
    ball("ffffff", (0, -0.9, 0.0), (1.9, 0.4, 0.17), outline=0.035)
    return 5.0, 4.4


def ice_spires():
    for x, h, r, tilt, c in ((0, 1.7, 0.3, 0, "bfeaff"), (-0.45, 1.05, 0.22, -16, "9fd4f8"), (0.48, 1.2, 0.24, 14, "dff6ff"), (0.85, 0.55, 0.16, 28, "9fd4f8"), (-0.8, 0.5, 0.16, -30, "bfeaff")):
        node = empty("c", (x * 0.7, 0, -0.05))
        node.rotation_euler = (0, math.radians(tilt), math.radians(20))
        cone(c, (0, 0, h * 0.5), r, 0.03, h, vertices=6, parent=node, outline=0.045, smooth=False)
    ball("ffffff", (0, -0.25, 0.0), (1.0, 0.3, 0.16), outline=0.035)
    return 2.3, 1.9


def palm_tree():
    curve("a87850", [(0, 0, -0.1), (0.12, 0, 1.0), (0.05, 0, 2.0), (-0.2, 0, 3.0)], 0.2, [1.4, 1, 0.9, 0.8], outline=0.045)
    for z in (0.35, 0.75, 1.15, 1.55, 1.95, 2.35):
        torus("8a5f3c", (0.09 - max(0, z - 1.6) * 0.17, 0, z), 0.19, 0.035, outline=0.015)
    for a, l, z in ((10, 1.45, 0.0), (52, 1.2, 0.35), (95, 0.95, 0.5), (135, 1.25, 0.3), (172, 1.45, 0.0), (215, 1.0, -0.25), (325, 1.0, -0.25)):
        t = math.radians(a)
        x, y = math.cos(t) * l, -abs(math.sin(t)) * 0.35
        curve(("6fae5a", "8fcc66")[a % 2], [(-0.2, 0, 3.05), (-0.2 + x * 0.5, y, 3.45 + z * 0.6), (-0.2 + x, y, 3.1 + z)], 0.23, [0.6, 1.1, 0.05], outline=0.05)
    for x, y in ((-0.34, -0.18), (-0.06, -0.22)):
        ball("8a5a3c", (x, y, 2.88), 0.15, outline=0.035)
    return 3.6, 4.2


def cactus():
    tube("7fae68", (0, 0, 0.85), 0.27, 1.8, bevel=0.2, outline=0.05)
    ball("7fae68", (0, 0, 1.72), (0.27, 0.27, 0.22), outline=0.05)
    for s, z, h in ((-1, 0.8, 0.6), (1, 1.05, 0.5)):
        curve("7fae68", [(0, 0, z), (s * 0.5, 0, z + 0.02), (s * 0.56, 0, z + h)], 0.17, [1, 1, 0.9], outline=0.045)
        ball("ff9fb0", (s * 0.56, 0, z + h + 0.12), (0.12, 0.12, 0.09), outline=0.025)
    ball("ff9fb0", (0.02, 0, 1.96), (0.16, 0.16, 0.11), outline=0.03)
    for x in (-0.1, 0.1):
        box("5f8e52", (x, -0.26, 0.9), (0.03, 0.03, 1.4), bevel=0, outline=0)
    return 2.0, 2.3


def adobe_house():
    box("e8c08a", (0, 0, 0.9), (3.0, 1.4, 1.9), bevel=0.16, outline=0.055)
    box("dcae74", (0.45, 0.1, 2.2), (1.7, 1.1, 1.0), bevel=0.14, outline=0.055)
    box("f4d6a2", (0, 0, 1.86), (3.14, 1.5, 0.16), bevel=0.06, outline=0.04)
    box("f4d6a2", (0.45, 0.1, 2.72), (1.84, 1.2, 0.14), bevel=0.05, outline=0.04)
    for x in (-1.2, -0.6, 0.0, 0.6, 1.2):
        tube("8a5f3c", (x, -0.8, 1.62), 0.07, 0.24, (90, 0, 0), outline=0.028)
    box(DARK, (-0.7, -0.7, 0.62), (0.74, 0.1, 1.26), bevel=0.2, outline=0.035)
    extrude("4fa8b8", [(-0.36, 0.6), (0.36, 0.6), (0.3, -0.5), (0.04, -0.36), (-0.3, -0.56)], 0.06, (-0.7, -0.78, 0.62), bevel=0.02, outline=0.026)
    box(DARK, (0.65, -0.7, 1.0), (0.7, 0.1, 0.56), bevel=0.08, outline=0.035)
    box("ffe6a0", (0.65, -0.75, 1.0), (0.54, 0.06, 0.4), bevel=0.06, outline=0, flat=True)
    for i in range(5):
        extrude(("d9604a", "fff3dc")[i % 2], [(-0.12, 0), (0.12, 0), (0.12, -0.26), (0, -0.36), (-0.12, -0.26)], 0.05, (0.17 + i * 0.24, -0.98, 1.44), bevel=0.01, outline=0.022)
    box(DARK, (0.45, -0.46, 2.24), (0.42, 0.08, 0.5), bevel=0.12, outline=0.03)
    for x, r in ((1.72, 0.26), (1.36, 0.19)):
        ball("c9764a", (x, -0.7, r * 1.0), (r, r, r * 1.15), outline=0.035)
        torus("a85f3a", (x, -0.7, r * 2.1), r * 0.5, 0.05, outline=0.02)
    return 4.2, 3.2


def awning():
    for x in (-1.0, 1.0):
        tube("8a5f3c", (x, -0.3, 0.8), 0.06, 1.7, outline=0.035)
    for i in range(7):
        extrude(("4fa8b8", "fff3dc")[i % 2], [(-0.18, 0.5), (0.18, 0.5), (0.18, -0.08), (0, -0.22), (-0.18, -0.08)], 0.06, (-1.08 + i * 0.36, -0.4, 1.6), (-25, 0, 0), bevel=0.01, outline=0.03)
    box("a87850", (0, -0.2, 0.42), (2.0, 0.7, 0.12), bevel=0.03, outline=0.035)
    box("8a5f3c", (0, -0.2, 0.2), (1.8, 0.6, 0.36), bevel=0.03, outline=0.035)
    for x, c in ((-0.7, "ff8a3c"), (-0.45, "ffc84d"), (-0.2, "ff8a3c"), (0.15, "9bd45a"), (0.42, "d9604a"), (0.7, "9bd45a")):
        ball(c, (x, -0.35, 0.58), 0.14, outline=0.028)
    return 2.9, 2.3


def obelisk():
    cone("e0b070", (0, 0, 1.4), 0.5, 0.3, 2.6, outline=0.055, bevel=0.02)
    cone("f2c14b", (0, 0, 2.9), 0.32, 0.0, 0.5, outline=0.045)
    box("c98f55", (0, 0, 0.12), (1.3, 1.0, 0.3), bevel=0.04, outline=0.045)
    for z, w in ((0.7, 0.34), (1.1, 0.24), (1.5, 0.3), (1.9, 0.18)):
        box("a86a3f", (0, -0.46 + z * 0.06, z), (w, 0.06, 0.08), bevel=0.01, outline=0)
    ball("5fd0d8", (0, -0.32, 2.3), (0.13, 0.08, 0.13), outline=0.025, flat=True)
    return 1.9, 3.4


def cloud_puff():
    for x, z, r in ((-0.8, 0.05, 0.34), (-0.3, 0.22, 0.46), (0.3, 0.16, 0.42), (0.8, 0.02, 0.32)):
        ball("fbfdff", (x, 0, z), (r * 1.1, 0.4, r * 0.8), outline=0.042)
    return 2.8, 1.0


def windsock():
    tube("dcc08a", (0, 0, 1.3), 0.06, 2.7, outline=0.035)
    ball("f2c14b", (0, 0, 2.7), 0.1, outline=0.028)
    for i, c in enumerate(("f2857a", "fff6e4", "f2857a", "fff6e4")):
        cone(c, (0.28 + i * 0.32, 0, 2.42 - i * 0.05 - i * i * 0.015), 0.26 - i * 0.045, 0.22 - i * 0.045, 0.34, (0, 96 + i * 4, 0), outline=0.035)
    return 2.8, 3.0


def sky_house():
    ball("fbfdff", (0, 0, 0.0), (1.9, 0.6, 0.3), outline=0.045)
    tube("f4f1ff", (-0.35, 0, 1.0), 0.95, 1.8, bevel=0.08, outline=0.055)
    cone("6fb0e8", (-0.35, 0, 2.55), 1.25, 0.08, 1.4, outline=0.055, bevel=0.05)
    tube("e6e2fa", (0.95, 0.05, 0.75), 0.6, 1.3, bevel=0.06, outline=0.05)
    cone("f2857a", (0.95, 0.05, 1.85), 0.82, 0.06, 0.95, outline=0.05, bevel=0.04)
    tube("f2c14b", (-0.35, 0, 3.45), 0.035, 0.6, outline=0.025)
    extrude("ffe08a", [(0, 0.16), (0.55, 0), (0, -0.16)], 0.05, (-0.3, 0, 3.6), bevel=0.01, outline=0.028)
    box(DARK, (-0.55, -0.9, 0.72), (0.66, 0.14, 1.2), bevel=0.2, outline=0.035)
    box("c98a4b", (-0.55, -0.98, 0.7), (0.5, 0.1, 1.04), bevel=0.16, outline=0.02)
    for x, y, z, r in ((0.12, -0.92, 1.35, 0.2), (0.95, -0.6, 0.95, 0.2)):
        tube("f2c14b", (x, y, z), r + 0.06, 0.1, (90, 0, 0), outline=0.028)
        tube("bfeaff", (x, y - 0.05, z), r, 0.08, (90, 0, 0), outline=0, flat=True)
    return 4.0, 4.0


def airship():
    ball("f2857a", (0, 0, 2.5), (1.75, 0.8, 0.85), outline=0.055)
    ball("fff6e4", (0, -0.1, 2.5), (1.62, 0.76, 0.4), outline=0)
    for s in (-1, 1):
        extrude("6fb0e8", [(0, 0), (0.6, 0.42 * s), (0.66, 0.12 * s), (0.16, 0)], 0.07, (1.35, 0, 2.5 + s * 0.14), bevel=0.02, outline=0.035)
    for x in (-0.7, -0.25, 0.25, 0.7):
        tube("dcc08a", (x, -0.3, 1.45), 0.02, 0.7, outline=0.016)
    extrude("a87850", [(-1.15, 0.36), (1.15, 0.36), (0.85, -0.3), (-0.8, -0.3)], 0.8, (0, 0, 0.8), bevel=0.06, outline=0.05)
    box("c98a4b", (0, -0.42, 1.14), (2.4, 0.1, 0.12), bevel=0.02, outline=0.03)
    for x in (-0.55, 0.0, 0.55):
        tube("bfeaff", (x, -0.44, 0.84), 0.12, 0.06, (90, 0, 0), outline=0.028, flat=True)
    for a in (20, 110, 200, 290):
        box("dcc08a", (1.32 + math.cos(math.radians(a)) * 0.0, math.cos(math.radians(a)) * 0.3, 0.8 + math.sin(math.radians(a)) * 0.3), (0.06, 0.14, 0.5), (90 - a, 0, 0), bevel=0.01, outline=0.025)
    return 4.4, 3.5


def pillar():
    tube("b3a8cc", (0, 0, 1.4), 0.42, 2.5, outline=0.055, bevel=0.03)
    for x in (-0.24, -0.08, 0.08, 0.24):
        box("8f84ab", (x, -0.4 + abs(x) * 0.3, 1.4), (0.05, 0.05, 2.3), bevel=0, outline=0)
    box("c6bcdc", (0, 0, 2.72), (1.2, 1.0, 0.2), bevel=0.05, outline=0.045)
    box("c6bcdc", (0, 0, 0.1), (1.24, 1.0, 0.26), bevel=0.05, outline=0.045)
    curve("6fb08a", [(-0.42, -0.3, 2.7), (-0.2, -0.46, 2.1), (-0.32, -0.44, 1.5), (-0.1, -0.46, 1.0)], 0.045, [1, 1, 0.8, 0.2], outline=0.022)
    for x, z in ((-0.24, 2.2), (-0.32, 1.7), (-0.2, 1.3)):
        ball("86c6a4", (x, -0.5, z), (0.12, 0.05, 0.1), outline=0.02)
    return 1.6, 3.1


def pillar_broken():
    tube("b3a8cc", (-0.3, 0, 0.6), 0.42, 1.0, outline=0.055, bevel=0.03)
    cone("b3a8cc", (-0.4, 0, 1.2), 0.32, 0.1, 0.4, (0, -14, 0), outline=0.045, bevel=0.03)
    box("c6bcdc", (-0.3, 0, 0.08), (1.24, 1.0, 0.24), bevel=0.05, outline=0.045)
    tube("a79cc2", (0.85, -0.2, 0.3), 0.34, 0.9, (0, 82, 0), outline=0.05, bevel=0.04)
    for x, r in ((0.3, 0.16), (1.45, 0.14)):
        ball("b3a8cc", (x, -0.4, 0.08), (r, r, r * 0.8), outline=0.035)
    return 3.0, 1.6


def arch():
    for x in (-1.2, 1.2):
        box("b3a8cc", (x, 0, 1.0), (0.62, 0.8, 2.1), bevel=0.05, outline=0.05)
        box("c6bcdc", (x, 0, 2.08), (0.8, 0.92, 0.18), bevel=0.04, outline=0.04)
    for a in range(8, 180, 24):
        t = math.radians(a + 6)
        if a > 140:
            continue
        box(("b3a8cc", "a79cc2")[(a // 24) % 2], (math.cos(t) * 1.2, 0, 2.02 + math.sin(t) * 1.15), (0.6, 0.74, 0.52), (0, 90 - a - 6, 0), bevel=0.05, outline=0.045)
    extrude("ffe08a", [(math.sin(math.radians(a * 36)) * (0.24 if a % 2 == 0 else 0.1), math.cos(math.radians(a * 36)) * (0.24 if a % 2 == 0 else 0.1)) for a in range(10)], 0.08, (0.05, -0.42, 3.17), bevel=0.01, outline=0.03, flat=True)
    return 4.2, 4.6


def orrery():
    box("a79cc2", (0, 0, 0.16), (1.5, 1.1, 0.36), bevel=0.05, outline=0.045)
    cone("c98f3f", (0, 0, 0.75), 0.34, 0.1, 0.9, outline=0.04, bevel=0.03)
    ball("ffcf5a", (0, 0, 1.6), 0.36, outline=0.045, flat=True)
    for r, tilt, spots in ((0.75, 16, ((20, 0.13, "ff9a6b"),)), (1.12, -14, ((200, 0.18, "8ff5e0"),)), (1.42, 8, ((320, 0.15, "c9a0ff"), (120, 0.1, "ff9fc8")))):
        torus("f2c14b", (0, 0, 1.6), r, 0.03, (78, tilt, 0), outline=0.02)
        for a, q, c in spots:
            t = math.radians(a)
            ball(c, (math.cos(t) * r, -0.25, 1.6 + math.sin(t) * r * 0.28 - math.cos(t) * r * math.sin(math.radians(tilt))), q, outline=0.032)
    return 3.3, 2.9


def telescope():
    for x, t in ((-0.45, 18), (0.45, -18), (0.05, 0)):
        tube("8a6a4f", (x * 0.8, 0, 0.55), 0.055, 1.25, (0, t, 0), outline=0.035)
    node = empty("i", (0, 0, 1.3))
    node.rotation_euler = (0, math.radians(-32), 0)
    tube("6f5fb8", (0.0, 0, 0), 0.24, 1.3, (0, 90, 0), parent=node, outline=0.045)
    tube("8f7fd8", (0.85, 0, 0), 0.3, 0.6, (0, 90, 0), parent=node, outline=0.045)
    tube("f2c14b", (1.16, 0, 0), 0.33, 0.1, (0, 90, 0), parent=node, outline=0.035)
    tube("f2c14b", (0.55, 0, 0), 0.32, 0.08, (0, 90, 0), parent=node, outline=0.03)
    tube("c98f3f", (-0.75, 0, 0), 0.14, 0.32, (0, 90, 0), parent=node, outline=0.035)
    return 2.9, 2.6


def star_lamp():
    tube("7a6a92", (0, 0, 0.9), 0.06, 1.9, outline=0.035)
    box("a79cc2", (0, 0, 0.06), (0.6, 0.5, 0.18), bevel=0.04, outline=0.035)
    curve("7a6a92", [(0, 0, 1.8), (0.1, 0, 2.15), (0.42, 0, 2.1)], 0.05, outline=0.03)
    extrude("ffe08a", [(math.sin(math.radians(a * 36)) * (0.32 if a % 2 == 0 else 0.15), math.cos(math.radians(a * 36)) * (0.32 if a % 2 == 0 else 0.15)) for a in range(10)], 0.14, (0.44, 0, 1.74), bevel=0.02, outline=0.04, flat=True)
    return 1.5, 2.4


def camp_tent():
    extrude("8f7fd8", [(-1.5, 0), (1.5, 0), (0, 1.9)], 1.3, (0, 0.1, 0), bevel=0.05, outline=0.055)
    extrude("ffe08a", [(-1.36, 0.02), (1.36, 0.02), (0, 1.74)], 0.05, (0, -0.58, 0), bevel=0.01, outline=0.025)
    extrude("8f7fd8", [(-1.15, 0.0), (1.15, 0.0), (0, 1.46)], 0.05, (0, -0.63, 0.02), bevel=0.01, outline=0)
    extrude(DARK, [(-0.46, 0), (0.46, 0), (0, 1.1)], 0.05, (0, -0.68, 0), bevel=0.01, outline=0.03)
    for s in (-1, 1):
        extrude("b3a6ec", [(s * 0.46, 0), (s * 0.78, 0), (s * 0.03, 1.1)], 0.06, (0, -0.72, 0), bevel=0.01, outline=0.026)
    tube("8a6a4f", (0, -0.5, 1.95), 0.04, 0.5, outline=0.025)
    extrude("ff9a6b", [(0, 0.12), (0.4, 0), (0, -0.12)], 0.04, (0.03, -0.5, 2.1), bevel=0.01, outline=0.024)
    return 3.6, 2.5


def cart():
    box("a8763f", (0, 0, 0.72), (1.9, 0.9, 0.5), bevel=0.04, outline=0.05)
    for z in (0.62, 0.8):
        box(DARK, (0, -0.47, z), (1.86, 0.03, 0.035), bevel=0, outline=0)
    for r, c, o in ((0.42, DARK, 0.045), (0.31, "d9b48a", 0)):
        tube(c, (-0.35, -0.54 - (0.06 if o == 0 else 0), 0.42), r, 0.1, (90, 0, 0), bevel=0.02, outline=o)
    for a in (0, 60, 120):
        box(DARK, (-0.35, -0.68, 0.42), (0.07, 0.04, 0.66), (0, a, 0), bevel=0, outline=0)
    ball("ffd257", (-0.35, -0.72, 0.42), 0.09, outline=0.025)
    box(DARK, (1.35, 0, 0.66), (1.0, 0.1, 0.1), (0, 14, 0), bevel=0.02, outline=0.035)
    ball("f3e3c3", (-0.1, 0, 1.12), (0.86, 0.42, 0.36), outline=0.05)
    curve("d9604a", [(-0.4, -0.4, 0.95), (-0.42, -0.36, 1.3), (-0.4, 0, 1.46)], 0.035, outline=0.02)
    curve("d9604a", [(0.25, -0.4, 0.95), (0.27, -0.36, 1.28), (0.25, 0, 1.44)], 0.035, outline=0.02)
    return 3.9, 1.7


def glow_tree():
    """A young tree of the Aurora Wood, with lights for fruit."""
    curve("6a5a8f", [(0, 0, -0.1), (0.1, 0, 0.8), (-0.06, 0, 1.7), (0.06, 0, 2.4)], 0.24, [1.5, 0.9, 0.75, 0.6], outline=0.05)
    for s in (-1, 1):
        curve("6a5a8f", [(0, 0, 1.3 + 0.2 * s), (s * 0.45, 0, 1.75), (s * 0.95, 0, 2.0)], 0.12, [1, 0.8, 0.5], outline=0.045)
        curve("6a5a8f", [(s * 0.1, -0.1, 0.12), (s * 0.4, -0.2, 0.06), (s * 0.7, -0.2, -0.06)], 0.13, [1, 0.8, 0.2], outline=0.04)
    for x, y, z, r, c in ((0, 0.2, 3.1, 0.95, "2f9f94"), (-0.95, 0, 2.5, 0.68, "38ac9c"), (0.98, 0, 2.55, 0.7, "2f9f94"), (-0.42, -0.3, 3.0, 0.72, "4fcfb0"), (0.42, -0.4, 2.8, 0.66, "5fdcba"), (0.05, -0.2, 3.65, 0.6, "4fcfb0")):
        ball(c, (x, y, z), (r, r, r * 0.8), outline=0.055)
    for x, z, l, c in ((-1.25, 2.05, 0.34, "fff0a8"), (-0.62, 2.25, 0.5, "9fe8ff"), (0.5, 2.15, 0.42, "ffc4ec"), (1.2, 2.1, 0.3, "fff0a8"), (0.0, 2.3, 0.3, "c9ffe0")):
        tube("d9fff0", (x, -0.75, z - l * 0.5), 0.012, l, outline=0)
        ball(c, (x, -0.75, z - l - 0.1), 0.13, outline=0.03, flat=True)
    return 4.2, 4.6


def lantern_lily():
    for x, h, lean, c in ((-0.4, 0.9, -0.3, "ffc4ec"), (0.1, 1.35, 0.35, "9fe8ff"), (0.55, 0.7, 0.3, "fff0a8")):
        curve("3f9f86", [(x * 0.4, 0, -0.05), (x * 0.7, 0, h * 0.7), (x + lean * 0.4, 0, h), (x + lean, 0, h - 0.06)], 0.05, [1.2, 1, 0.8, 0.6], outline=0.03)
        cone(c, (x + lean, 0, h - 0.22), 0.21, 0.08, 0.3, bevel=0.03, outline=0.035)
        for a in (-1, 0, 1): cone(c, (x + lean + a * 0.13, -0.1, h - 0.4), 0.075, 0.01, 0.13, (180, 0, 0), outline=0.02)
        ball("ffffff", (x + lean, -0.02, h - 0.4), 0.075, outline=0.016, flat=True)
    for a, l in ((-60, 0.6), (-20, 0.5), (32, 0.55), (68, 0.62)):
        extrude("5fcfa8", [(0, 0), (0.1, l * 0.5), (0, l), (-0.1, l * 0.5)], 0.04, (0, -0.1, 0), (0, a, 0), bevel=0.01, outline=0.025)
    return 2.2, 1.7


def root_gate():
    """Two roots that grew into an archway."""
    for s in (-1, 1):
        curve("6a5a8f", [(s * 1.15, 0, -0.15), (s * 1.3, 0, 1.1), (s * 0.95, 0, 2.2), (s * 0.1, 0, 2.75), (-s * 0.5, 0, 2.6)], 0.27, [1.4, 1.05, 0.95, 0.75, 0.2], outline=0.055)
        curve("7d6ba6", [(s * 1.5, -0.1, -0.1), (s * 1.5, -0.12, 0.9), (s * 1.15, -0.12, 1.9)], 0.13, [1.3, 0.9, 0.3], outline=0.04)
        for z, x in ((0.5, 1.28), (1.3, 1.26), (2.1, 0.98)): ball("4fcfb0", (s * x, -0.26, z), (0.2, 0.1, 0.1), outline=0.03)
    for x, l, c in ((-0.5, 0.5, "9fe8ff"), (0.0, 0.75, "fff0a8"), (0.5, 0.45, "ffc4ec")):
        tube("d9fff0", (x, -0.2, 2.45 - l * 0.5), 0.014, l, outline=0)
        ball(c, (x, -0.2, 2.4 - l), 0.13, outline=0.03, flat=True)
    return 3.6, 3.1


def tree_house():
    """A home in a living stump, with a round door."""
    cone("7d6ba6", (0, 0, 0.85), 1.3, 0.98, 1.9, vertices=14, bevel=0.08, outline=0.055)
    for x in (-1.2, -0.5, 0.5, 1.2): curve("7d6ba6", [(x * 0.7, -0.6, 0.4), (x, -0.8, 0.1), (x * 1.35, -0.85, -0.06)], 0.17, [1, 0.9, 0.2], outline=0.04)
    for x, y, z, r, c in ((0, 0.1, 2.15, 1.2, "2f9f94"), (-0.75, -0.2, 2.0, 0.72, "38ac9c"), (0.78, -0.2, 2.0, 0.7, "2f9f94"), (0.0, -0.5, 2.35, 0.8, "4fcfb0"), (0.25, 0, 2.85, 0.7, "5fdcba")):
        ball(c, (x, y, z), (r, r, r * 0.62), outline=0.055)
    tube("4a3d66", (0.0, -1.06, 0.62), 0.52, 0.12, (90, 0, 0), outline=0.045)
    tube("c98a5a", (0.0, -1.13, 0.6), 0.42, 0.08, (90, 0, 0), outline=0.03)
    box("c98a5a", (0.0, -1.2, 0.3), (0.84, 0.3, 0.62), outline=0.03, bevel=0.02)
    ball("ffe08a", (0.24, -1.4, 0.5), 0.05, outline=0.018)
    for x, z in ((-0.72, 1.12), (0.72, 1.12)):
        tube("4a3d66", (x, -0.9, z), 0.2, 0.1, (90, 0, 0), outline=0.035); tube("ffe9a0", (x, -0.97, z), 0.145, 0.06, (90, 0, 0), outline=0, flat=True)
    curve("6a5a8f", [(0.8, 0, 2.5), (1.0, 0, 3.0), (0.92, 0, 3.3)], 0.12, [1.2, 1, 0.9], outline=0.04)
    for x, z, r in ((0.95, 3.55, 0.13), (1.08, 3.8, 0.18)): ball("e6f2ff", (x, 0, z), r, outline=0.03)
    return 4.2, 4.6


def moss_stone():
    for x, z, sx, sz, r in ((0, 0.42, 1.1, 0.9, 8), (0.66, 0.2, 0.56, 0.46, -14), (-0.62, 0.18, 0.5, 0.4, 20)):
        box("5f6a9a", (x, 0, z), (sx, 0.8, sz), (8, r, r), bevel=0.14, outline=0.05)
    for x, z, r in ((-0.2, 0.86, 0.34), (0.22, 0.88, 0.28), (0.66, 0.42, 0.22), (-0.62, 0.36, 0.2)): ball("4fcfb0", (x, -0.1, z), (r, 0.4, r * 0.42), outline=0.035)
    for a in range(5):
        t = math.radians(a * 72 + 18); ball("c9ffe0", (0.04 + math.cos(t) * 0.17, -0.5, 0.42 + math.sin(t) * 0.17), 0.045, outline=0, flat=True)
    torus("c9ffe0", (0.04, -0.47, 0.42), 0.26, 0.026, (90, 0, 0), outline=0, flat=True)
    return 2.2, 1.4


def first_tree():
    """The oldest tree of all. Lights run up its bark."""
    curve("8f7fc4", [(0, 0, -0.2), (0.14, 0, 1.5), (-0.1, 0, 3.2), (0.06, 0, 4.4)], 0.62, [1.5, 0.95, 0.8, 0.7], outline=0.06)
    for s in (-1, 1):
        curve("8f7fc4", [(s * 0.3, 0, 0.7), (s * 1.0, -0.1, 0.24), (s * 1.75, -0.15, -0.1)], 0.3, [1.2, 0.9, 0.2], outline=0.055)
        curve("8f7fc4", [(0, 0, 2.7), (s * 0.9, 0, 3.5), (s * 1.7, 0, 3.9)], 0.26, [1.1, 0.8, 0.5], outline=0.055)
    curve("c9ffe0", [(0.1, -0.86, 0.1), (0.3, -0.66, 1.0), (-0.12, -0.6, 1.9), (0.16, -0.55, 2.8)], 0.05, outline=0, flat=True)
    curve("c9ffe0", [(-0.3, -0.8, 0.3), (-0.2, -0.64, 1.2), (0.2, -0.6, 2.0)], 0.032, outline=0, flat=True)
    for x, y, z, r, c in ((0, 0.3, 5.3, 1.6, "2f9f94"), (-1.7, 0, 4.4, 1.05, "38ac9c"), (1.75, 0, 4.45, 1.05, "2f9f94"), (-0.8, -0.4, 5.1, 1.2, "4fcfb0"), (0.8, -0.5, 4.9, 1.1, "5fdcba"), (0.1, -0.3, 6.2, 1.0, "7ff0cf")):
        ball(c, (x, y, z), (r, r, r * 0.8), outline=0.06)
    for i, (x, z, l) in enumerate(((-2.2, 3.7, 0.7), (-1.5, 3.6, 1.0), (-0.8, 4.0, 0.7), (0.9, 3.9, 0.8), (1.5, 3.7, 1.1), (2.2, 3.8, 0.6))):
        tube("d9fff0", (x, -1.1, z - l * 0.5), 0.016, l, outline=0)
        ball(("fff0a8", "9fe8ff", "ffc4ec")[i % 3], (x, -1.1, z - l - 0.12), 0.18, outline=0.035, flat=True)
    return 6.4, 8.0


def moonbell():
    """The bell at the end of the crossing, under a carved moon."""
    for x in (-1.15, 1.15):
        curve(DARK, [(x, 0, -0.1), (x * 1.04, 0, 1.4), (x * 0.92, 0, 2.7)], 0.17, [1.25, 1, 0.9], outline=0.05)
        ball(STONE, (x, 0, 0.08), (0.36, 0.34, 0.2), outline=0.045)
    curve(WOOD, [(-1.5, 0, 2.62), (0, 0, 2.95), (1.5, 0, 2.62)], 0.17, [0.8, 1.1, 0.8], outline=0.05)
    torus("bfe9f2", (0, -0.12, 3.42), 0.36, 0.11, (90, 0, 0), outline=0.045)
    ball("fdf6d0", (0, -0.12, 3.42), (0.25, 0.1, 0.25), outline=0, flat=True)
    cone("a9c4d6", (0, 0, 1.95), 0.62, 0.34, 0.95, outline=0.055, bevel=0.12)
    ball("a9c4d6", (0, 0, 2.42), (0.36, 0.36, 0.26), outline=0.05)
    torus("e9f4fa", (0, 0, 1.5), 0.61, 0.09, outline=0.045)
    torus("f2c14b", (0, 0, 2.2), 0.42, 0.045, outline=0.03)
    ball("f2c14b", (0, -0.05, 1.33), 0.15, outline=0.04)
    curve("d9604a", [(0, 0, 1.25), (0.05, 0, 0.95), (-0.03, 0, 0.7)], 0.045, [1, 1, 1.6], outline=0.03)
    return 3.9, 4.1


def raft():
    """A moving platform; its deck lies half a unit above the origin."""
    for i in range(6):
        box("b98a52" if i % 2 else "a8763f", (-1.25 + i * 0.5, 0, 0.37), (0.47, 0.9, 0.24), bevel=0.05, outline=0.04)
    for x in (-1.0, 1.0):
        torus("e0cfa0", (x, 0, 0.37), 0.2, 0.055, (0, 90, 0), scale=(1, 2.2, 1), outline=0.025)
        ball("7fd6c2", (x, -0.42, 0.1), (0.19, 0.19, 0.19), outline=0.04)
    curve("5fae94", [(-1.45, -0.3, 0.45), (-1.6, -0.3, 0.15), (-1.5, -0.3, -0.1)], 0.05, [1, 0.8, 0.2], outline=0.025)
    return 3.5, 1.5


def lily_float():
    """A pad that sinks underfoot; its top lies half a unit above the origin."""
    ball("3f8f5c", (0, 0, 0.37), (1.02, 0.6, 0.15), outline=0.05)
    ball("6fc27a", (0, 0, 0.42), (0.9, 0.5, 0.1), outline=0.02)
    for x in (-0.5, 0, 0.5):
        curve("4fa668", [(0, -0.2, 0.5), (x, -0.42, 0.48)], 0.022, outline=0)
    for a in range(5):
        t = math.radians(a * 45)
        ball("ffc4dd", (0.72 + math.cos(t) * 0.13, -0.3, 0.52 + math.sin(t) * 0.12), (0.08, 0.06, 0.08), outline=0.022)
    ball("ffe07a", (0.72, -0.4, 0.55), 0.06, outline=0.015)
    curve("3f8f5c", [(0, 0, 0.3), (0.08, 0, 0.05), (-0.04, 0, -0.2)], 0.06, [1.2, 0.8, 0.3], outline=0.03)
    return 2.4, 1.3


def trunk():
    """The travelling storage: a big chest with brass corners."""
    box("8f4f3f", (0, 0, 0.42), (1.7, 0.95, 0.8), bevel=0.06, outline=0.055)
    tube("a65f4a", (0, 0, 0.82), 0.475, 1.7, (0, 90, 0), outline=0.055, bevel=0.05)
    for x in (-0.68, 0, 0.68):
        box("f2c14b", (x, -0.5, 0.42), (0.13, 0.06, 0.82), bevel=0.02, outline=0.025)
        tube("f2c14b", (x, 0, 0.82), 0.50, 0.13, (0, 90, 0), outline=0.025, bevel=0.02)
    box("fff0c0", (0, -0.56, 0.74), (0.3, 0.08, 0.32), bevel=0.04, outline=0.03)
    ball("5a3c30", (0, -0.61, 0.74), 0.05, outline=0)
    box("5f8fc9", (-0.35, -0.52, 0.36), (0.28, 0.02, 0.24), (0, 12, 0), bevel=0.01, outline=0.015)
    box("7cc957", (0.36, -0.52, 0.32), (0.26, 0.02, 0.2), (0, -9, 0), bevel=0.01, outline=0.015)
    return 2.3, 1.7


def vanity():
    """The stylist's mirror, with brushes and bottles."""
    box("f4e3ee", (0, 0, 0.42), (1.5, 0.6, 0.84), bevel=0.06, outline=0.05)
    box("d78fb0", (0, 0, 0.88), (1.7, 0.74, 0.12), bevel=0.04, outline=0.045)
    for x in (-0.38, 0.38):
        box("e9c9da", (x, -0.33, 0.44), (0.62, 0.05, 0.5), bevel=0.03, outline=0.025)
        ball("f2c14b", (x, -0.39, 0.46), 0.05, outline=0.018)
    torus("f2c14b", (0, 0.05, 1.72), 0.62, 0.09, (90, 0, 0), scale=(1, 1, 1), outline=0.045)
    ball("d8f3fb", (0, 0.05, 1.72), (0.58, 0.05, 0.58), outline=0, flat=True)
    curve("ffffff", [(-0.32, -0.02, 1.58), (0.02, -0.02, 2.02)], 0.045, outline=0, flat=True)
    for x, c, h in ((-0.62, "b093e6", 0.28), (-0.42, "7fd6c2", 0.2), (0.62, "ff8fa3", 0.24)):
        tube(c, (x, -0.12, 0.94 + h / 2), 0.09, h, outline=0.03, bevel=0.02)
        ball("fff3dc", (x, -0.12, 0.97 + h), 0.05, outline=0.02)
    return 2.2, 2.6


def star_points(outer, inner, points=5):
    return [(math.sin(math.pi * a / points) * (outer if a % 2 == 0 else inner), math.cos(math.pi * a / points) * (outer if a % 2 == 0 else inner)) for a in range(points * 2)]


def lighthouse():
    ball("8f98a8", (0, 0, 0.1), (1.5, 0.9, 0.5), outline=0.055)
    cone("f7f0e4", (0, 0, 2.5), 0.95, 0.62, 4.6, bevel=0.04, outline=0.06)
    for z, r in ((1.2, 0.905), (2.6, 0.795), (4.0, 0.69)): cone("e0605a", (0, 0, z), r + 0.02, r - 0.04, 0.72, outline=0)
    box("5a3f4f", (0, -0.9, 0.62), (0.44, 0.2, 0.86), outline=0.035, bevel=0.06); ball("ffe08a", (0.12, -1.02, 0.6), 0.045, outline=0.014)
    for z in (2.0, 3.35): box("ffe9a0", (0.0, -0.8 + z * 0.04, z), (0.26, 0.12, 0.34), outline=0.03, flat=True)
    tube("5a6a8f", (0, 0, 4.86), 0.94, 0.14, outline=0.045)
    for a in range(0, 360, 45): tube("5a6a8f", (math.cos(math.radians(a)) * 0.86, math.sin(math.radians(a)) * 0.86, 5.08), 0.026, 0.36, outline=0.014)
    torus("5a6a8f", (0, 0, 5.26), 0.86, 0.03, outline=0.016)
    ball("fff3b0", (0, 0, 5.3), (0.42, 0.42, 0.46), outline=0.03, flat=True)
    for a in (-60, 0, 60): tube("5a6a8f", (math.sin(math.radians(a)) * 0.5, -math.cos(math.radians(a)) * 0.5, 5.3), 0.03, 0.86, outline=0.014)
    cone("e0605a", (0, 0, 6.04), 0.78, 0.0, 0.72, outline=0.055); ball("ffd35f", (0, 0, 6.46), 0.11, outline=0.03)
    return 3.2, 7.6


def beach_hut():
    """Painted boards on stilts, with a towel over the rail."""
    for x in (-0.95, 0.95): tube(WOOD, (x, -0.4, 0.22), 0.09, 0.6, outline=0.04)
    box("c99a6a", (0, -0.2, 0.52), (2.7, 1.5, 0.14), outline=0.05)
    for i in range(7): box(("8fd8e0", "fff7ea")[i % 2], (-0.9 + i * 0.3, 0, 1.4), (0.3, 1.0, 1.66), outline=0.03 if i in (0, 6) else 0.02, bevel=0.01)
    extrude("ff9f8a", [(-1.36, 0), (1.36, 0), (0, 1.0)], 1.5, (0, 0, 2.2), outline=0.055, bevel=0.03)
    extrude("ffc4b0", [(-0.98, 0.1), (0.98, 0.1), (0, 0.8)], 0.06, (0, -0.8, 2.2), outline=0.02, bevel=0.01)
    ball("fff7ea", (0, -0.86, 2.5), (0.17, 0.05, 0.17), outline=0.03)
    box("e0605a", (0.0, -0.54, 1.12), (0.62, 0.08, 1.1), outline=0.035, bevel=0.03); ball("ffe08a", (0.2, -0.62, 1.1), 0.05, outline=0.016)
    for x in (-1.28, 1.28): tube(WOOD, (x, -0.86, 0.86), 0.05, 0.62, outline=0.03)
    curve("f0dcb4", [(-1.28, -0.86, 1.1), (-0.8, -0.88, 0.98), (-0.44, -0.86, 1.06)], 0.03, outline=0.018)
    box("ffd35f", (-0.92, -0.93, 0.82), (0.36, 0.06, 0.44), outline=0.024, bevel=0.02); box("ff7f8f", (-0.92, -0.965, 0.8), (0.36, 0.03, 0.1), outline=0, bevel=0)
    return 3.1, 4.0


def rowboat():
    boat = empty("i"); boat.location = (0, 0, 0.42); boat.rotation_euler = (math.radians(10), math.radians(-7), 0)
    extrude("5f9fd0", [(-1.35, 0.36), (1.45, 0.44), (1.1, -0.3), (-1.05, -0.32)], 0.86, (0, 0, 0), parent=boat, outline=0.055, bevel=0.1)
    box("fff7ea", (0.03, -0.48, 0.3), (2.7, 0.08, 0.15), (0, -2, 0), parent=boat, outline=0.03)
    for x in (-0.5, 0.45): box("c99a6a", (x, 0, 0.42), (0.22, 0.86, 0.08), parent=boat, outline=0.03)
    tube("c99a6a", (0.2, -0.52, 0.56), 0.045, 2.2, (0, 78, 0), parent=boat, outline=0.03); ball("c99a6a", (1.3, -0.52, 0.8), (0.3, 0.05, 0.13), (0, -12, 0), parent=boat, outline=0.03)
    ball("f5d99a", (0, 0, 0), (1.5, 0.8, 0.16), outline=0.03)
    return 3.2, 1.3


def sea_shells():
    for x, z, r, c, a in ((-0.4, 0.1, 0.3, "ffb0a0", -16), (0.42, 0.06, 0.22, "c9b0f0", 20)):
        extrude(c, [(0, -r * 0.5)] + [(math.sin(math.radians(t)) * r, math.cos(math.radians(t)) * r) for t in range(-80, 81, 20)], 0.12, (x, 0, z + r * 0.4), (0, a, 0), bevel=0.04, outline=0.035)
        for t in (-45, 0, 45): curve("fff7ea", [(x + math.sin(math.radians(a)) * -r * 0.3, -0.09, z + r * 0.1), (x + math.sin(math.radians(t + a)) * r * 0.85, -0.09, z + r * 0.4 + math.cos(math.radians(t)) * r * 0.8)], 0.016, outline=0)
    extrude("ffd35f", star_points(0.26, 0.12, 5), 0.1, (0.02, -0.3, 0.13), (-24, 8, 0), bevel=0.03, outline=0.03)
    return 1.5, 0.7


def coral():
    for x, h, lean, c in ((-0.55, 1.2, -0.3, "ff8fa8"), (0.05, 1.6, 0.12, "ffa87f"), (0.6, 1.0, 0.4, "c98fe8")):
        curve(c, [(x * 0.6, 0, -0.1), (x, 0, h * 0.5), (x + lean, 0, h)], 0.13, [1.3, 1, 0.8], outline=0.045)
        for s, z in ((-1, 0.42), (1, 0.62)): curve(c, [(x + lean * z, 0, h * z), (x + lean * z + s * 0.26, -0.04, h * z + 0.12), (x + lean * z + s * 0.3, -0.04, h * z + 0.4)], 0.09, [1, 0.95, 0.8], outline=0.035)
        ball("fff0e0", (x + lean, -0.06, h), 0.07, outline=0)
    ball("5a7fa8", (0, 0, 0), (0.95, 0.5, 0.2), outline=0.045)
    return 2.4, 2.1


def kelp():
    for x, h, seed in ((-0.45, 2.6, 0.0), (0.1, 3.4, 1.4), (0.55, 2.0, 2.7)):
        pts = [(x + math.sin(seed + i * 0.9) * 0.17, 0, h * i / 7) for i in range(8)]
        curve("2f8f80", pts, 0.06, [1.2] + [1] * 6 + [0.3], outline=0.03)
        for i in range(1, 8):
            s = 1 if i % 2 else -1
            extrude("4fc49a" if i % 3 else "8fe8b0", [(0, 0), (0.13, 0.2), (0, 0.52), (-0.1, 0.2)], 0.04, pts[i], (0, s * 58, 0), bevel=0.012, outline=0.026)
    return 2.0, 4.4


def lost_luggage():
    """Whoever packed these meant to come back."""
    for x, z, w, h, c, a in ((-0.1, 0.36, 1.3, 0.7, "a86a4a", 0), (0.04, 0.98, 1.0, 0.5, "5f9f9a", -5)):
        node = empty("i"); node.location = (x, 0, z); node.rotation_euler = (0, math.radians(a), 0)
        box(c, (0, 0, 0), (w, 0.6, h), parent=node, outline=0.05, bevel=0.08)
        for g in (-0.3, 0.3): box("e8c98a", (g * w, -0.3, 0), (0.12, 0.05, h), parent=node, outline=0.02, bevel=0.01); box("ffd35f", (g * w, -0.34, h * 0.1), (0.15, 0.04, 0.12), parent=node, outline=0.016, bevel=0.01)
    curve("5a3f33", [(-0.12, 0, 1.24), (-0.08, 0, 1.4), (0.2, 0, 1.38), (0.24, 0, 1.2)], 0.045, outline=0.026)
    box("ffb0a0", (-0.1, -0.35, 0.44), (0.24, 0.03, 0.18), (0, 14, 0), outline=0.012, bevel=0)
    ball("f5c98a", (0.92, -0.1, 0.32), (0.26, 0.24, 0.3), outline=0.04); ball("f5c98a", (0.92, -0.14, 0.76), 0.23, outline=0.04)  # a bear
    for s in (-1, 1): ball("f5c98a", (0.92 + s * 0.17, -0.1, 0.95), 0.09, outline=0.03); ball("3b2a3a", (0.92 + s * 0.08, -0.37, 0.8), 0.028, outline=0, flat=True)
    ball("fff0d8", (0.92, -0.33, 0.7), (0.1, 0.07, 0.08), outline=0)
    return 2.5, 1.6


def carousel_horse():
    """It still goes up and down a little, when nobody looks."""
    tube("ffd35f", (0, 0, 1.5), 0.05, 3.2, outline=0.035)
    ball("ffd35f", (0, 0, 3.14), 0.13, outline=0.035)
    ball("f5f0ff", (0, 0, 1.2), (0.72, 0.36, 0.42), outline=0.05)
    curve("f5f0ff", [(0.5, 0, 1.3), (0.8, 0, 1.75), (0.84, 0, 2.0)], 0.24, [1.2, 0.95, 0.9], outline=0.05)
    ball("f5f0ff", (1.0, 0, 2.02), (0.36, 0.2, 0.2), (0, 26, 0), outline=0.045)
    for i in range(4): ball("ff8fa8", (0.66 - i * 0.07, 0, 2.2 - i * 0.24), (0.15, 0.12, 0.17), outline=0.03)
    curve("ff8fa8", [(-0.66, 0, 1.3), (-1.0, 0, 1.4), (-1.1, 0, 1.0), (-1.25, 0, 0.8)], 0.13, [0.8, 1.1, 1, 0.1], outline=0.035)
    for x, d, k in ((0.45, 0.36, 0.2), (0.3, 0.5, -0.1), (-0.45, -0.34, -0.2), (-0.3, -0.12, 0.2)): curve("f5f0ff", [(x, -0.12 if k > 0 else 0.12, 0.95), (x + d * 0.6, -0.12 if k > 0 else 0.12, 0.66), (x + d * 0.3, -0.12 if k > 0 else 0.12, 0.4)], 0.09, [1.2, 1, 0.8], outline=0.035); ball("ffd35f", (x + d * 0.3, -0.12 if k > 0 else 0.12, 0.37), 0.1, outline=0.03)
    ball("5fb8d8", (-0.02, 0, 1.44), (0.36, 0.38, 0.24), outline=0.04); torus("ffd35f", (-0.02, 0, 1.4), 0.38, 0.04, outline=0.02)
    ball("3b2a5f", (1.02, -0.18, 2.1), 0.045, outline=0, flat=True); curve("e0605a", [(0.86, -0.2, 1.84), (1.12, -0.2, 1.98), (1.16, 0, 2.14)], 0.03, outline=0.014)
    tube("b48fe0", (0, 0, 0.04), 0.62, 0.16, outline=0.045); torus("ffd35f", (0, 0, 0.1), 0.6, 0.04, outline=0.02)
    return 2.9, 3.8


def message_bottles():
    for x, y, a, c in ((-0.42, 0, 62, "8fe0b8"), (0.4, -0.1, -14, "8fd0f0")):
        node = empty("i"); node.location = (x, y, 0.24 if abs(a) > 40 else 0.4); node.rotation_euler = (0, math.radians(a), 0)
        tube(c, (0, 0, -0.05), 0.22, 0.6, parent=node, bevel=0.06, outline=0.04); cone(c, (0, 0, 0.33), 0.2, 0.09, 0.18, parent=node, outline=0.035); tube(c, (0, 0, 0.48), 0.085, 0.2, parent=node, outline=0.03)
        tube("a86a4a", (0, 0, 0.62), 0.075, 0.12, parent=node, outline=0.024); tube("fff6df", (0, -0.13, -0.04), 0.1, 0.4, parent=node, outline=0.018, flat=True); ball("ffffff", (-0.1, -0.2, 0.08), (0.035, 0.02, 0.14), parent=node, outline=0, flat=True)
    return 1.8, 1.2


PROPS = {f.__name__: f for f in (moonbell, raft, lily_float, trunk, vanity, palm_tree, cactus, adobe_house, awning, obelisk, cloud_puff, windsock, sky_house, airship, pillar, pillar_broken, arch, orrery, telescope, star_lamp, camp_tent, willow, lilypads, cattails, stilt_hut, glowcap, snow_pine, snowdrift, snowman, lodge, ice_spires, cart, tree, bush, flowers, windmill, well, lamp, fence, sign, barrel, mushroom_big, mushroom_small, sunflower, hive, tent, campfire, minecart, crystal, rock, beam, roots, bones, glow_tree, lantern_lily, root_gate, tree_house, moss_stone, first_tree,
                              lighthouse, beach_hut, rowboat, sea_shells, coral, kelp, lost_luggage, carousel_horse, message_bottles)}
PROPS["house_red"] = lambda: house("f7e7c8", "d9604a")
PROPS["house_blue"] = lambda: house("fff3dc", "5f8fc9")


def render_props(out):
    path = os.path.join(out, "manifest.json")
    manifest = {}
    if os.path.exists(path):
        with open(path) as existing:
            manifest = json.load(existing)
    for name, builder in PROPS.items():
        reset((8, 8), 1, 0)
        width, height = builder()
        side = max(width, height) + 0.3
        pixels = min(512, int(round(side * 80)))
        base = 0.12  # share of the frame below ground level
        reset((pixels, pixels), side, side * (0.5 - base), samples=12, pitch=4)
        builder()
        render(os.path.join(out, name + ".png"))
        manifest[name] = {"world": round(side * 32, 1), "anchor": round(1 - base, 3)}
    with open(path, "w") as target:
        json.dump(manifest, target, indent=2)


# ---- Icons: centred at the origin, about 2 units wide. Light parts are tinted in the engine. -----------

N, D = "f2efe9", "8f8a86"


def swordlike(length, width, guard):
    node = empty("i")
    node.rotation_euler = (0, math.radians(-45), 0)
    extrude(N, [(-0.25, -width), (length, -width * 0.9), (length + 0.25, 0), (length, width * 0.9), (-0.25, width)], 0.12, parent=node, outline=0.06, bevel=0.04)
    box("f2c14b", (-0.3, 0, 0), (0.14, 0.2, guard), parent=node, outline=0.06, bevel=0.04)
    tube(WOOD, (-0.58, 0, 0), 0.08, 0.45, (0, 90, 0), parent=node, outline=0.06)
    ball("f2c14b", (-0.84, 0, 0), 0.12, parent=node, outline=0.06)


def polearm(head):
    node = empty("i")
    node.rotation_euler = (0, math.radians(-45), 0)
    tube(WOOD, (-0.1, 0, 0), 0.075, 1.9, (0, 90, 0), parent=node, outline=0.06)
    head(node)


def i_axe(): polearm(lambda n: extrude(N, [(-0.18, 0), (-0.42, 0.62), (0, 0.76), (0.42, 0.62), (0.18, 0), (0.14, -0.2), (-0.14, -0.2)], 0.16, (0.56, 0, 0), parent=n, outline=0.06, bevel=0.04))
def i_mace(): polearm(lambda n: (box(N, (0.62, 0, 0), (0.55, 0.5, 0.85), parent=n, outline=0.06, bevel=0.1), box(D, (0.62, 0, 0), (0.18, 0.54, 0.9), parent=n, outline=0.02, bevel=0.03)))
def i_wand(): polearm(lambda n: (ball(N, (0.75, 0, 0), 0.32, parent=n, outline=0.06), torus("f2c14b", (0.75, 0, 0), 0.43, 0.06, (90, 0, 0), parent=n, outline=0.03)))
def i_staff(): polearm(lambda n: (curve(WOOD, [(0.6, 0, 0), (0.75, 0, 0.42), (1.2, 0, 0.3), (1.15, 0, -0.1)], 0.09, [1, 1, 0.8, 0.4], parent=n, outline=0.06), ball(N, (0.88, 0, 0.06), 0.24, parent=n, outline=0.06)))


def i_bow():
    node = empty("i")
    node.rotation_euler = (0, math.radians(45), 0)
    for s in (-1, 1):
        curve(N, [(0.35, 0, s * 0.05), (0.34, 0, s * 0.5), (0, 0, s * 0.85), (-0.12, 0, s * 1.02)], 0.09, [1.1, 1, 0.8, 0.5], parent=node, outline=0.06)
    tube(DARK, (0.36, 0, 0), 0.11, 0.36, parent=node, outline=0.05)
    curve("fff6e0", [(-0.1, 0, -1.0), (-0.1, 0, 1.0)], 0.02, parent=node, outline=0.025, flat=True)


def i_crossbow():
    node = empty("i")
    node.rotation_euler = (0, math.radians(-45), 0)
    box(N, (-0.1, 0, 0), (1.7, 0.22, 0.24), parent=node, outline=0.06, bevel=0.06)
    curve(D, [(0.3, 0, -0.85), (0.6, 0, -0.5), (0.72, 0, 0), (0.6, 0, 0.5), (0.3, 0, 0.85)], 0.085, [0.6, 1, 1.1, 1, 0.6], parent=node, outline=0.055)
    curve("fff6e0", [(0.3, -0.1, -0.83), (0.05, -0.1, 0), (0.3, -0.1, 0.83)], 0.02, parent=node, outline=0.022, flat=True)


def i_claw():
    ball(D, (-0.25, 0, -0.3), (0.5, 0.4, 0.45), outline=0.06)
    for y in (-0.38, 0, 0.38):
        curve(N, [(0.0 + y * 0.3, -0.2, -0.05 - y * 0.6), (0.5 + y * 0.2, -0.2, 0.35 - y * 0.5), (0.85, -0.2, 0.3 - y * 0.7)], 0.11, [1, 0.9, 0.08], outline=0.05)


def i_shield():
    extrude(N, [(-0.75, 0.75), (0, 0.9), (0.75, 0.75), (0.7, -0.1), (0, -0.95), (-0.7, -0.1)], 0.2, outline=0.07, bevel=0.06)
    ball("f2c14b", (0, -0.15, 0.1), (0.26, 0.12, 0.26), outline=0.04)


def i_hat_straw():
    cone(N, (0, 0, -0.3), 1.0, 0.95, 0.1, outline=0.06, bevel=0.03)
    cone(N, (0, 0, 0.05), 0.6, 0.46, 0.6, outline=0.06, bevel=0.14)
    tube("d9604a", (0, 0, -0.16), 0.61, 0.16, outline=0.02)


def i_hat_cap():
    ball(N, (-0.1, 0, -0.05), (0.72, 0.7, 0.58), outline=0.06)
    ball(N, (0.5, -0.1, -0.2), (0.5, 0.5, 0.1), outline=0.05)
    box(N, (0, 0, -0.62), (3, 3, 0.5), outline=0).is_holdout = True
    curve("fff6e0", [(-0.35, -0.6, -0.1), (-0.55, -0.6, 0.5), (-0.85, -0.6, 0.8)], 0.13, [0.5, 1.1, 0.1], outline=0.045)


def i_hat_helmet():
    ball(N, (0, 0, -0.15), (0.78, 0.75, 0.72), outline=0.06)
    box(N, (0, 0, -0.72), (3, 3, 0.7), outline=0).is_holdout = True
    torus(D, (0, 0, -0.3), 0.77, 0.09, outline=0.05)
    ball("fff2a8", (0.1, -0.72, 0.12), 0.2, outline=0.07, flat=True)


def i_hat_wizard():
    cone(N, (0, 0, -0.5), 0.95, 0.85, 0.1, outline=0.06, bevel=0.03)
    cone(N, (0, 0, -0.05), 0.56, 0.28, 0.9, outline=0.06)
    cone(N, (-0.16, 0, 0.55), 0.3, 0.02, 0.62, (0, -30, 0), outline=0.06)
    tube("f2c14b", (0, 0, -0.38), 0.57, 0.15, outline=0.02)


def i_top_shirt():
    extrude(N, [(-0.5, -0.8), (0.5, -0.8), (0.5, 0.2), (0.82, -0.12), (1.0, 0.2), (0.55, 0.72), (0.2, 0.75), (0, 0.6), (-0.2, 0.75), (-0.55, 0.72), (-1.0, 0.2), (-0.82, -0.12), (-0.5, 0.2)], 0.3, outline=0.065, bevel=0.06)
    box(D, (0, -0.16, -0.5), (0.98, 0.04, 0.14), outline=0, bevel=0.01)


def i_top_coat():
    i_top_shirt()
    extrude(D, [(-0.28, 0.78), (0, 0.3), (0.28, 0.78), (0.12, 0.85), (0, 0.66), (-0.12, 0.85)], 0.1, (0, -0.2, 0), outline=0.03, bevel=0.02)
    for z in (0.12, -0.18):
        ball("f2c14b", (0, -0.2, z), 0.08, outline=0.025)
    box("f2c14b", (0, -0.2, -0.5), (0.2, 0.06, 0.2), outline=0.025, bevel=0.03)


def i_bottom():
    extrude(N, [(-0.55, 0.8), (0.55, 0.8), (0.68, -0.85), (0.14, -0.85), (0, 0.1), (-0.14, -0.85), (-0.68, -0.85)], 0.3, outline=0.065, bevel=0.06)
    box(D, (0, -0.16, 0.68), (1.04, 0.05, 0.16), outline=0, bevel=0.01)


def i_shoes():
    for x, y, z in ((0.22, 0.2, 0.18), (-0.18, -0.2, -0.2)):
        cone(N, (x - 0.18, y, z + 0.22), 0.3, 0.33, 0.62, outline=0.06, bevel=0.06)
        ball(N, (x + 0.12, y, z - 0.18), (0.56, 0.34, 0.27), outline=0.06)
        box(D, (x + 0.08, y, z - 0.42), (1.05, 0.6, 0.12), outline=0.05, bevel=0.04)


def i_gloves():
    ball(N, (0, 0, 0.05), (0.52, 0.34, 0.52), outline=0.06)
    ball(N, (0.5, 0, 0.1), (0.2, 0.2, 0.34), (0, 35, 0), outline=0.06)
    for x in (-0.33, -0.02, 0.28):
        ball(N, (x, -0.05, 0.52), (0.17, 0.2, 0.3), outline=0.055)
    cone(N, (0, 0, -0.55), 0.55, 0.42, 0.4, outline=0.06, bevel=0.06)
    tube(D, (0, 0, -0.42), 0.47, 0.1, outline=0.02)


def i_cape():
    extrude(N, [(-0.35, 0.7), (0.35, 0.7), (0.6, 0), (0.85, -0.85), (0.42, -0.68), (0, -0.9), (-0.42, -0.68), (-0.85, -0.85), (-0.6, 0)], 0.2, outline=0.065, bevel=0.05)
    torus(N, (0, -0.05, 0.72), 0.3, 0.12, outline=0.055)
    ball("f2c14b", (0, -0.42, 0.62), 0.14, outline=0.04)


def i_earring():
    torus("f2c14b", (0, 0, 0.45), 0.3, 0.07, (90, 0, 0), outline=0.05)
    ball(N, (0, 0, -0.3), (0.36, 0.36, 0.45), outline=0.06)
    ball(DARK, (0, 0, -0.02), (0.4, 0.4, 0.2), outline=0.055)


def i_ring():
    torus("f2c14b", (0, 0, -0.2), 0.55, 0.13, (82, 0, 0), outline=0.06)
    cone(N, (0, 0, 0.62), 0.2, 0.36, 0.3, vertices=6, smooth=False, outline=0.06)
    cone(N, (0, 0, 0.36), 0.0, 0.2, 0.22, vertices=6, smooth=False, outline=0.06)


def i_pendant():
    curve("f2c14b", [(-0.6, 0, 0.85), (-0.5, 0, 0.2), (0, 0, -0.1), (0.5, 0, 0.2), (0.6, 0, 0.85)], 0.055, outline=0.045)
    ball(N, (0, -0.1, -0.42), (0.34, 0.24, 0.42), outline=0.06)
    torus("f2c14b", (0, -0.1, -0.02), 0.12, 0.05, (90, 0, 0), outline=0.035)


# Better gear: gold is the trim colour and pink the gem colour, see gear_weapons.py.
G, J, PLUME = "f2c14b", "ff3da6", "ffe2ac"


def plumes(x, y, z, side, sizes, start=100, step=24):
    for i, size in enumerate(sizes):
        a = start + step * i
        extrude(PLUME if i % 2 == 0 else G, [(0, -0.06), (size * 0.45, -0.13), (size, 0), (size * 0.45, 0.13), (0, 0.06)], 0.08, (x, y + 0.02 * i, z), (0, -a if side > 0 else a - 180, 0), outline=0.045, bevel=0.02)


def i_gloves_2():
    i_gloves()
    torus(G, (0, 0, -0.74), 0.53, 0.07, outline=0.04)
    torus(G, (0, 0, -0.42), 0.47, 0.05, outline=0.035)


def i_gloves_3():
    i_gloves_2()
    for x in (-0.33, -0.02, 0.28):
        ball(G, (x, -0.27, 0.36), (0.13, 0.1, 0.11), outline=0.035)
    ball(J, (0, -0.42, -0.05), (0.2, 0.12, 0.2), outline=0.04)


def i_gloves_4():
    plumes(-0.45, 0.1, -0.55, -1, (0.62, 0.6, 0.5), 20, 26)
    plumes(0.45, 0.1, -0.55, 1, (0.5, 0.45), 60, -30)
    i_gloves_3()
    ball(J, (0, -0.55, -0.6), (0.14, 0.1, 0.14), outline=0.04)
    torus(G, (0, -0.40, -0.05), 0.24, 0.05, (90, 0, 0), outline=0.03)


def i_bottom_2():
    i_bottom()
    for s in (-1, 1):
        curve(G, [(s * 0.45, -0.2, 0.55), (s * 0.55, -0.2, -0.8)], 0.045, outline=0.03)
    box(G, (0, -0.2, 0.68), (0.24, 0.06, 0.22), outline=0.03, bevel=0.03)


def i_bottom_3():
    i_bottom_2()
    for s in (-1, 1):
        ball(D, (s * 0.38, -0.18, -0.2), (0.2, 0.1, 0.22), outline=0.045)
        box(G, (s * 0.41, -0.16, -0.72), (0.58, 0.08, 0.12), outline=0.035, bevel=0.03)


def i_bottom_4():
    i_bottom_3()
    for s in (-1, 1):
        extrude(N, [(-0.24, 0.3), (0.24, 0.3), (0.27, -0.1), (0, -0.3), (-0.27, -0.1)], 0.1, (s * 0.42, -0.24, 0.28), outline=0.045, bevel=0.03)
        extrude(G, [(-0.18, 0.05), (0, 0.42), (0.18, 0.05), (0, -0.05)], 0.1, (s * 0.38, -0.26, -0.16), outline=0.035, bevel=0.02)
        ball(J, (s * 0.38, -0.34, -0.2), 0.11, outline=0.035)
    ball(J, (0, -0.28, 0.68), 0.13, outline=0.035)


def i_shoes_2():
    i_shoes()
    for x, y, z in ((0.22, 0.2, 0.18), (-0.18, -0.2, -0.2)):
        torus(G, (x - 0.18, y, z + 0.5), 0.32, 0.06, outline=0.035)


def i_shoes_3():
    i_shoes_2()
    for x, y, z in ((0.22, 0.2, 0.18), (-0.18, -0.2, -0.2)):
        ball(G, (x + 0.48, y, z - 0.19), (0.23, 0.27, 0.2), outline=0.04)
        torus(G, (x - 0.18, y, z + 0.05), 0.31, 0.045, outline=0.03)


def i_shoes_4():
    for x, y, z in ((0.22, 0.2, 0.18), (-0.18, -0.2, -0.2)):
        plumes(x - 0.42, y - 0.36, z + 0.2, -1, (0.62, 0.55, 0.44), 60, 26)
    i_shoes_3()
    for x, y, z in ((0.22, 0.2, 0.18), (-0.18, -0.2, -0.2)):
        ball(J, (x + 0.02, y - 0.3, z + 0.28), (0.13, 0.1, 0.15), outline=0.04)


def i_earring_3():
    torus("f2c14b", (0, 0, 0.55), 0.27, 0.07, (90, 0, 0), outline=0.05)
    for a in (-120, -60, 0, 60, 120):
        extrude("f2c14b", [(-0.10, 0.25), (0.10, 0.25), (0.13, 0.55), (0, 0.80), (-0.13, 0.55)], 0.1, (0, 0.05, -0.28), (0, a + 180, 0), outline=0.045, bevel=0.03)
    ball("ff3da6", (0, -0.05, -0.28), (0.34, 0.3, 0.40), outline=0.055)
    ball("ffffff", (-0.11, -0.4, -0.12), (0.07, 0.03, 0.1), outline=0, flat=True)


def i_ring_3():
    torus("f2c14b", (0, 0, -0.28), 0.55, 0.14, (82, 0, 0), outline=0.06)
    for s in (-1, 1):
        for a, size in ((62, 0.62), (28, 0.5)):
            curve("f2c14b", [(0.12 * s, 0, 0.12), (0.3 * s, 0, 0.18 + size * 0.2), (s * (0.2 + 0.62 * math.cos(math.radians(a))), 0, 0.15 + size * 0.95 * math.sin(math.radians(a)))], 0.09, [1, 1, 0.05], outline=0.045)
    ball("ff3da6", (0, -0.1, 0.42), (0.34, 0.26, 0.38), outline=0.06)
    ball("ffffff", (-0.11, -0.4, 0.55), (0.07, 0.03, 0.1), outline=0, flat=True)


def i_pendant_3():
    curve(N, [(-0.75, 0, 0.9), (-0.6, 0, 0.2), (0, 0, -0.05), (0.6, 0, 0.2), (0.75, 0, 0.9)], 0.065, outline=0.045)
    for a in range(0, 360, 45):
        extrude("f2c14b", [(-0.12, 0.3), (0.12, 0.3), (0, 0.66 if a % 90 == 0 else 0.54)], 0.1, (0, 0.0, -0.36), (0, a, 0), outline=0.045, bevel=0.02)
    ball(N, (0, -0.05, -0.36), (0.4, 0.2, 0.4), outline=0.05)
    ball("ff3da6", (0, -0.2, -0.36), (0.28, 0.2, 0.28), outline=0.04)
    ball("ffffff", (-0.09, -0.42, -0.26), (0.06, 0.03, 0.08), outline=0, flat=True)


def i_potion():
    ball(N, (0, 0, -0.28), (0.66, 0.66, 0.6), outline=0.065)
    ball("ffffff", (-0.28, -0.5, -0.05), (0.12, 0.06, 0.18), (0, 30, 0), outline=0, flat=True)
    tube("e6f2f5", (0, 0, 0.42), 0.22, 0.36, outline=0.06)
    torus("e6f2f5", (0, 0, 0.6), 0.23, 0.07, outline=0.045)
    tube(WOOD, (0, 0, 0.76), 0.17, 0.26, outline=0.055, bevel=0.03)


def i_bun():
    ball(N, (0, 0, -0.1), (0.85, 0.7, 0.52), outline=0.065)
    curve("fff3dc", [(-0.5, -0.45, 0.22), (-0.2, -0.62, 0.05), (0.15, -0.55, 0.3), (0.5, -0.48, 0.12)], 0.08, [0.6, 1, 1, 0.5], outline=0.03)


def i_stew():
    cone("a8643f", (0, 0, -0.3), 0.45, 0.9, 0.75, outline=0.065, bevel=0.1)
    tube("c98a5f", (0, 0, 0.1), 0.92, 0.12, outline=0.05, bevel=0.03)
    tube(N, (0, 0, 0.16), 0.78, 0.06, outline=0.0)
    for x, y, c in ((-0.3, -0.35, "ff9a4d"), (0.3, -0.3, "8fcf5a"), (0.02, -0.55, "ff9a4d")):
        ball(c, (x, y, 0.27), 0.14, outline=0.035)
    for x in (-0.25, 0.2):
        curve("ffffff", [(x, 0, 0.5), (x + 0.1, 0, 0.7), (x - 0.02, 0, 0.95)], 0.05, [1, 1, 0.2], outline=0.03, flat=True)


def i_scroll():
    box(N, (0, 0, 0), (0.95, 0.12, 1.25), (0, 12, 0), outline=0.06, bevel=0.03)
    for z in (0.68, -0.68):
        node = empty("i")
        node.rotation_euler = (0, math.radians(12), 0)
        tube(N, (0, -0.05, z), 0.17, 1.15, (0, 90, 0), parent=node, outline=0.055, bevel=0.03)
        for x in (-0.64, 0.64):
            ball("d9604a", (x, -0.05, z), 0.12, parent=node, outline=0.045)
    for z in (0.25, 0.0, -0.25):
        box(D, (z * 0.2, -0.1, z), (0.6, 0.03, 0.08), (0, 12, 0), outline=0, bevel=0)


def i_charm():
    extrude(N, [(math.sin(math.radians(a * 36)) * (0.9 if a % 2 == 0 else 0.42), math.cos(math.radians(a * 36)) * (0.9 if a % 2 == 0 else 0.42)) for a in range(10)], 0.26, outline=0.065, bevel=0.07)
    ball("ffffff", (0, -0.18, 0), (0.16, 0.08, 0.16), outline=0, flat=True)


def i_clump():
    for x, z, r in ((-0.35, -0.2, 0.45), (0.35, -0.22, 0.42), (0, 0.22, 0.5), (0.02, -0.32, 0.4)):
        box(N, (x, -abs(z) * 0.4, z), (r * 1.6, r * 1.6, r * 1.5), (20, 30 + x * 80, 25), bevel=0.2, outline=0.06)


def i_tusk(): curve(N, [(-0.6, 0, -0.45), (0.1, 0, -0.5), (0.6, 0, 0.0), (0.55, 0, 0.75)], 0.27, [1.1, 1, 0.75, 0.05], outline=0.06); torus(D, (-0.52, 0, -0.47), 0.27, 0.07, (0, 90, 0), outline=0.04)


def i_mushroom():
    cone("f7e6cc", (0, 0, -0.4), 0.3, 0.24, 0.8, outline=0.06, bevel=0.08)
    ball(N, (0, 0, 0.15), (0.88, 0.8, 0.55), outline=0.065)
    for x, z, r in ((-0.35, 0.4, 0.15), (0.2, 0.5, 0.17), (0.5, 0.22, 0.11)):
        ball("ffffff", (x, -0.72, z), (r, 0.05, r * 0.8), outline=0)


def i_honeycomb():
    for x, z in ((0, 0), (0.6, 0.35), (-0.6, 0.35), (0, 0.7), (0, -0.7), (0.6, -0.35), (-0.6, -0.35)):
        cone(N, (x * 0.98, 0, z * 0.98), 0.38, 0.38, 0.35, (90, 0, 0), vertices=6, outline=0.055, smooth=False)
        cone(D, (x * 0.98, -0.2, z * 0.98), 0.22, 0.22, 0.05, (90, 0, 0), vertices=6, outline=0, smooth=False)


def i_gem():
    cone(N, (0, 0, 0.3), 0.72, 0.42, 0.35, vertices=6, smooth=False, outline=0.065)
    cone(N, (0, 0, -0.38), 0.0, 0.72, 1.0, vertices=6, smooth=False, outline=0.065)


def i_flame():
    curve(N, [(0, 0, -0.5), (-0.14, 0, 0.1), (0.1, 0, 0.55), (0.0, 0, 0.95)], 0.55, [1.0, 1.0, 0.5, 0.05], outline=0.065)
    curve("fff6d0", [(0.04, -0.5, -0.55), (0.0, -0.5, -0.1), (0.06, -0.4, 0.3)], 0.28, [1, 0.8, 0.05], outline=0, flat=True)


def i_reed():
    for x, h, t in ((-0.35, 0.65, -14), (0.05, 0.95, 2), (0.42, 0.6, 16)):
        node = empty("i", (x * 0.4, 0, -0.9))
        node.rotation_euler = (0, math.radians(t), 0)
        tube(N, (0, 0, h * 0.7), 0.055, h * 1.4, parent=node, outline=0.05)
        ball("a8744a", (0, 0, h * 1.6), (0.13, 0.13, 0.36), parent=node, outline=0.055)


def i_gear():
    for a in range(0, 360, 45):
        box(N, (math.cos(math.radians(a)) * 0.72, 0, math.sin(math.radians(a)) * 0.72), (0.3, 0.3, 0.3), (0, -a, 0), bevel=0.05, outline=0.06)
    torus(N, (0, 0, 0), 0.5, 0.24, (90, 0, 0), outline=0.055)


def i_coin():
    tube("ffcf4a", (0, 0, 0), 0.78, 0.2, (90, 0, 0), outline=0.07, bevel=0.06)
    torus("e8a92e", (0, -0.1, 0), 0.6, 0.05, (90, 0, 0), outline=0)
    extrude("fff0a8", [(0, 0.38), (0.14, 0.0), (0, -0.38), (-0.14, 0)], 0.1, (0, -0.12, 0), outline=0, bevel=0.02)


def i_feather():
    node = empty("i")
    node.rotation_euler = (0, math.radians(38), 0)
    extrude(N, [(0, -0.5), (0.3, -0.25), (0.36, 0.3), (0.16, 0.8), (0, 1.0), (-0.24, 0.7), (-0.34, 0.2), (-0.26, -0.3)], 0.12, parent=node, outline=0.06, bevel=0.04)
    curve(D, [(0, -0.12, -1.0), (0, -0.12, 0), (0.02, -0.12, 0.8)], 0.05, [1, 0.9, 0.3], parent=node, outline=0.035)


def i_shell():
    extrude(N, [(-0.25, -0.75), (0.25, -0.75), (0.85, 0.05), (0.72, 0.55), (0.36, 0.8), (0, 0.88), (-0.36, 0.8), (-0.72, 0.55), (-0.85, 0.05)], 0.22, outline=0.065, bevel=0.07)
    for x in (-0.55, -0.28, 0, 0.28, 0.55):
        curve(D, [(x * 0.25, -0.14, -0.6), (x, -0.14, 0.62 - abs(x) * 0.4)], 0.035, outline=0)


def i_spear(): polearm(lambda n: (extrude(N, [(0, -0.26), (0.62, 0), (0, 0.26), (-0.12, 0)], 0.16, (0.62, 0, 0), parent=n, outline=0.06, bevel=0.04), box("d9604a", (0.5, 0, 0), (0.16, 0.2, 0.26), parent=n, outline=0.045, bevel=0.03)))


# Skill glyphs
def i_sun():
    ball(N, (0, 0, 0), (0.5, 0.3, 0.5), outline=0.06)
    for a in range(0, 360, 45):
        t = math.radians(a)
        extrude(N, [(-0.12, 0), (0.12, 0), (0, 0.32)], 0.14, (math.sin(t) * 0.64, 0, math.cos(t) * 0.64), (0, a, 0), outline=0.05, bevel=0.03)
    ball("ffffff", (-0.16, -0.27, 0.18), (0.12, 0.05, 0.1), outline=0, flat=True)


def i_wing():
    for x, z, l, t in ((-0.35, 0.35, 1.25, 72), (-0.35, 0.08, 1.12, 88), (-0.35, -0.2, 0.92, 104), (-0.35, -0.44, 0.66, 120)):
        node = empty("i", (x, 0, z))
        node.rotation_euler = (0, math.radians(t), 0)
        ball(N, (0, 0, l * 0.45), (0.17, 0.12, l * 0.5), parent=node, outline=0.05)
    ball(N, (-0.46, -0.05, 0.0), (0.26, 0.18, 0.55), outline=0.055)


def i_fang():
    for s in (-1, 1):
        curve(N, [(s * 0.4, 0, 0.62), (s * 0.46, 0, 0.0), (s * 0.3, 0, -0.72)], 0.24, [1.1, 0.9, 0.05], outline=0.06)
    curve("e2574c", [(-0.75, 0, 0.7), (0, 0, 0.5), (0.75, 0, 0.7)], 0.16, [0.7, 1, 0.7], outline=0.055)


def i_slash():
    for k, r in ((0, 0.95), (1, 0.62)):
        curve(N, [(-0.7 + k * 0.1, 0, 0.75 - k * 0.45), (0.35, 0, 0.55 - k * 0.45), (0.62, 0, -0.35 - k * 0.2), (0.2, 0, -0.85)], 0.16 * r, [0.05, 1, 1, 0.05], outline=0.05)


def i_hammer(): i_mace()
def i_heart():
    for s in (-1, 1): ball(N, (0.33 * s, 0, 0.25), (0.46, 0.3, 0.46), outline=0.065)
    cone(N, (0, 0, -0.32), 0.0, 0.74, 0.95, scale=(1, 0.4, 1), outline=0.065)


def i_boot():
    cone(N, (-0.22, 0, 0.25), 0.36, 0.4, 1.0, outline=0.065, bevel=0.08)
    ball(N, (0.14, 0, -0.38), (0.72, 0.42, 0.34), outline=0.065)
    box(D, (0.1, 0, -0.7), (1.36, 0.7, 0.16), outline=0.055, bevel=0.05)
    for z in (0.45, 0.15, -0.12):
        extrude("ffffff", [(0, 0), (-0.62, 0.22), (-0.56, 0.02)], 0.08, (-0.42, -0.35, z), outline=0.04, bevel=0.02)


def i_dash():
    extrude(N, [(-0.1, 0.55), (0.9, 0), (-0.1, -0.55), (0.12, 0)], 0.2, outline=0.06, bevel=0.05)
    for z in (0.35, 0.0, -0.35):
        box(N, (-0.55 - abs(z) * 0.3, 0, z), (0.6, 0.14, 0.12), outline=0.05, bevel=0.04)


def i_bolt(): ball(N, (0.3, 0, 0.3), 0.48, outline=0.065); curve(N, [(0.2, 0.1, 0.2), (-0.3, 0.1, -0.2), (-0.85, 0.1, -0.8)], 0.36, [1, 0.6, 0.03], outline=0.05); ball("ffffff", (0.25, -0.42, 0.4), (0.18, 0.08, 0.18), outline=0, flat=True)
def i_lightning(): extrude(N, [(0.15, 1.0), (-0.6, -0.1), (-0.08, -0.1), (-0.25, -1.0), (0.6, 0.22), (0.08, 0.22), (0.45, 1.0)], 0.24, outline=0.065, bevel=0.05)
def i_drop(): ball(N, (0, 0, -0.25), (0.58, 0.45, 0.58), outline=0.065); cone(N, (0, 0, 0.48), 0.5, 0.0, 0.95, scale=(1, 0.8, 1), outline=0.065); ball("ffffff", (-0.2, -0.45, -0.1), (0.1, 0.05, 0.18), outline=0, flat=True)


def i_arrow():
    node = empty("i")
    node.rotation_euler = (0, math.radians(-45), 0)
    tube(WOOD, (0, 0, 0), 0.07, 1.6, (0, 90, 0), parent=node, outline=0.055)
    extrude(N, [(0, -0.3), (0.58, 0), (0, 0.3), (0.1, 0)], 0.16, (0.62, 0, 0), parent=node, outline=0.06, bevel=0.03)
    for s in (-1, 1):
        extrude(N, [(0, 0), (-0.38, 0.3 * s), (-0.68, 0.3 * s), (-0.4, 0)], 0.08, (-0.38, 0, 0.03 * s), parent=node, outline=0.045, bevel=0.01)


def i_snow():
    for a in (0, 60, 120):
        node = empty("i")
        node.rotation_euler = (0, math.radians(a), 0)
        box(N, (0, 0, 0), (0.16, 0.16, 1.8), parent=node, outline=0.05, bevel=0.04)
        for s in (-1, 1):
            for t in (-1, 1):
                box(N, (0.16 * t, 0, 0.62 * s), (0.12, 0.12, 0.4), (0, 45 * t * s, 0), parent=node, outline=0.04, bevel=0.03)


def i_eye():
    extrude("fffaf0", [(-0.95, 0), (-0.5, 0.45), (0, 0.6), (0.5, 0.45), (0.95, 0), (0.5, -0.45), (0, -0.6), (-0.5, -0.45)], 0.2, outline=0.07, bevel=0.08)
    ball(N, (0, -0.12, 0), (0.4, 0.12, 0.4), outline=0.04)
    ball("3b2a3a", (0, -0.25, 0), (0.2, 0.05, 0.22), outline=0, flat=True)
    ball("ffffff", (0.1, -0.32, 0.12), (0.07, 0.03, 0.07), outline=0, flat=True)


def i_target():
    for r, c, y in ((0.88, N, 0), (0.62, "5b5060", -0.06), (0.36, N, -0.12)):
        tube(c, (0, y, 0), r, 0.16, (90, 0, 0), outline=0.06 if r > 0.8 else 0, bevel=0.03)
    ball("fffaf0", (0, -0.22, 0), (0.11, 0.05, 0.11), outline=0, flat=True)


def i_star():
    extrude(N, [(math.sin(math.radians(a * 45)) * (0.98 if a % 2 == 0 else 0.34), math.cos(math.radians(a * 45)) * (0.98 if a % 2 == 0 else 0.34)) for a in range(8)], 0.18, (0, 0, 0), (0, 20, 0), outline=0.065, bevel=0.04)
    ball("5b6070", (0, -0.1, 0), (0.17, 0.08, 0.17), outline=0.03)


def i_scarab():
    ball(N, (0, 0, -0.1), (0.56, 0.3, 0.66), outline=0.06)
    box(D, (0, -0.28, -0.15), (0.05, 0.06, 1.0), outline=0, bevel=0)
    ball(D, (0, 0, 0.62), (0.32, 0.26, 0.24), outline=0.055)
    for s in (-1, 1):
        for z, d in ((0.3, 0.25), (-0.1, 0.0), (-0.5, -0.25)):
            curve(D, [(s * 0.48, 0, z), (s * 0.78, 0, z + d * 0.4), (s * 0.88, 0, z + d)], 0.07, [1, 1, 0.4], outline=0.035)


def i_cloud():
    for x, z, r in ((-0.55, -0.12, 0.36), (-0.1, 0.2, 0.48), (0.42, 0.02, 0.42), (0.0, -0.2, 0.42)):
        ball(N, (x, 0, z), r, outline=0.065)
    for x, z, r in ((-0.55, -0.12, 0.36), (-0.1, 0.2, 0.48), (0.42, 0.02, 0.42), (0.0, -0.2, 0.42)):
        ball(N, (x, -0.06, z), r * 0.98, outline=0)


def i_rune():
    extrude(N, [(-0.6, -0.8), (0.55, -0.85), (0.65, 0.4), (0.3, 0.85), (-0.5, 0.75), (-0.7, 0.2)], 0.3, outline=0.07, bevel=0.08)
    for x, z, w, h in ((-0.15, 0.1, 0.12, 0.9), (0.15, 0.3, 0.5, 0.12), (0.12, -0.05, 0.44, 0.12)):
        box("ffffff", (x, -0.2, z), (w, 0.06, h), outline=0, bevel=0.02, flat=True)


def i_moon():
    pts = [(math.cos(math.radians(a)) * 0.9, math.sin(math.radians(a)) * 0.9) for a in range(50, 311, 20)]
    pts += [(math.cos(math.radians(a)) * 0.68 + 0.34, math.sin(math.radians(a)) * 0.68) for a in range(290, 69, -20)]
    extrude(N, pts, 0.28, outline=0.07, bevel=0.05)


def i_quake():
    extrude(N, [(-0.95, -0.7), (-0.75, 0.15), (-0.45, -0.1), (-0.15, 0.85), (0.12, 0.1), (0.4, 0.5), (0.6, -0.1), (0.95, -0.7)], 0.3, outline=0.07, bevel=0.05)
    box(D, (0, -0.05, -0.76), (1.9, 0.4, 0.16), outline=0.05, bevel=0.04)


def i_saddle():
    curve(N, [(-0.8, 0, 0.45), (-0.4, 0, 0.0), (0.2, 0, -0.02), (0.7, 0, 0.55)], 0.3, [0.7, 1.1, 1.1, 0.7], outline=0.065)
    extrude(N, [(-0.3, 0), (0.35, 0), (0.28, -0.55), (-0.22, -0.55)], 0.16, (0, -0.3, 0.0), outline=0.055, bevel=0.05)
    torus(D, (0.03, -0.36, -0.72), 0.2, 0.05, (90, 0, 0), outline=0.035)


def i_cup():
    cone(N, (-0.08, 0, -0.1), 0.46, 0.7, 0.9, bevel=0.06, outline=0.065); torus(N, (-0.08, 0, 0.36), 0.66, 0.07, outline=0.04)
    torus(N, (0.7, 0, -0.02), 0.27, 0.085, (90, 0, 0), outline=0.05); tube("a86a4a", (-0.08, 0, 0.36), 0.58, 0.04, outline=0)
    for x in (-0.34, 0.16): extrude("ff9fb8", star_points(0.17, 0.09, 5), 0.05, (x, -0.62, -0.1), outline=0.02, bevel=0)
    extrude(D, [(0, 0), (0.16, -0.12), (0.04, -0.3), (0.2, -0.46)], 0.02, (0.24, -0.6, 0.3), outline=0, bevel=0)


def i_sock():
    curve(N, [(-0.22, 0, 0.78), (-0.2, 0, 0.1), (-0.14, 0, -0.42), (0.24, 0, -0.6), (0.62, 0, -0.52)], 0.33, [1, 1, 1.12, 1.02, 0.86], outline=0.065)
    for z in (0.2, 0.44): tube("ff7f8f", (-0.21, 0, z), 0.345, 0.1, outline=0)
    ball("5fb8d8", (0.62, 0, -0.52), (0.33, 0.32, 0.32), outline=0.05); ball("5fb8d8", (-0.2, 0, -0.5), (0.3, 0.34, 0.3), outline=0.04)
    tube("ff7f8f", (-0.22, 0, 0.8), 0.38, 0.24, bevel=0.06, outline=0.055)


def i_letter():
    node = empty("i"); node.rotation_euler = (0, math.radians(-10), 0)
    box(N, (0, 0, 0), (1.7, 0.12, 1.12), parent=node, outline=0.065, bevel=0.05)
    for s in (-1, 1): curve(D, [(s * 0.8, -0.09, 0.5), (0, -0.1, -0.08)], 0.028, parent=node, outline=0); curve(D, [(s * 0.8, -0.08, -0.5), (s * 0.24, -0.09, -0.02)], 0.022, parent=node, outline=0)
    ball("e8574a", (0, -0.12, -0.08), (0.22, 0.08, 0.22), parent=node, outline=0.035); extrude("ffb0a0", star_points(0.12, 0.05, 5), 0.03, (0, -0.2, -0.08), parent=node, outline=0, bevel=0)


def i_pearl():
    extrude("b48fe0", [(0, -0.72)] + [(math.sin(math.radians(a)) * 0.92, math.cos(math.radians(a)) * 0.78) for a in range(-84, 85, 21)], 0.2, (0, 0.1, -0.02), outline=0.065, bevel=0.06)
    for a in (-52, -18, 18, 52): curve("e8d9ff", [(math.sin(math.radians(a)) * 0.2, -0.05, -0.3), (math.sin(math.radians(a)) * 0.78, -0.05, math.cos(math.radians(a)) * 0.64)], 0.035, outline=0)
    ball(N, (0, -0.24, -0.16), 0.42, outline=0.055); ball("ffffff", (-0.14, -0.6, 0.0), (0.1, 0.05, 0.1), outline=0, flat=True)


ICONS = {name[2:]: f for name, f in list(globals().items()) if name.startswith("i_")}
ICONS["sword"] = lambda: swordlike(0.85, 0.15, 0.6)
ICONS["greatsword"] = lambda: swordlike(0.95, 0.25, 0.8)
ICONS["dagger"] = lambda: swordlike(0.45, 0.15, 0.5)


def render_icons(out):
    for name, builder in ICONS.items():
        reset((96, 96), 2.35, 0, samples=16, pitch=8)
        builder()
        render(os.path.join(out, name + ".png"))


if __name__ == "__main__":
    kind, folder, only = sys.argv[1], sys.argv[2], sys.argv[3:]
    if only:  # re-render a few entries without touching the rest
        table = PROPS if kind == "props" else ICONS
        for key in [k for k in table if k not in only]:
            del table[key]
    {"props": render_props, "icons": render_icons}[kind](folder)
