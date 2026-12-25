"""Renders monsters and bosses. Usage: python monsters.py OUT_DIR [monster ...]

Every sheet is 6x2 frames: idle x4, move x4, windup, attack, hit, dead.
manifest.json records how many world pixels one frame covers.
"""
import json
import math
import os
import sys
import tempfile

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from toon import ball, box, cone, curve, empty, extrude, render, reset, save_blend, torus, tube  # noqa: E402

COLUMNS, ROWS = 6, 2
POSES = ["idle"] * 4 + ["move"] * 4 + ["windup", "attack", "hit", "dead"]


class Creature:
    """A root empty (origin at the feet) plus named joints that `animate` moves."""

    def __init__(self):
        self.root = empty("root")
        self.root.rotation_mode = "ZYX"
        self.joints = {"root": self.root}
        self.rest = {}
        self.eyes = {"open": [], "shut": []}

    def joint(self, name, location=(0, 0, 0), parent="root"):
        self.joints[name] = empty(name, location, self.joints[parent])
        self.rest[name] = location
        return self.joints[name]

    def set(self, name, dx=0, dy=0, dz=0, rx=0, ry=0, rz=0, sx=1, sy=1, sz=1):
        node = self.joints[name]
        base = self.rest.get(name, (0, 0, 0))
        node.location = (base[0] + dx, base[1] + dy, base[2] + dz)
        node.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
        node.scale = (sx, sy, sz)

    def eye_pair(self, parent, x, z, gap, size, iris="3b2a3a", tilt=0):
        for sign in (-1, 1):
            y = sign * gap
            self.eyes["open"] += [
                ball(iris, (x, y, z), (size * 0.45, size * 0.72, size), (sign * tilt, 0, 0), parent=parent, outline=0, flat=True),
                ball("ffffff", (x + size * 0.45, y - size * 0.18, z + size * 0.38), (size * 0.2, size * 0.26, size * 0.3), parent=parent, outline=0, flat=True)]
            for turn in (-38, 38):
                self.eyes["shut"].append(box(iris, (x + size * 0.3, y, z), (size * 0.3, size * 0.3, size * 1.5), (turn, 0, 0), parent=parent, outline=0, flat=True, bevel=0))

    def show_eyes(self, state):
        for kind, objects in self.eyes.items():
            for obj in objects:
                obj.hide_render = kind != state


def cycle(frame):
    return math.sin(frame / 4 * math.tau), math.cos(frame / 4 * math.tau)


def squash(c, name, amount):
    c.set(name, sx=1 + amount * 0.5, sy=1 + amount * 0.5, sz=1 - amount)


# ---- Creatures ---------------------------------------------------------------------------------

def mossling(c):
    body = c.joint("body")
    ball("8ccf5a", (0, 0, 0.42), (0.56, 0.56, 0.44), parent=body)
    ball("dff2b0", (0.2, 0, 0.32), (0.4, 0.42, 0.28), parent=body, outline=0)
    for a in range(0, 360, 45):
        ball("6fb548", (math.cos(math.radians(a)) * 0.36, math.sin(math.radians(a)) * 0.36, 0.68), 0.19, parent=body)
    ball("6fb548", (0, 0, 0.78), (0.4, 0.4, 0.2), parent=body)
    curve("5a8f3a", [(0, 0, 0.9), (0.02, 0, 1.08), (0.08, 0, 1.18)], 0.03, parent=body)
    for s in (-1, 1):
        extrude("a9e26e", [(0, 0), (0.12, 0.09), (0.28, 0.06), (0.14, -0.05)], 0.04, (0.08, s * 0.02, 1.16), (0, -10, 60 * s), parent=body, bevel=0.01)
        ball("ff9d8f", (0.49, s * 0.27, 0.34), (0.03, 0.07, 0.04), parent=body, outline=0, flat=True)
        ball("5a8f3a", (0.12, s * 0.26, 0.05), (0.16, 0.12, 0.08), parent=body)
    c.eye_pair(body, 0.51, 0.45, 0.17, 0.1)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": squash(c, "body", 0.05 * s)
        elif pose == "move": squash(c, "body", 0.14 * k); c.joints["body"].location.z = max(0, s) * 0.1
        elif pose == "windup": squash(c, "body", 0.26)
        elif pose == "attack": squash(c, "body", -0.18)
        elif pose == "hit": c.set("body", ry=-16, dx=-0.08)
        else: squash(c, "body", 0.55)
    return dict(ortho=1.75, animate=animate, yaw=-54)


def pip_boar(c, main="c98a5f", mane="7d4f35", scale=1.0, boss=False):
    body = c.joint("body", (0, 0, 0.5))
    ball(main, (-0.05, 0, 0.08), (0.62, 0.42, 0.40), parent=body)
    head = c.joint("head", (0.46, 0, 0.1), "body")
    ball(main, (0.05, 0, 0.02), (0.34, 0.34, 0.32), parent=head)
    ball("eab896", (0.34, 0, -0.06), (0.15, 0.18, 0.13), parent=head)
    for s in (-1, 1):
        ball("6b3f2a", (0.475, s * 0.06, -0.04), (0.02, 0.03, 0.04), parent=head, outline=0, flat=True)
        curve("fff6e0", [(0.24, s * 0.2, -0.14), (0.38, s * 0.27, -0.10), (0.42, s * 0.26, 0.08 + (0.16 if boss else 0))], 0.05 if not boss else 0.075, [1, 0.9, 0.1], parent=head, outline=0.025)
        extrude(main, [(-0.09, 0), (0, 0.24), (0.09, 0)], 0.06, (-0.06, s * 0.22, 0.24), (s * -24, 0, 90), parent=head, bevel=0.02)
    for i, x in enumerate((0.16, 0.0, -0.18, -0.36, -0.52)):
        cone(mane, (x, 0, 0.5 - i * 0.035), 0.12, 0.0, 0.28 if not boss else 0.4, (0, -28, 0), parent=body, outline=0.028)
    curve(mane, [(-0.64, 0, 0.14), (-0.78, 0, 0.22), (-0.74, 0, 0.34)], 0.035, [1, 1, 0.4], parent=body, outline=0.022)
    if boss:
        curve("d9604a", [(0.3, -0.32, 0.2), (0.2, -0.36, 0.05), (0.12, -0.34, -0.08)], 0.02, parent=head, outline=0, flat=True)
        torus("f2c14b", (0.42, 0, -0.17), 0.08, 0.02, (0, 30, 90), parent=head, outline=0.015)
        for x, y in ((-0.3, -0.38), (-0.1, -0.41)):
            box("e8d9b8", (x, y, 0.14), (0.05, 0.03, 0.26), (0, 20, 0), parent=body, outline=0.015)
    for name, x, s in (("fr", 0.26, -1), ("fl", 0.26, 1), ("br", -0.34, -1), ("bl", -0.34, 1)):
        leg = c.joint(name, (x, s * 0.2, -0.2), "body")
        tube(main, (0, 0, -0.1), 0.1, 0.24, parent=leg, bevel=0.03)
        tube("5a3a2a", (0.01, 0, -0.25), 0.105, 0.1, parent=leg, bevel=0.02)
    c.eye_pair(head, 0.31, 0.12, 0.15, 0.075, tilt=0)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.012 * s); c.set("head", ry=3 * s)
        elif pose == "move":
            c.set("body", dz=0.03 * abs(s), ry=2 * k)
            for name, sign in (("fr", 1), ("bl", 1), ("fl", -1), ("br", -1)): c.set(name, ry=32 * s * sign)
        elif pose == "windup":
            c.set("body", dx=-0.1, ry=8); c.set("head", ry=22)
            for name in ("fr", "fl"): c.set(name, ry=-30)
        elif pose == "attack":
            c.set("body", dx=0.06, dz=0.05, ry=4); c.set("head", ry=16)
            for name, a in (("fr", -52), ("fl", -40), ("br", 50), ("bl", 40)): c.set(name, ry=a)
        elif pose == "hit": c.set("body", ry=-14, dx=-0.06); c.set("head", ry=-14)
        else: c.set("root", dz=0.42); c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-82))
    return dict(ortho=2.0, animate=animate)


def old_tusker(c):
    return {**pip_boar(c, "8f7a70", "4a3a42", boss=True), "world": 150, "size": 256, "ortho": 2.0}


def capshroom(c):
    body = c.joint("body")
    cone("f7e6cc", (0, 0, 0.34), 0.34, 0.27, 0.6, parent=body, bevel=0.12)
    cap = c.joint("cap", (0, 0, 0.62), "body")
    ball("ee6a5a", (0, 0, 0.12), (0.64, 0.64, 0.42), parent=cap)
    ball("f7d9c0", (0, 0, 0.0), (0.56, 0.56, 0.12), parent=cap, outline=0)
    for x, y, z, r in ((0.34, -0.3, 0.38, 0.12), (0.02, -0.5, 0.3, 0.13), (0.12, -0.12, 0.53, 0.13), (-0.38, -0.32, 0.32, 0.11), (0.5, 0.1, 0.3, 0.09), (-0.2, 0.1, 0.52, 0.1)):
        ball("fff3dc", (x, y, z), (r, r, r * 0.55), parent=cap, outline=0)
    for s in (-1, 1):
        foot = c.joint("foot%d" % s, (0.05, s * 0.18, 0.07))
        ball("d9b48f", (0.03, 0, 0), (0.17, 0.13, 0.09), parent=foot)
        ball("ff9d8f", (0.3, s * 0.21, 0.3), (0.03, 0.06, 0.035), parent=body, outline=0, flat=True)
    c.eye_pair(body, 0.29, 0.41, 0.13, 0.08)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("cap", dz=0.015 * s)
        elif pose == "move":
            c.set("body", rx=6 * s, dz=0.03 * abs(k)); c.set("cap", rx=-4 * s)
            for g in (-1, 1): c.set("foot%d" % g, dx=0.12 * s * g, dz=max(0, k * g) * 0.08)
        elif pose == "windup": squash(c, "body", 0.2)
        elif pose == "attack": c.set("body", ry=20, dx=0.1)
        elif pose == "hit": c.set("body", ry=-18); c.set("cap", ry=-12, dz=0.06)
        else: c.set("body", ry=-84, dx=0.3, dz=0.62); [c.set("foot%d" % g, dz=0.6, dx=0.35) for g in (-1, 1)]
    return dict(ortho=1.95, animate=animate, yaw=-56)


def honey_wasp(c):
    body = c.joint("body", (0, 0, 0.62))
    ball("ffc53d", (0.02, 0, 0.02), (0.30, 0.28, 0.27), parent=body)
    tail = c.joint("tail", (-0.2, 0, -0.02), "body")
    for i, (color, r) in enumerate((("4a3340", 0.27), ("ffc53d", 0.26), ("4a3340", 0.22), ("ffc53d", 0.165))):
        ball(color, (-0.08 - i * 0.13, 0, -0.03 - i * 0.055), (0.13, r, r), (0, -20, 0), parent=tail)
    cone("fff3dc", (-0.66, 0, -0.27), 0.06, 0, 0.24, (0, -115, 0), parent=tail, outline=0.02)
    ball("ffd873", (0.34, 0, 0.1), (0.25, 0.27, 0.25), parent=body)
    for s in (-1, 1):
        curve("4a3340", [(0.4, s * 0.1, 0.32), (0.48, s * 0.16, 0.5), (0.6, s * 0.18, 0.52)], 0.022, parent=body, outline=0.012)
        ball("4a3340", (0.61, s * 0.18, 0.52), 0.05, parent=body, outline=0.012)
        wing = c.joint("wing%d" % s, (-0.02, s * 0.12, 0.26), "body")
        ball("dff4ff", (-0.12, s * 0.12, 0.3), (0.17, 0.03, 0.34), (s * -18, -22, 0), parent=wing, outline=0.025)
    c.eye_pair(body, 0.52, 0.13, 0.13, 0.09, tilt=18)

    def animate(pose, f):
        s, k = cycle(f)
        flap = 38 if f % 2 else -14
        for g in (-1, 1): c.set("wing%d" % g, rx=-flap * g)
        if pose in ("idle", "move"): c.set("body", ry=4 * s + (6 if pose == "move" else 0)); c.set("tail", ry=8 * k)
        elif pose == "windup": c.set("body", ry=-16); c.set("tail", ry=20)
        elif pose == "attack": c.set("body", ry=-24, dx=0.05); c.set("tail", ry=-52)
        elif pose == "hit": c.set("body", ry=-28, dx=-0.08)
        else: c.set("body", rx=170, dz=-0.18)
    return dict(ortho=1.9, animate=animate)


def coal_mite(c):
    body = c.joint("body", (0, 0, 0.36))
    ball("4a4f60", (-0.06, 0, 0.04), (0.5, 0.42, 0.33), parent=body)
    for x, y, z, r in ((-0.1, -0.22, 0.28, 0.2), (0.14, 0.05, 0.32, 0.17), (-0.34, 0.02, 0.26, 0.19), (-0.12, 0.16, 0.36, 0.16)):
        box("3a3e4d", (x, y, z), (r * 1.6, r * 1.5, r * 1.3), (20, 30, 40), parent=body, bevel=0.03)
    for x, y, z in ((-0.02, -0.36, 0.14), (-0.28, -0.34, 0.1), (0.16, -0.26, 0.26)):
        ball("ff9a4d", (x, y, z), (0.07, 0.04, 0.05), parent=body, outline=0, flat=True)
    head = c.joint("head", (0.42, 0, 0.0), "body")
    ball("5d6377", (0.02, 0, 0), (0.24, 0.27, 0.22), parent=head)
    for s in (-1, 1):
        curve("d8dbe6", [(0.16, s * 0.12, -0.08), (0.32, s * 0.15, -0.06), (0.36, s * 0.04, -0.08)], 0.04, [1, 0.9, 0.15], parent=head, outline=0.022)
        for i, x in enumerate((0.2, -0.08, -0.34)):
            leg = c.joint("leg%d%d" % (s, i), (x, s * 0.3, -0.1), "body")
            curve("2f3340", [(0, 0, 0), (0.0, s * 0.18, 0.06), (0.02, s * 0.26, -0.24)], 0.05, [1, 0.9, 0.5], parent=leg, outline=0.022)
    c.eye_pair(head, 0.2, 0.07, 0.11, 0.07, iris="ffb35e")

    def animate(pose, f):
        s, k = cycle(f)
        for g in (-1, 1):
            for i in range(3): c.set("leg%d%d" % (g, i), ry=(22 * s * (1 if (i + g) % 2 else -1)) if pose == "move" else 0)
        if pose == "idle": c.set("body", dz=0.012 * s)
        elif pose == "move": c.set("body", dz=0.02 * abs(k)); c.set("head", ry=5 * s)
        elif pose == "windup": c.set("body", ry=-14)
        elif pose == "attack": c.set("body", ry=10, dx=0.1)
        elif pose == "hit": c.set("body", ry=-16, dx=-0.06)
        else: c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-160)); c.joints["root"].location.z = 0.74
    return dict(ortho=1.8, animate=animate)


def clay_golem(c):
    body = c.joint("body", (0, 0, 0.72))
    box("c4875e", (0, 0, 0.16), (0.62, 0.86, 0.72), parent=body, bevel=0.16)
    box("a86f4b", (0, 0, -0.22), (0.5, 0.62, 0.26), parent=body, bevel=0.08)
    ball("ffb35e", (0.31, 0, 0.16), (0.05, 0.14, 0.14), parent=body, outline=0.03, flat=True)
    curve("6fa84f", [(0.2, -0.42, 0.42), (0.3, -0.36, 0.2), (0.24, -0.42, 0.02)], 0.035, parent=body, outline=0.018)
    head = c.joint("head", (0.1, 0, 0.62), "body")
    box("d39a70", (0, 0, 0.04), (0.4, 0.5, 0.34), parent=head, bevel=0.1)
    ball("7fbf58", (-0.04, 0.06, 0.23), (0.2, 0.22, 0.07), parent=head)
    for s in (-1, 1):
        ball("ffe07a", (0.2, s * 0.11, 0.05), (0.03, 0.055, 0.045), parent=head, outline=0.018, flat=True)
        arm = c.joint("arm%d" % s, (0, s * 0.5, 0.36), "body")
        ball("a86f4b", (0, s * 0.04, 0), 0.19, parent=arm)
        tube("c4875e", (0.02, s * 0.08, -0.28), 0.12, 0.4, parent=arm, bevel=0.03)
        box("d39a70", (0.05, s * 0.09, -0.58), (0.34, 0.32, 0.32), parent=arm, bevel=0.09)
        leg = c.joint("leg%d" % s, (0, s * 0.22, -0.34), "body")
        box("a86f4b", (0.03, 0, -0.2), (0.32, 0.3, 0.38), parent=leg, bevel=0.07)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.012 * s); [c.set("arm%d" % g, ry=3 * s) for g in (-1, 1)]
        elif pose == "move":
            c.set("body", dz=0.03 * abs(k), rx=4 * s)
            for g in (-1, 1): c.set("arm%d" % g, ry=24 * s * g); c.set("leg%d" % g, ry=-24 * s * g)
        elif pose == "windup": c.set("body", ry=-10); [c.set("arm%d" % g, ry=-150) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=16); [c.set("arm%d" % g, ry=-60) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-10, dx=-0.05); c.set("head", ry=-14)
        else:
            c.set("body", dz=-0.44, ry=14); c.set("head", dx=0.42, dz=-0.42, ry=50)
            for g in (-1, 1): c.set("arm%d" % g, dz=-0.1, ry=-70); c.set("leg%d" % g, dz=0.36, ry=-80)
    return dict(ortho=2.35, animate=animate, yaw=-50)


def lantern_wisp(c):
    body = c.joint("body", (0, 0, 0.62))
    ball("ff8a3c", (0, 0, 0.02), (0.34, 0.34, 0.36), parent=body)
    ball("ffd36b", (0.1, -0.06, -0.03), (0.27, 0.27, 0.27), parent=body, outline=0, flat=True)
    flame = c.joint("flame", (0, 0, 0.26), "body")
    curve("ff8a3c", [(0, 0, -0.1), (-0.04, 0, 0.2), (0.06, 0, 0.42), (-0.02, 0, 0.6)], 0.2, [1.2, 1.0, 0.5, 0.05], parent=flame)
    curve("ffd36b", [(0.08, -0.12, -0.16), (0.03, -0.14, 0.1), (0.08, -0.12, 0.26)], 0.1, [1.2, 0.8, 0.05], parent=flame, outline=0, flat=True)
    for s in (-1, 1):
        curve("ff8a3c", [(-0.1, s * 0.28, -0.05), (-0.24, s * 0.42, 0.04), (-0.3, s * 0.44, 0.22)], 0.08, [1, 0.8, 0.05], parent=flame)
        hand = c.joint("hand%d" % s, (0.16, s * 0.42, -0.12), "body")
        ball("ffb35e", (0, 0, 0), 0.09, parent=hand)
    lamp = c.joint("lamp", (0.2, -0.46, -0.24), "body")
    tube("5d6377", (0, 0, 0.13), 0.1, 0.05, parent=lamp, outline=0.02)
    tube("fff2a8", (0, 0, 0.02), 0.085, 0.18, parent=lamp, outline=0.025, flat=True)
    tube("5d6377", (0, 0, -0.09), 0.11, 0.05, parent=lamp, outline=0.02)
    c.eye_pair(body, 0.32, 0.03, 0.12, 0.085)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("flame", ry=8 * s, sz=1 + 0.1 * k); c.set("lamp", ry=10 * s)
        if pose in ("idle", "move"): c.set("body", ry=(8 if pose == "move" else 0) + 3 * k)
        elif pose == "windup": c.set("body", ry=-14); [c.set("hand%d" % g, dz=0.42, dx=0.04) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=14); [c.set("hand%d" % g, dx=0.26, dz=0.1) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-24); c.set("flame", ry=-20, sz=0.7)
        else: c.set("body", dz=-0.3, sx=0.8, sy=0.8, sz=0.6); c.set("flame", sz=0.25, sx=0.5, sy=0.5)
    return dict(ortho=2.0, animate=animate, yaw=-52)


def reed_wraith(c):
    body = c.joint("body", (0, 0, 0.7))
    cone("5f7a68", (0, 0, 0.0), 0.44, 0.2, 0.9, parent=body, bevel=0.08)
    for i in range(9):
        a = math.radians(i * 40)
        x, y = math.cos(a), math.sin(a)
        curve("86a77f" if i % 2 else "6d8f73", [(x * 0.2, y * 0.2, 0.36), (x * 0.36, y * 0.36, -0.1), (x * 0.5, y * 0.5, -0.62)], 0.065, [0.9, 1, 0.1], parent=body, outline=0.025)
    head = c.joint("head", (0.04, 0, 0.56), "body")
    ball("6d8f73", (-0.05, 0, 0.05), (0.34, 0.34, 0.36), parent=head)
    ball("22303a", (0.1, 0, 0.02), (0.25, 0.26, 0.27), parent=head, outline=0, flat=True)
    for i, (y, h) in enumerate(((-0.2, 0.5), (-0.07, 0.68), (0.08, 0.6), (0.21, 0.46))):
        curve("86a77f", [(-0.05, y, 0.3), (-0.1, y * 1.3, h * 0.8), (-0.18, y * 1.7, h)], 0.035, [1, 0.8, 0.5], parent=head, outline=0.02)
        ball("a8744a", (-0.18, y * 1.7, h + 0.04), (0.055, 0.055, 0.13), (0, -18, 0), parent=head, outline=0.022)
    for s in (-1, 1):
        ball("c9ffd2", (0.33, s * 0.1, 0.05), (0.03, 0.05, 0.075), (s * 22, 0, 0), parent=head, outline=0, flat=True)
        arm = c.joint("arm%d" % s, (0.05, s * 0.3, 0.26), "body")
        curve("6d8f73", [(0, 0, 0), (0.2, s * 0.14, -0.1), (0.42, s * 0.1, -0.06)], 0.08, [1, 0.9, 0.7], parent=arm)
        for g in (-1, 0, 1):
            curve("d8e6c8", [(0.42, s * 0.1 + g * 0.05, -0.06), (0.54, s * 0.1 + g * 0.08, -0.1), (0.58, s * 0.1 + g * 0.08, -0.2)], 0.025, [1, 0.8, 0.1], parent=arm, outline=0.015)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            c.set("body", ry=(10 if pose == "move" else 0) + 3 * s, dz=0.03 * k); [c.set("arm%d" % g, ry=8 * s * g) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-12); [c.set("arm%d" % g, ry=-74) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=16); [c.set("arm%d" % g, ry=-10, dx=0.08) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-20); c.set("head", ry=-18)
        else: c.set("body", dz=-0.36, sz=0.45, sx=1.2, sy=1.2); c.set("head", dz=-0.2, ry=30)
    return dict(ortho=2.5, animate=animate)


def grandmother_oak(c):
    body = c.joint("body")
    bark, dark = "8f6547", "6b4633"
    cone(bark, (0, 0, 1.15), 0.86, 0.56, 2.2, parent=body, bevel=0.1, outline=0.05)
    for a, r in ((-150, 1.0), (-115, 1.2), (-70, 1.25), (-30, 1.1), (15, 1.0), (60, 1.0), (170, 1.05)):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        curve(bark, [(x * 0.5, y * 0.5, 0.75), (x * 0.95, y * 0.95, 0.24), (x * 1.35 * r, y * 1.35 * r, 0.04)], 0.24, [1, 0.8, 0.12], parent=body, outline=0.045)
    # Face
    face = c.joint("face", (0, 0, 1.25), "body")
    ball("a87a56", (0.42, -0.34, -0.1), (0.24, 0.26, 0.22), (0, 0, -40), parent=face, outline=0.035)
    for s in (-1, 1):
        x, y = 0.58 - (0.24 if s < 0 else 0), -0.36 + s * 0.27
        ball("33222a", (x, y, 0.2), (0.12, 0.15, 0.17), parent=face, outline=0.03, flat=True)
        c.eyes["open"].append(ball("ffd257", (x + 0.08, y - 0.07, 0.19), (0.06, 0.075, 0.09), parent=face, outline=0, flat=True))
        curve(dark, [(x + 0.04, y - 0.2, 0.36), (x + 0.12, y - 0.02, 0.47), (x + 0.06, y + 0.14, 0.40)], 0.06, [0.6, 1, 0.5], parent=face, outline=0.03)
    mouth = c.joint("mouth", (0.42, -0.40, -0.47), "face")
    ball("33222a", (0, 0, 0), (0.17, 0.32, 0.11), (0, 0, -40), parent=mouth, outline=0.03, flat=True)
    for t in (-0.16, 0.0, 0.15):
        box("fff3dc", (0.12 + t * 0.4, -0.12 + t * 0.6, 0.06), (0.07, 0.07, 0.09), (0, 0, -40), parent=mouth, outline=0.012, bevel=0.01)
    # Arms
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0.1 * -s, s * 0.45, 1.75), "body")
        reach = 1.0 if s < 0 else 0.85
        side = -1 if s < 0 else 1
        curve(bark, [(0, 0, 0), (0.35 * -side, -0.2, 0.18), (0.95 * reach * -side, -0.3, 0.05), (1.15 * reach * -side, -0.35, -0.35)], 0.15, [1.3, 1, 0.8, 0.55], parent=arm, outline=0.045)
        for g in (-1, 0, 1):
            curve(bark, [(1.13 * reach * -side, -0.35, -0.3), ((1.16 + g * 0.13) * reach * -side, -0.4, -0.55), ((1.2 + g * 0.17) * reach * -side, -0.4, -0.78)], 0.06, [1, 0.8, 0.1], parent=arm, outline=0.035)
    # Canopy
    crown = c.joint("crown", (0, 0, 2.35), "body")
    for x, y, z, r, color in ((0, 0.2, 0.35, 0.95, "c9632f"), (-0.8, 0.1, 0.1, 0.66, "d97a35"), (0.8, 0.1, 0.12, 0.66, "c9632f"), (-0.45, -0.35, 0.05, 0.6, "e8963f"),
                              (0.42, -0.42, 0.08, 0.58, "e08a3a"), (-0.35, 0, 0.75, 0.6, "e8963f"), (0.4, -0.05, 0.75, 0.58, "d97a35"), (0.0, -0.5, 0.42, 0.5, "f2ad4e")):
        ball(color, (x, y, z), (r, r, r * 0.78), parent=crown, outline=0.05)
    for x, y, z in ((-0.7, -0.62, 0.05), (0.66, -0.66, 0.0), (0.1, -0.95, 0.12), (-0.25, -0.82, 0.55)):
        ball("ffe07a", (x, y, z), 0.09, parent=crown, outline=0.025)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle":
            c.set("body", ry=1.2 * s); c.set("crown", dz=0.03 * k, ry=1.5 * s); [c.set("arm%d" % g, ry=4 * s) for g in (-1, 1)]
        elif pose == "move": c.set("crown", ry=2 * s); [c.set("arm%d" % g, ry=5 * k) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-5); c.set("arm-1", ry=-70); c.set("arm1", ry=60); c.set("mouth", sz=1.7); c.set("crown", ry=-4)
        elif pose == "attack": c.set("body", ry=7); c.set("arm-1", ry=26); c.set("arm1", ry=-20); c.set("mouth", sz=2.4, dz=-0.04); c.set("crown", ry=5)
        elif pose == "hit": c.set("body", ry=-4); c.set("mouth", sz=1.4)
        else: c.set("arm-1", ry=34); c.set("arm1", ry=-30); c.set("crown", dz=-0.14); c.set("face", dz=-0.05); c.set("mouth", sz=0.35)
    return dict(ortho=4.9, animate=animate, world=300, size=384, yaw=-14)


