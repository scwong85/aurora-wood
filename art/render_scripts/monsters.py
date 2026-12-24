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


CREATURES = {f.__name__: f for f in (mossling, pip_boar, capshroom, honey_wasp, coal_mite, clay_golem, lantern_wisp, reed_wraith, old_tusker, grandmother_oak,
                                    bog_toad, mire_snapper, gloom_moth, mire_shaman, frost_hare, drift_yeti, glacier_owl, rime_sentinel, tidemother, aurora_king)}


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