def bog_toad(c):
    body = c.joint("body", (0, 0, 0.42))
    ball("7fa85a", (-0.04, 0, 0.0), (0.58, 0.52, 0.42), parent=body)
    ball("dfe3a8", (0.2, 0, -0.12), (0.42, 0.42, 0.28), parent=body, outline=0)
    for x, y, z, r in ((-0.3, -0.3, 0.24, 0.1), (-0.12, -0.12, 0.38, 0.11), (-0.42, 0.05, 0.22, 0.09), (0.02, 0.2, 0.36, 0.08)):
        ball("5f8646", (x, y, z), (r, r, r * 0.6), parent=body, outline=0.015)
    curve("4a3a3a", [(0.42, -0.34, -0.02), (0.55, 0, -0.06), (0.42, 0.34, -0.02)], 0.018, parent=body, outline=0, flat=True)
    throat = c.joint("throat", (0.36, 0, -0.2), "body")
    ball("f2d98a", (0, 0, 0), (0.2, 0.3, 0.14), parent=throat, outline=0.02)
    for s in (-1, 1):
        ball("7fa85a", (0.26, s * 0.25, 0.34), 0.17, parent=body)
        ball("ff9d8f", (0.46, s * 0.33, 0.04), (0.03, 0.06, 0.04), parent=body, outline=0, flat=True)
        back = c.joint("back%d" % s, (-0.28, s * 0.42, -0.12), "body")
        ball("6f9850", (0, 0, 0), (0.3, 0.16, 0.22), parent=back)
        ball("6f9850", (0.12, s * 0.05, -0.22), (0.26, 0.13, 0.07), parent=back)
        front = c.joint("front%d" % s, (0.32, s * 0.34, -0.22), "body")
        tube("7fa85a", (0, 0, -0.04), 0.08, 0.2, parent=front, bevel=0.03)
        ball("6f9850", (0.06, 0, -0.14), (0.15, 0.12, 0.055), parent=front)
    c.eye_pair(body, 0.42, 0.37, 0.25, 0.08, iris="4a3216")

    def animate(pose, f):
        s, k = cycle(f)
        c.set("throat", sx=1 + 0.25 * max(0, s), sz=1 + 0.35 * max(0, s))
        if pose == "idle": squash(c, "body", 0.03 * s)
        elif pose == "move":
            c.set("body", dz=0.2 * max(0, s), ry=-12 * k); [c.set("back%d" % g, ry=50 * max(0, s)) for g in (-1, 1)]
        elif pose == "windup": c.set("body", dz=-0.08, sz=0.78, sx=1.1, sy=1.1); c.set("throat", sx=1.6, sz=1.9)
        elif pose == "attack": c.set("body", dz=0.18, ry=-10, sx=1.12); [c.set("back%d" % g, ry=80, dx=-0.16) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-16, dx=-0.08)
        else: c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-165)); c.joints["root"].location.z = 0.72
    return dict(ortho=1.95, animate=animate, yaw=-50)


def mire_snapper(c):
    body = c.joint("body", (0, 0, 0.44))
    ball("4f7a6a", (-0.06, 0, 0.12), (0.62, 0.54, 0.42), parent=body)
    torus("c9b278", (-0.06, 0, 0.0), 0.56, 0.09, parent=body, scale=(1.04, 0.92, 1))
    for x, y, z, r in ((-0.06, 0, 0.5, 0.2), (0.24, -0.1, 0.4, 0.15), (-0.36, -0.1, 0.38, 0.16), (0.02, -0.36, 0.33, 0.16), (-0.3, -0.36, 0.22, 0.13), (0.3, -0.34, 0.2, 0.12)):
        cone("6fa08a", (x, y, z), r, 0.02, r * 1.5, (y * -70, x * 60, 0), vertices=6, parent=body, outline=0.028, smooth=False)
    ball("7fcf5a", (-0.2, 0.1, 0.5), (0.2, 0.18, 0.08), parent=body, outline=0.02)
    head = c.joint("head", (0.56, 0, 0.0), "body")
    ball("a5b87a", (0.08, 0, 0.04), (0.27, 0.25, 0.23), parent=head)
    cone("e8d49a", (0.34, 0, 0.02), 0.13, 0.02, 0.22, (0, 105, 0), parent=head, outline=0.025)
    jaw = c.joint("jaw", (0.12, 0, -0.1), "head")
    ball("a5b87a", (0.08, 0, -0.02), (0.22, 0.2, 0.08), parent=jaw)
    for name, x, s in (("fr", 0.3, -1), ("fl", 0.3, 1), ("br", -0.4, -1), ("bl", -0.4, 1)):
        leg = c.joint(name, (x, s * 0.36, -0.16), "body")
        tube("a5b87a", (0, 0, -0.1), 0.12, 0.28, parent=leg, bevel=0.04)
    curve("a5b87a", [(-0.6, 0, -0.08), (-0.78, 0, -0.12), (-0.92, 0, 0.0)], 0.08, [1, 0.7, 0.1], parent=body)
    c.eye_pair(head, 0.26, 0.14, 0.14, 0.06, tilt=16)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("head", dz=0.02 * s)
        elif pose == "move":
            c.set("body", rx=3 * s, dz=0.015 * abs(k)); c.set("head", dx=0.04 * k)
            for name, sign in (("fr", 1), ("bl", 1), ("fl", -1), ("br", -1)): c.set(name, ry=24 * s * sign)
        elif pose == "windup": c.set("head", dx=-0.2, sx=0.9); c.set("body", dz=-0.06)
        elif pose == "attack": c.set("head", dx=0.2, dz=0.06, ry=-8); c.set("jaw", ry=34)
        elif pose == "hit": c.set("body", ry=-10, dx=-0.06); c.set("head", dx=-0.16)
        else:
            c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-172)); c.joints["root"].location.z = 0.86; c.set("head", dx=-0.1)
    return dict(ortho=2.15, animate=animate, yaw=-44)


def gloom_moth(c):
    body = c.joint("body", (0, 0, 0.72))
    ball("6a5a8f", (0, 0, 0.04), (0.24, 0.24, 0.26), parent=body)
    for i, r in enumerate((0.2, 0.17, 0.12)):
        ball("54477a" if i % 2 else "d9c9f0", (-0.12 - i * 0.12, 0, -0.14 - i * 0.12), (0.14, r, r), (0, -40, 0), parent=body, outline=0.03)
    ball("7d6ca8", (0.16, 0, 0.2), (0.22, 0.24, 0.21), parent=body)
    ball("f0e6ff", (0.06, 0, 0.03), (0.25, 0.27, 0.12), parent=body, outline=0.03)
    for s in (-1, 1):
        curve("54477a", [(0.24, s * 0.08, 0.38), (0.34, s * 0.2, 0.62), (0.46, s * 0.3, 0.66)], 0.03, [1, 1.3, 0.2], parent=body, outline=0.014)
        wing = c.joint("wing%d" % s, (-0.06, s * 0.14, 0.1), "body")
        extrude("8f7cc9", [(0, -0.05), (0.18, 0.42), (0.02, 0.72), (-0.44, 0.62), (-0.5, 0.2), (-0.2, -0.02)], 0.04, (0, s * 0.06, 0.02), (s * -26, 0, 0), parent=wing, outline=0.03, bevel=0.015)
        extrude("b7a5e8", [(0, 0), (-0.36, 0.06), (-0.52, -0.26), (-0.28, -0.42), (-0.06, -0.2)], 0.04, (0, s * 0.05, 0.0), (s * -20, 0, 0), parent=wing, outline=0.03, bevel=0.015)
        for x, z, r, col in ((-0.14, 0.42, 0.13, "ffd98a"), (-0.14, 0.42, 0.07, "3b2a3a"), (-0.3, -0.2, 0.07, "ffd98a")):
            ball(col, (x, s * 0.06 - 0.23 * z * s * 0 + s * (0.2 * z) - (0.05 if col == "3b2a3a" else 0.03), z), (r, 0.02, r), (s * -26, 0, 0), parent=wing, outline=0, flat=True)
    c.eye_pair(body, 0.34, 0.22, 0.12, 0.085, iris="ffd257")

    def animate(pose, f):
        s, k = cycle(f)
        flap = (46, 8, -30, 8)[f]
        for g in (-1, 1): c.set("wing%d" % g, rx=-flap * g)
        if pose in ("idle", "move"): c.set("body", ry=(8 if pose == "move" else 0) + 3 * s, dz=0.04 * k)
        elif pose == "windup": c.set("body", ry=-18); [c.set("wing%d" % g, rx=-60 * g) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=18, dx=0.08); [c.set("wing%d" % g, rx=30 * g) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-28, dx=-0.08)
        else: c.set("body", rx=165, dz=-0.42)
    return dict(ortho=2.2, animate=animate, yaw=-56)


def mire_shaman(c):
    body = c.joint("body", (0, 0, 0.5))
    cone("5a6f4a", (0, 0, 0.0), 0.46, 0.24, 0.9, parent=body, bevel=0.08)
    for a in range(0, 360, 40):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        ball("7f9a55", (x * 0.44, y * 0.44, -0.36), (0.14, 0.14, 0.12), parent=body, outline=0.025)
    torus("c98a4a", (0, 0, 0.26), 0.28, 0.05, parent=body, outline=0.02)
    head = c.joint("head", (0.03, 0, 0.58), "body")
    ball("a8cf6a", (0, 0, 0), (0.38, 0.38, 0.32), parent=head)
    curve("4a3a3a", [(0.3, -0.2, -0.1), (0.38, 0, -0.14), (0.3, 0.2, -0.1)], 0.015, parent=head, outline=0, flat=True)
    extrude("e8d9b8", [(-0.3, 0), (0.3, 0), (0.42, 0.4), (0.14, 0.24), (0, 0.5), (-0.14, 0.24), (-0.42, 0.4)], 0.1, (-0.02, 0, 0.22), (0, 0, 90), parent=head, outline=0.03, bevel=0.03)
    ball("c78bff", (0.07, 0, 0.36), 0.07, parent=head, outline=0.018, flat=True)
    for s in (-1, 1):
        ball("a8cf6a", (0.16, s * 0.24, 0.2), 0.14, parent=head)
        arm = c.joint("arm%d" % s, (0.06, s * 0.3, 0.16), "body")
        curve("6f8a50", [(0, 0, 0), (0.18, s * 0.12, -0.08), (0.36, s * 0.1, 0.0)], 0.1, [1, 1.1, 1.0], parent=arm)
        ball("a8cf6a", (0.38, s * 0.1, 0.0), 0.09, parent=arm)
        if s < 0:
            tube("8a5a3c", (0.42, -0.12, 0.02), 0.035, 1.3, parent=arm, outline=0.025)
            ball("f4ead2", (0.42, -0.12, 0.72), (0.16, 0.15, 0.14), parent=arm, outline=0.03)
            for g in (-0.06, 0.06):
                ball("c78bff", (0.55, -0.12 + g, 0.72), (0.03, 0.035, 0.045), parent=arm, outline=0, flat=True)
    c.eye_pair(head, 0.29, 0.22, 0.23, 0.065, iris="4a3216")

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            c.set("body", rx=(5 * s if pose == "move" else 0), dz=0.015 * k); [c.set("arm%d" % g, ry=5 * s) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-8); [c.set("arm%d" % g, ry=-52, dz=0.1) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=14); [c.set("arm%d" % g, ry=22, dx=0.08) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-18); c.set("head", ry=-14)
        else: c.set("body", ry=-84, dx=0.3, dz=-0.1)
    return dict(ortho=2.45, animate=animate, yaw=-46)


def frost_hare(c):
    body = c.joint("body", (0, 0, 0.42))
    ball("e8f3fb", (-0.08, 0, 0.0), (0.44, 0.36, 0.36), parent=body)
    ball("ffffff", (0.02, 0, -0.1), (0.32, 0.3, 0.22), parent=body, outline=0)
    ball("ffffff", (-0.5, 0, 0.06), 0.14, parent=body)
    head = c.joint("head", (0.3, 0, 0.32), "body")
    ball("f4faff", (0, 0, 0), (0.31, 0.32, 0.29), parent=head)
    ball("ff9fb0", (0.31, 0, -0.03), (0.035, 0.045, 0.03), parent=head, outline=0, flat=True)
    for s in (-1, 1):
        ear = c.joint("ear%d" % s, (-0.1, s * 0.13, 0.22), "head")
        curve("f4faff", [(0, 0, 0), (-0.06, s * 0.05, 0.3), (-0.2, s * 0.07, 0.56)], 0.1, [0.9, 1.15, 0.25], parent=ear)
        curve("a9d8f5", [(0.07, s * 0.0, 0.08), (0.02, s * 0.04, 0.3), (-0.1, s * 0.06, 0.46)], 0.045, [0.9, 1.15, 0.25], parent=ear, outline=0, flat=True)
        cone("9fe0ff", (0.02, s * 0.15, 0.24), 0.05, 0, 0.24, (s * -22, 10, 0), vertices=6, parent=head, outline=0.018, smooth=False)
        ball("ffb8c4", (0.25, s * 0.19, -0.08), (0.03, 0.05, 0.03), parent=head, outline=0, flat=True)
        back = c.joint("back%d" % s, (-0.2, s * 0.26, -0.14), "body")
        ball("dcebf7", (0, 0, 0), (0.24, 0.13, 0.22), parent=back)
        ball("f4faff", (0.12, 0, -0.2), (0.24, 0.1, 0.075), parent=back)
        front = c.joint("front%d" % s, (0.24, s * 0.16, -0.2), "body")
        tube("f4faff", (0, 0, -0.07), 0.075, 0.24, parent=front, bevel=0.03)
    c.eye_pair(head, 0.27, 0.06, 0.13, 0.075, iris="3b5a8a")

    def animate(pose, f):
        s, k = cycle(f)
        [c.set("ear%d" % g, ry=5 * s * g) for g in (-1, 1)]
        if pose == "idle": squash(c, "body", 0.025 * s)
        elif pose == "move":
            c.set("body", dz=0.22 * max(0, s), ry=-10 * k); [c.set("ear%d" % g, ry=-26 * max(0, s)) for g in (-1, 1)]
            for g in (-1, 1): c.set("back%d" % g, ry=48 * s); c.set("front%d" % g, ry=-42 * s)
        elif pose == "windup": c.set("body", dz=-0.08, dx=-0.08, ry=6); [c.set("ear%d" % g, ry=-50) for g in (-1, 1)]
        elif pose == "attack":
            c.set("body", dz=0.14, dx=0.06, ry=4); [c.set("ear%d" % g, ry=-62) for g in (-1, 1)]
            for g in (-1, 1): c.set("back%d" % g, ry=64, dx=-0.1); c.set("front%d" % g, ry=-66)
        elif pose == "hit": c.set("body", ry=-18, dx=-0.06)
        else: c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-86)); c.joints["root"].location = (-0.3, 0, 0.34)
    return dict(ortho=2.0, animate=animate)


def drift_yeti(c):
    body = c.joint("body", (0, 0, 0.72))
    ball("eef6fc", (0, 0, 0.08), (0.52, 0.56, 0.56), parent=body)
    ball("cfe2f0", (0.18, 0, -0.04), (0.4, 0.4, 0.4), parent=body, outline=0)
    for a in range(0, 360, 36):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        cone("eef6fc", (x * 0.44, y * 0.46, -0.3), 0.15, 0.0, 0.34, (180, 0, 0), parent=body, outline=0.03)
    head = c.joint("head", (0.16, 0, 0.6), "body")
    ball("eef6fc", (-0.04, 0, 0.04), (0.4, 0.42, 0.36), parent=head)
    ball("8fb4d6", (0.2, 0, -0.02), (0.22, 0.29, 0.21), parent=head, outline=0.02)
    curve("33425e", [(0.38, -0.13, -0.1), (0.42, 0, -0.07), (0.38, 0.13, -0.1)], 0.016, parent=head, outline=0, flat=True)
    for s in (-1, 1):
        cone("ffffff", (0.4, s * 0.09, -0.04), 0.03, 0.0, 0.09, parent=head, outline=0.01)
        curve("d9c79a", [(-0.04, s * 0.3, 0.26), (0.0, s * 0.5, 0.34), (0.06, s * 0.52, 0.56)], 0.08, [1, 0.8, 0.1], parent=head)
        arm = c.joint("arm%d" % s, (0.04, s * 0.5, 0.28), "body")
        curve("eef6fc", [(0, 0, 0), (0.06, s * 0.16, -0.26), (0.14, s * 0.12, -0.54)], 0.17, [1, 1.1, 1.2], parent=arm)
        ball("8fb4d6", (0.17, s * 0.12, -0.68), (0.18, 0.17, 0.16), parent=arm)
        leg = c.joint("leg%d" % s, (0, s * 0.24, -0.42), "body")
        tube("eef6fc", (0, 0, -0.1), 0.18, 0.3, parent=leg, bevel=0.06)
        ball("8fb4d6", (0.09, 0, -0.24), (0.24, 0.17, 0.08), parent=leg)
    c.eye_pair(head, 0.38, 0.08, 0.12, 0.06, iris="23304a")

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": squash(c, "body", 0.02 * s); [c.set("arm%d" % g, ry=4 * s) for g in (-1, 1)]
        elif pose == "move":
            c.set("body", rx=5 * s, dz=0.03 * abs(k))
            for g in (-1, 1): c.set("arm%d" % g, ry=28 * s * g); c.set("leg%d" % g, ry=-26 * s * g)
        elif pose == "windup": c.set("body", ry=-12); [c.set("arm%d" % g, ry=-160) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=18, dx=0.05); [c.set("arm%d" % g, ry=-58) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-14, dx=-0.06); c.set("head", ry=-14)
        else: c.set("root", dx=0.7, dz=0.4); c.joints["root"].rotation_euler.rotate_axis("Y", math.radians(-84))
    return dict(ortho=2.6, animate=animate, yaw=-48)


def glacier_owl(c):
    body = c.joint("body", (0, 0, 0.6))
    ball("a9c4e6", (0, 0, 0), (0.4, 0.42, 0.46), parent=body)
    ball("f4faff", (0.14, 0, -0.06), (0.3, 0.32, 0.34), parent=body, outline=0)
    for y, z in ((-0.14, -0.02), (0.02, -0.02), (-0.06, -0.14), (0.1, -0.14), (-0.18, -0.14)):
        ball("a9c4e6", (0.42 - abs(y) * 0.3 + z * 0.1, y, z), (0.03, 0.05, 0.035), parent=body, outline=0, flat=True)
    for s in (-1, 1):
        ball("f4faff", (0.28, s * 0.15, 0.2), (0.1, 0.17, 0.17), parent=body, outline=0.022)
        extrude("7f9fd0", [(-0.06, 0), (0.08, 0.0), (-0.06, 0.3)], 0.07, (0.08, s * 0.26, 0.34), (s * -24, -10, 0), parent=body, outline=0.028, bevel=0.015)
        wing = c.joint("wing%d" % s, (-0.04, s * 0.34, 0.14), "body")
        for i, (x, l) in enumerate(((0.12, 0.56), (-0.04, 0.66), (-0.2, 0.58))):
            curve("7f9fd0" if i % 2 else "a9c4e6", [(x * 0.5, 0, 0), (x, s * l * 0.55, 0.06), (x - 0.06, s * l, -0.04)], 0.12, [1, 1, 0.2], parent=wing, outline=0.028)
        for g in (-0.05, 0.05):
            curve("f2c14b", [(0.08, s * 0.14 + g, -0.4), (0.14, s * 0.14 + g, -0.5), (0.2, s * 0.14 + g, -0.52)], 0.03, [1, 1, 0.3], parent=body, outline=0.014)
    cone("f2c14b", (0.42, 0, 0.12), 0.06, 0.0, 0.16, (0, 140, 0), parent=body, outline=0.018)
    extrude("7f9fd0", [(-0.16, 0), (0.16, 0), (0.22, -0.34), (0, -0.4), (-0.22, -0.34)], 0.06, (-0.36, 0, -0.18), (0, 40, 90), parent=body, outline=0.028, bevel=0.015)
    c.eye_pair(body, 0.37, 0.2, 0.15, 0.09, iris="2b4a86")

    def animate(pose, f):
        s, k = cycle(f)
        flap = (40, 0, -36, 0)[f]
        for g in (-1, 1): c.set("wing%d" % g, rx=flap * g)
        if pose in ("idle", "move"): c.set("body", ry=(10 if pose == "move" else 0) + 2 * s, dz=0.04 * k)
        elif pose == "windup": c.set("body", ry=-20); [c.set("wing%d" % g, rx=62 * g) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=34, dx=0.06); [c.set("wing%d" % g, rx=20 * g, rz=-30 * g) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-26, dx=-0.08)
        else: c.set("body", rx=170, dz=-0.14)
    return dict(ortho=2.2, animate=animate, yaw=-54)


def rime_sentinel(c):
    body = c.joint("body", (0, 0, 0.86))
    cone("6f86ad", (0, 0, 0.12), 0.3, 0.38, 0.56, parent=body, bevel=0.08)
    extrude("c9dcf0", [(-0.3, 0.24), (0, 0.32), (0.3, 0.24), (0.2, -0.2), (0, -0.3), (-0.2, -0.2)], 0.12, (0.3, 0, 0.16), (0, 0, 90), parent=body, outline=0.03, bevel=0.04)
    ball("8feaff", (0.38, 0, 0.2), (0.05, 0.08, 0.1), parent=body, outline=0.018, flat=True)
    for a in range(0, 360, 60):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        cone("4f6388", (x * 0.24, y * 0.26, -0.24), 0.17, 0.12, 0.3, parent=body, outline=0.028, bevel=0.03)
    head = c.joint("head", (0.04, 0, 0.62), "body")
    ball("8aa3cc", (0, 0, 0), (0.32, 0.32, 0.33), parent=head)
    box("22304a", (0.26, 0, 0.0), (0.12, 0.42, 0.12), parent=head, outline=0.018, bevel=0.02)
    for s in (-1, 1):
        ball("8feaff", (0.33, s * 0.11, 0.0), (0.03, 0.06, 0.04), parent=head, outline=0, flat=True)
    curve("5f8fe0", [(-0.02, 0, 0.3), (-0.2, 0, 0.56), (-0.48, 0, 0.44), (-0.56, 0, 0.16)], 0.1, [0.6, 1.2, 1, 0.1], parent=head)
    for s in (-1, 1):
        ball("c9dcf0", (0, s * 0.42, 0.34), (0.22, 0.2, 0.18), parent=body)
        cone("9fe0ff", (0, s * 0.48, 0.54), 0.07, 0, 0.24, (s * -20, 0, 0), vertices=6, parent=body, outline=0.02, smooth=False)
        arm = c.joint("arm%d" % s, (0.02, s * 0.44, 0.22), "body")
        tube("6f86ad", (0.04, s * 0.02, -0.2), 0.1, 0.38, parent=arm, bevel=0.03)
        ball("c9dcf0", (0.08, s * 0.02, -0.42), 0.13, parent=arm)
        if s < 0:
            tube("4f6388", (0.12, -0.06, -0.1), 0.035, 1.7, (0, 8, 0), parent=arm, outline=0.025)
            cone("9fe0ff", (0.24, -0.06, 0.86), 0.11, 0.0, 0.44, (0, 8, 0), vertices=6, parent=arm, outline=0.028, smooth=False)
        leg = c.joint("leg%d" % s, (0, s * 0.18, -0.34), "body")
        tube("6f86ad", (0, 0, -0.16), 0.12, 0.34, parent=leg, bevel=0.03)
        ball("c9dcf0", (0.07, 0, -0.42), (0.22, 0.15, 0.11), parent=leg)
        tube("8aa3cc", (0, 0, -0.3), 0.14, 0.16, parent=leg, bevel=0.03)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.012 * s)
        elif pose == "move":
            c.set("body", dz=0.02 * abs(k), rx=2 * s)
            for g in (-1, 1): c.set("arm%d" % g, ry=14 * s * g); c.set("leg%d" % g, ry=-26 * s * g)
        elif pose == "windup": c.set("body", ry=-10); c.set("arm-1", ry=-64, dz=0.1); c.set("arm1", ry=-30)
        elif pose == "attack": c.set("body", ry=14, dx=0.05); c.set("arm-1", ry=54, dx=0.1); c.set("arm1", ry=30)
        elif pose == "hit": c.set("body", ry=-14, dx=-0.05); c.set("head", ry=-16)
        else:
            c.set("body", dz=-0.5, ry=20); c.set("head", dx=0.5, dz=-0.55, ry=70)
            for g in (-1, 1): c.set("leg%d" % g, dz=0.42, ry=-80); c.set("arm%d" % g, dz=-0.12, ry=-40)
    return dict(ortho=2.9, animate=animate, yaw=-46)


def tidemother(c):
    body = c.joint("body", (0, 0, 0.0))
    skin, belly, fin = "4f9aa8", "d8efd8", "f28f7a"
    # Coiled tail rising from the pool
    for x, y, z, rx, r in ((0.5, 0.2, 0.3, 0.95, 0.34), (-0.55, 0.3, 0.3, 0.9, 0.34)):
        curve(skin, [(x - rx, y, -0.1), (x - rx * 0.5, y, z + 0.62), (x + rx * 0.5, y, z + 0.62), (x + rx, y, -0.1)], r, [1, 1.1, 1.1, 1], parent=body, outline=0.05)
        for i in (-1, 0, 1):
            cone(fin, (x + i * 0.4, y - 0.02, z + 0.92 - abs(i) * 0.16), 0.15, 0.0, 0.34, (0, i * 28, 0), parent=body, outline=0.035)
    curve(skin, [(1.5, 0.3, -0.1), (1.75, 0.3, 0.7), (1.5, 0.3, 1.2)], 0.24, [1.1, 0.8, 0.4], parent=body, outline=0.045)
    extrude(fin, [(0, 0), (-0.5, 0.4), (-0.34, 0.62), (0, 0.42), (0.34, 0.62), (0.5, 0.4)], 0.08, (1.5, 0.1, 1.3), (0, 12, 0), parent=body, outline=0.045, bevel=0.03)
    # Neck and torso
    torso = c.joint("torso", (0, -0.35, 0.35), "body")
    curve(skin, [(0, 0, -0.4), (0.06, 0, 0.5), (-0.04, 0, 1.3), (-0.02, 0, 1.75)], 0.56, [1.15, 1.05, 0.8, 0.62], parent=torso, outline=0.05)
    for i in range(6):
        z = 0.02 + i * 0.25
        ball(belly, (-0.04, -0.33 + i * 0.035, z), (0.4 - i * 0.032, 0.26, 0.15), parent=torso, outline=0.018)
    head = c.joint("head", (-0.02, 0, 2.0), "torso")
    ball(skin, (0, 0, 0.12), (0.72, 0.62, 0.58), parent=head, outline=0.05)
    ball(belly, (-0.08, -0.36, -0.12), (0.48, 0.36, 0.3), parent=head, outline=0.03)
    mouth = c.joint("mouth", (-0.1, -0.68, -0.2), "head")
    ball("33222a", (0, 0, 0), (0.2, 0.06, 0.07), parent=mouth, outline=0.02, flat=True)
    for s in (-1, 1):
        x = -0.1 + s * 0.3
        ball("fff8e8", (x, -0.52, 0.2), (0.15, 0.1, 0.18), parent=head, outline=0.028, flat=True)
        c.eyes["open"].append(ball("22405a", (x - 0.02, -0.62, 0.19), (0.085, 0.04, 0.12), parent=head, outline=0, flat=True))
        c.eyes["open"].append(ball("ffffff", (x + 0.03, -0.66, 0.25), (0.03, 0.02, 0.04), parent=head, outline=0, flat=True))
        ball("ff9d8f", (-0.1 + s * 0.44, -0.55, -0.02), (0.09, 0.03, 0.05), parent=head, outline=0, flat=True)
        ear = c.joint("ear%d" % s, (s * 0.62, 0.0, 0.2), "head")
        extrude(fin, [(0, -0.22), (s * 0.62, -0.3), (s * 0.5, -0.02), (s * 0.78, 0.2), (s * 0.48, 0.28), (s * 0.5, 0.56), (0, 0.24)], 0.07, parent=ear, outline=0.045, bevel=0.03)
        arm = c.joint("arm%d" % s, (s * 0.46, -0.12, 1.15), "torso")
        curve(skin, [(0, 0, 0), (s * 0.4, -0.18, -0.2), (s * 0.7, -0.3, 0.06)], 0.17, [1, 1, 0.9], parent=arm, outline=0.045)
        extrude(fin, [(0, -0.12), (s * 0.4, -0.18), (s * 0.34, 0.02), (s * 0.44, 0.2), (s * 0.24, 0.24), (s * 0.12, 0.4), (-s * 0.06, 0.14)], 0.07, (s * 0.72, -0.32, 0.06), parent=arm, outline=0.04, bevel=0.025)
    for i, x in enumerate((-0.36, -0.12, 0.14, 0.38)):
        cone("ffd98a", (x, -0.05, 0.72 + (0.12 if i in (1, 2) else 0)), 0.1, 0.0, 0.42, (0, x * 50, 0), parent=head, outline=0.035)
    ball("8feaff", (0.0, -0.36, 0.62), 0.1, parent=head, outline=0.028, flat=True)
    # Water skirt
    for x, y, r in ((-1.45, -0.4, 0.3), (-0.95, -0.7, 0.38), (-0.35, -0.85, 0.42), (0.3, -0.85, 0.42), (0.9, -0.7, 0.38), (1.45, -0.4, 0.32)):
        ball("a5e4ea", (x, y, 0.08), (r * 1.15, r, r * 0.6), parent=body, outline=0.04)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            c.set("torso", ry=2.5 * s, dz=0.03 * k); c.set("head", ry=-3 * s)
            for g in (-1, 1): c.set("arm%d" % g, ry=5 * s); c.set("ear%d" % g, ry=5 * k * g)
        elif pose == "windup":
            c.set("torso", dz=0.12, ry=4); c.set("mouth", sz=1.8, sx=0.8); c.set("arm-1", ry=70); c.set("arm1", ry=-70)
        elif pose == "attack":
            c.set("torso", ry=-9, dz=-0.05); c.set("mouth", sz=2.8, sx=1.1); c.set("arm-1", ry=-22); c.set("arm1", ry=22)
            for g in (-1, 1): c.set("ear%d" % g, ry=-16 * g)
        elif pose == "hit": c.set("torso", ry=8); c.set("mouth", sz=1.5)
        else: c.set("torso", dz=-0.55, ry=10); c.set("head", ry=16); c.set("mouth", sz=0.4); c.set("arm-1", ry=-50); c.set("arm1", ry=50)
    return dict(ortho=4.4, animate=animate, world=250, size=384, yaw=-8)


def aurora_king(c):
    body = c.joint("body", (0, 0, 1.0))
    robe, trim, ice = "3f5fa8", "f2d27a", "bfeaff"
    cone(robe, (0, 0, -0.1), 0.92, 0.42, 1.7, parent=body, bevel=0.1, outline=0.045)
    for a in range(0, 360, 30):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        ball("f4faff", (x * 0.86, y * 0.86, -0.86), (0.25, 0.25, 0.15), parent=body, outline=0.035)
        if a % 60 == 0:
            cone(ice, (x * 0.7, y * 0.7, -0.98), 0.1, 0.0, 0.3, (180, 0, 0), vertices=6, parent=body, outline=0.03, smooth=False)
    for i in range(3):
        extrude(("4fd6a5", "8fe8d0", "b99cff")[i], [(-0.08, 0.62), (0.08, 0.62), (0.15, -0.62), (-0.15, -0.62)], 0.05, (0.64 - 0.02 * i, (i - 1) * 0.28, -0.12), (0, -17, 90 + (i - 1) * 24), parent=body, outline=0, bevel=0.01, )
    torus("f4faff", (0, 0, 0.7), 0.44, 0.2, parent=body, outline=0.045)
    ball(trim, (0.55, 0, 0.66), 0.13, parent=body, outline=0.03)
    head = c.joint("head", (0.04, 0, 1.12), "body")
    ball("cfe0f4", (0, 0, 0.02), (0.46, 0.46, 0.44), parent=head, outline=0.045)
    beard = c.joint("beard", (0.24, 0, -0.18), "head")
    for y, l, r in ((-0.26, 0.34, 0.12), (-0.13, 0.5, 0.14), (0.0, 0.62, 0.15), (0.13, 0.5, 0.14), (0.26, 0.34, 0.12)):
        curve("ffffff", [(0.1, y, 0.08), (0.2, y * 1.05, -l * 0.5), (0.14, y * 0.7, -l)], r, [1, 1, 0.1], parent=beard, outline=0.035)
    for s in (-1, 1):
        curve("ffffff", [(0.42, s * 0.03, -0.08), (0.48, s * 0.16, -0.1), (0.42, s * 0.3, -0.02)], 0.07, [1, 0.9, 0.1], parent=head, outline=0.026)
        curve("ffffff", [(0.42, s * 0.07, 0.17), (0.44, s * 0.2, 0.22), (0.36, s * 0.31, 0.15)], 0.045, [0.9, 1, 0.2], parent=head, outline=0.018)
        arm = c.joint("arm%d" % s, (0.0, s * 0.44, 0.52), "body")
        curve(robe, [(0, 0, 0), (0.16, s * 0.3, -0.26), (0.42, s * 0.32, -0.34)], 0.2, [0.9, 1.1, 1.35], parent=arm, outline=0.045)
        torus("f4faff", (0.44, s * 0.32, -0.35), 0.22, 0.09, (0, 72, 0), parent=arm, outline=0.035)
        ball("cfe0f4", (0.58, s * 0.32, -0.38), 0.15, parent=arm, outline=0.04)
        if s < 0:
            tube(trim, (0.62, -0.34, 0.0), 0.05, 2.5, parent=arm, outline=0.035)
            for a in range(0, 360, 72):
                cone(ice, (0.62 + math.cos(math.radians(a)) * 0.13, -0.34 + math.sin(math.radians(a)) * 0.13, 1.42), 0.09, 0.0, 0.52, (math.sin(math.radians(a)) * -24, math.cos(math.radians(a)) * 24, 0), vertices=6, parent=arm, outline=0.03, smooth=False)
            ball("8ff5cf", (0.62, -0.34, 1.32), 0.17, parent=arm, outline=0.03, flat=True)
    ball("e0a59a", (0.47, 0, 0.0), (0.08, 0.09, 0.08), parent=head, outline=0.022)
    crown = c.joint("crown", (-0.02, 0, 0.32), "head")
    tube(trim, (0, 0, 0), 0.42, 0.14, parent=crown, outline=0.035)
    for a in range(0, 360, 45):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        cone(ice if a % 90 else "8ff5cf", (x * 0.4, y * 0.4, 0.28), 0.11, 0.0, 0.5 if a % 90 == 0 else 0.36, (y * -14, x * 14, 0), vertices=6, parent=crown, outline=0.03, smooth=False)
    c.eye_pair(head, 0.41, 0.07, 0.17, 0.075, iris="2b4a86")

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            c.set("body", dz=0.05 * s + (0.08 if pose == "move" else 0), ry=(9 if pose == "move" else 0) + k); c.set("beard", ry=3 * s)
            for g in (-1, 1): c.set("arm%d" % g, ry=4 * s)
        elif pose == "windup": c.set("body", ry=-8, dz=0.12); c.set("arm-1", ry=-26, dz=0.3); c.set("arm1", ry=-80); c.set("head", ry=-6)
        elif pose == "attack": c.set("body", ry=12); c.set("arm-1", ry=24, dx=0.1); c.set("arm1", ry=-20); c.set("head", ry=6)
        elif pose == "hit": c.set("body", ry=-8, dx=-0.05); c.set("head", ry=-8)
        else: c.set("body", dz=-0.4, sz=0.7, ry=14); c.set("head", ry=30, dx=0.1); c.set("crown", dx=0.2, dz=0.1, ry=30); c.set("arm-1", ry=40); c.set("arm1", ry=20)
    return dict(ortho=4.1, animate=animate, world=205, size=384, yaw=-42)


def dune_skitter(c):
    body = c.joint("body", (0, 0, 0.3))
    for i, (x, r) in enumerate(((0.22, 0.32), (-0.06, 0.34), (-0.32, 0.28))):
        ball("d9964f" if i % 2 else "e8ac62", (x, 0, 0), (0.2, r, r * 0.72), parent=body)
    ball("ffe2a8", (0.2, 0, -0.1), (0.26, 0.24, 0.12), parent=body, outline=0)
    tail = c.joint("tail", (-0.5, 0, 0.06), "body")
    for x, z, r in ((-0.08, 0.1, 0.15), (-0.18, 0.34, 0.14), (-0.14, 0.58, 0.13), (0.04, 0.76, 0.12)):
        ball("e8ac62", (x, 0, z), (r, r, r), parent=tail, outline=0.03)
    cone("b8483f", (0.24, 0, 0.74), 0.1, 0.0, 0.3, (0, 118, 0), parent=tail, outline=0.025)
    for s in (-1, 1):
        claw = c.joint("claw%d" % s, (0.36, s * 0.26, 0.02), "body")
        curve("d9964f", [(0, 0, 0), (0.16, s * 0.18, 0.06), (0.34, s * 0.14, 0.08)], 0.07, parent=claw, outline=0.028)
        ball("e8ac62", (0.42, s * 0.12, 0.1), (0.16, 0.13, 0.12), parent=claw, outline=0.03)
        for g in (-1, 1):
            cone("e8ac62", (0.6, s * 0.12 + g * 0.07, 0.12), 0.06, 0.0, 0.24, (g * 8, 90, 0), parent=claw, outline=0.022)
        for i, x in enumerate((0.12, -0.08, -0.28)):
            leg = c.joint("leg%d%d" % (s, i), (x, s * 0.26, -0.04), "body")
            curve("a8683f", [(0, 0, 0), (0, s * 0.2, 0.1), (0, s * 0.32, -0.24)], 0.045, [1, 1, 0.5], parent=leg, outline=0.022)
    c.eye_pair(body, 0.4, 0.12, 0.13, 0.085, iris="4a2418")

    def animate(pose, f):
        s, k = cycle(f)
        c.set("tail", ry=6 * s)
        if pose == "idle": c.set("body", dz=0.012 * s); [c.set("claw%d" % g, rz=5 * s * g) for g in (-1, 1)]
        elif pose == "move":
            c.set("body", dz=0.02 * abs(k))
            for g in (-1, 1):
                for i in range(3): c.set("leg%d%d" % (g, i), ry=24 * (s if (i + (g > 0)) % 2 else -s))
        elif pose == "windup": c.set("body", dx=-0.08, ry=-8); c.set("tail", ry=-24); [c.set("claw%d" % g, rz=24 * g, dz=0.1) for g in (-1, 1)]
        elif pose == "attack": c.set("body", dx=0.1, ry=8); c.set("tail", ry=46, dz=0.1); [c.set("claw%d" % g, rz=-14 * g, dx=0.12) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-14, dx=-0.06); c.set("tail", ry=-20)
        else: c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-170)); c.joints["root"].location.z = 0.74; c.set("tail", ry=-75, dz=-0.1)
    return dict(ortho=2.2, animate=animate, yaw=-40)


def dust_djinn(c):
    body = c.joint("body", (0, 0, 0.82))
    for i, (z, r, col) in enumerate(((-0.7, 0.12, "c98f55"), (-0.54, 0.2, "e0ac6a"), (-0.36, 0.28, "c98f55"), (-0.16, 0.36, "e0ac6a"))):
        ring = c.joint("ring%d" % i, (0, 0, z), "body")
        torus(col, (0, 0, 0), r, 0.1, parent=ring, outline=0.028)
        ball(col, (0, 0, 0), (r, r, 0.09), parent=ring, outline=0)
        ball("fff0c9", (r * 0.9, -r * 0.4, 0.02), (0.07, 0.07, 0.05), parent=ring, outline=0.015)
    ball("f0c484", (0, 0, 0.14), (0.38, 0.38, 0.34), parent=body)
    ball("5f8fc9", (-0.02, 0, 0.34), (0.4, 0.4, 0.2), parent=body)
    torus("f2c14b", (0, 0, 0.26), 0.36, 0.05, parent=body, outline=0.02)
    ball("ff7f6b", (0.36, 0, 0.32), 0.09, parent=body, outline=0.022)
    curve("5f8fc9", [(-0.2, 0, 0.48), (-0.34, 0, 0.66), (-0.56, 0, 0.62)], 0.1, [1, 0.9, 0.1], parent=body)
    curve("4a2f2a", [(0.33, -0.12, 0.0), (0.38, 0, -0.03), (0.33, 0.12, 0.0)], 0.018, parent=body, outline=0, flat=True)
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0.06, s * 0.42, 0.02), "body")
        curve("f0c484", [(0, 0, 0), (0.08, s * 0.16, -0.06), (0.24, s * 0.16, 0.04)], 0.09, [0.4, 1, 1.2], parent=arm, outline=0.028)
        torus("f2c14b", (0.17, s * 0.17, 0.0), 0.09, 0.03, (0, 60, 0), parent=arm, outline=0.014)
        ball("f0c484", (0.3, s * 0.16, 0.08), 0.12, parent=arm, outline=0.028)
    c.eye_pair(body, 0.34, 0.14, 0.13, 0.08, iris="2b4a86", tilt=10)

    def animate(pose, f):
        s, k = cycle(f)
        for i in range(4): c.set("ring%d" % i, dx=0.05 * math.sin(f / 4 * math.tau + i * 1.4), rz=f * 90)
        if pose in ("idle", "move"): c.set("body", dz=0.04 * s, ry=12 if pose == "move" else 0); [c.set("arm%d" % g, ry=8 * k) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-14); [c.set("arm%d" % g, ry=-70) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=22, dx=0.08); [c.set("arm%d" % g, ry=10, dx=0.14) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-22, dx=-0.08)
        else:
            c.set("body", dz=-0.1, ry=-70)
            for i in range(4): c.set("ring%d" % i, sx=1.5, sy=1.5, sz=0.4, dx=-0.1 * i)
    return dict(ortho=2.3, animate=animate, yaw=-46)


def cinder_imp(c):
    body = c.joint("body", (0, 0, 0.44))
    ball("c9483a", (0, 0, 0), (0.27, 0.27, 0.3), parent=body)
    ball("ffb36b", (0.1, 0, -0.04), (0.2, 0.2, 0.2), parent=body, outline=0)
    head = c.joint("head", (0.04, 0, 0.46), "body")
    ball("d9543f", (0, 0, 0), (0.37, 0.37, 0.32), parent=head)
    for s in (-1, 1):
        curve("5b2f35", [(0.06, s * 0.22, 0.2), (0.12, s * 0.38, 0.36), (0.04, s * 0.38, 0.56)], 0.07, [1, 0.8, 0.05], parent=head, outline=0.026)
        extrude("d9543f", [(0, -0.08), (0.36, 0.06), (0, 0.1)], 0.06, (-0.04, s * 0.32, 0.02), (0, 0, 90 * s), parent=head, outline=0.026, bevel=0.015)
        arm = c.joint("arm%d" % s, (0.04, s * 0.24, 0.1), "body")
        curve("c9483a", [(0, 0, 0), (0.1, s * 0.14, -0.1), (0.26, s * 0.12, -0.02)], 0.065, parent=arm, outline=0.025)
        ball("ffb36b", (0.29, s * 0.12, 0.0), 0.08, parent=arm, outline=0.022)
        leg = c.joint("leg%d" % s, (0, s * 0.14, -0.24), "body")
        tube("c9483a", (0, 0, -0.06), 0.07, 0.16, parent=leg, bevel=0.02, outline=0.025)
        ball("5b2f35", (0.05, 0, -0.15), (0.13, 0.09, 0.055), parent=leg, outline=0.022)
    flame = c.joint("flame", (-0.06, 0, 0.26), "head")
    for x, y, h, r, col in ((0, 0, 0.46, 0.17, "ff8a3c"), (-0.12, 0.08, 0.34, 0.13, "ff8a3c"), (-0.1, -0.1, 0.32, 0.13, "ff8a3c"), (0.05, -0.05, 0.3, 0.1, "ffd257")):
        cone(col, (x, y, h * 0.4), r, 0.0, h, parent=flame, outline=0.022 if col != "ffd257" else 0, flat=True)
    tail = c.joint("tail", (-0.24, 0, -0.1), "body")
    curve("c9483a", [(0, 0, 0), (-0.24, 0, -0.04), (-0.36, 0, 0.18)], 0.045, [1, 0.8, 0.6], parent=tail, outline=0.022)
    ball("ffb84d", (-0.37, 0, 0.26), (0.09, 0.09, 0.13), parent=tail, outline=0.022, flat=True)
    curve("4a1f24", [(0.32, -0.13, -0.1), (0.36, 0, -0.15), (0.32, 0.13, -0.1)], 0.018, parent=head, outline=0, flat=True)
    c.eye_pair(head, 0.32, 0.05, 0.15, 0.085, iris="ffe27a", tilt=-14)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("flame", ry=8 * s, sz=1 + 0.14 * k); c.set("tail", ry=10 * s)
        if pose == "idle": squash(c, "body", 0.03 * s)
        elif pose == "move":
            c.set("body", dz=0.06 * abs(k), rx=5 * s)
            for g in (-1, 1): c.set("leg%d" % g, ry=40 * s * g); c.set("arm%d" % g, ry=-26 * s * g)
        elif pose == "windup": c.set("body", ry=-10); [c.set("arm%d" % g, ry=-110) for g in (-1, 1)]; c.set("flame", sx=1.3, sy=1.3, sz=1.5)
        elif pose == "attack": c.set("body", ry=16, dx=0.05); [c.set("arm%d" % g, ry=-10, dx=0.1) for g in (-1, 1)]; c.set("flame", ry=-20)
        elif pose == "hit": c.set("body", ry=-16, dx=-0.05); c.set("flame", sz=0.6)
        else: c.set("tail", ry=60); c.set("root", dx=0.45, dz=0.38); c.joints["root"].rotation_euler.rotate_axis("Y", math.radians(-84)); c.set("flame", sx=0.5, sy=0.5, sz=0.3)
    return dict(ortho=2.1, animate=animate, yaw=-44)


def cloud_ram(c):
    body = c.joint("body", (0, 0, 0.58))
    for x, y, z, r in ((0, 0, 0.05, 0.42), (0.26, -0.2, 0.0, 0.26), (0.26, 0.2, 0.0, 0.26), (-0.32, -0.18, 0.02, 0.27), (-0.32, 0.18, 0.02, 0.27), (0.02, -0.32, -0.02, 0.28), (0, 0, 0.32, 0.26), (-0.26, 0, 0.26, 0.24), (0.24, 0, 0.26, 0.22), (-0.54, 0, 0.1, 0.15)):
        ball("fbfdff", (x, y, z), r, parent=body)
    for x, y, z, r in ((0.05, -0.36, -0.12, 0.2), (-0.28, -0.26, -0.12, 0.2)):
        ball("d3e6f6", (x, y, z), (r, r, r * 0.6), parent=body, outline=0)
    head = c.joint("head", (0.5, 0, 0.18), "body")
    ball("6f7fa8", (0.06, 0, 0), (0.24, 0.2, 0.22), parent=head)
    ball("8c9cc2", (0.22, 0, -0.07), (0.12, 0.14, 0.1), parent=head, outline=0.02)
    ball("fbfdff", (-0.02, 0, 0.18), (0.2, 0.2, 0.13), parent=head, outline=0.03)
    for s in (-1, 1):
        curve("f2c14b", [(-0.02, s * 0.16, 0.16), (-0.16, s * 0.3, 0.2), (-0.2, s * 0.34, 0.0), (-0.02, s * 0.36, -0.08), (0.1, s * 0.36, 0.04)], 0.085, [1.1, 1, 0.8, 0.5, 0.1], parent=head, outline=0.03)
    for name, x, s in (("fr", 0.24, -1), ("fl", 0.24, 1), ("br", -0.28, -1), ("bl", -0.28, 1)):
        leg = c.joint(name, (x, s * 0.18, -0.28), "body")
        tube("6f7fa8", (0, 0, -0.1), 0.075, 0.28, parent=leg, bevel=0.02)
        tube("f2c14b", (0, 0, -0.25), 0.085, 0.09, parent=leg, bevel=0.02, outline=0.025)
    c.eye_pair(head, 0.24, 0.05, 0.12, 0.06, iris="1f2a4a")

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": squash(c, "body", 0.02 * s); c.set("head", ry=3 * k)
        elif pose == "move":
            c.set("body", dz=0.07 * abs(k), ry=-5 * s)
            for name, sign in (("fr", 1), ("bl", 1), ("fl", -1), ("br", -1)): c.set(name, ry=38 * s * sign)
        elif pose == "windup": c.set("body", dx=-0.1, ry=-8); c.set("head", ry=34, dz=0.03)
        elif pose == "attack":
            c.set("body", dx=0.1, dz=0.08, ry=8); c.set("head", ry=46, dx=0.06)
            for name, a in (("fr", -50), ("fl", -50), ("br", 50), ("bl", 50)): c.set(name, ry=a)
        elif pose == "hit": c.set("body", ry=-12, dx=-0.06); c.set("head", ry=-20)
        else: c.joints["root"].rotation_euler.rotate_axis("X", math.radians(-90)); c.joints["root"].location = (0, 0, 0.42)
    return dict(ortho=2.3, animate=animate, yaw=-38)


def kite_spirit(c):
    body = c.joint("body", (0, 0, 0.86))
    sail = [(0, 0.56), (0.44, 0.1), (0, -0.56), (-0.44, 0.1)]
    extrude("f2705c", sail, 0.05, (0, 0, 0), (0, 0, 90), parent=body, outline=0.04, bevel=0.02)
    extrude("fff3d6", [(0, 0.5), (0.36, 0.1), (0, 0.06)], 0.03, (0.035, 0, 0), (0, 0, 90), parent=body, outline=0, bevel=0)
    extrude("ffd257", [(0, 0.06), (0, -0.48), (-0.36, 0.1)], 0.03, (0.035, 0, 0), (0, 0, 90), parent=body, outline=0, bevel=0)
    box("8a5a3c", (0.06, 0, 0), (0.03, 0.03, 1.06), parent=body, outline=0.012, bevel=0)
    box("8a5a3c", (0.06, 0, 0.1), (0.03, 0.84, 0.03), parent=body, outline=0.012, bevel=0)
    tail = c.joint("tail", (0, 0, -0.56), "body")
    curve("f7e7c8", [(0, 0, 0), (-0.16, 0, -0.12), (-0.1, 0, -0.3), (-0.3, 0, -0.42)], 0.022, parent=tail, outline=0.016)
    for i, (x, z, col) in enumerate(((-0.15, -0.12, "5f8fd9"), (-0.12, -0.3, "9bd98a"), (-0.32, -0.42, "f2705c"))):
        knot = c.joint("knot%d" % i, (x, 0, z), "tail")
        for s in (-1, 1): cone(col, (0, s * 0.1, 0), 0.09, 0.02, 0.18, (s * 90, 0, 0), parent=knot, outline=0.022)
    for s in (-1, 1):
        rib = c.joint("rib%d" % s, (0, s * 0.44, 0.1), "body")
        for g in (-1, 0, 1): curve(("5f8fd9", "ffd257", "9bd98a")[g + 1], [(0, 0, 0), (-0.14, s * 0.1, g * 0.08), (-0.3, s * 0.14, g * 0.15 - 0.05)], 0.035, [1, 1, 0.3], parent=rib, outline=0.018)
    curve("4a2a2a", [(0.09, -0.12, -0.1), (0.09, 0, -0.17), (0.09, 0.12, -0.1)], 0.02, parent=body, outline=0, flat=True)
    c.eye_pair(body, 0.08, 0.14, 0.15, 0.1)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("tail", ry=16 * s)
        for g in (-1, 1): c.set("rib%d" % g, rz=16 * k)
        if pose in ("idle", "move"): c.set("body", ry=(20 if pose == "move" else 6) + 4 * s, rx=5 * k, dz=0.05 * s)
        elif pose == "windup": c.set("body", ry=-26, dx=-0.08, dz=0.08)
        elif pose == "attack": c.set("body", ry=62, dx=0.14); c.set("tail", ry=-30)
        elif pose == "hit": c.set("body", ry=-34, rx=20)
        else: c.set("body", ry=82, dz=-0.72, dx=-0.1); c.set("tail", ry=20)
    return dict(ortho=2.4, animate=animate, yaw=-32)


def storm_cogling(c):
    body = c.joint("body", (0, 0, 0.54))
    tube("d9a84a", (0, 0, 0), 0.34, 0.56, parent=body, bevel=0.07)
    torus("8f6a35", (0, 0, 0.2), 0.34, 0.045, parent=body, outline=0.02)
    torus("8f6a35", (0, 0, -0.2), 0.34, 0.045, parent=body, outline=0.02)
    tube("33405e", (0.33, 0, 0.0), 0.17, 0.06, (0, 90, 0), parent=body, outline=0.028)
    ball("8feaff", (0.36, 0, 0.0), (0.03, 0.12, 0.12), parent=body, outline=0, flat=True)
    head = c.joint("head", (0, 0, 0.42), "body")
    ball("e8c06a", (0, 0, 0.04), (0.33, 0.33, 0.25), parent=head)
    box("33405e", (0.24, 0, 0.05), (0.18, 0.44, 0.18), parent=head, outline=0.022, bevel=0.05)
    coil = c.joint("coil", (0, 0, 0.26), "head")
    for i in range(3): torus("c9764a", (0, 0, i * 0.09), 0.12 - i * 0.02, 0.035, parent=coil, outline=0.018)
    ball("bff4ff", (0, 0, 0.36), 0.12, parent=coil, outline=0.028, flat=True)
    gear = c.joint("gear", (-0.36, 0, 0.06), "body")
    tube("b8863f", (0, 0, 0), 0.24, 0.09, (0, 90, 0), parent=gear, outline=0.028)
    for a in range(0, 360, 45): box("b8863f", (0, math.cos(math.radians(a)) * 0.26, math.sin(math.radians(a)) * 0.26), (0.09, 0.1, 0.1), (a, 0, 0), parent=gear, outline=0.022, bevel=0.01)
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0, s * 0.38, 0.12), "body")
        ball("b8863f", (0, 0, 0), 0.11, parent=arm, outline=0.026)
        tube("8f9ab0", (0.08, s * 0.05, -0.16), 0.05, 0.28, (0, -24, 0), parent=arm, outline=0.022)
        for g in (-1, 1): curve("d9a84a", [(0.14, s * 0.05, -0.3), (0.22, s * 0.05 + g * 0.08, -0.36), (0.3, s * 0.05 + g * 0.04, -0.42)], 0.035, [1, 1, 0.5], parent=arm, outline=0.02)
        leg = c.joint("leg%d" % s, (0, s * 0.17, -0.3), "body")
        tube("8f9ab0", (0, 0, -0.07), 0.055, 0.18, parent=leg, outline=0.022)
        ball("b8863f", (0.05, 0, -0.18), (0.17, 0.12, 0.08), parent=leg, outline=0.026)
    c.eye_pair(head, 0.33, 0.06, 0.11, 0.055, iris="8feaff")

    def animate(pose, f):
        s, k = cycle(f)
        c.set("gear", rx=f * 22.5)
        if pose == "idle": c.set("body", dz=0.015 * s); c.set("head", rz=8 * k)
        elif pose == "move":
            c.set("body", dz=0.03 * abs(k), rx=5 * s)
            for g in (-1, 1): c.set("leg%d" % g, ry=32 * s * g); c.set("arm%d" % g, ry=-22 * s * g)
        elif pose == "windup": c.set("body", sz=0.88, ry=-6); c.set("coil", sx=1.25, sy=1.25, sz=1.35); [c.set("arm%d" % g, ry=-120) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=14); c.set("coil", ry=20, sx=1.1, sy=1.1); [c.set("arm%d" % g, ry=-60) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-14); c.set("head", dz=0.1, ry=-20)
        else: c.set("body", ry=80, dz=-0.2, dx=-0.2); c.set("head", dz=0.2, ry=24); c.set("gear", dx=-0.24, ry=30)
    return dict(ortho=2.3, animate=animate, yaw=-44)


def rune_tablet(c):
    body = c.joint("body", (0, 0, 0.84))
    extrude("8f86ad", [(-0.36, -0.54), (0.32, -0.54), (0.38, 0.3), (0.2, 0.56), (0.02, 0.48), (-0.18, 0.6), (-0.38, 0.4)], 0.24, (0, 0, 0), (0, 0, 90), parent=body, outline=0.04, bevel=0.05)
    extrude("71688f", [(-0.27, -0.44), (0.24, -0.44), (0.28, 0.26), (-0.28, 0.3)], 0.03, (0.12, 0, 0), (0, 0, 90), parent=body, outline=0, bevel=0)
    for y, z, w, h in ((-0.16, -0.18, 0.16, 0.04), (0.08, -0.18, 0.2, 0.04), (-0.02, -0.3, 0.38, 0.04), (0.14, -0.06, 0.04, 0.16), (-0.16, -0.05, 0.04, 0.14)):
        box("8ff5e0", (0.145, y, z), (0.03, w, h), parent=body, outline=0, flat=True, bevel=0)
    for y, z in ((-0.36, 0.42), (0.32, 0.42), (0.3, -0.5)): ball("68ad90", (0.02, y, z), (0.15, 0.13, 0.08), parent=body, outline=0.025)
    for i, (y, z, r) in enumerate(((-0.56, 0.2, 0.1), (0.58, 0.0, 0.11), (-0.5, -0.4, 0.08), (0.5, 0.5, 0.07))):
        chip = c.joint("chip%d" % i, (0, y, z), "body")
        box("8f86ad", (0, 0, 0), (r * 1.6, r * 1.7, r * 1.5), (20 * i, 30, 40), parent=chip, outline=0.026, bevel=0.03)
    for s in (-1, 1):
        hand = c.joint("hand%d" % s, (0.24, s * 0.56, -0.16), "body")
        ball("a59cc4", (0, 0, 0), (0.12, 0.13, 0.13), parent=hand, outline=0.028)
        for g in (-1, 0, 1): ball("a59cc4", (0.11, g * 0.07, 0.03), (0.08, 0.04, 0.045), parent=hand, outline=0.018)
    c.eye_pair(body, 0.15, 0.14, 0.13, 0.09, iris="8ff5e0", tilt=8)

    def animate(pose, f):
        s, k = cycle(f)
        for i in range(4): c.set("chip%d" % i, dz=0.05 * math.sin(f / 4 * math.tau + i * 1.6), rx=12 * s)
        if pose in ("idle", "move"): c.set("body", dz=0.05 * s, ry=8 if pose == "move" else 0, rz=4 * k); [c.set("hand%d" % g, dz=0.05 * k) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-12, dz=0.1); [c.set("hand%d" % g, dz=0.5, dy=-0.1 * g) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=16, dx=0.08); [c.set("hand%d" % g, dx=0.3, dz=0.1) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-20, dx=-0.08); [c.set("hand%d" % g, dy=0.14 * g) for g in (-1, 1)]
        else: c.set("body", dz=-0.64, ry=-80, dx=0.1); [c.set("hand%d" % g, dx=0.1, dz=0.3) for g in (-1, 1)]
    return dict(ortho=2.4, animate=animate, yaw=-34)


def hollow_armor(c):
    body = c.joint("body", (0, 0, 0.9))
    cone("7a6fa0", (0, 0, 0.12), 0.27, 0.38, 0.56, parent=body, bevel=0.08)
    ball("9a8fc4", (0.18, 0, 0.18), (0.22, 0.32, 0.26), parent=body, outline=0.03)
    extrude("f2c14b", [(0, 0.16), (0.1, 0), (0, -0.2), (-0.1, 0)], 0.05, (0.4, 0, 0.18), (0, 0, 90), parent=body, outline=0.02, bevel=0.01)
    tube("2a1f3f", (0, 0, 0.42), 0.24, 0.08, parent=body, outline=0.025)
    glow = c.joint("glow", (0, 0, 0.5), "body")
    for x, h, r in ((0, 0.46, 0.17), (-0.1, 0.34, 0.12), (0.09, 0.3, 0.1)): cone("b98cff", (x, 0, h * 0.42), r, 0.0, h, parent=glow, outline=0, flat=True)
    helm = c.joint("helm", (0.06, 0, 0.78), "body")
    ball("8a7fb4", (0, 0, 0.02), (0.31, 0.3, 0.32), parent=helm)
    box("2a1f3f", (0.25, 0, 0.0), (0.12, 0.42, 0.1), parent=helm, outline=0.018, bevel=0.02)
    box("2a1f3f", (0.28, 0, -0.14), (0.08, 0.06, 0.22), parent=helm, outline=0.015, bevel=0.01)
    for s in (-1, 1):
        ball("d9b8ff", (0.32, s * 0.1, 0.0), (0.03, 0.06, 0.045), parent=helm, outline=0, flat=True)
        curve("d9d2c0", [(-0.02, s * 0.26, 0.14), (-0.06, s * 0.46, 0.22), (0.02, s * 0.5, 0.44)], 0.07, [1, 0.8, 0.05], parent=helm, outline=0.026)
        ball("9a8fc4", (0, s * 0.42, 0.32), (0.2, 0.19, 0.17), parent=body)
        arm = c.joint("arm%d" % s, (0.02, s * 0.44, 0.22), "body")
        tube("7a6fa0", (0.04, s * 0.02, -0.18), 0.09, 0.34, parent=arm, bevel=0.03)
        ball("9a8fc4", (0.08, s * 0.02, -0.38), 0.12, parent=arm)
        if s < 0:
            box("cfd3e6", (0.2, -0.03, 0.34), (0.05, 0.2, 1.24), (0, 10, 0), parent=arm, outline=0.03, bevel=0.03)
            box("b98cff", (0.21, -0.03, 0.34), (0.06, 0.05, 1.0), (0, 10, 0), parent=arm, outline=0, bevel=0, flat=True)
            box("f2c14b", (0.08, -0.03, -0.27), (0.1, 0.46, 0.08), (0, 10, 0), parent=arm, outline=0.025, bevel=0.02)
        leg = c.joint("leg%d" % s, (0, s * 0.17, -0.2), "body")
        tube("7a6fa0", (0, 0, -0.24), 0.11, 0.46, parent=leg, bevel=0.03)
        ball("9a8fc4", (0.04, 0, -0.26), (0.12, 0.12, 0.1), parent=leg, outline=0.025)
        ball("9a8fc4", (0.07, 0, -0.58), (0.21, 0.14, 0.11), parent=leg)
    extrude("8a3f5a", [(-0.3, 0.3), (0.3, 0.3), (0.36, -0.52), (0.14, -0.4), (0, -0.62), (-0.18, -0.42), (-0.34, -0.56)], 0.05, (-0.3, 0, 0.06), (0, 8, 90), parent=body, outline=0.03, bevel=0.01)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("glow", sz=1 + 0.16 * s, ry=6 * k); c.set("helm", dz=0.03 * s)
        if pose == "idle": c.set("body", dz=0.012 * s)
        elif pose == "move":
            c.set("body", dz=0.03 * abs(k), ry=5)
            for g in (-1, 1): c.set("arm%d" % g, ry=16 * s * g); c.set("leg%d" % g, ry=-30 * s * g)
        elif pose == "windup": c.set("body", ry=-12); c.set("arm-1", ry=-70, dz=0.1); c.set("arm1", ry=-40); c.set("helm", dz=0.08)
        elif pose == "attack": c.set("body", ry=16, dx=0.06); c.set("arm-1", ry=66, dx=0.12); c.set("arm1", ry=20)
        elif pose == "hit": c.set("body", ry=-14, dx=-0.05); c.set("helm", dz=0.16, ry=-24)
        else:
            c.set("body", dz=-0.56, ry=16); c.set("helm", dx=0.5, dz=-0.76, ry=60); c.set("glow", sx=0.4, sy=0.4, sz=0.3)
            for g in (-1, 1): c.set("leg%d" % g, dz=0.42, ry=-76); c.set("arm%d" % g, ry=44, dz=-0.1)
    return dict(ortho=2.9, animate=animate, yaw=-46)


def star_gargoyle(c):
    body = c.joint("body", (0, 0, 0.7))
    ball("847a9f", (0, 0, 0), (0.33, 0.32, 0.36), parent=body)
    ball("a59cc0", (0.12, 0, -0.03), (0.24, 0.24, 0.27), parent=body, outline=0)
    head = c.joint("head", (0.16, 0, 0.38), "body")
    ball("847a9f", (0, 0, 0), (0.3, 0.3, 0.26), parent=head)
    ball("a59cc0", (0.2, 0, -0.08), (0.15, 0.19, 0.12), parent=head, outline=0.025)
    extrude("ffe08a", [(math.sin(math.radians(a * 36)) * (0.11 if a % 2 == 0 else 0.05), math.cos(math.radians(a * 36)) * (0.11 if a % 2 == 0 else 0.05)) for a in range(10)], 0.05, (0.29, 0, 0.17), (0, -20, 90), parent=head, outline=0.018, bevel=0, flat=True)
    for s in (-1, 1):
        curve("5a5175", [(-0.02, s * 0.18, 0.16), (-0.12, s * 0.3, 0.32), (-0.3, s * 0.3, 0.36)], 0.075, [1, 0.8, 0.05], parent=head, outline=0.026)
        cone("f4ead2", (0.3, s * 0.08, -0.14), 0.03, 0, 0.1, (180, 0, 0), parent=head, outline=0.012)
        wing = c.joint("wing%d" % s, (-0.16, s * 0.2, 0.16), "body")
        extrude("6a6088", [(0, -0.06), (0.1, 0.34), (-0.1, 0.72), (-0.22, 0.5), (-0.4, 0.62), (-0.42, 0.34), (-0.6, 0.32), (-0.44, 0.02)], 0.05, (0, s * 0.06, 0), (s * -30, 0, 0), parent=wing, outline=0.034, bevel=0.015)
        curve("5a5175", [(0, s * 0.05, 0), (0.08, s * 0.22, 0.32), (-0.1, s * 0.4, 0.66)], 0.05, [1, 0.9, 0.4], parent=wing, outline=0.02)
        arm = c.joint("arm%d" % s, (0.14, s * 0.28, 0.04), "body")
        curve("847a9f", [(0, 0, 0), (0.12, s * 0.1, -0.12), (0.26, s * 0.06, -0.1)], 0.075, parent=arm, outline=0.026)
        for g in (-1, 0, 1): cone("d9d2c0", (0.35, s * 0.06 + g * 0.05, -0.11), 0.025, 0, 0.11, (0, 100, 0), parent=arm, outline=0.012)
        leg = c.joint("leg%d" % s, (-0.08, s * 0.18, -0.28), "body")
        ball("847a9f", (0, 0, 0), (0.15, 0.11, 0.15), parent=leg)
        ball("5a5175", (0.08, 0, -0.14), (0.14, 0.09, 0.06), parent=leg, outline=0.024)
    curve("847a9f", [(-0.28, 0, -0.18), (-0.52, 0, -0.26), (-0.64, 0, -0.08)], 0.06, [1, 0.8, 0.5], parent=body, outline=0.026)
    cone("5a5175", (-0.66, 0, 0.02), 0.09, 0, 0.2, (0, -20, 0), parent=body, outline=0.022)
    c.eye_pair(head, 0.25, 0.04, 0.14, 0.07, iris="ffe08a", tilt=-12)

    def animate(pose, f):
        s, k = cycle(f)
        flap = (40, 4, -34, 4)[f]
        for g in (-1, 1): c.set("wing%d" % g, rx=-flap * g)
        if pose in ("idle", "move"): c.set("body", dz=0.05 * k, ry=(12 if pose == "move" else 0) + 2 * s)
        elif pose == "windup": c.set("body", ry=-20, dz=0.06); [c.set("wing%d" % g, rx=-56 * g) for g in (-1, 1)]; [c.set("arm%d" % g, ry=-80) for g in (-1, 1)]
        elif pose == "attack": c.set("body", ry=30, dx=0.1); [c.set("wing%d" % g, rx=26 * g) for g in (-1, 1)]; [c.set("arm%d" % g, ry=-10, dx=0.1) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-26, dx=-0.08)
        else: c.set("body", rx=78, dz=-0.1, dx=0.1); [c.set("wing%d" % g, rx=30 * g) for g in (-1, 1)]
    return dict(ortho=2.5, animate=animate, yaw=-48)


def sunback(c):
    body = c.joint("body", (0, 0, 0.95))
    shell, dark, gold = "2f7f8f", "235f70", "f2c14b"
    ball("5b3f4a", (0, 0, -0.18), (1.12, 0.84, 0.44), parent=body, outline=0.05)
    ball(shell, (-0.2, 0, 0.06), (1.12, 0.9, 0.74), parent=body, outline=0.05)
    curve(gold, [(0.86, -0.28, 0.3), (0.2, -0.36, 0.78), (-0.7, -0.34, 0.66), (-1.2, -0.2, 0.2)], 0.05, parent=body, outline=0.025)
    for x, z in ((0.45, 0.32), (-0.1, 0.3), (-0.65, 0.26)): ball(dark, (x, -0.72 + abs(x + 0.1) * 0.16, z), (0.17, 0.09, 0.2), parent=body, outline=0.02)
    head = c.joint("head", (1.0, 0, 0.0), "body")
    ball(shell, (0, 0, 0), (0.44, 0.5, 0.4), parent=head, outline=0.05)
    extrude(gold, [(-0.44, 0), (-0.52, 0.4), (-0.28, 0.24), (-0.14, 0.52), (0, 0.28), (0.14, 0.52), (0.28, 0.24), (0.52, 0.4), (0.44, 0)], 0.12, (0.2, 0, 0.2), (0, 20, 90), parent=head, outline=0.04, bevel=0.03)
    jaw = c.joint("jaw", (0.36, 0, -0.14), "head")
    for s in (-1, 1):
        curve("5b3f4a", [(0, s * 0.18, 0), (0.24, s * 0.24, -0.04), (0.38, s * 0.06, -0.02)], 0.08, [1, 0.9, 0.2], parent=jaw, outline=0.03)
        wing = c.joint("wing%d" % s, (0.3, s * 0.1, 0.66), "body")
        for i, (x, y) in enumerate(((0.6, 0.0), (0.1, -0.68), (-0.6, -0.86))):
            leg = c.joint("leg%d%d" % (s, i), (x, s * 0.62, -0.3), "body")
            curve("5b3f4a", [(0, 0, 0), (0.1, s * 0.34, 0.12), (0.16, s * 0.5, -0.6)], 0.11, [1.1, 1, 0.4], parent=leg, outline=0.04)
    sun = c.joint("sun", (-0.24, 0, 1.36), "body")
    ball("ffb84d", (0, 0, 0), 0.6, parent=sun, outline=0.05)
    ball("ffe58a", (0.0, -0.12, 0.05), (0.5, 0.52, 0.48), parent=sun, outline=0, flat=True)
    rays = c.joint("rays", (0, 0.1, 0), "sun")
    for a in range(0, 360, 30):
        t = math.radians(a)
        cone("ffcf5a", (math.cos(t) * 0.8, 0, math.sin(t) * 0.8), 0.13, 0.0, 0.32 if a % 60 else 0.46, (0, 90 - a, 0), parent=rays, outline=0.035)
    for s in (-1, 1): c.eyes["open"].append(ball("4a2418", (s * 0.18, -0.58, 0.06), (0.06, 0.03, 0.1), parent=sun, outline=0, flat=True)); 
    for s in (-1, 1): c.eyes["shut"].append(box("4a2418", (s * 0.18, -0.58, 0.04), (0.14, 0.03, 0.035), parent=sun, outline=0, flat=True, bevel=0))
    curve("4a2418", [(-0.12, -0.6, -0.12), (0, -0.62, -0.19), (0.12, -0.6, -0.12)], 0.02, parent=sun, outline=0, flat=True)
    for s in (-1, 1): ball("ff9a7a", (s * 0.32, -0.5, -0.1), (0.08, 0.03, 0.05), parent=sun, outline=0, flat=True)
    c.eye_pair(head, 0.38, 0.06, 0.24, 0.1, iris="ffd98a", tilt=-10)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("rays", ry=f * 7.5 if pose in ("idle", "move") else 0)
        if pose == "idle": c.set("body", dz=0.03 * s); c.set("sun", dz=0.05 * k); c.set("jaw", ry=5 * s)
        elif pose == "move":
            c.set("body", dz=0.04 * abs(k), ry=2 * s); c.set("sun", dz=0.05 * k)
            for g in (-1, 1):
                for i in range(3): c.set("leg%d%d" % (g, i), ry=18 * (s if (i + (g > 0)) % 2 else -s))
        elif pose == "windup": c.set("body", ry=-9, dz=0.06); c.set("sun", dz=0.2, sx=1.14, sy=1.14, sz=1.14); c.set("jaw", ry=-10)
        elif pose == "attack": c.set("body", ry=9, dx=0.08); c.set("sun", dx=0.16, ry=14, sx=1.06, sy=1.06, sz=1.06); c.set("jaw", ry=22)
        elif pose == "hit": c.set("body", ry=-6, dx=-0.08); c.set("sun", ry=-14)
        else: c.set("body", dz=-0.24, ry=4); c.set("sun", dx=0.1, dz=-0.2, sx=0.86, sy=0.86, sz=0.86); c.set("head", ry=20, dz=-0.1)
    return dict(ortho=4.0, animate=animate, world=230, size=384, yaw=-26)


def nimbus(c):
    body = c.joint("body", (0, 0, 1.25))
    skin, belly = "5f7fb8", "e8f3fb"
    ball(skin, (0.1, 0, 0.0), (1.3, 0.86, 0.82), parent=body, outline=0.05)
    ball(belly, (0.24, -0.12, -0.22), (1.12, 0.8, 0.6), parent=body, outline=0)
    for i in range(5): curve("b9d2e8", [(1.1 - i * 0.12, -0.42 - i * 0.11, -0.24 - i * 0.09), (0.4, -0.76 - i * 0.02, -0.22 - i * 0.1), (-0.5, -0.66, -0.2 - i * 0.07)], 0.018, parent=body, outline=0, flat=True)
    tail = c.joint("tail", (-1.0, 0, 0.1), "body")
    curve(skin, [(0, 0, 0), (-0.5, 0, 0.12), (-0.86, 0, 0.44)], 0.5, [1.1, 0.6, 0.26], parent=tail, outline=0.05)
    for s in (-1, 1): extrude(skin, [(0, -0.1), (s * 0.5, 0.0), (s * 0.7, 0.34), (s * 0.3, 0.26), (0, 0.16)], 0.1, (-0.92, 0, 0.5), (24, 0, 60), parent=tail, outline=0.045, bevel=0.03)
    for s in (-1, 1):
        fin = c.joint("fin%d" % s, (0.3, s * 0.74, -0.24), "body")
        extrude(skin, [(0.14, 0.06), (0.24, -0.2), (-0.1, -0.74), (-0.36, -0.66), (-0.24, 0.0)], 0.1, (0, s * 0.02, 0), (s * 28, 0, 0), parent=fin, outline=0.045, bevel=0.04)
    storm = c.joint("storm", (-0.1, 0, 0.78), "body")
    for x, y, z, r, col in ((0, 0, 0.1, 0.5, "8fa3c4"), (-0.48, 0, 0.02, 0.38, "7a8fb4"), (0.48, 0, 0.02, 0.38, "9fb3d2"), (0.18, -0.2, 0.3, 0.36, "b4c5de"), (-0.24, -0.18, 0.26, 0.34, "9fb3d2"), (0.8, 0, -0.1, 0.22, "b4c5de"), (-0.8, 0, -0.06, 0.24, "8fa3c4")):
        ball(col, (x, y, z), (r, r, r * 0.84), parent=storm, outline=0.045)
    for x, t in ((-0.44, 10), (0.34, -8)):
        extrude("ffe27a", [(0.05, 0.32), (-0.16, -0.02), (-0.02, -0.02), (-0.08, -0.32), (0.17, 0.08), (0.03, 0.08), (0.14, 0.32)], 0.06, (x, -0.56, 0.1), (0, t, 0), parent=storm, outline=0.028, bevel=0.01, flat=True)
    mouth = c.joint("mouth", (1.12, -0.36, -0.16), "body")
    ball("2f3f66", (0, 0, 0), (0.14, 0.2, 0.05), (0, 0, -30), parent=mouth, outline=0.02, flat=True)
    for s in (-1, 1): ball("ff9fb0", (1.02, s * 0.62 - 0.02, -0.06), (0.06, 0.09, 0.06), parent=body, outline=0, flat=True)
    c.eye_pair(body, 1.08, 0.12, 0.52, 0.13, iris="1f2a4a")
    puffs = c.joint("puffs", (0, 0, -1.05), "body")
    for x, y, r in ((-0.9, -0.2, 0.3), (-0.4, -0.4, 0.36), (0.2, -0.45, 0.38), (0.75, -0.3, 0.32), (1.1, 0, 0.22)): ball("fbfdff", (x, y, 0), (r * 1.2, r, r * 0.6), parent=puffs, outline=0.04)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("puffs", dx=0.05 * s, dz=-0.03 * s)
        if pose in ("idle", "move"):
            c.set("body", dz=0.07 * s, ry=2 * k); c.set("tail", ry=9 * k); c.set("storm", dz=0.04 * k); [c.set("fin%d" % g, rx=14 * s * g) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-13, dz=0.14); c.set("storm", sx=1.12, sy=1.12, sz=1.2); c.set("mouth", sz=1.6); c.set("tail", ry=-20)
        elif pose == "attack": c.set("body", ry=9, dx=0.1); c.set("mouth", sz=5, sx=1.2); c.set("tail", ry=22); [c.set("fin%d" % g, rx=40 * g) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-7, dx=-0.1); c.set("mouth", sz=2.4)
        else: c.set("body", dz=-0.34, rx=-16, ry=8); c.set("storm", sx=0.7, sy=0.7, sz=0.6, dz=-0.1); c.set("puffs", dz=0.42)
    return dict(ortho=4.9, animate=animate, world=290, size=384, yaw=-30)


def stargazer(c):
    body = c.joint("body", (0, 0, 1.0))
    robe, lining, gold = "3a2f6b", "6f5fb8", "f2c14b"
    cone(robe, (0, 0, -0.12), 0.86, 0.34, 1.66, parent=body, bevel=0.1, outline=0.045)
    extrude(lining, [(-0.1, 0.66), (0.1, 0.66), (0.26, -0.72), (-0.26, -0.72)], 0.06, (0.6, 0, -0.1), (0, -18, 90), parent=body, outline=0.02, bevel=0.01)
    rnd = ((0.62, -0.38, -0.5), (0.5, -0.32, -0.1), (0.7, 0.2, -0.62), (0.3, -0.66, -0.6), (0.36, -0.42, 0.2), (0.1, -0.6, -0.2), (-0.2, -0.66, -0.55), (-0.1, -0.52, 0.12))
    for x, y, z in rnd: ball("ffe9a0", (x * 1.05, y * 1.05, z), 0.04, parent=body, outline=0, flat=True)
    torus(gold, (0, 0, -0.9), 0.84, 0.06, parent=body, outline=0.03)
    torus(lining, (0, 0, 0.64), 0.36, 0.17, parent=body, outline=0.04)
    head = c.joint("head", (0.02, 0, 1.06), "body")
    ball("22193f", (0, 0, 0), (0.42, 0.42, 0.42), parent=head, outline=0.045)
    for a in range(0, 360, 60): ball("fff2c0", (0.36, math.cos(math.radians(a)) * 0.2, math.sin(math.radians(a)) * 0.2 - 0.08), 0.018, parent=head, outline=0, flat=True)
    curve(robe, [(0.16, 0, 0.32), (-0.1, 0, 0.62), (-0.4, 0, 0.82), (-0.66, 0, 0.68)], 0.32, [1.3, 0.9, 0.5, 0.08], parent=head, outline=0.045)
    torus(gold, (0.02, 0, 0.24), 0.42, 0.06, (0, 12, 0), parent=head, outline=0.03)
    extrude("ffe08a", [(math.sin(math.radians(a * 36)) * (0.15 if a % 2 == 0 else 0.065), math.cos(math.radians(a * 36)) * (0.15 if a % 2 == 0 else 0.065)) for a in range(10)], 0.06, (0.46, 0, 0.36), (0, 0, 90), parent=head, outline=0.024, bevel=0, flat=True)
    orrery = c.joint("orrery", (0, 0, 0.3), "body")
    for i, (r, tilt, col) in enumerate(((0.98, 14, gold), (1.22, -20, "9f8fe0"))):
        ring = c.joint("orbit%d" % i, (0, 0, 0), "orrery")
        torus(col, (0, 0, 0), r, 0.03, (0, tilt, 0), parent=ring, outline=0.02)
        for a, q, planet in ((20 + i * 70, 0.13, "ff9a6b"), (200 + i * 40, 0.1, "8ff5e0")) if i == 0 else ((90, 0.17, "ffe08a"), (300, 0.12, "ff9fc8")):
            t = math.radians(a); x = math.cos(t) * r
            ball(planet, (x * math.cos(math.radians(tilt)), math.sin(t) * r, -x * math.sin(math.radians(tilt))), q, parent=ring, outline=0.03)
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0.0, s * 0.38, 0.46), "body")
        curve(robe, [(0, 0, 0), (0.16, s * 0.3, -0.2), (0.4, s * (0.3 if s > 0 else 0.5), -0.16)], 0.18, [0.9, 1.1, 1.4], parent=arm, outline=0.045)
        torus(gold, (0.44 if s < 0 else 0.5, s * (0.3 if s > 0 else 0.54), -0.16), 0.22, 0.045, (0, 84, 0), parent=arm, outline=0.026)
        ball("22193f", (0.5 if s < 0 else 0.62, s * (0.3 if s > 0 else 0.62), -0.14), 0.13, parent=arm, outline=0.035)
        if s < 0:
            tube("8a6a3f", (0.5, -0.62, 0.0), 0.05, 2.3, parent=arm, outline=0.035)
            torus(gold, (0.5, -0.62, 1.36), 0.26, 0.05, (90, 0, 20), parent=arm, outline=0.03)
            ball("8ff5e0", (0.5, -0.62, 1.36), 0.14, parent=arm, outline=0.03, flat=True)
        else:
            box("a8683f", (0.72, 0.3, 0.02), (0.1, 0.46, 0.36), (0, 20, 0), parent=arm, outline=0.035, bevel=0.03)
            box("fff3d6", (0.78, 0.3, 0.04), (0.06, 0.38, 0.28), (0, 20, 0), parent=arm, outline=0.02, bevel=0.01)
    c.eye_pair(head, 0.38, 0.02, 0.16, 0.085, iris="ffe08a", tilt=6)

    def animate(pose, f):
        s, k = cycle(f)
        c.set("orbit0", rz=f * 22); c.set("orbit1", rz=-f * 18)
        if pose in ("idle", "move"):
            c.set("body", dz=0.06 * s + (0.06 if pose == "move" else 0), ry=(8 if pose == "move" else 0) + k); [c.set("arm%d" % g, ry=4 * s) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-7, dz=0.14); c.set("arm-1", ry=-24, dz=0.28); c.set("arm1", ry=-60); c.set("orrery", sx=1.12, sy=1.12, dz=0.16)
        elif pose == "attack": c.set("body", ry=11); c.set("arm-1", ry=24, dx=0.1); c.set("arm1", ry=-16); c.set("orrery", ry=14, sx=1.05, sy=1.05)
        elif pose == "hit": c.set("body", ry=-8, dx=-0.05); c.set("head", ry=-10); c.set("orrery", ry=-14)
        else: c.set("body", dz=-0.4, sz=0.7, ry=12); c.set("head", ry=24, dx=0.1); c.set("orrery", dz=-0.1, sx=0.9, sy=0.9); c.set("arm-1", ry=40); c.set("arm1", ry=30)
    return dict(ortho=4.3, animate=animate, world=215, size=384, yaw=-40)


def sand_strider(c):
    """The hero's mount: only idle and move are used, with the hero drawn behind its near wing."""
    body = c.joint("body", (0, 0, 0.86))
    ball("e8b45f", (-0.06, 0, 0), (0.52, 0.34, 0.34), parent=body)
    ball("fff0cf", (0.08, 0, -0.1), (0.38, 0.28, 0.22), parent=body, outline=0)
    for a, z in ((-18, 0.16), (0, 0.06), (16, -0.04)): curve("d9764a", [(-0.46, a * 0.008, 0.06), (-0.7, a * 0.012, z + 0.1), (-0.92, a * 0.014, z)], 0.09, [1, 1, 0.1], parent=body, outline=0.028)
    neck = c.joint("neck", (0.36, 0, 0.12), "body")
    curve("e8b45f", [(0, 0, 0), (0.16, 0, 0.26), (0.18, 0, 0.56)], 0.13, [1.3, 0.9, 0.9], parent=neck)
    ball("e8b45f", (0.24, 0, 0.66), (0.21, 0.18, 0.18), parent=neck)
    cone("f28f4a", (0.46, 0, 0.62), 0.09, 0.01, 0.26, (0, 98, 0), parent=neck, outline=0.026)
    for i, x in enumerate((0.1, 0.2, 0.3)): curve("d9764a", [(x, 0, 0.8), (x - 0.08, 0, 0.98), (x - 0.2, 0, 1.0 + 0.03 * i)], 0.045, [1, 1, 0.1], parent=neck, outline=0.02)
    box("5f8fc9", (-0.06, 0, 0.3), (0.5, 0.52, 0.1), parent=body, outline=0.028, bevel=0.04)
    box("a8683f", (-0.06, 0, 0.36), (0.36, 0.34, 0.12), parent=body, outline=0.028, bevel=0.05)
    curve("a8683f", [(0.52, -0.17, 0.72), (0.34, -0.24, 0.54), (0.12, -0.16, 0.5)], 0.02, parent=body, outline=0.014)
    for s in (-1, 1):
        wing = c.joint("wing%d" % s, (0.04, s * 0.32, 0.08), "body")
        for l, z in ((0.62, 0.02), (0.54, -0.12), (0.4, -0.22)): curve("d99a4a", [(0.08, 0, z), (-0.2, s * 0.05, z - 0.02), (-l, s * 0.02, z + 0.02)], 0.1, [0.9, 1, 0.1], parent=wing, outline=0.026)
        leg = c.joint("leg%d" % s, (-0.02, s * 0.16, -0.24), "body")
        ball("e8b45f", (0, 0, -0.04), (0.17, 0.13, 0.18), parent=leg)
        shin = c.joint("shin%d" % s, (0, 0, -0.16), "leg%d" % s)
        tube("f28f4a", (0, 0, -0.18), 0.045, 0.4, parent=shin, outline=0.024)
        for g in (-1, 0, 1): curve("f28f4a", [(-0.02, 0, -0.4), (0.12, g * 0.07, -0.41), (0.22, g * 0.1, -0.42)], 0.04, [1, 1, 0.5], parent=shin, outline=0.02)
    c.eye_pair(neck, 0.38, 0.7, 0.11, 0.055)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "move":
            c.set("body", dz=0.05 * abs(k)); c.set("neck", ry=5 * s, dx=0.02 * k)
            for g in (-1, 1): c.set("leg%d" % g, ry=42 * s * g); c.set("shin%d" % g, ry=22 * max(0, -s * g)); c.set("wing%d" % g, ry=5 * s)
        elif pose == "attack":
            c.set("body", ry=-8); [c.set("leg%d" % g, ry=-30 + 60 * (g > 0)) for g in (-1, 1)]; [c.set("wing%d" % g, rx=-46 * g) for g in (-1, 1)]
        else: c.set("neck", ry=2 * s, dz=0.012 * k); squash(c, "wing-1", 0.02 * s)
    return dict(ortho=2.9, animate=animate, yaw=-22)


def grey_wolf(c):
    """The hunter's wolf. `windup` is the crouch before a leap, `attack` the leap and bite, `hit` the howl, `dead` a rest."""
    fur, dark, pale = "8f9fb4", "56657f", "eef2f4"
    body = c.joint("body", (0, 0, 0.66))
    ball(fur, (-0.18, 0, 0.0), (0.44, 0.24, 0.25), parent=body)
    ball(fur, (0.2, 0, 0.05), (0.34, 0.28, 0.32), parent=body)
    ball(pale, (0.26, 0, -0.08), (0.27, 0.23, 0.22), parent=body, outline=0)
    for i, (x, z) in enumerate(((0.28, 0.32), (0.12, 0.29), (-0.04, 0.24), (-0.2, 0.2))):
        cone(dark, (x, 0, z), 0.13, 0.0, 0.26, (0, -58, 0), parent=body, outline=0.024)
    # A leaf-green scarf shows whose wolf this is.
    torus("5fae4a", (0.3, 0, 0.2), 0.27, 0.075, (0, 52, 0), parent=body, outline=0.024)
    extrude("5fae4a", [(-0.12, 0), (0.12, 0), (0.0, -0.32)], 0.05, (0.4, -0.27, 0.06), (0, 0, 30), parent=body, outline=0.022, bevel=0.01)
    tail = c.joint("tail", (-0.56, 0, 0.08), "body")
    curve(fur, [(0.02, 0, 0), (-0.14, 0, 0.12), (-0.3, 0, 0.14), (-0.4, 0, 0.36)], 0.13, [0.5, 1.1, 1.2, 0.2], parent=tail, outline=0.03)
    ball(pale, (-0.38, 0, 0.3), (0.09, 0.08, 0.1), parent=tail, outline=0)
    head = c.joint("head", (0.46, 0, 0.32), "body")
    ball(fur, (0.02, 0, 0.06), (0.27, 0.26, 0.24), parent=head)
    ball(pale, (0.15, 0, -0.02), (0.18, 0.21, 0.15), parent=head, outline=0)
    ball(fur, (0.29, 0, 0.0), (0.2, 0.115, 0.095), parent=head, outline=0.026)
    ball("2a2433", (0.48, 0, 0.045), (0.05, 0.055, 0.045), parent=head, outline=0, flat=True)
    jaw = c.joint("jaw", (0.14, 0, -0.07), "head")
    ball(pale, (0.13, 0, -0.02), (0.18, 0.09, 0.055), parent=jaw, outline=0.022)
    for s in (-1, 1):
        extrude(fur, [(-0.1, 0), (0.0, 0.32), (0.1, 0)], 0.07, (-0.05, s * 0.14, 0.22), (s * -14, 0, 58), parent=head, bevel=0.02)
        extrude("e8a9a0", [(-0.05, 0), (0.0, 0.2), (0.05, 0)], 0.02, (0.0, s * 0.14 - 0.035, 0.24), (s * -14, 0, 58), parent=head, outline=0, bevel=0.005)
        cone("ffffff", (0.42, s * 0.05, -0.07), 0.02, 0.0, 0.07, (180, 0, 0), parent=head, outline=0)
    for name, x, s in (("fr", 0.26, -1), ("fl", 0.26, 1), ("br", -0.42, -1), ("bl", -0.42, 1)):
        leg = c.joint(name, (x, s * 0.15, -0.12), "body")
        ball(fur, (0, 0, -0.06), (0.13, 0.1, 0.18), parent=leg)
        tube(fur, (0.0, 0, -0.27), 0.062, 0.34, parent=leg, bevel=0.02)
        ball(pale, (0.04, 0, -0.45), (0.105, 0.075, 0.06), parent=leg)
    c.eye_pair(head, 0.235, 0.12, 0.13, 0.07, iris="2f2410")

    def legs(front, back):
        for name, a in (("fr", front), ("fl", front - 14), ("br", back), ("bl", back + 14)): c.set(name, ry=a)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.01 * s); c.set("tail", rz=16 * s); c.set("head", ry=2 * s)
        elif pose == "move":  # a bounding run
            c.set("body", dz=0.06 + 0.07 * k, ry=-7 * s); legs(46 * s, -46 * s); c.set("tail", ry=12 * k); c.set("head", ry=6 * s)
        elif pose == "windup": c.set("body", dz=-0.16, dx=-0.08, ry=6); legs(-34, 26); c.set("tail", ry=-18); c.set("jaw", ry=8)
        elif pose == "attack": c.set("body", dz=0.18, dx=0.05, ry=-6); legs(-72, 66); c.set("jaw", ry=34); c.set("head", ry=-10); c.set("tail", ry=20)
        elif pose == "hit": c.set("head", ry=-58, dx=-0.06, dz=0.06); c.set("jaw", ry=26); c.set("tail", ry=-20)
        else: c.set("body", dz=-0.3); legs(-84, -80); c.set("head", ry=14, dz=-0.14); c.set("tail", rz=60)
    return dict(ortho=2.1, animate=animate, yaw=-30, world=74)


def star_points(outer, inner, points=5):
    return [(math.sin(math.pi * a / points) * (outer if a % 2 == 0 else inner), math.cos(math.pi * a / points) * (outer if a % 2 == 0 else inner)) for a in range(points * 2)]


def tide_seahorse(c):
    """The mount for under water. The rider sits behind the near fin."""
    skin, belly, fin, gold = "5fc4c8", "fff0c4", "ff9f8a", "ffd35f"
    body = c.joint("body", (0, 0, 0.98))
    curve(skin, [(0.14, 0, 0.72), (0.06, 0, 0.36), (-0.1, 0, 0.0), (-0.02, 0, -0.36), (0.1, 0, -0.58)], 0.3, [0.72, 1.1, 1.25, 0.86, 0.55], parent=body, outline=0.038)
    curve(belly, [(0.34, 0, 0.5), (0.24, 0, 0.1), (0.2, 0, -0.3)], 0.17, [0.8, 1.1, 0.7], parent=body, outline=0)
    for z in (0.34, 0.12, -0.1, -0.3): curve("e8c98a", [(0.37 - abs(z) * 0.1, -0.13, z), (0.4 - abs(z) * 0.1, 0, z - 0.02), (0.37 - abs(z) * 0.1, 0.13, z)], 0.018, parent=body, outline=0)
    tail = c.joint("tail", (0.1, 0, -0.54), "body")
    curve(skin, [(0, 0, 0.04), (0.1, 0, -0.16), (0.3, 0, -0.24), (0.42, 0, -0.1), (0.3, 0, 0.02), (0.22, 0, -0.08)], 0.15, [1.1, 0.95, 0.8, 0.65, 0.5, 0.25], parent=tail, outline=0.03)
    for i, (x, z, a) in enumerate(((-0.42, 0.24, -84), (-0.42, 0.02, -96), (-0.3, -0.22, -110))): extrude(fin, [(-0.13, 0), (0.13, 0), (0.02, 0.3)], 0.06, (x + 0.02, 0, z), (0, a, 0), parent=body, outline=0.026, bevel=0.012)
    head = c.joint("head", (0.2, 0, 0.82), "body")
    ball(skin, (0.06, 0, 0.06), (0.27, 0.22, 0.25), parent=head, outline=0.036)
    curve(skin, [(0.2, 0, 0.0), (0.46, 0, -0.06), (0.62, 0, -0.06)], 0.1, [1.2, 0.85, 1.05], parent=head, outline=0.03)
    for i, (x, z, a) in enumerate(((0.12, 0.28, 10), (-0.04, 0.27, -20), (-0.17, 0.16, -52))): extrude(fin, [(-0.09, 0), (0.09, 0), (0, 0.27)], 0.06, (x, 0, z), (0, a, 0), parent=head, outline=0.024, bevel=0.012)
    curve("a8683f", [(0.4, -0.12, -0.04), (0.16, -0.24, -0.14), (-0.2, -0.24, -0.4)], 0.02, parent=head, outline=0.014)
    ball(gold, (0.4, -0.12, -0.04), 0.045, parent=head, outline=0.014)
    box("b48fe0", (-0.16, 0, 0.36), (0.42, 0.5, 0.1), (0, -14, 0), parent=body, outline=0.028, bevel=0.04)
    for s in (-1, 1):
        wing = c.joint("wing%d" % s, (-0.04, s * 0.3, 0.1), "body")
        extrude(fin, [(0.06, 0.1), (0.1, -0.14), (-0.2, -0.36), (-0.44, -0.26), (-0.4, -0.02), (-0.2, 0.12)], 0.05, (0, 0, 0), (0, 0, 0), parent=wing, outline=0.028, bevel=0.015)
        for z in (-0.22, -0.1): curve(gold, [(0.02, s * 0.03 - 0.03, z * 0.3), (-0.34, s * 0.03 - 0.03, z)], 0.018, parent=wing, outline=0)
    c.eye_pair(head, 0.24, 0.12, 0.13, 0.07, iris="22344a")

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("move", "attack"): c.set("body", dz=0.06 * s, ry=12 + 4 * k); c.set("tail", ry=18 * s); c.set("head", ry=-8); [c.set("wing%d" % g, rx=30 * k * g, ry=16 * s) for g in (-1, 1)]
        else: c.set("body", dz=0.03 * s); c.set("tail", ry=8 * k); c.set("head", ry=3 * s); [c.set("wing%d" % g, rx=12 * k * g) for g in (-1, 1)]
    return dict(ortho=2.9, animate=animate, yaw=-22)


def glow_fawn(c):
    """A small deer with leaves for ears and lights along its back."""
    fur, dark, pale, light = "5f8f8a", "3a5f6b", "d9f5e4", "9ff5c8"
    body = c.joint("body", (0, 0, 0.88))
    ball(fur, (-0.16, 0, 0.0), (0.42, 0.25, 0.27), parent=body)
    ball(fur, (0.18, 0, 0.03), (0.32, 0.25, 0.29), parent=body)
    ball(pale, (0.16, 0, -0.12), (0.34, 0.2, 0.18), parent=body, outline=0)
    for x, y, z in ((-0.42, -0.14, 0.12), (-0.24, -0.2, 0.16), (-0.05, -0.2, 0.17), (-0.32, -0.24, 0.0), (-0.12, -0.25, 0.04), (0.12, -0.18, 0.18)): ball(light, (x, y, z), 0.042, parent=body, outline=0, flat=True)
    tail = c.joint("tail", (-0.54, 0, 0.12), "body")
    ball(pale, (-0.08, 0, 0.06), (0.14, 0.1, 0.13), parent=tail, outline=0.026)
    neck = c.joint("neck", (0.38, 0, 0.14), "body")
    curve(fur, [(-0.04, 0, -0.08), (0.1, 0, 0.2), (0.14, 0, 0.42)], 0.16, [1.2, 0.9, 0.85], parent=neck)
    ball(pale, (0.12, 0, 0.12), (0.1, 0.1, 0.2), (0, 12, 0), parent=neck, outline=0)
    head = c.joint("head", (0.16, 0, 0.5), "neck")
    ball(fur, (0.02, 0, 0.04), (0.25, 0.22, 0.21), parent=head)
    ball(pale, (0.22, 0, -0.05), (0.15, 0.13, 0.11), parent=head, outline=0.024)
    ball("2a2433", (0.35, 0, -0.01), (0.045, 0.06, 0.04), parent=head, outline=0, flat=True)
    for s in (-1, 1):
        extrude("7fd99a", [(0, 0), (0.13, 0.16), (0.06, 0.4), (-0.1, 0.18)], 0.05, (-0.08, s * 0.17, 0.12), (s * -52, 0, 40), parent=head, bevel=0.015, outline=0.026)
        curve("c9a878", [(0, s * 0.08, 0.2), (-0.08, s * 0.16, 0.4), (0.0, s * 0.22, 0.58)], 0.034, [1, 0.8, 0.4], parent=head, outline=0.02)
        curve("c9a878", [(-0.07, s * 0.15, 0.38), (-0.2, s * 0.19, 0.5)], 0.028, [1, 0.4], parent=head, outline=0.018)
        ball(light, (0.0, s * 0.22, 0.6), 0.075, parent=head, outline=0.02, flat=True)
        ball(light, (-0.21, s * 0.19, 0.52), 0.055, parent=head, outline=0.018, flat=True)
    for name, x, s in (("fr", 0.26, -1), ("fl", 0.26, 1), ("br", -0.36, -1), ("bl", -0.36, 1)):
        leg = c.joint(name, (x, s * 0.14, -0.16), "body")
        ball(fur, (0, 0, -0.04), (0.11, 0.09, 0.17), parent=leg)
        tube(fur, (0.0, 0, -0.34), 0.05, 0.48, parent=leg, bevel=0.015)
        cone(dark, (0.02, 0, -0.62), 0.085, 0.05, 0.14, parent=leg, outline=0.024)
    c.eye_pair(head, 0.17, 0.08, 0.14, 0.085, iris="22323a")

    def legs(front, back):
        for name, a in (("fr", front), ("fl", front - 16), ("br", back), ("bl", back + 16)): c.set(name, ry=a)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.01 * s); c.set("neck", ry=3 * s); c.set("tail", rz=18 * s)
        elif pose == "move": c.set("body", dz=0.08 + 0.09 * k, ry=-6 * s); legs(44 * s, -44 * s); c.set("neck", ry=6 * s)
        elif pose == "windup": c.set("body", dz=-0.04, dx=-0.1, ry=8); c.set("neck", ry=52); c.set("head", ry=20); legs(-14, 20)
        elif pose == "attack": c.set("body", dx=-0.06, dz=0.1, ry=4); c.set("neck", ry=64); c.set("head", ry=22); legs(-66, 60)
        elif pose == "hit": c.set("body", ry=-14, dx=-0.06); c.set("neck", ry=-22); legs(-26, 8)
        else: c.set("body", rx=80, dz=-0.62); c.set("neck", ry=24)
    return dict(ortho=3.0, animate=animate, yaw=-34)


def bramble_knight(c):
    """A knight's armour that a rose bush moved into."""
    steel, vine, thorn, rose = "6f8f7a", "4f7a45", "2f5238", "ff6f9f"
    body = c.joint("body", (0, 0, 1.0))
    cone(steel, (0, 0, 0.08), 0.34, 0.44, 0.6, parent=body, bevel=0.08)
    extrude("8fb59a", [(-0.2, 0.24), (0.2, 0.24), (0.14, -0.12), (0, -0.24), (-0.14, -0.12)], 0.06, (0.4, 0, 0.12), (0, 0, 90), parent=body, outline=0.024, bevel=0.015)
    for i, (a, z) in enumerate(((20, 0.26), (200, 0.06), (30, -0.14))):
        torus(vine, (0, 0, z), 0.42 - i * 0.02, 0.055, (14 * (1 if i % 2 else -1), 10, a), parent=body, outline=0.024)
    for x, y, z, r in ((0.42, -0.2, 0.3, 0.12), (0.36, 0.26, -0.04, 0.09), (0.2, -0.4, -0.1, 0.1)):
        ball(rose, (x, y, z), r, parent=body, outline=0.024); ball("ffd0de", (x + 0.05, y - 0.03, z + 0.03), r * 0.45, parent=body, outline=0)
    cone(thorn, (0, 0, -0.32), 0.42, 0.28, 0.34, vertices=7, parent=body, bevel=0.02)
    head = c.joint("head", (0.04, 0, 0.6), "body")
    ball(steel, (0, 0, 0), (0.29, 0.28, 0.32), parent=head)
    box("1f2e28", (0.2, 0, 0.0), (0.18, 0.44, 0.13), parent=head, outline=0, bevel=0.03)
    extrude("8fb59a", [(-0.05, -0.3), (0.05, -0.3), (0.04, 0.22), (-0.04, 0.22)], 0.05, (0.3, 0, 0.0), (0, 0, 90), parent=head, outline=0.016, bevel=0.01)
    for s in (-1, 1): curve(thorn, [(0, s * 0.2, 0.16), (-0.06, s * 0.36, 0.36), (0.08, s * 0.36, 0.56)], 0.06, [1, 0.8, 0.06], parent=head, outline=0.026)
    ball(rose, (-0.02, -0.04, 0.36), 0.15, parent=head, outline=0.028); ball("ffd0de", (0.05, -0.1, 0.4), 0.07, parent=head, outline=0)
    for g in (-50, 50): extrude("6fae5a", [(0, 0), (0.1, 0.1), (0.04, 0.28), (-0.08, 0.12)], 0.03, (-0.04, 0, 0.32), (0, g, 0), parent=head, outline=0.02, bevel=0.01)
    for s in (-1, 1):
        ball("ffe07a", (0.3, s * 0.1, 0.0), (0.03, 0.055, 0.035), parent=head, outline=0, flat=True)
        ball("8fb59a", (0, s * 0.46, 0.3), (0.2, 0.18, 0.18), parent=body)
        cone(thorn, (0, s * 0.56, 0.44), 0.07, 0, 0.22, (s * -34, 0, 0), parent=body, outline=0.022)
        arm = c.joint("arm%d" % s, (0.02, s * 0.5, 0.24), "body")
        curve(vine, [(0, 0, 0), (0.12, s * 0.1, -0.24), (0.32, s * 0.02, -0.34)], 0.1, [1, 0.9, 1], parent=arm)
        ball(steel, (0.35, s * 0.02, -0.34), 0.13, parent=arm)
        leg = c.joint("leg%d" % s, (0, s * 0.18, -0.42), "body")
        tube(vine, (0, 0, -0.14), 0.1, 0.34, parent=leg)
        ball(steel, (0.05, 0, -0.4), (0.2, 0.14, 0.12), parent=leg)
    lance = c.joint("lance", (0.36, -0.02, -0.34), "arm-1")
    cone(thorn, (0.42, 0, 0), 0.13, 0.0, 1.5, (0, 90, 0), parent=lance, outline=0.034)
    curve("7fbf5a", [(-0.2, -0.1, 0.08), (0.1, 0.1, 0.08), (0.36, -0.08, -0.08), (0.66, 0.06, 0.06)], 0.035, parent=lance, outline=0.018)
    torus(steel, (-0.26, 0, 0), 0.17, 0.05, (0, 90, 0), parent=lance, outline=0.024)
    shield = c.joint("shield", (0.42, 0.06, -0.3), "arm1")
    extrude("7fbf5a", [(0, 0.44), (0.32, 0.16), (0.22, -0.26), (0, -0.46), (-0.22, -0.26), (-0.32, 0.16)], 0.08, (0.06, 0.04, 0), (0, 0, 78), parent=shield, outline=0.034, bevel=0.025)
    curve("d9f5a8", [(0.12, 0.04, -0.4), (0.13, 0.02, 0), (0.12, 0.04, 0.38)], 0.022, parent=shield, outline=0, flat=True)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.02 * s); c.set("arm-1", ry=3 * s); c.set("arm1", ry=-3 * s)
        elif pose == "move":
            c.set("body", dz=0.04 * abs(k), ry=5)
            for g in (-1, 1): c.set("leg%d" % g, ry=30 * s * g); c.set("arm%d" % g, ry=-12 * s * g)
        elif pose == "windup": c.set("body", ry=-10, dx=-0.08); c.set("arm-1", ry=10, dx=-0.34, dz=0.1); c.set("arm1", ry=-16)
        elif pose == "attack": c.set("body", ry=12, dx=0.1); c.set("arm-1", ry=-12, dx=0.34, dz=0.06); c.set("leg1", ry=-28); c.set("leg-1", ry=24)
        elif pose == "hit": c.set("body", ry=-16, dx=-0.08); c.set("head", ry=-14); c.set("arm1", ry=-40)
        else: c.set("body", rx=74, dz=-0.5); c.set("head", ry=20, dx=0.1); c.set("arm-1", ry=50)
    return dict(ortho=3.1, animate=animate, yaw=-42)


def chimebloom(c):
    """A flower that rings. Its shots are notes."""
    stem, bell, inner = "4f9a72", "7f9fff", "fff0a8"
    root = c.joint("foot", (0, 0, 0.1))
    ball("6a4f3f", (0, 0, 0.04), (0.4, 0.38, 0.2), parent=root)
    for a in range(0, 360, 60):
        t = math.radians(a + 14); curve("6a4f3f", [(0, 0, 0.06), (math.cos(t) * 0.42, math.sin(t) * 0.42, 0.04), (math.cos(t) * 0.6, math.sin(t) * 0.6, -0.08)], 0.08, [1.2, 0.9, 0.2], parent=root, outline=0.026)
    for s in (-1, 1):
        leaf = c.joint("leaf%d" % s, (0, s * 0.16, 0.22), "foot")
        extrude("6fc48a", [(0, 0), (0.16, 0.2), (0.12, 0.54), (0, 0.72), (-0.12, 0.5), (-0.14, 0.18)], 0.05, (0, 0, 0), (s * -58, 0, 90), parent=leaf, bevel=0.015, outline=0.028)
    body = c.joint("body", (0, 0, 0.16))
    curve(stem, [(0, 0, 0), (-0.14, 0, 0.42), (-0.08, 0, 0.86), (0.2, 0, 1.12), (0.42, 0, 1.06)], 0.085, [1.2, 1, 0.9, 0.8, 0.7], parent=body)
    head = c.joint("head", (0.42, 0, 1.06), "body")
    cone(bell, (0.02, 0, -0.32), 0.44, 0.16, 0.6, parent=head, bevel=0.06, outline=0.036)
    ball(bell, (0.02, 0, -0.04), (0.2, 0.2, 0.14), parent=head, outline=0.03)
    for a in range(0, 360, 60):
        t = math.radians(a); cone("a8c0ff", (0.02 + math.cos(t) * 0.42, math.sin(t) * 0.42, -0.64), 0.13, 0.03, 0.2, (0, 180 - 0, 0), parent=head, outline=0.024)
    torus(inner, (0.02, 0, -0.42), 0.36, 0.03, parent=head, outline=0)
    clapper = c.joint("clapper", (0.02, 0, -0.5), "head")
    ball(inner, (0, 0, -0.26), 0.14, parent=clapper, outline=0.028, flat=True)
    for x, z, y, r in ((-0.22, 0.6, -0.16, 0.17), (-0.16, 0.92, 0.16, 0.13)):
        bud = c.joint("bud%d" % (1 if y > 0 else 0), (x, y, z), "body")
        curve(stem, [(0.1, -y, 0), (0, 0, 0.06), (-0.12, y, 0.0)], 0.04, parent=bud, outline=0.02)
        cone(bell, (-0.14, y, -0.12), r, 0.05, r * 1.7, parent=bud, bevel=0.02, outline=0.026)
        ball(inner, (-0.14, y, -0.12 - r), r * 0.36, parent=bud, outline=0.016, flat=True)
    c.eye_pair(head, 0.3, -0.24, 0.13, 0.085, iris="26305a")
    ball("ff9fc0", (0.33, -0.25, -0.36), (0.03, 0.055, 0.035), parent=head, outline=0, flat=True)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            a = 5 if pose == "idle" else 11
            c.set("body", ry=a * 0.5 * s); c.set("head", ry=a * k); c.set("clapper", ry=-a * 2.6 * k); [c.set("bud%d" % g, ry=a * s) for g in (0, 1)]; [c.set("leaf%d" % g, rx=5 * s * g) for g in (-1, 1)]
            if pose == "move": c.set("foot", dz=0.05 * abs(s))
        elif pose == "windup": c.set("body", ry=-18); c.set("head", ry=-34); c.set("clapper", ry=30)
        elif pose == "attack": c.set("body", ry=16); c.set("head", ry=-48, dx=0.08); c.set("clapper", ry=-24, dz=-0.1); [c.set("leaf%d" % g, rx=-24 * g) for g in (-1, 1)]
        elif pose == "hit": c.set("body", ry=-22); c.set("head", ry=22); c.set("clapper", ry=-34)
        else: c.set("body", ry=46, dz=0.04, dx=-0.16); c.set("head", ry=26); [c.set("leaf%d" % g, rx=-26 * g) for g in (-1, 1)]
    return dict(ortho=2.8, animate=animate, yaw=-40)


def owlbear(c):
    """All the worst parts of an owl and of a bear, and very soft."""
    fur, feather, pale, beak = "5a6f9f", "3f4f80", "dfe6f5", "ffb84d"
    body = c.joint("body", (0, 0, 0.98))
    ball(fur, (-0.04, 0, 0), (0.66, 0.62, 0.72), parent=body, outline=0.042)
    ball(pale, (0.2, 0, -0.08), (0.5, 0.48, 0.54), parent=body, outline=0)
    for r, z in ((0, 0.16), (1, -0.06), (2, -0.28)):
        for i in range(-1, 1 + (r + 1) % 2):
            extrude("a9b8d9", [(-0.09, 0.05), (0.09, 0.05), (0, -0.11)], 0.03, (0.69 - abs(i) * 0.05 - r * 0.02, (i + (0.5 if r % 2 else 0)) * 0.24, z), (0, 0, 90 + i * 16), parent=body, outline=0, bevel=0.01)
    head = c.joint("head", (0.14, 0, 0.72), "body")
    ball(fur, (0, 0, 0.1), (0.5, 0.52, 0.42), parent=head, outline=0.04)
    for s in (-1, 1):
        ball(pale, (0.3, s * 0.2, 0.12), (0.22, 0.24, 0.24), parent=head, outline=0.026)
        curve(feather, [(0.2, s * 0.2, 0.36), (0.06, s * 0.4, 0.5), (-0.1, s * 0.52, 0.74)], 0.12, [1, 0.9, 0.08], parent=head, outline=0.034)
        ball("ffd76b", (0.47, s * 0.2, 0.13), (0.06, 0.15, 0.15), parent=head, outline=0.018, flat=True)
    cone(beak, (0.55, 0, -0.03), 0.12, 0.0, 0.3, (0, 158, 0), parent=head, outline=0.028)
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0.04, s * 0.56, 0.3), "body")
        for i, l in enumerate((0.86, 0.74, 0.6)): curve(feather if i % 2 == 0 else fur, [(0.02 - i * 0.12, 0, 0.02), (0.1 - i * 0.14, s * 0.14, -l * 0.5), (0.16 - i * 0.16, s * 0.04, -l)], 0.16 - i * 0.02, [1, 1, 0.35], parent=arm, outline=0.034)
        for g in (-1, 0, 1): cone("f4ead2", (0.24, s * 0.04 + g * 0.09, -0.88), 0.045, 0, 0.18, (0, 150, 0), parent=arm, outline=0.018)
        leg = c.joint("leg%d" % s, (0.02, s * 0.3, -0.56), "body")
        ball(fur, (0, 0, -0.08), (0.26, 0.22, 0.24), parent=leg)
        ball(beak, (0.12, 0, -0.3), (0.22, 0.18, 0.09), parent=leg, outline=0.028)
        for g in (-1, 0, 1): cone("4a3a3a", (0.33, g * 0.1, -0.33), 0.04, 0, 0.13, (0, 96, 0), parent=leg, outline=0.014)
    c.eye_pair(head, 0.51, 0.13, 0.2, 0.085, iris="1f1a2e", tilt=-14)
    for x, z in ((-0.4, 0.42), (-0.5, 0.1), (-0.2, 0.62)): ball("9ff5c8", (x, -0.5 + abs(x) * 0.36, z), 0.05, parent=body, outline=0, flat=True)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.025 * s, sz=1 + 0.015 * s); c.set("head", ry=3 * k); [c.set("arm%d" % g, rx=-4 * s * g) for g in (-1, 1)]
        elif pose == "move":
            c.set("body", rx=5 * s, dz=0.05 * abs(k), ry=6)
            for g in (-1, 1): c.set("leg%d" % g, ry=32 * s * g); c.set("arm%d" % g, ry=-24 * s * g)
        elif pose == "windup": c.set("body", ry=-14, dz=0.08); [c.set("arm%d" % g, ry=-146, rx=-16 * g) for g in (-1, 1)]; c.set("head", ry=-10)
        elif pose == "attack": c.set("body", ry=20, dx=0.1); [c.set("arm%d" % g, ry=-52, dx=0.14) for g in (-1, 1)]; c.set("head", ry=6, dx=0.06)
        elif pose == "hit": c.set("body", ry=-14, dx=-0.08); c.set("head", ry=-12); [c.set("arm%d" % g, ry=-30, rx=-34 * g) for g in (-1, 1)]
        else: c.set("body", ry=78, dz=-0.42, dx=-0.1); c.set("head", ry=-20); [c.set("arm%d" % g, rx=-40 * g) for g in (-1, 1)]
    return dict(ortho=3.3, animate=animate, yaw=-44, size=176)


def prism_dragonfly(c):
    """A dragonfly with a body of glass."""
    a, b, d, gem = "7fe0e6", "b09cff", "3f5f9f", "ff9fd8"
    body = c.joint("body", (0, 0, 0.86))
    ball(a, (0.06, 0, 0), (0.29, 0.24, 0.24), parent=body)
    ball(gem, (0.14, -0.14, 0.1), (0.09, 0.06, 0.09), parent=body, outline=0.016, flat=True)
    head = c.joint("head", (0.36, 0, 0.04), "body")
    ball(d, (0, 0, 0), (0.18, 0.2, 0.17), parent=head)
    for s in (-1, 1):
        ball("ff7fc4", (0.05, s * 0.15, 0.06), (0.15, 0.13, 0.16), parent=head, outline=0.026)
        ball("ffe0f4", (0.13, s * 0.2 - 0.03, 0.12), (0.045, 0.045, 0.055), parent=head, outline=0, flat=True)
        curve(d, [(0.1, s * 0.05, -0.1), (0.2, s * 0.08, -0.18), (0.24, s * 0.02, -0.24)], 0.03, [1, 0.8, 0.2], parent=head, outline=0.014)
    x, z = -0.2, 0.02
    parent = "body"
    for i in range(6):
        tail = c.joint("tail%d" % i, (-0.24 if i == 0 else -0.21, 0, 0.0), parent)
        ball((a, b)[i % 2], (-0.05, 0, 0), (0.15, 0.13 - i * 0.012, 0.13 - i * 0.012), parent=tail, outline=0.026)
        parent = "tail%d" % i
    for g in (-1, 0, 1): cone(gem, (-0.24, g * 0.07, 0.03), 0.05, 0, 0.26, (0, -90 + abs(g) * 0, g * -24), parent=c.joints["tail5"], outline=0.02)
    for s in (-1, 1):
        for i, (px, l, turn) in enumerate(((0.12, 1.02, -14), (-0.1, 0.86, 16))):
            wing = c.joint("wing%d%d" % (s, i), (px, s * 0.12, 0.2), "body")
            extrude("d9f7ff" if i == 0 else "e6dcff", [(0, 0), (0.12, 0.3), (0.13, l * 0.8), (0.02, l), (-0.12, l * 0.86), (-0.12, 0.3)], 0.02, (0, 0, 0), (s * -46, 0, turn), parent=wing, outline=0.02, bevel=0.005)
            extrude((b, a)[i], [(0, 0.1), (0.05, 0.4), (0.05, l * 0.74), (-0.03, l * 0.8), (-0.05, 0.4)], 0.03, (0, -0.015, 0), (s * -46, 0, turn), parent=wing, outline=0, bevel=0.003, flat=True)
        for i in range(2): curve(d, [(0.14 - i * 0.16, s * 0.1, -0.16), (0.2 - i * 0.16, s * 0.2, -0.3), (0.12 - i * 0.16, s * 0.18, -0.44)], 0.026, [1, 0.9, 0.4], parent=body, outline=0.014)

    def animate(pose, f):
        s, k = cycle(f)
        flap = (30, -16, 30, -16)[f]
        for g in (-1, 1):
            c.set("wing%d0" % g, rx=-flap * g); c.set("wing%d1" % g, rx=flap * 0.8 * g)
        bend = 3 * s if pose in ("idle", "move") else 0
        if pose in ("idle", "move"): c.set("body", dz=0.05 * k, ry=9 if pose == "move" else 0)
        elif pose == "windup": c.set("body", ry=-26, dz=0.08); bend = -7
        elif pose == "attack": c.set("body", ry=20, dx=0.16); bend = 15
        elif pose == "hit": c.set("body", ry=-20, dx=-0.1); bend = 12
        else: c.set("body", rx=100, dz=-0.2, dx=0.1); bend = -5
        for i in range(6): c.set("tail%d" % i, ry=bend + (2 if pose == "idle" else 0))
    return dict(ortho=3.0, animate=animate, yaw=-44)


def the_unchosen(c):
    """Every path the hero did not take, in one coat."""
    coat, dark, pale, gold = "4a4470", "2a2748", "e6e0f5", "f2c14b"
    body = c.joint("body", (0, 0, 1.1))
    cone(coat, (0, 0, -0.2), 0.92, 0.3, 1.8, vertices=9, parent=body, bevel=0.06, outline=0.045)
    for a, tone in ((0, "c9584f"), (40, "5f8fd9"), (-40, "6fae5a"), (78, "9f6fd0"), (-78, "c9584f")):
        t = math.radians(a)
        extrude(tone, [(-0.1, 0.5), (0.1, 0.5), (0.2, -0.86), (0.06, -0.72), (-0.06, -0.9), (-0.2, -0.74)], 0.05, (math.cos(t) * 0.62, math.sin(t) * 0.62, -0.12), (0, -21, 90 + a), parent=body, outline=0.022, bevel=0.01)
    ball(dark, (0, 0, 0.62), (0.44, 0.52, 0.26), parent=body, outline=0.04)
    torus(gold, (0, 0, 0.72), 0.34, 0.07, parent=body, outline=0.03)
    head = c.joint("head", (0.04, 0, 1.06), "body")
    ball(dark, (-0.04, 0, 0), (0.38, 0.38, 0.4), parent=head, outline=0.045)
    masks = c.joint("masks", (0, 0, 0), "head")
    for i, (a, tone, mark) in enumerate(((0, pale, "4a4470"), (118, "f5cfc4", "c9584f"), (-118, "cfe0f5", "3f6fb0"))):
        face = c.joint("mask%d" % i, (0, 0, 0), "masks"); t = math.radians(a)
        n = [ball(tone, (0.32, 0, 0), (0.13, 0.27, 0.34), parent=face, outline=0.035)]
        for s in (-1, 1):
            n.append(box(mark, (0.45, s * 0.12, 0.05), (0.03, 0.13, 0.05 if i else 0.09), (s * (18 if i == 1 else -14 if i == 2 else 0), 0, 0), parent=face, outline=0, flat=True, bevel=0))
        n.append(box(mark, (0.43, 0, -0.15), (0.03, 0.12, 0.025), parent=face, outline=0, flat=True, bevel=0))
        n.append(extrude(gold, star_points(0.09, 0.04, 4), 0.03, (0.43, 0, 0.21), (0, -14, 90), parent=face, outline=0, bevel=0, flat=True))
        face.rotation_euler = (0, 0, t); c.rest["mask%d" % i] = (0, 0, 0)
    for k in range(5):
        h = -44 + k * 22; t = math.radians(h)
        cone(gold, (-0.04 + math.cos(t) * 0.0, math.sin(t) * 0.38, 0.32 + math.cos(t) * 0.16), 0.06, 0.0, 0.4, (-h * 0.8, 0, 0), parent=head, outline=0.026)
    arms = (("sword", -1, 0.3), ("staff", 1, 0.3), ("bow", -1, -0.06), ("dagger", 1, -0.06))
    for name, s, z in arms:
        arm = c.joint(name, (0.0, s * 0.44, z + 0.26), "body")
        reach = 0.62 if z > 0 else 0.5
        curve(coat, [(0, 0, 0), (0.18, s * 0.3, -0.1), (reach, s * (0.46 if z > 0 else 0.34), 0.02)], 0.13, [1, 1, 1.25], parent=arm, outline=0.04)
        ball(pale, (reach + 0.1, s * (0.46 if z > 0 else 0.34), 0.03), 0.11, parent=arm, outline=0.032)
        px, py = reach + 0.12, s * (0.48 if z > 0 else 0.36)
        if name == "sword":
            extrude("ffb0a0", [(-0.07, 0), (0.07, 0), (0.085, 1.1), (0, 1.36), (-0.085, 1.1)], 0.05, (px, py, 0.1), (0, 26, 60), parent=arm, outline=0.03, bevel=0.012); box(gold, (px, py, 0.1), (0.12, 0.42, 0.08), (0, 26, 0), parent=arm, outline=0.026, bevel=0.02)
        elif name == "staff":
            tube("8a6a4f", (px, py, 0.24), 0.045, 1.9, parent=arm, outline=0.03); ball("8fd0ff", (px, py, 1.3), 0.19, parent=arm, outline=0.03, flat=True); torus(gold, (px, py, 1.3), 0.28, 0.035, (74, 0, 20), parent=arm, outline=0.02)
        elif name == "bow":
            curve("9fe08a", [(px - 0.12, py, -0.7), (px + 0.14, py, -0.3), (px + 0.14, py, 0.36), (px - 0.12, py, 0.76)], 0.05, [0.5, 1, 1, 0.5], parent=arm, outline=0.028); tube("ffffff", (px - 0.12, py, 0.03), 0.012, 1.44, parent=arm, outline=0, flat=True)
        else:
            extrude("d0a8ff", [(-0.055, 0), (0.055, 0), (0.06, 0.42), (0, 0.62), (-0.06, 0.42)], 0.04, (px, py, 0.02), (0, 104, 0), parent=arm, outline=0.026, bevel=0.01)

    def animate(pose, f):
        s, k = cycle(f)
        turn = f * 30 if pose == "move" else 0
        c.set("masks", rz=turn)
        for i, a in enumerate((0, 118, -118)): c.set("mask%d" % i, rz=a, dz=0.03 * math.sin((f + i) * 1.6))
        if pose in ("idle", "move"):
            c.set("body", dz=0.07 * s + (0.05 if pose == "move" else 0), ry=7 if pose == "move" else 0)
            for i, (n, g, _) in enumerate(arms): c.set(n, ry=5 * math.sin((f + i) * math.pi / 2))
        elif pose == "windup": c.set("body", ry=-8, dz=0.12); c.set("sword", ry=-50); c.set("staff", ry=-14, dz=0.2); c.set("bow", ry=-14); c.set("dagger", ry=-46)
        elif pose == "attack": c.set("body", ry=12, dx=0.08); c.set("sword", ry=42); c.set("staff", ry=14, dx=0.12); c.set("bow", dx=0.1); c.set("dagger", ry=20, dx=0.16)
        elif pose == "hit": c.set("body", ry=-10, dx=-0.06); c.set("masks", rz=46); c.set("head", ry=-10)
        else: c.set("body", dz=-0.42, sz=0.7, ry=10); c.set("head", ry=26, dx=0.12); c.set("masks", rz=20); [c.set(n, ry=36) for n, _, _ in arms]
    return dict(ortho=4.4, animate=animate, world=205, size=384, yaw=-36)


def nidra(c):
    """A wyrm as old as the wood, asleep among its roots until somebody steps on her."""
    scale, belly, moss, bark = "3f7f8f", "bfe8d0", "6fae5a", "6a4f3f"
    ground = c.joint("ground", (0, 0, 0))
    for x, y, r in ((-1.5, 0.1, 0.44), (-0.95, 0.3, 0.54), (0.95, 0.24, 0.4), (1.45, 0.0, 0.3), (-0.7, -0.62, 0.34), (0.1, -0.72, 0.36), (0.75, -0.58, 0.32)): ball(bark, (x, y, 0.02), (r * 1.3, r, r * 0.6), parent=ground, outline=0.04)
    for x, y, z, h in ((-1.3, -0.2, 0.0, 0.9), (1.2, -0.24, 0.0, 0.7), (-0.6, -0.5, 0.0, 0.5), (0.7, -0.5, 0.0, 0.46)): curve(bark, [(x, y, z), (x * 1.16, y - 0.12, h * 0.6), (x * 0.92, y - 0.1, h)], 0.15, [1.3, 0.9, 0.1], parent=ground, outline=0.034)
    coil = c.joint("coil", (0, 0, 0))
    curve(scale, [(-1.7, 0.2, -0.3), (-1.44, 0.1, 0.62), (-0.86, 0.06, 0.94), (-0.32, 0.0, 0.5), (-0.16, 0, -0.3)], 0.4, [0.7, 0.95, 1.05, 1.1, 1.1], parent=coil, outline=0.05)
    for i, (x, z, a) in enumerate(((-1.5, 0.86, -44), (-1.16, 1.2, -22), (-0.78, 1.3, 8), (-0.42, 1.04, 38))): extrude(moss, [(-0.17, 0), (0.17, 0), (-0.04, 0.4)], 0.07, (x, 0, z - 0.04), (0, a, 0), parent=coil, outline=0.032, bevel=0.015)
    for x, z in ((-1.44, 0.44), (-1.02, 0.72), (-0.56, 0.58)): ball("9ff5c8", (x, -0.4, z), 0.075, parent=coil, outline=0.016, flat=True)
    neck = c.joint("neck", (0.2, 0, 0.0))
    curve(scale, [(0, 0, -0.3), (0.16, 0, 0.6), (-0.02, 0, 1.3), (0.06, 0, 1.9), (0.42, 0, 2.2)], 0.44, [1.15, 1.05, 0.92, 0.8, 0.74], parent=neck, outline=0.05)
    curve(belly, [(0.26, -0.1, -0.2), (0.42, -0.08, 0.6), (0.24, -0.08, 1.3), (0.3, -0.06, 1.8)], 0.28, [1, 1, 0.9, 0.7], parent=neck, outline=0)
    for i in range(5): curve("8fc9b8", [(0.62 - abs(i - 1.4) * 0.05, -0.26, 0.16 + i * 0.36), (0.7 - abs(i - 1.2) * 0.06, 0, 0.12 + i * 0.36), (0.62 - abs(i - 1.4) * 0.05, 0.26, 0.16 + i * 0.36)], 0.026, parent=neck, outline=0)
    for x, z, a in ((-0.28, 0.5, -84), (-0.4, 1.0, -78), (-0.42, 1.5, -66), (-0.24, 1.98, -44)): extrude(moss, [(-0.16, 0), (0.16, 0), (-0.04, 0.42)], 0.07, (x, 0, z), (0, a, 0), parent=neck, outline=0.032, bevel=0.015)
    head = c.joint("head", (0.5, 0, 2.24), "neck")
    ball(scale, (0.02, 0, 0.04), (0.5, 0.46, 0.4), parent=head, outline=0.05)
    ball(scale, (0.5, 0, -0.02), (0.46, 0.32, 0.23), parent=head, outline=0.045)
    ball("63a8b0", (0.52, 0, 0.1), (0.36, 0.2, 0.13), parent=head, outline=0)
    jaw = c.joint("jaw", (0.16, 0, -0.18), "head")
    ball(belly, (0.38, 0, -0.03), (0.44, 0.26, 0.12), parent=jaw, outline=0.04)
    for s in (-1, 1):
        curve(bark, [(-0.1, s * 0.24, 0.3), (-0.4, s * 0.44, 0.66), (-0.36, s * 0.56, 1.06), (-0.62, s * 0.6, 1.3)], 0.105, [1.1, 0.9, 0.6, 0.06], parent=head, outline=0.036)
        curve(bark, [(-0.38, s * 0.48, 0.78), (-0.66, s * 0.6, 0.84), (-0.8, s * 0.6, 1.0)], 0.07, [1, 0.8, 0.06], parent=head, outline=0.03)
        for x, y, z in ((-0.62, 0.6, 1.26), (-0.8, 0.6, 1.0)): ball(moss, (x, s * y, z), 0.13, parent=head, outline=0.03)
        extrude("7fd99a", [(0, 0), (0.1, 0.26), (-0.04, 0.6), (-0.18, 0.24)], 0.05, (-0.2, s * 0.4, 0.06), (s * -70, -50, 0), parent=head, outline=0.03, bevel=0.015)
        ball("26323f", (0.88, s * 0.11, 0.08), (0.05, 0.05, 0.04), parent=head, outline=0, flat=True)
        curve("d9f5e4", [(0.7, s * 0.24, -0.04), (0.84, s * 0.5, -0.24), (0.6, s * 0.62, -0.6)], 0.03, [1, 0.8, 0.2], parent=head, outline=0.018)
        for x in (0.52, 0.68, 0.82): cone("ffffff", (x, s * (0.24 - (x - 0.5) * 0.3), -0.16), 0.035, 0, 0.13, (180, 0, 0), parent=head, outline=0.012)
    c.eye_pair(head, 0.33, 0.14, 0.29, 0.125, iris="ffe07a", tilt=-14)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"): c.set("neck", ry=2.4 * s, sz=1 + 0.012 * k); c.set("head", ry=3.4 * k); c.set("jaw", ry=3 + 3 * s); c.set("coil", dz=0.05 * k)
        elif pose == "windup": c.set("neck", ry=-16); c.set("head", ry=-14); c.set("jaw", ry=26); c.set("coil", dz=0.12)
        elif pose == "attack": c.set("neck", ry=20); c.set("head", ry=-6, dx=0.14); c.set("jaw", ry=38); c.set("coil", dz=-0.1)
        elif pose == "hit": c.set("neck", ry=-12); c.set("head", ry=-24); c.set("jaw", ry=16)
        else: c.set("neck", ry=46, dz=-0.3, dx=-0.44); c.set("head", ry=-20); c.set("jaw", ry=6); c.set("coil", dz=-0.34)
    return dict(ortho=5.4, animate=animate, world=330, size=384, yaw=-30)


def aurelion(c):
    """The stag the wood is named after. He carries the northern lights home every morning."""
    coat, mane, light, gold, hoof = "3a4a86", "e6f2ff", "9ff5d8", "ffe08a", "f2c14b"
    body = c.joint("body", (0, 0, 1.5))
    ball(coat, (-0.42, 0, 0.0), (0.74, 0.46, 0.5), parent=body, outline=0.05)
    ball(coat, (0.24, 0, 0.06), (0.62, 0.5, 0.58), parent=body, outline=0.05)
    ball("5f78b8", (-0.1, 0, -0.2), (0.86, 0.4, 0.34), parent=body, outline=0)
    for x, y, z, r in ((-0.86, -0.24, 0.2, 0.05), (-0.62, -0.4, 0.1, 0.07), (-0.36, -0.42, 0.24, 0.05), (-0.5, -0.36, 0.34, 0.045), (-0.14, -0.44, 0.1, 0.06), (0.0, -0.42, 0.34, 0.05), (-0.74, -0.34, -0.1, 0.045)):
        extrude(gold, star_points(r * 1.7, r * 0.7, 4), 0.02, (x, y - 0.06, z), parent=body, outline=0, bevel=0, flat=True)
    tail = c.joint("tail", (-1.1, 0, 0.16), "body")
    for i, tone in enumerate((light, "b09cff", "8fd8ff")): curve(tone, [(0, 0, 0), (-0.3, i * 0.06 - 0.06, 0.1 - i * 0.1), (-0.56, i * 0.1 - 0.1, -0.14 - i * 0.16), (-0.86, 0, -0.1 - i * 0.24)], 0.1, [0.6, 1.1, 0.9, 0.05], parent=tail, outline=0.03)
    neck = c.joint("neck", (0.6, 0, 0.3), "body")
    curve(coat, [(-0.16, 0, -0.2), (0.16, 0, 0.32), (0.26, 0, 0.84)], 0.34, [1.25, 0.95, 0.78], parent=neck, outline=0.048)
    for i, (x, z, l) in enumerate(((0.3, -0.22, 0.5), (0.4, 0.06, 0.44), (0.46, 0.34, 0.36))):
        for s in (-1, 0, 1): curve(mane, [(x - 0.14, s * 0.2, z + 0.16), (x + 0.12, s * 0.24, z - 0.04), (x + 0.02, s * 0.14, z - l)], 0.13, [1, 1, 0.06], parent=neck, outline=0.03)
    for i in range(4): curve((light, "8fd8ff", "b09cff", light)[i], [(0.08 - i * 0.05, 0, 0.98 - i * 0.26), (-0.24 - i * 0.05, 0.04, 1.0 - i * 0.28), (-0.56 - i * 0.04, 0, 0.78 - i * 0.28)], 0.13, [1.1, 1, 0.05], parent=neck, outline=0.032)
    head = c.joint("head", (0.32, 0, 0.98), "neck")
    ball(coat, (0.02, 0, 0.02), (0.36, 0.3, 0.3), parent=head, outline=0.044)
    ball(coat, (0.36, 0, -0.12), (0.3, 0.19, 0.18), (0, 18, 0), parent=head, outline=0.038)
    ball(mane, (0.5, 0, -0.17), (0.16, 0.15, 0.12), parent=head, outline=0)
    ball("22284a", (0.64, 0, -0.14), (0.06, 0.09, 0.06), parent=head, outline=0, flat=True)
    extrude(gold, star_points(0.16, 0.06, 4), 0.05, (0.3, 0, 0.18), (0, -34, 90), parent=head, outline=0.022, bevel=0, flat=True)
    lights = c.joint("lights", (0, 0, 0), "head")
    for s in (-1, 1):
        extrude(coat, [(0, 0), (0.1, 0.16), (0.02, 0.4), (-0.1, 0.16)], 0.06, (-0.12, s * 0.26, 0.12), (s * -72, 0, 24), parent=head, outline=0.03, bevel=0.015)
        curve(gold, [(-0.04, s * 0.14, 0.26), (-0.3, s * 0.46, 0.66), (-0.2, s * 0.92, 1.14), (0.06, s * 1.08, 1.66)], 0.075, [1.3, 1.05, 0.85, 0.3], parent=head, outline=0.032)
        for (x, y, z), (x2, y2, z2) in (((-0.24, 0.4, 0.58), (0.16, 0.56, 0.86)), ((-0.28, 0.66, 0.86), (-0.6, 0.76, 1.3)), ((-0.22, 0.88, 1.1), (0.22, 1.24, 1.3)), ((-0.1, 0.98, 1.34), (-0.36, 1.12, 1.76))):
            curve(gold, [(x, s * y, z), ((x + x2) / 2, s * (y + y2) / 2 + s * 0.04, (z + z2) / 2 - 0.05), (x2, s * y2, z2)], 0.055, [1.1, 0.9, 0.3], parent=head, outline=0.028)
        for i, (x, y, z) in enumerate(((0.06, 1.08, 1.7), (0.17, 0.57, 0.92), (-0.62, 0.77, 1.37), (0.25, 1.27, 1.35), (-0.38, 1.13, 1.82))):
            ball((light, "8fd8ff", "ff9fd8", gold, "b09cff")[i], (x, s * y, z), 0.13 if i else 0.16, parent=lights, outline=0.03, flat=True)
    for name, x, s in (("fr", 0.42, -1), ("fl", 0.42, 1), ("br", -0.72, -1), ("bl", -0.72, 1)):
        leg = c.joint(name, (x, s * 0.26, -0.3), "body")
        ball(coat, (0, 0, -0.06), (0.2, 0.17, 0.32), parent=leg, outline=0.04)
        shin = c.joint("s" + name, (0, 0, -0.34), name)
        tube(coat, (0.0, 0, -0.24), 0.09, 0.56, parent=shin, bevel=0.03, outline=0.036)
        ball(mane, (0, 0, -0.5), (0.14, 0.13, 0.13), parent=shin, outline=0.03)
        cone(hoof, (0.03, 0, -0.68), 0.15, 0.1, 0.2, parent=shin, outline=0.032)
    c.eye_pair(head, 0.27, 0.06, 0.2, 0.1, iris="ffe9a0", tilt=-8)

    def legs(front, back, bend=0):
        for name, a in (("fr", front), ("fl", front - 18), ("br", back), ("bl", back + 18)): c.set(name, ry=a); c.set("s" + name, ry=bend * (1 if name[0] == "f" else 0.6))

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.02 * s); c.set("neck", ry=2 * s); c.set("tail", ry=6 * k); c.set("lights", dz=0.02 * k)
        elif pose == "move": c.set("body", dz=0.1 + 0.1 * k, ry=-5 * s); legs(36 * s, -36 * s, 16 + 14 * k); c.set("tail", ry=14 * k); c.set("neck", ry=5 * s)
        elif pose == "windup": c.set("body", ry=-20, dz=0.24); legs(-62, 22, 66); c.set("neck", ry=-6); c.set("tail", ry=-20)
        elif pose == "attack": c.set("body", ry=7, dx=-0.36, dz=0.02); legs(-30, 34); c.set("neck", ry=46); c.set("head", ry=8); c.set("tail", ry=24)
        elif pose == "hit": c.set("body", ry=-7, dx=-0.08); c.set("neck", ry=-16); c.set("head", ry=-10)
        else: c.set("body", dz=-0.86, dx=-0.3); legs(-78, -74, 130); c.set("neck", ry=34); c.set("head", ry=12); c.set("lights", dz=-0.04)
    return dict(ortho=5.9, animate=animate, world=350, size=416, yaw=-32)


def heart_ward(c):
    """A lantern of heartwood that keeps a boss safe until it is broken."""
    base = c.joint("base")
    cone("6b4a3a", (0, 0, 0.14), 0.5, 0.42, 0.28, parent=base)
    for a in range(0, 360, 60):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        curve("7d563f", [(x * 0.52, y * 0.52, 0.02), (x * 0.4, y * 0.4, 0.3), (x * 0.44, y * 0.44, 0.8), (x * 0.2, y * 0.2, 1.3)], 0.055, parent=base)
    ball("6b4a3a", (0, 0, 1.38), (0.26, 0.26, 0.12), parent=base)
    for s in (-1, 1):
        extrude("8ccf5a", [(0, 0), (0.12, 0.1), (0.3, 0.05), (0.14, -0.06)], 0.04, (0, s * 0.05, 1.46), (0, -14, 90 * s), parent=base, bevel=0.01)
    heart = c.joint("heart", (0, 0, 0.72))
    for s in (-1, 1):
        ball("ff7f9a", (0.0, s * 0.12, 0.09), (0.16, 0.17, 0.17), (s * 24, 0, 0), parent=heart, outline=0.03)
    cone("ff7f9a", (0, 0, -0.12), 0.24, 0.0, 0.34, (180, 0, 0), parent=heart, outline=0.03)
    ball("fff0d8", (0.15, 0.08, 0.13), (0.03, 0.06, 0.07), parent=heart, outline=0, flat=True)

    def animate(pose, f):
        s, _ = cycle(f)
        beat = 1 + 0.1 * s
        if pose in ("idle", "move"): c.set("heart", dz=0.03 * s, sx=beat, sy=beat, sz=beat)
        elif pose in ("windup", "attack"): c.set("heart", sx=1.3, sy=1.3, sz=1.3)
        elif pose == "hit": c.set("base", ry=-9); c.set("heart", dx=-0.06, sx=0.85, sy=0.85, sz=0.85)
        else: c.set("base", sz=0.35, sx=1.15, sy=1.15); c.set("heart", dz=-0.6, sx=0.3, sy=0.3, sz=0.3)
    return dict(ortho=2.4, animate=animate, yaw=-30)


def root_snare(c):
    """Roots that hold a hero until friends cut them."""
    body = c.joint("body")
    for i, a in enumerate(range(10, 370, 45)):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        turn = 0.5 if i % 2 else -0.5
        bx, by = math.cos(math.radians(a) + turn), math.sin(math.radians(a) + turn)
        top = 0.95 if i % 2 else 0.72
        curve("6d4a35" if i % 2 else "835a41", [(x * 0.62, y * 0.62, 0), (x * 0.5, y * 0.5, 0.3), (bx * 0.42, by * 0.42, 0.62), (bx * 0.24, by * 0.24, top)], 0.075, parent=body)
        cone("d9b56a", (x * 0.55, y * 0.55, 0.34), 0.05, 0.0, 0.16, (0, 70, a), parent=body, outline=0.015)
    for a in (40, 160, 280):
        x, y = math.cos(math.radians(a)) * 0.5, math.sin(math.radians(a)) * 0.5
        extrude("8ccf5a", [(0, 0), (0.09, 0.07), (0.22, 0.03), (0.1, -0.05)], 0.03, (x, y, 0.5), (0, -20, a), parent=body, bevel=0.01, outline=0.015)

    def animate(pose, f):
        s, _ = cycle(f)
        if pose in ("idle", "move"): c.set("body", sx=1 + 0.03 * s, sy=1 + 0.03 * s, sz=1 - 0.03 * s)
        elif pose in ("windup", "attack"): c.set("body", sx=0.8, sy=0.8, sz=1.15)
        elif pose == "hit": c.set("body", rz=10, sx=1.12, sy=1.12, sz=0.92)
        else: c.set("body", sz=0.2, sx=1.35, sy=1.35)
    return dict(ortho=2.2, animate=animate, yaw=-30)


def teapot_hermit(c):
    """A hermit crab that found a teapot nobody came back for."""
    crab, pale, pot, band, gold = "ff8f6a", "ffc9a8", "8fd0e8", "f5f0ff", "f2c14b"
    shell = c.joint("shell", (-0.16, 0, 0.62))
    ball(pot, (0, 0, 0), (0.6, 0.56, 0.52), parent=shell, outline=0.042)
    torus(band, (0, 0, 0.06), 0.575, 0.045, parent=shell, outline=0)
    for a in range(200, 341, 28):
        t = math.radians(a); extrude("ff9fc0", star_points(0.1, 0.06, 5), 0.03, (math.cos(t) * 0.575, math.sin(t) * 0.54, -0.12), (0, 0, a + 90), parent=shell, outline=0, bevel=0, flat=True)
    lid = c.joint("lid", (0, 0, 0.44), "shell")
    ball(pot, (0, 0, 0), (0.36, 0.34, 0.17), parent=lid, outline=0.034)
    ball(gold, (0, 0, 0.22), 0.1, parent=lid, outline=0.026)
    curve(gold, [(-0.5, 0, 0.3), (-0.9, 0, 0.34), (-0.98, 0, -0.06), (-0.55, 0, -0.24)], 0.06, parent=shell, outline=0.03)
    curve(pot, [(0.3, 0.3, 0.1), (0.62, 0.46, 0.24), (0.76, 0.5, 0.56)], 0.12, [1.3, 0.9, 0.7], parent=shell, outline=0.034)
    body = c.joint("body", (0.34, 0, 0.36))
    ball(crab, (0, 0, 0), (0.3, 0.36, 0.25), parent=body, outline=0.036)
    ball(pale, (0.16, 0, -0.08), (0.18, 0.24, 0.12), parent=body, outline=0)
    for s in (-1, 1):
        curve(crab, [(0.08, s * 0.14, 0.16), (0.14, s * 0.17, 0.4)], 0.045, parent=body, outline=0.022)
        ball("ffffff", (0.15, s * 0.17, 0.46), 0.105, parent=body, outline=0.026)
        for g in range(2):
            leg = c.joint("l%d%d" % (s, g), (-0.02 - g * 0.24, s * 0.26, -0.08), "body")
            curve(crab, [(0, 0, 0), (0.02, s * 0.2, 0.02), (0.04, s * 0.32, -0.24)], 0.06, [1.1, 0.9, 0.35], parent=leg, outline=0.026)
        arm = c.joint("arm%d" % s, (0.18, s * 0.28, 0.02), "body")
        big = 1.25 if s < 0 else 0.9
        curve(crab, [(0, 0, 0), (0.16, s * 0.1, 0.02)], 0.07, parent=arm, outline=0.026)
        ball(crab, (0.32, s * 0.1, 0.06), (0.17 * big, 0.12 * big, 0.14 * big), parent=arm, outline=0.03)
        for z, turn in ((0.14, -28), (0.0, 14)): cone(crab, (0.32 + 0.2 * big, s * 0.1, z), 0.075 * big, 0.0, 0.24 * big, (0, 90 + turn, 0), parent=arm, outline=0.026)
    c.eye_pair(body, 0.23, 0.46, 0.17, 0.055, iris="33222c")

    def animate(pose, f):
        s, k = cycle(f)
        legs = lambda a: [c.set("l%d%d" % (g, i), ry=a * (1 if i else -1) * g, dz=0.03 * max(0, s * (1 if i else -1) * g)) for g in (-1, 1) for i in (0, 1)]
        if pose == "idle": c.set("shell", dz=0.02 * s, ry=1.5 * k); c.set("lid", dz=0.02 * k); c.set("body", dz=0.015 * k); [c.set("arm%d" % g, ry=-8 * s * g) for g in (-1, 1)]
        elif pose == "move": legs(24 * s); c.set("shell", ry=5 * s, dz=0.03 * abs(k)); c.set("lid", dz=0.05 * abs(s), ry=6 * s); [c.set("arm%d" % g, ry=-14 + 10 * s * g) for g in (-1, 1)]
        elif pose == "windup": c.set("shell", ry=-16, dx=-0.08); c.set("lid", dz=0.14, ry=-12); c.set("body", dx=-0.08); [c.set("arm%d" % g, ry=-54) for g in (-1, 1)]
        elif pose == "attack": c.set("shell", ry=14, dx=0.12); c.set("lid", dz=0.3, dx=0.1, ry=26); c.set("body", dx=0.18); [c.set("arm%d" % g, ry=16, dx=0.16) for g in (-1, 1)]
        elif pose == "hit": c.set("shell", ry=-20); c.set("lid", dz=0.22, ry=-30); c.set("body", dx=-0.16, dz=-0.05); [c.set("arm%d" % g, ry=-30) for g in (-1, 1)]
        else: c.set("shell", ry=70, dz=-0.05); c.set("lid", dx=0.36, dz=0.0, ry=44); c.set("body", dx=-0.1, dz=-0.18, sx=0.8); [c.set("arm%d" % g, ry=30) for g in (-1, 1)]
    return dict(ortho=2.5, animate=animate, yaw=-34)


def lampshade_jelly(c):
    """A jellyfish under a lampshade. Somebody left the light on."""
    shade, trim, glow, arm = "ffb7a0", "ff7f8f", "fff3b8", "b9a0ff"
    body = c.joint("body", (0, 0, 1.02))
    cone(shade, (0, 0, 0.14), 0.62, 0.3, 0.62, parent=body, bevel=0.05, outline=0.042)
    for i in range(12):
        t = math.radians(i * 30); curve("ffd9c4", [(math.cos(t) * 0.6, math.sin(t) * 0.6, -0.1), (math.cos(t) * 0.33, math.sin(t) * 0.33, 0.42)], 0.018, parent=body, outline=0)
        ball(trim, (math.cos(t) * 0.62, math.sin(t) * 0.62, -0.2), 0.06, parent=body, outline=0.02)
    torus(trim, (0, 0, -0.15), 0.61, 0.04, parent=body, outline=0.02)
    ball(trim, (0, 0, 0.5), 0.09, parent=body, outline=0.026)
    bulb = c.joint("bulb", (0, 0, -0.34), "body")
    ball(glow, (0, 0, 0), (0.44, 0.44, 0.36), parent=bulb, outline=0.034, flat=True)
    c.eye_pair(bulb, 0.4, -0.08, 0.15, 0.1, iris="5a3a5f")
    ball("ffb0b0", (0.34, -0.26, -0.18), (0.03, 0.05, 0.03), parent=bulb, outline=0, flat=True)
    for i in range(5):
        t = math.radians(i * 72 + 20); x, y = math.cos(t) * 0.26, math.sin(t) * 0.26
        leg = c.joint("t%d" % i, (x, y, -0.54), "body")
        curve(arm, [(0, 0, 0.06), (x * 0.5, y * 0.4, -0.18), (-x * 0.2, -y * 0.2, -0.36), (x * 0.5, y * 0.4, -0.56)], 0.075, [1.2, 1, 0.8, 0.15], parent=leg, outline=0.026)

    def animate(pose, f):
        s, k = cycle(f)
        wave = lambda a, lean=0: [c.set("t%d" % i, ry=lean + a * math.sin(f / 4 * math.tau + i), rx=a * math.cos(f / 4 * math.tau + i * 1.7), sz=1 + 0.08 * k) for i in range(5)]
        if pose == "idle": c.set("body", dz=0.05 * s, sx=1 + 0.03 * k, sy=1 + 0.03 * k); wave(9)
        elif pose == "move": c.set("body", dz=0.09 * s, ry=10, sx=1 + 0.06 * k, sy=1 + 0.06 * k, sz=1 - 0.05 * k); wave(14, 18)
        elif pose == "windup": c.set("body", dz=-0.08, sx=1.12, sy=1.12, sz=0.84); wave(4, -14); c.set("bulb", sx=0.9, sy=0.9)
        elif pose == "attack": c.set("body", dz=0.14, sx=0.92, sy=0.92, sz=1.12); wave(20, 26); c.set("bulb", sx=1.2, sy=1.2, sz=1.2)
        elif pose == "hit": c.set("body", ry=-24, dx=-0.08); wave(26, 20)
        else: c.set("body", ry=58, dz=-0.6); wave(10, 44)
    return dict(ortho=2.6, animate=animate, yaw=-34)


def sock_eel(c):
    """The other sock. It went through the washing and did not stop."""
    wool, stripe, toe = "f5f0e4", "ff7f8f", "5fb8d8"
    parts = [((-0.98, 0, 0.5), 0.3), ((-0.5, 0, 0.44), 0.3), ((-0.02, 0, 0.5), 0.33), ((0.46, 0, 0.56), 0.37)]
    names = []
    for i, ((x, y, z), r) in enumerate(parts):
        name = "p%d" % i; names.append(name)
        node = c.joint(name, (x, y, z))
        ball(wool if i != 0 else stripe, (0, 0, 0), (0.34, r * 0.9, r), parent=node, outline=0.038)
        if i: torus(stripe if i % 2 else toe, (-0.05, 0, 0), r * 0.9, 0.06, (0, 90, 0), (1, 1, 1), parent=node, outline=0)
    cuff = c.joint("cuff", (-0.3, 0, 0), "p0")
    tube(stripe, (0, 0, 0), 0.3, 0.2, (0, 90, 0), parent=cuff, bevel=0.05, outline=0.036)
    for a in range(0, 360, 45): ball(wool, (-0.09, math.cos(math.radians(a)) * 0.27, math.sin(math.radians(a)) * 0.27), 0.07, parent=cuff, outline=0.02)
    head = c.joint("head", (0.26, 0, 0.05), "p3")
    ball(wool, (0.06, 0, 0.04), (0.42, 0.37, 0.36), parent=head, outline=0.04)
    ball(toe, (0.32, 0, -0.02), (0.24, 0.31, 0.28), parent=head, outline=0.034)
    jaw = c.joint("jaw", (0.1, 0, -0.2), "head")
    ball(toe, (0.16, 0, -0.03), (0.32, 0.26, 0.1), parent=jaw, outline=0.032)
    for s in (-1, 1):
        for x in (0.3, 0.42): cone("ffffff", (x, s * 0.16, -0.18), 0.045, 0, 0.12, (180, 0, 0), parent=head, outline=0.014)
        extrude(stripe, [(0, 0), (0.12, 0.2), (0, 0.42), (-0.14, 0.18)], 0.05, (-0.06, s * 0.3, 0.02), (s * -74, 0, 20), parent=head, outline=0.028, bevel=0.015)
    extrude(stripe, [(-0.3, 0), (0.3, 0), (0.06, 0.34), (-0.24, 0.26)], 0.06, (0, 0, 0.26), (0, 0, 0), parent=c.joints["p2"], outline=0.03, bevel=0.015)
    box("6fbf8a", (-0.1, -0.3, 0.1), (0.2, 0.05, 0.2), (0, 14, 8), parent=c.joints["p3"], outline=0.02, bevel=0.02)
    c.eye_pair(head, 0.43, 0.22, 0.2, 0.115, iris="2f2a3f", tilt=-10)

    def animate(pose, f):
        s, k = cycle(f)
        swim = lambda a: [c.set(n, dz=a * math.sin(f / 4 * math.tau - i * 1.2 + 3.6), ry=-a * 130 * math.cos(f / 4 * math.tau - i * 1.2 + 3.6)) for i, n in enumerate(names)]
        if pose == "idle": swim(0.06); c.set("jaw", ry=4 + 3 * s)
        elif pose == "move": swim(0.13); c.set("jaw", ry=6)
        elif pose == "windup": [c.set(n, dx=0.12 * (1.5 - i) - 0.12, dz=0.16 * (i % 2), ry=-14 * (1 if i % 2 else -1)) for i, n in enumerate(names)]; c.set("jaw", ry=32); c.set("head", ry=-14)
        elif pose == "attack": [c.set(n, dx=0.05 * i) for i, n in enumerate(names)]; c.set("jaw", ry=44); c.set("head", ry=-10, dx=0.05)
        elif pose == "hit": [c.set(n, dz=0.12 * (1 if i % 2 else -0.4), ry=20 * (1 if i % 2 else -1)) for i, n in enumerate(names)]; c.set("head", ry=-22)
        else: [c.set(n, dz=-0.2 - 0.03 * i, rx=0) for i, n in enumerate(names)]; c.set("head", ry=16); c.set("jaw", ry=20)
    return dict(ortho=2.9, animate=animate, yaw=-32)


def letter_ray(c):
    """A letter that was never sent. It learned to swim while it waited."""
    paper, fold, wax, ink = "fff6df", "e8d3a8", "e8574a", "7f8fc4"
    body = c.joint("body", (0, 0, 0.9))
    extrude(paper, [(-0.5, -0.36), (0.5, -0.36), (0.5, 0.36), (-0.5, 0.36)], 0.12, (0, 0, 0), (90, 0, 0), parent=body, outline=0.034, bevel=0.03)
    for s in (-1, 1):
        wing = c.joint("w%d" % s, (0, s * 0.34, 0), "body")
        extrude(paper, [(-0.5, 0), (0.46, 0), (0.3, s * 0.34), (-0.12, s * 0.66), (-0.42, s * 0.3)], 0.09, (0, 0, 0), (90, 0, 0), parent=wing, outline=0.034, bevel=0.025)
        for x in (-0.24, 0.0, 0.2): curve(ink, [(x, s * 0.06, 0.075), (x - 0.06, s * (0.34 - abs(x) * 0.3), 0.075)], 0.018, parent=wing, outline=0, flat=True)
        curve(fold, [(-0.48, s * 0.34, 0.08), (0.02, 0, 0.09)], 0.02, parent=body, outline=0)
        curve(fold, [(0.48, s * 0.34, 0.08), (0.02, 0, 0.09)], 0.02, parent=body, outline=0)
    ball(wax, (-0.02, 0, 0.1), (0.16, 0.16, 0.06), parent=body, outline=0.024)
    extrude("ff9f8f", star_points(0.08, 0.035, 5), 0.03, (-0.02, 0, 0.16), (90, 0, 0), parent=body, outline=0, bevel=0, flat=True)
    head = c.joint("head", (0.5, 0, 0.0), "body")
    ball(paper, (0.02, 0, 0), (0.24, 0.36, 0.17), parent=head, outline=0.034)
    for s in (-1, 1): curve(paper, [(0.12, s * 0.28, 0), (0.36, s * 0.3, -0.02), (0.42, s * 0.18, -0.04)], 0.065, [1.2, 1, 0.3], parent=head, outline=0.026)
    c.eye_pair(head, 0.18, 0.07, 0.2, 0.08, iris="33304f")
    tail = c.joint("tail", (-0.5, 0, 0), "body")
    curve(wax, [(0, 0, 0), (-0.36, 0, 0.06), (-0.7, 0, -0.04), (-1.0, 0, 0.06)], 0.045, [1.2, 1, 0.9, 0.4], parent=tail, outline=0.022)
    extrude("8fd0a8", [(-0.13, -0.16), (0.13, -0.16), (0.13, 0.16), (-0.13, 0.16)], 0.04, (-1.04, 0, 0.08), (90, 20, 0), parent=tail, outline=0.026, bevel=0.01)

    def animate(pose, f):
        s, k = cycle(f)
        flap = lambda a: [c.set("w%d" % g, rx=a * g) for g in (-1, 1)]
        if pose == "idle": flap(16 * s); c.set("body", dz=-0.04 * s, rx=46); c.set("tail", ry=8 * k)
        elif pose == "move": flap(34 * s); c.set("body", dz=-0.09 * s, rx=46, ry=4); c.set("tail", ry=16 * k)
        elif pose == "windup": flap(48); c.set("body", rx=46, ry=-26, dx=-0.1); c.set("tail", ry=-30)
        elif pose == "attack": flap(-30); c.set("body", rx=46, ry=24, dx=0.18); c.set("tail", ry=24)
        elif pose == "hit": flap(40); c.set("body", rx=62, ry=-18); c.set("tail", ry=-24)
        else: flap(-40); c.set("body", rx=40, dz=-0.66, ry=8); c.set("tail", ry=-6)
    return dict(ortho=3.2, animate=animate, yaw=-34)


def hollow_diver(c):
    """A diving suit still doing its job. Nobody has told it that nobody is inside."""
    brass, suit, dark, glass = "e0a23f", "6f8f7a", "33424a", "8ff0e0"
    body = c.joint("body", (0, 0, 0.92))
    ball(suit, (0, 0, 0), (0.46, 0.48, 0.52), parent=body, outline=0.044)
    torus(dark, (0, 0, -0.16), 0.46, 0.055, parent=body, outline=0.024)
    box(brass, (0.44, 0, -0.16), (0.08, 0.2, 0.16), parent=body, outline=0.024)
    torus(brass, (0, 0, 0.42), 0.32, 0.09, parent=body, outline=0.034)
    ball("7f8894", (0.36, -0.14, 0.12), (0.14, 0.12, 0.17), parent=body, outline=0.03)
    head = c.joint("head", (0, 0, 0.76), "body")
    ball(brass, (0, 0, 0.02), (0.44, 0.44, 0.44), parent=head, outline=0.044)
    for turn, y, r in ((0, 0, 0.27), (-62, -0.36, 0.17), (62, 0.36, 0.17)):
        a = math.radians(turn); x = math.cos(a) * 0.34; y = math.sin(a) * 0.36
        torus("b8792f", (x, y, 0.02), r, 0.05, (0, 90, turn), parent=head, outline=0.026)
        ball(dark, (x - math.cos(a) * 0.02, y - math.sin(a) * 0.02, 0.02), (0.1, r * 0.94, r * 0.94), (0, 0, turn), parent=head, outline=0, flat=True)
    for s in (-1, 1): ball(glass, (0.45, s * 0.1, 0.05), (0.03, 0.05, 0.08), parent=head, outline=0, flat=True)
    hose = c.joint("hose", (-0.2, 0, 0.36), "head")
    curve("c4553f", [(0, 0, 0), (-0.26, 0, 0.26), (-0.6, 0.06, 0.12), (-0.86, 0, -0.3), (-0.78, 0, -0.7)], 0.06, [1, 1, 1, 1, 0.8], parent=hose, outline=0.028)
    for s in (-1, 1):
        leg = c.joint("leg%d" % s, (0, s * 0.22, -0.4), "body")
        tube(suit, (0, 0, -0.12), 0.19, 0.36, parent=leg, bevel=0.05, outline=0.036)
        ball(dark, (0.07, 0, -0.38), (0.3, 0.2, 0.16), parent=leg, outline=0.036)
        box(brass, (0.2, 0, -0.42), (0.2, 0.32, 0.1), parent=leg, outline=0.024)
        arm = c.joint("arm%d" % s, (0.02, s * 0.44, 0.22), "body")
        curve(suit, [(0, 0, 0), (0.1, s * 0.2, -0.24), (0.3, s * 0.16, -0.42)], 0.15, [1.1, 1, 0.9], parent=arm, outline=0.036)
        ball(brass, (0.34, s * 0.15, -0.46), 0.14, parent=arm, outline=0.034)
    anchor = c.joint("anchor", (0.38, -0.16, -0.48), "arm-1")
    tube("8f98a8", (0, 0, 0.3), 0.055, 1.1, parent=anchor, outline=0.03)
    torus("8f98a8", (0, 0, -0.32), 0.12, 0.04, (90, 0, 0), parent=anchor, outline=0.026)
    curve("8f98a8", [(-0.42, 0, 0.56), (-0.24, 0, 0.84), (0, 0, 0.92), (0.24, 0, 0.84), (0.42, 0, 0.56)], 0.08, [0.4, 1, 1.2, 1, 0.4], parent=anchor, outline=0.034)

    def animate(pose, f):
        s, k = cycle(f)
        if pose == "idle": c.set("body", dz=0.02 * s); c.set("head", ry=3 * k); c.set("hose", ry=6 * s); c.set("arm-1", ry=-4 * s); c.set("arm1", ry=5 * s)
        elif pose == "move":
            c.set("body", dz=0.05 * abs(k), ry=6); c.set("head", ry=-3 * s); c.set("hose", ry=12 * s)
            for g in (-1, 1): c.set("leg%d" % g, ry=30 * s * g, dz=0.05 * max(0, k * g)); c.set("arm%d" % g, ry=-16 * s * g)
        elif pose == "windup": c.set("body", ry=-14); c.set("arm-1", ry=-118); c.set("arm1", ry=-30); c.set("leg1", ry=16); c.set("leg-1", ry=-14)
        elif pose == "attack": c.set("body", ry=20, dx=0.1); c.set("arm-1", ry=34); c.set("arm1", ry=30); c.set("leg1", ry=-26); c.set("leg-1", ry=20); c.set("hose", ry=-24)
        elif pose == "hit": c.set("body", ry=-20); c.set("head", ry=-16); c.set("arm-1", ry=-30); c.set("arm1", ry=-46); c.set("hose", ry=20)
        else: c.set("body", ry=80, dz=-0.52, dx=-0.3); c.set("head", ry=14, dz=0.12); c.set("arm-1", ry=-60); c.set("arm1", ry=-20)
    return dict(ortho=3.1, animate=animate, yaw=-36)


def madame_nacre(c):
    """The grandest clam of the bay. What she closes on, she keeps."""
    shell, rim, flesh, pearl, gold = "b48fe0", "f0dcff", "ff9fb8", "f5f6ff", "ffd35f"
    low = c.joint("low", (0, 0, 0.5))
    ball(shell, (0, 0, 0), (1.28, 1.2, 0.5), parent=low, outline=0.055)
    ball(flesh, (0.04, 0, 0.14), (1.12, 1.04, 0.44), parent=low, outline=0.03)
    for i in range(9):
        t = math.radians(-80 + i * 20); x, y = math.cos(t), math.sin(t)
        ball(rim, (x * 1.18, y * 1.12, 0.12), (0.26, 0.24, 0.22), parent=low, outline=0.036)
        curve(rim, [(x * 0.5, y * 0.5, -0.44), (x * 1.0, y * 0.95, -0.3), (x * 1.22, y * 1.14, 0.0)], 0.045, parent=low, outline=0)
    for x, y, z, r in ((-0.9, -0.7, -0.2, 0.16), (-0.5, -0.98, -0.28, 0.12), (0.5, -1.0, -0.3, 0.13)): cone("d9c9a8", (x, y, z), r, r * 0.5, r * 1.3, (40, 0, 0), parent=low, outline=0.024)
    lady = c.joint("lady", (0.0, 0, 0.36), "low")
    ball(pearl, (0, 0, 0.42), (0.56, 0.54, 0.54), parent=lady, outline=0.046)
    ball("ffe3f0", (-0.16, -0.24, 0.62), (0.2, 0.16, 0.14), parent=lady, outline=0, flat=True)
    curve(gold, [(-0.26, -0.3, 0.86), (-0.3, 0, 0.98), (-0.26, 0.3, 0.86)], 0.05, parent=lady, outline=0.026)
    for y, h in ((-0.26, 0.26), (0, 0.4), (0.26, 0.26)): cone(gold, (-0.26, y, 0.96 + h * 0.4), 0.1, 0.0, h, parent=lady, outline=0.028); ball("ff7f9f", (-0.26, y, 0.99 + h * 0.9), 0.055, parent=lady, outline=0.016, flat=True)
    c.eye_pair(lady, 0.5, 0.46, 0.2, 0.11, iris="6a3f7f", tilt=8)
    for s in (-1, 1): curve("6a3f7f", [(0.52, s * 0.14, 0.62), (0.5, s * 0.24, 0.66), (0.44, s * 0.33, 0.62)], 0.022, parent=lady, outline=0, flat=True); ball("ffa8c4", (0.48, s * 0.33, 0.3), (0.03, 0.07, 0.045), parent=lady, outline=0, flat=True)
    ball("e8577f", (0.55, 0, 0.26), (0.04, 0.07, 0.045), parent=lady, outline=0, flat=True)
    for s in (-1, 1):
        arm = c.joint("arm%d" % s, (0.1, s * 0.56, 0.2), "lady")
        curve(flesh, [(0, 0, 0), (0.26, s * 0.3, -0.06), (0.46, s * 0.42, 0.24), (0.7, s * 0.36, 0.36)], 0.12, [1.2, 1, 0.8, 0.25], parent=arm, outline=0.034)
    fan = c.joint("fan", (0.7, 0.38, 0.36), "arm1")
    extrude("8fe0e0", [(0, 0)] + [(math.sin(math.radians(a)) * (0.52 if i % 2 else 0.46), math.cos(math.radians(a)) * (0.52 if i % 2 else 0.46)) for i, a in enumerate(range(-60, 61, 12))], 0.05, (0, 0, 0), (0, 20, 60), parent=fan, outline=0.03, bevel=0.012)
    lid = c.joint("lid", (-1.08, 0, 0.2), "low")
    ball(shell, (0.36, 0, 1.02), (0.42, 1.24, 1.16), (0, -14, 0), parent=lid, outline=0.055)
    ball("ffd9ec", (0.46, 0, 1.0), (0.36, 1.08, 1.0), (0, -14, 0), parent=lid, outline=0)
    for i in range(9):
        t = math.radians(-80 + i * 20); y, z = math.sin(t), math.cos(t)
        ball(rim, (0.44 - z * 0.24, y * 1.18, 1.02 + z * 1.12), (0.24, 0.26, 0.24), parent=lid, outline=0.036)
        curve(rim, [(0.72, y * 0.3, 0.7), (0.72 - z * 0.1, y * 0.72, 0.98 + z * 0.55), (0.6 - z * 0.22, y * 1.08, 1.02 + z * 0.98)], 0.03, parent=lid, outline=0)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            c.set("lid", ry=-4 + 4 * s); c.set("lady", dz=0.03 * k, ry=2 * s); c.set("fan", rx=16 * k); [c.set("arm%d" % g, ry=-7 * k * g) for g in (-1, 1)]
            if pose == "move": c.set("low", dz=0.1 * abs(s), ry=-4 * s)
        elif pose == "windup": c.set("lid", ry=-22); c.set("lady", dz=0.12, ry=-8); [c.set("arm%d" % g, ry=-60) for g in (-1, 1)]; c.set("fan", rx=-40)
        elif pose == "attack": c.set("lid", ry=26); c.set("lady", ry=12, dz=-0.06); [c.set("arm%d" % g, ry=16, dx=0.1) for g in (-1, 1)]; c.set("fan", rx=30); c.set("low", ry=5)
        elif pose == "hit": c.set("lid", ry=14); c.set("lady", ry=-16, dz=-0.1); [c.set("arm%d" % g, ry=-26) for g in (-1, 1)]
        else: c.set("lid", ry=58); c.set("lady", dz=-0.34); c.set("low", dz=-0.1, ry=4)
    return dict(ortho=4.9, animate=animate, world=288, size=384, yaw=-32)


def lethea(c):
    """The oldest whale. She carries a lighthouse, and has forgotten whom it was for."""
    skin, belly, light, stone, red = "3f5f9f", "d5e6f5", "fff0a0", "f5efe4", "e0605a"
    body = c.joint("body", (0, 0, 1.3))
    ball(skin, (0.1, 0, 0), (1.42, 0.86, 0.84), parent=body, outline=0.06)
    ball(skin, (0.86, 0, -0.06), (0.86, 0.8, 0.72), parent=body, outline=0.05)
    ball(belly, (0.7, 0, -0.34), (1.0, 0.74, 0.5), parent=body, outline=0)
    for i in range(6): curve("a8c4de", [(1.5 - i * 0.02, -0.2 - i * 0.1, -0.34 + i * 0.035), (0.8, -0.34 - i * 0.09, -0.62 + i * 0.07), (0.0, -0.3 - i * 0.09, -0.62 + i * 0.07)], 0.022, parent=body, outline=0)
    for x, y, z, r in ((-0.5, -0.66, 0.36, 0.09), (-0.28, -0.74, 0.18, 0.07), (-0.72, -0.6, 0.1, 0.1), (0.3, -0.76, 0.3, 0.06), (1.2, -0.52, 0.34, 0.08), (1.4, -0.36, 0.42, 0.06)): torus("d9c9a8", (x, y, z), r, r * 0.5, (70, 0, 0), parent=body, outline=0.018)
    for x, y, z, r in ((-0.1, -0.8, 0.02, 0.05), (-0.4, -0.78, -0.14, 0.06), (0.2, -0.84, -0.02, 0.045), (-0.8, -0.62, -0.18, 0.05), (0.02, -0.76, 0.34, 0.04)): extrude("9fe8ff", star_points(r * 1.8, r * 0.7, 4), 0.02, (x, y - 0.06, z), parent=body, outline=0, bevel=0, flat=True)
    jaw = c.joint("jaw", (0.5, 0, -0.32), "body")
    ball(belly, (0.52, 0, -0.1), (0.72, 0.62, 0.24), parent=jaw, outline=0.044)
    c.eye_pair(body, 1.24, 0.04, 0.6, 0.13, iris="ffe9a0", tilt=0)
    for s in (-1, 1):
        curve("2f4a80", [(1.08, s * 0.72, 0.28), (1.3, s * 0.68, 0.34), (1.46, s * 0.56, 0.26)], 0.05, [0.4, 1, 0.4], parent=body, outline=0.02)
        fin = c.joint("fin%d" % s, (0.24, s * 0.66, -0.4), "body")
        extrude(skin, [(-0.3, 0), (0.34, 0), (0.12, 0.6), (-0.4, 1.04), (-0.5, 0.62)], 0.12, (0, 0, 0), (s * -112, 0, 0), parent=fin, outline=0.045, bevel=0.035)
    tail = c.joint("tail", (-1.14, 0, 0.06), "body")
    curve(skin, [(0.3, 0, 0), (-0.3, 0, 0.12), (-0.8, 0, 0.5), (-0.98, 0, 0.9)], 0.42, [1.35, 1.0, 0.6, 0.36], parent=tail, outline=0.055)
    fluke = c.joint("fluke", (-1.0, 0, 0.94), "tail")
    for s in (-1, 1): extrude(skin, [(-0.2, 0), (0.24, 0), (0.3, 0.5), (-0.12, 0.98), (-0.3, 0.5)], 0.12, (0, 0, 0), (s * -80, -20, 0), parent=fluke, outline=0.045, bevel=0.035)
    house = c.joint("house", (-0.12, 0, 0.72), "body")
    for x, y, r in ((-0.36, -0.2, 0.3), (0.36, -0.16, 0.28), (0.02, -0.36, 0.3), (0, 0.2, 0.36)): ball("6fae7a", (x, y, 0.02), (r * 1.2, r, r * 0.5), parent=house, outline=0.034)
    cone(stone, (0, 0, 0.56), 0.33, 0.22, 1.1, parent=house, bevel=0.03, outline=0.042)
    for z, r in ((0.32, 0.31), (0.78, 0.262)): tube(red, (0, 0, z), r, 0.2, parent=house, bevel=0.02, outline=0)
    box("5a3f4f", (0.3, -0.08, 0.14), (0.06, 0.16, 0.28), parent=house, outline=0.02)
    tube("5a6a8f", (0, 0, 1.12), 0.32, 0.08, parent=house, outline=0.032)
    lamp = c.joint("lamp", (0, 0, 1.32), "house")
    ball(light, (0, 0, 0), (0.2, 0.2, 0.2), parent=lamp, outline=0.028, flat=True)
    for a in range(45, 360, 90): tube("5a6a8f", (math.cos(math.radians(a)) * 0.23, math.sin(math.radians(a)) * 0.23, 1.32), 0.025, 0.34, parent=house, outline=0.012)
    cone(red, (0, 0, 1.64), 0.34, 0.0, 0.34, parent=house, outline=0.036)
    ball("ffd35f", (0, 0, 1.84), 0.06, parent=house, outline=0.02)

    def animate(pose, f):
        s, k = cycle(f)
        if pose in ("idle", "move"):
            a = 1 if pose == "idle" else 1.9
            c.set("body", dz=0.06 * a * s, ry=1.6 * a * k); c.set("tail", ry=6 * a * s); c.set("fluke", ry=12 * a * k); c.set("jaw", ry=2 + 2 * s); c.set("lamp", sx=1 + 0.12 * k, sy=1 + 0.12 * k, sz=1 + 0.12 * k)
            [c.set("fin%d" % g, rx=9 * a * s * g, ry=5 * a * k) for g in (-1, 1)]
        elif pose == "windup": c.set("body", ry=-13, dz=0.12); c.set("tail", ry=-16); c.set("fluke", ry=-24); c.set("jaw", ry=20); [c.set("fin%d" % g, rx=-26 * g) for g in (-1, 1)]; c.set("lamp", sx=1.4, sy=1.4, sz=1.4)
        elif pose == "attack": c.set("body", ry=12, dx=0.16, dz=-0.1); c.set("tail", ry=18); c.set("fluke", ry=30); c.set("jaw", ry=26); [c.set("fin%d" % g, rx=24 * g) for g in (-1, 1)]; c.set("lamp", sx=1.3, sy=1.3, sz=1.3)
        elif pose == "hit": c.set("body", ry=-8, dx=-0.1); c.set("tail", ry=12); c.set("jaw", ry=12); c.set("house", ry=-6); [c.set("fin%d" % g, rx=-14 * g) for g in (-1, 1)]
        else: c.set("body", ry=7, dz=-0.44); c.set("tail", ry=-24); c.set("fluke", ry=-20); c.set("jaw", ry=3); c.set("house", ry=5); c.set("lamp", sx=0.7, sy=0.7, sz=0.7); [c.set("fin%d" % g, rx=20 * g) for g in (-1, 1)]
    return dict(ortho=5.5, animate=animate, world=380, size=384, yaw=-30)


CREATURES = {f.__name__: f for f in (mossling, pip_boar, capshroom, honey_wasp, coal_mite, clay_golem, lantern_wisp, reed_wraith, old_tusker, grandmother_oak,
                                    bog_toad, mire_snapper, gloom_moth, mire_shaman, frost_hare, drift_yeti, glacier_owl, rime_sentinel, tidemother, aurora_king,
                                    dune_skitter, dust_djinn, cinder_imp, cloud_ram, kite_spirit, storm_cogling, rune_tablet, hollow_armor, star_gargoyle,
                                    sunback, nimbus, stargazer, sand_strider, grey_wolf,
                                    glow_fawn, bramble_knight, chimebloom, owlbear, prism_dragonfly, the_unchosen, nidra, aurelion, heart_ward, root_snare,
                                    teapot_hermit, lampshade_jelly, sock_eel, letter_ray, hollow_diver, madame_nacre, lethea, tide_seahorse)}


def build(name, out):
    # Built twice: once to learn the frame size, once inside the configured scene.
    reset((8, 8), 1, 0)
    size = CREATURES[name](Creature())
    ortho, frame = size["ortho"], size.get("size", 160)
    # The feet line sits 7.8% of the frame above its bottom edge, like the hero rig.
    reset((frame, frame), ortho, ortho * 0.422, samples=14, pitch=8)
    creature = Creature()
    spec = CREATURES[name](creature)
    save_blend(name)
    sheet = Image.new("RGBA", (frame * COLUMNS, frame * ROWS))
    with tempfile.TemporaryDirectory() as temp:
        for index, pose in enumerate(POSES):
            for joint in creature.joints:
                creature.set(joint)
            creature.joints["root"].rotation_euler = (0, 0, math.radians(spec.get("yaw", -38)))
            creature.show_eyes("shut" if pose in ("hit", "dead") else "open")
            spec["animate"](pose, index % 4)
            path = os.path.join(temp, "f.png")
            render(path)
            with Image.open(path) as image:
                sheet.paste(image, ((index % COLUMNS) * frame, (index // COLUMNS) * frame))
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, name + ".png"), optimize=True)
    print("rendered", name, flush=True)
    return {"world": spec.get("world", round(ortho * 32))}


if __name__ == "__main__":
    folder, names = sys.argv[1], sys.argv[2:] or list(CREATURES)
    for creature_name in names:
        entry = build(creature_name, folder)
        with open(os.path.join(folder, creature_name + ".part.json"), "w") as part:
            json.dump(entry, part)
    manifest = {}
    for file in sorted(os.listdir(folder)):
        if file.endswith(".part.json") and len(names) == len(CREATURES):
            with open(os.path.join(folder, file)) as part:
                manifest[file[:-10]] = json.load(part)
            os.remove(os.path.join(folder, file))
    if manifest:
        with open(os.path.join(folder, "manifest.json"), "w") as target:
            json.dump(manifest, target, indent=2)
