"""Renders the chibi hero: every paper-doll part x every animation frame, from one rig and camera.

Usage: python hero.py OUT_DIR [part ...]
Parts are the body, face, hair and clothes; gear.py renders hats, capes, shields and weapons.
Each part becomes OUT_DIR/<part>.png, an 8x12 sheet of 160 px frames, except the face: see hero_face.py. The body is a holdout
while other parts render, so parts hide correctly behind limbs yet stack in any combination.
"""
import math
import os
import sys
import tempfile

import bpy
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gear_wear  # noqa: E402
import costumes  # noqa: E402,F401  adds its designs to gear_wear
from hero_face import TURN, build_face, render_faces  # noqa: E402
from toon import ball, cone, curve, empty, finish, pack, render, reset, save_blend, torus, tube  # noqa: E402

FRAME = 160
COLUMNS, ROWS = 8, 12
ORTHO = 3.125  # world units per frame; 1 unit = 32 game px at 0.625 scale
NEUTRAL = "f2efe9"  # near-white, tinted in the engine
GEAR = ["top", "bottom", "shoes", "gloves"]  # clothes bend with the limbs; gear.py renders the rigid pieces

# ---- Poses -----------------------------------------------------------------------------------
# Angles in degrees. arm/leg: swing forward positive. r = near (weapon) side, l = far side.
# aim: pitch of the held weapon above horizontal, independent of the arm (bows stand upright at 90)
BASE = dict(bob=0, lean=0, head=0, arm_r=12, arm_l=-8, out_r=14, out_l=14, elbow_r=22, elbow_l=20, leg_r=0, leg_l=0,
            knee_r=0, knee_l=0, aim=22, reach=0, turn=0, roll=0, eyes="calm", x=0,
            yaw=0)  # yaw: extra turn around the vertical axis, for spins and twists


def pose(**kw):
    return {**BASE, **kw}


FRAMES = [
    # idle 0-2
    pose(), pose(bob=-0.012, arm_r=14, arm_l=-6), pose(bob=-0.028, arm_r=17, arm_l=-4, head=2),
    # walk 3-6
    pose(leg_r=34, leg_l=-32, knee_l=18, arm_r=-28, arm_l=34, lean=5), pose(bob=0.035, leg_r=4, leg_l=6, knee_l=42, arm_r=6, arm_l=2, lean=5),
    pose(leg_r=-32, leg_l=34, knee_r=18, arm_r=38, arm_l=-30, lean=5), pose(bob=0.035, leg_r=6, leg_l=4, knee_r=42, arm_r=8, arm_l=0, lean=5),
    # jump 7, crouch 8
    pose(aim=40, bob=0.05, leg_r=38, leg_l=-18, knee_r=58, knee_l=40, arm_r=72, arm_l=-52, out_r=30, out_l=30),
    pose(bob=-0.2, leg_r=62, leg_l=52, knee_r=100, knee_l=96, lean=16, arm_r=34, arm_l=20, head=-8),
    # climb 9-10 (back view)
    pose(turn=1, arm_r=160, arm_l=118, elbow_r=18, elbow_l=40, leg_r=20, leg_l=48, knee_r=30, knee_l=64, out_r=8, out_l=8),
    pose(turn=1, arm_r=118, arm_l=160, elbow_r=40, elbow_l=18, leg_r=48, leg_l=20, knee_r=64, knee_l=30, out_r=8, out_l=8),
    # swing 11-14
    pose(arm_r=172, elbow_r=30, out_r=24, aim=148, lean=-9, leg_r=-10, leg_l=14, arm_l=26), pose(arm_r=128, elbow_r=14, out_r=20, aim=74, lean=7, leg_r=20, leg_l=-18, arm_l=-10, eyes="fierce"),
    pose(arm_r=66, elbow_r=6, out_r=18, aim=-4, reach=0.12, lean=17, leg_r=32, leg_l=-28, arm_l=-34, eyes="fierce", x=0.05), pose(arm_r=34, elbow_r=10, aim=-38, lean=12, leg_r=26, leg_l=-22, arm_l=-28, eyes="fierce", x=0.04),
    # stab 15-18
    pose(arm_r=-40, elbow_r=92, out_r=24, aim=8, lean=-6, leg_r=-6, leg_l=12, arm_l=40), pose(arm_r=58, elbow_r=30, out_r=20, aim=4, reach=0.08, lean=9, leg_r=24, leg_l=-20, arm_l=-12, eyes="fierce"),
    pose(arm_r=84, elbow_r=0, out_r=16, aim=0, reach=0.2, lean=15, leg_r=36, leg_l=-30, arm_l=-40, eyes="fierce", x=0.07), pose(arm_r=70, elbow_r=14, aim=4, reach=0.12, lean=10, leg_r=28, leg_l=-22, arm_l=-28, x=0.04),
    # shoot 19-22: near hand holds the bow out, far hand draws
    pose(arm_r=64, elbow_r=10, aim=84, reach=0.08, arm_l=70, elbow_l=26, leg_r=16, leg_l=-14), pose(arm_r=88, elbow_r=2, aim=90, reach=0.14, arm_l=78, elbow_l=88, lean=-4, leg_r=18, leg_l=-18, eyes="fierce"),
    pose(arm_r=90, elbow_r=0, aim=90, reach=0.16, arm_l=20, elbow_l=96, lean=-6, leg_r=20, leg_l=-20, eyes="fierce"), pose(arm_r=84, elbow_r=4, aim=86, reach=0.12, arm_l=-6, elbow_l=60, lean=-3, leg_r=18, leg_l=-16),
    # cast 23-26
    pose(arm_r=60, elbow_r=64, aim=80, arm_l=50, elbow_l=64, lean=-4), pose(bob=0.03, arm_r=140, elbow_r=22, out_r=26, aim=105, arm_l=120, elbow_l=26, lean=-7, head=-6),
    pose(arm_r=96, elbow_r=4, out_r=20, aim=26, reach=0.16, arm_l=84, elbow_l=8, lean=12, leg_r=22, leg_l=-20, eyes="fierce", x=0.04), pose(arm_r=80, elbow_r=12, aim=32, reach=0.1, arm_l=66, elbow_l=18, lean=7, leg_r=16, leg_l=-14),
    # hit 27
    pose(arm_r=-42, arm_l=-52, out_r=34, out_l=34, aim=-40, lean=-19, head=-12, leg_r=26, leg_l=10, eyes="hurt", x=-0.05),
    # death 28-31
    pose(lean=-14, head=-10, arm_r=-30, arm_l=-36, eyes="hurt", bob=-0.04, leg_r=20, aim=-20), pose(roll=-38, arm_r=-46, arm_l=-60, eyes="out", leg_r=22, leg_l=8, bob=0.02, aim=-10),
    pose(roll=-72, arm_r=-58, arm_l=-70, eyes="out", leg_r=16, leg_l=4, aim=10), pose(roll=-88, arm_r=-64, arm_l=-80, out_r=30, eyes="out", leg_r=8, leg_l=-2, bob=-0.02, aim=20),
    # Gestures: 5 frames each. Two wind up, the third is the hit, the last two follow through.
    # smash 32-36: weapon far behind the head, then all the way down
    pose(arm_r=188, elbow_r=40, out_r=14, aim=178, lean=-16, head=-6, arm_l=150, elbow_l=40, leg_r=-6, leg_l=16, bob=0.02, eyes="fierce"),
    pose(arm_r=186, elbow_r=16, out_r=12, aim=128, lean=-8, arm_l=160, elbow_l=20, leg_r=14, leg_l=-6, bob=0.1, eyes="fierce"),
    pose(arm_r=62, elbow_r=4, out_r=10, aim=-28, reach=0.12, lean=30, arm_l=56, elbow_l=14, leg_r=48, leg_l=-34, knee_r=44, bob=-0.1, x=0.07, eyes="shout"),
    pose(arm_r=48, elbow_r=4, out_r=10, aim=-42, reach=0.1, lean=34, arm_l=44, elbow_l=14, leg_r=54, leg_l=-36, knee_r=56, bob=-0.14, x=0.07, eyes="shout"),
    pose(arm_r=36, elbow_r=10, aim=-20, lean=18, arm_l=20, leg_r=30, leg_l=-20, knee_r=24, bob=-0.06, x=0.04),
    # spin 37-41: one full turn with the blade held out
    pose(yaw=50, arm_r=30, elbow_r=30, out_r=40, aim=6, lean=4, arm_l=30, out_l=30, leg_r=20, leg_l=-16, bob=-0.05, eyes="fierce"),
    pose(yaw=-30, arm_r=60, elbow_r=6, out_r=66, aim=2, lean=8, arm_l=-20, out_l=60, leg_r=24, leg_l=-24, bob=-0.03, eyes="shout"),
    pose(yaw=-120, arm_r=60, elbow_r=4, out_r=74, aim=2, lean=8, arm_l=-10, out_l=70, leg_r=10, leg_l=-26, knee_l=30, eyes="shout"),
    pose(yaw=-210, arm_r=60, elbow_r=4, out_r=74, aim=2, lean=8, arm_l=-10, out_l=70, leg_r=-16, leg_l=22, knee_r=30, eyes="fierce"),
    pose(yaw=-330, arm_r=70, elbow_r=6, out_r=50, aim=-4, lean=10, arm_l=-30, out_l=40, leg_r=28, leg_l=-24, bob=-0.04, eyes="shout"),
    # rise 42-46: from a crouch to a climbing cut
    pose(arm_r=-46, elbow_r=8, out_r=22, aim=-128, lean=26, head=-6, arm_l=40, leg_r=50, leg_l=-24, knee_r=76, knee_l=20, bob=-0.17, eyes="fierce"),
    pose(arm_r=10, elbow_r=6, out_r=22, aim=-62, lean=20, arm_l=20, leg_r=46, leg_l=-24, knee_r=60, bob=-0.12, x=0.03, eyes="fierce"),
    pose(arm_r=112, elbow_r=4, out_r=18, aim=42, reach=0.12, lean=-2, arm_l=-30, leg_r=20, leg_l=-24, bob=0.07, x=0.05, eyes="shout"),
    pose(arm_r=168, elbow_r=6, out_r=18, aim=104, reach=0.06, lean=-14, head=-8, arm_l=-46, out_l=30, leg_r=30, leg_l=-14, knee_r=46, bob=0.13, x=0.04, eyes="shout"),
    pose(arm_r=150, elbow_r=16, aim=112, lean=-8, arm_l=-24, leg_r=12, leg_l=-10, knee_r=16, bob=0.05),
    # draw 47-51: blade sheathed at the hip, then one long cut
    pose(yaw=24, arm_r=-34, elbow_r=60, out_r=8, aim=-166, lean=24, head=6, arm_l=26, elbow_l=70, leg_r=40, leg_l=-34, knee_r=52, bob=-0.13, eyes="shut"),
    pose(yaw=30, arm_r=-38, elbow_r=64, out_r=8, aim=-170, lean=30, head=8, arm_l=30, elbow_l=74, leg_r=46, leg_l=-38, knee_r=60, bob=-0.17, x=-0.03, eyes="fierce"),
    pose(yaw=26, arm_r=92, elbow_r=0, out_r=6, aim=4, reach=0.2, lean=20, arm_l=-54, out_l=34, leg_r=52, leg_l=-44, knee_r=40, bob=-0.12, x=0.1, eyes="shout"),
    pose(yaw=30, arm_r=104, elbow_r=0, out_r=8, aim=16, reach=0.16, lean=16, arm_l=-58, out_l=36, leg_r=52, leg_l=-44, knee_r=42, bob=-0.12, x=0.1, eyes="shut"),
    pose(yaw=16, arm_r=60, elbow_r=20, out_r=14, aim=-34, lean=8, arm_l=-30, leg_r=34, leg_l=-28, knee_r=20, bob=-0.05, x=0.06, eyes="shut"),
    # flurry 52-56: alternating thrusts
    pose(arm_r=-30, elbow_r=96, out_r=26, aim=14, lean=4, leg_r=20, leg_l=-14, arm_l=60, elbow_l=40, bob=-0.05, eyes="fierce"),
    pose(arm_r=100, elbow_r=0, aim=20, reach=0.2, lean=14, leg_r=36, leg_l=-28, arm_l=-30, x=0.05, bob=-0.04, eyes="fierce"),
    pose(arm_r=10, elbow_r=80, out_r=26, aim=2, lean=8, leg_r=30, leg_l=-24, arm_l=80, elbow_l=10, x=0.03, bob=-0.05, eyes="fierce"),
    pose(arm_r=84, elbow_r=0, aim=-2, reach=0.24, lean=20, leg_r=42, leg_l=-34, arm_l=-40, x=0.08, bob=-0.07, eyes="shout"),
    pose(arm_r=64, elbow_r=0, aim=-22, reach=0.2, lean=22, leg_r=40, leg_l=-32, arm_l=-36, x=0.07, bob=-0.07, eyes="shout"),
    # dive 57-61: tucked in the air, weapon first
    pose(arm_r=170, elbow_r=30, aim=60, lean=-14, arm_l=150, leg_r=60, leg_l=30, knee_r=96, knee_l=80, bob=0.12, eyes="fierce"),
    pose(arm_r=150, elbow_r=40, aim=-60, lean=10, arm_l=120, elbow_l=40, leg_r=70, leg_l=50, knee_r=110, knee_l=100, bob=0.17, eyes="fierce"),
    pose(arm_r=70, elbow_r=10, aim=-66, reach=0.12, lean=36, arm_l=50, elbow_l=20, leg_r=10, leg_l=-34, knee_r=60, knee_l=50, bob=0.06, x=0.04, eyes="shout"),
    pose(arm_r=52, elbow_r=10, aim=-72, reach=0.1, lean=30, arm_l=40, elbow_l=20, leg_r=62, leg_l=-20, knee_r=96, knee_l=60, bob=-0.2, x=0.04, eyes="shout"),
    pose(arm_r=44, elbow_r=20, aim=-50, lean=18, arm_l=20, leg_r=46, leg_l=-14, knee_r=70, knee_l=30, bob=-0.12),
    # pound 62-66: both fists into the ground
    pose(arm_r=172, elbow_r=14, out_r=18, aim=96, arm_l=172, elbow_l=14, out_l=18, lean=-12, head=-10, bob=0.08, leg_r=12, leg_l=-6, eyes="fierce"),
    pose(arm_r=178, elbow_r=30, out_r=18, aim=80, arm_l=178, elbow_l=30, out_l=18, lean=-18, head=-10, bob=0.13, leg_r=30, leg_l=20, knee_r=50, knee_l=60, eyes="fierce"),
    pose(arm_r=34, elbow_r=0, out_r=22, aim=-70, reach=0.1, arm_l=34, elbow_l=0, out_l=22, lean=40, head=-14, leg_r=66, leg_l=-10, knee_r=100, knee_l=86, bob=-0.22, eyes="shout"),
    pose(arm_r=30, elbow_r=0, out_r=24, aim=-74, reach=0.1, arm_l=30, elbow_l=0, out_l=24, lean=42, head=-18, leg_r=68, leg_l=-10, knee_r=104, knee_l=90, bob=-0.23, eyes="shout"),
    pose(arm_r=26, elbow_r=10, aim=-50, arm_l=20, lean=24, head=-6, leg_r=52, leg_l=-6, knee_r=76, knee_l=50, bob=-0.14),
    # raise 67-71: weapon to the sky
    pose(arm_r=60, elbow_r=70, aim=70, lean=8, head=6, arm_l=40, elbow_l=70, bob=-0.06, leg_r=20, leg_l=-12, knee_r=26, eyes="shut"),
    pose(arm_r=130, elbow_r=40, aim=84, lean=0, arm_l=20, elbow_l=40, bob=0.0, leg_r=12, leg_l=-12, eyes="shut"),
    pose(arm_r=176, elbow_r=2, out_r=10, aim=92, lean=-8, head=-14, arm_l=-36, out_l=40, bob=0.07, leg_r=16, leg_l=-18, eyes="shout"),
    pose(arm_r=178, elbow_r=0, out_r=10, aim=90, lean=-10, head=-16, arm_l=-44, out_l=46, bob=0.08, leg_r=18, leg_l=-20, eyes="shout"),
    pose(arm_r=150, elbow_r=20, aim=84, lean=-4, head=-6, arm_l=-20, out_l=26, bob=0.02, leg_r=10, leg_l=-10),
    # blast 72-76: gather at the hip, push out with both hands
    pose(yaw=26, arm_r=-10, elbow_r=84, aim=30, lean=6, arm_l=10, elbow_l=92, leg_r=30, leg_l=-26, knee_r=30, bob=-0.08, eyes="shut"),
    pose(yaw=34, arm_r=-20, elbow_r=92, aim=20, lean=2, arm_l=0, elbow_l=100, leg_r=32, leg_l=-30, knee_r=36, bob=-0.1, x=-0.02, eyes="fierce"),
    pose(arm_r=92, elbow_r=0, out_r=6, aim=8, reach=0.2, lean=18, arm_l=92, elbow_l=0, out_l=6, leg_r=44, leg_l=-40, knee_r=26, bob=-0.07, x=0.06, eyes="shout"),
    pose(arm_r=98, elbow_r=0, out_r=8, aim=14, reach=0.16, lean=10, arm_l=98, elbow_l=0, out_l=8, leg_r=42, leg_l=-42, knee_r=22, bob=-0.05, x=0.0, eyes="shout"),
    pose(arm_r=70, elbow_r=24, aim=24, reach=0.06, lean=6, arm_l=60, elbow_l=30, leg_r=24, leg_l=-22, bob=-0.02),
    # rapid 77-81: draw and loose twice
    pose(arm_r=88, elbow_r=2, aim=92, reach=0.14, arm_l=80, elbow_l=88, lean=2, leg_r=26, leg_l=-24, bob=-0.04, eyes="fierce"),
    pose(arm_r=92, elbow_r=0, aim=94, reach=0.18, arm_l=14, elbow_l=100, lean=-4, leg_r=26, leg_l=-26, bob=-0.04, eyes="fierce"),
    pose(arm_r=86, elbow_r=2, aim=88, reach=0.12, arm_l=84, elbow_l=80, lean=2, leg_r=28, leg_l=-26, bob=-0.05, eyes="fierce"),
    pose(arm_r=94, elbow_r=0, aim=96, reach=0.18, arm_l=6, elbow_l=100, lean=-8, leg_r=26, leg_l=-28, bob=-0.03, x=-0.02, eyes="fierce"),
    pose(arm_r=84, elbow_r=4, aim=88, reach=0.12, arm_l=-10, elbow_l=60, lean=-3, leg_r=22, leg_l=-20, bob=-0.02),
    # kneel 82-86: one knee down for a heavy shot
    pose(arm_r=60, elbow_r=30, aim=70, arm_l=60, elbow_l=50, lean=10, leg_r=60, leg_l=-10, knee_r=86, knee_l=80, bob=-0.2, eyes="fierce"),
    pose(arm_r=90, elbow_r=0, aim=90, reach=0.14, arm_l=30, elbow_l=100, lean=4, head=6, leg_r=70, leg_l=-10, knee_r=96, knee_l=92, bob=-0.24, eyes="fierce"),
    pose(arm_r=104, elbow_r=0, aim=106, reach=0.02, arm_l=-6, elbow_l=80, lean=-12, leg_r=70, leg_l=-14, knee_r=90, knee_l=92, bob=-0.22, x=-0.05, eyes="fierce"),
    pose(arm_r=98, elbow_r=0, aim=100, reach=0.08, arm_l=-16, elbow_l=60, lean=-6, leg_r=70, leg_l=-12, knee_r=94, knee_l=92, bob=-0.23, x=-0.04, eyes="fierce"),
    pose(arm_r=70, elbow_r=20, aim=84, arm_l=10, elbow_l=40, lean=4, leg_r=50, leg_l=-8, knee_r=66, knee_l=50, bob=-0.13),
    # cross 87-91: arms crossed, then thrown open in a dash
    pose(arm_r=70, elbow_r=80, out_r=-14, aim=120, arm_l=70, elbow_l=80, out_l=-14, lean=20, leg_r=50, leg_l=-30, knee_r=64, bob=-0.15, eyes="shut"),
    pose(arm_r=66, elbow_r=90, out_r=-16, aim=130, arm_l=66, elbow_l=90, out_l=-16, lean=28, leg_r=54, leg_l=-34, knee_r=70, bob=-0.18, x=-0.02, eyes="fierce"),
    pose(arm_r=60, elbow_r=0, out_r=54, aim=-8, reach=0.12, arm_l=30, out_l=70, lean=34, leg_r=60, leg_l=-54, knee_l=20, bob=-0.1, x=0.1, eyes="shout"),
    pose(arm_r=30, elbow_r=0, out_r=60, aim=-24, arm_l=0, out_l=76, lean=30, leg_r=56, leg_l=-50, knee_l=26, bob=-0.1, x=0.1, eyes="shout"),
    pose(arm_r=20, elbow_r=16, out_r=30, aim=-10, arm_l=-6, out_l=40, lean=16, leg_r=34, leg_l=-28, knee_r=20, bob=-0.06, x=0.05),
    # back 92-95: the return stroke of a combo (4 frames)
    pose(yaw=20, arm_r=20, elbow_r=60, out_r=0, aim=-150, lean=14, arm_l=40, elbow_l=50, leg_r=26, leg_l=-22, bob=-0.05, eyes="fierce"),
    pose(yaw=14, arm_r=74, elbow_r=6, out_r=30, aim=-20, reach=0.12, lean=14, arm_l=-20, leg_r=36, leg_l=-28, bob=-0.05, x=0.05, eyes="fierce"),
    pose(yaw=22, arm_r=108, elbow_r=0, out_r=14, aim=34, reach=0.1, lean=6, arm_l=-44, out_l=30, leg_r=34, leg_l=-30, x=0.05, eyes="fierce"),
    pose(yaw=14, arm_r=110, elbow_r=14, out_r=14, aim=62, lean=2, arm_l=-26, leg_r=22, leg_l=-18, x=0.02),
]
assert len(FRAMES) == COLUMNS * ROWS


class Rig:
    """Empties as joints. Meshes are parented to joints; `parts` groups them by layer."""

    def __init__(self):
        self.root = empty("root")
        self.hips = empty("hips", (0, 0, 0.58), self.root)
        self.chest = empty("chest", (0, 0, 0.30), self.hips)
        self.head = empty("head", (0, 0, 0.17), self.chest)
        self.arm, self.fore, self.hand, self.leg, self.shin = {}, {}, {}, {}, {}
        for side, sign in (("r", -1), ("l", 1)):  # near side faces the camera (-Y before the turn)
            self.arm[side] = empty("arm_" + side, (0, sign * 0.215, 0.06), self.chest)
            self.fore[side] = empty("fore_" + side, (0, 0, -0.17), self.arm[side])
            self.hand[side] = empty("hand_" + side, (0, 0, -0.17), self.fore[side])
            self.leg[side] = empty("leg_" + side, (0, sign * 0.115, 0.0), self.hips)
            self.shin[side] = empty("shin_" + side, (0, 0, -0.26), self.leg[side])
        self.hair = empty("hair", (0, 0, 0), self.head)  # hair turns with the face, a little towards the camera
        self.parts = {}
        self.faces = {}  # expression: its objects, see hero_face.py

    def add(self, part, *objects):
        self.parts.setdefault(part, []).extend(objects)

    def apply(self, p):
        r = math.radians
        self.root.location = (p["x"], 0, 0)
        # The rig faces +X; turn it a little toward the camera for a three-quarter view.
        yaw = (-40 if not p["turn"] else 90) + p["yaw"]
        self.root.rotation_mode = "ZYX"
        self.root.rotation_euler = (0, 0, r(yaw))
        self.hips.location = (0, 0, 0.58 + p["bob"])
        if p["roll"]:
            # Falling: rotate about the feet, then drop onto the back.
            self.root.rotation_euler = (0, r(p["roll"]), r(yaw))
            self.root.location = (p["x"] + 0.92 * abs(p["roll"]) / 90, 0, 0.36 * abs(p["roll"]) / 90)
        self.chest.rotation_euler = (0, r(p["lean"]), 0)
        self.head.rotation_euler = (0, r(p["head"] - p["lean"] * 0.6), 0 if p["turn"] else r(-8))
        self.hair.rotation_euler = (0, 0, 0 if p["turn"] else r(TURN))
        # Chibi arms are short, so strikes also slide the shoulder forward.
        self.arm["r"].location = (p["reach"], -0.215, 0.06)
        for side, sign in (("r", -1), ("l", 1)):
            self.arm[side].rotation_euler = (r(sign * p["out_" + side]), r(-p["arm_" + side]), 0)
            self.fore[side].rotation_euler = (0, r(-p["elbow_" + side]), 0)
            self.leg[side].rotation_euler = (0, r(-p["leg_" + side]), 0)
            self.shin[side].rotation_euler = (0, r(p["knee_" + side]), 0)
        # Undo the arm chain so the weapon ends up at the requested pitch.
        self.hand["r"].rotation_euler = (0, r(p["arm_r"] + p["elbow_r"] - p["lean"] - p["aim"]), 0)


def build(rig):
    skin = NEUTRAL  # tinted by skin tone in the engine
    ol = 0.026
    # Body -------------------------------------------------------------------------------
    rig.add("body",
            ball(skin, (0, 0, 0.36), (0.40, 0.43, 0.385), parent=rig.head, outline=ol),
            ball(skin, (0.03, 0, 0.25), (0.355, 0.37, 0.27), parent=rig.head, outline=ol),
            tube(skin, (0, 0, 0.0), 0.09, 0.14, parent=rig.head, outline=ol),
            cone(skin, (0, 0, -0.04), 0.175, 0.15, 0.38, parent=rig.chest, scale=(0.85, 1, 1), outline=ol, bevel=0.05),
            ball(skin, (0, 0, 0.0), (0.155, 0.19, 0.13), parent=rig.hips, outline=ol))
    for side, sign in (("r", -1), ("l", 1)):
        rig.add("body",
                ball(skin, (-0.02, sign * 0.42, 0.33), (0.07, 0.045, 0.085), parent=rig.head, outline=ol),
                cone(skin, (0, 0, -0.085), 0.062, 0.07, 0.20, parent=rig.arm[side], outline=ol, bevel=0.03),
                cone(skin, (0, 0, -0.08), 0.066, 0.062, 0.20, parent=rig.fore[side], outline=ol, bevel=0.03),
                ball(skin, (0, 0, -0.01), 0.088, parent=rig.hand[side], outline=ol),
                cone(skin, (0, 0, -0.13), 0.085, 0.095, 0.28, parent=rig.leg[side], outline=ol, bevel=0.03),
                cone(skin, (0, 0, -0.11), 0.082, 0.085, 0.24, parent=rig.shin[side], outline=ol, bevel=0.03),
                ball(skin, (0.05, 0, -0.245), (0.135, 0.09, 0.075), parent=rig.shin[side], outline=ol))
    build_face(rig)
    # Hair -------------------------------------------------------------------------------
    build_hair(rig, ol)
    gear_wear.build(rig, ol, GEAR)


def _cap(rig, name, ol, grow=1.0):
    """Hair shell: a sphere with the face area cut away, rounded at the temples."""
    obj = ball(NEUTRAL, (-0.03, 0, 0.40), (0.43 * grow, 0.462 * grow, 0.41 * grow), parent=rig.hair, outline=0, segments=56)
    mesh = obj.data
    import bmesh
    edit = bmesh.new()
    edit.from_mesh(mesh)

    def open_face(c):
        hairline = 0.02 - max(0, -c.z) * 0.2 + 0.30 * max(0, c.z + 0.06)
        return c.z < -0.24 or (c.z < 0.13 and c.x > hairline)
    bmesh.ops.delete(edit, geom=[f for f in edit.faces if open_face(f.calc_center_median())], context="FACES")
    edit.to_mesh(mesh)
    edit.free()
    thick = obj.modifiers.new("Thick", "SOLIDIFY")
    thick.thickness = 0.05
    thick.offset = 1
    finish(obj, NEUTRAL, outline=ol, parent=rig.hair)
    rig.add(name, obj)


def _lock(rig, name, points, radius, taper, ol):
    rig.add(name, curve(NEUTRAL, points, radius, taper, parent=rig.hair, outline=ol))


def _temples(rig, name, ol, low, radius=0.06):
    """A tapered lock in front of each ear, down to height `low`."""
    for sign in (-1, 1):
        _lock(rig, name, [(0.08, sign * 0.42, 0.62), (0.10, sign * 0.47, 0.44), (0.06, sign * 0.47, (0.44 + low) / 2), (0.10, sign * 0.43, low)],
              radius, [0.9, 1.15, 0.85, 0.1], ol)


def build_hair(rig, ol):
    # Fringe tips stay above the brows (height 0.45), so every expression can be read.
    def fringe(name, locks, radius=0.085):
        for y, drop, sweep in locks:
            _lock(rig, name, [(0.20, y * 0.45, 0.76), (0.385, y * 0.95, 0.62), (0.425, y * 1.12 + sweep, drop)], radius, [1.0, 1.05, 0.1], ol)
    # 0: short and tousled
    _cap(rig, "hair_0", ol)
    fringe("hair_0", ((-0.29, 0.45, -0.03), (-0.11, 0.48, -0.05), (0.08, 0.49, 0.04), (0.27, 0.46, 0.03)))
    _temples(rig, "hair_0", ol, 0.27, 0.055)
    for y, z, x in ((-0.2, 0.86, -0.1), (0.05, 0.92, -0.05), (0.22, 0.84, -0.15)):
        _lock(rig, "hair_0", [(x * 0.6, y * 0.6, z - 0.16), (x, y, z - 0.02), (x - 0.13, y * 1.35, z + 0.06)], 0.1, [1, 0.85, 0.1], ol)
    for y, z in ((-0.03, 0.72), (-0.24, 0.52), (0.20, 0.50), (-0.10, 0.30), (0.10, 0.28)):  # the back lies in shingles
        _lock(rig, "hair_0", [(-0.33, y * 0.8, z + 0.12), (-0.445, y, z - 0.02), (-0.50, y * 1.2, z - 0.18)], 0.1, [0.7, 1, 0.1], ol)
    # 1: long, falls behind the shoulders
    _cap(rig, "hair_1", ol)
    fringe("hair_1", ((-0.27, 0.46, -0.05), (-0.07, 0.49, -0.05), (0.10, 0.49, 0.04), (0.28, 0.46, 0.04)), 0.09)
    for y in (-0.33, -0.17, 0.0, 0.17, 0.33):
        _lock(rig, "hair_1", [(-0.24, y, 0.5), (-0.40, y * 1.05, 0.2), (-0.36, y * 1.0, -0.16), (-0.30, y * 0.9, -0.36)], 0.12, [1, 1.1, 0.9, 0.15], ol)
    for sign in (-1, 1):
        _lock(rig, "hair_1", [(0.06, sign * 0.42, 0.60), (0.05, sign * 0.48, 0.36), (0.02, sign * 0.46, 0.10), (0.05, sign * 0.38, -0.12)], 0.085, [1, 1.1, 0.95, 0.1], ol)
    # 2: high ponytail
    _cap(rig, "hair_2", ol)
    fringe("hair_2", ((-0.26, 0.45, -0.06), (-0.06, 0.49, -0.07), (0.16, 0.48, 0.06), (0.29, 0.47, 0.02)))
    _temples(rig, "hair_2", ol, 0.12, 0.05)
    rig.add("hair_2", torus("e8d9b8", (-0.36, 0, 0.72), 0.08, 0.035, (0, 50, 0), parent=rig.hair, outline=ol))
    _lock(rig, "hair_2", [(-0.30, 0, 0.70), (-0.58, 0, 0.86), (-0.84, 0, 0.60), (-0.84, 0, 0.22), (-0.96, 0, -0.10)], 0.14, [0.6, 1.0, 1.1, 0.85, 0.1], ol)
    _lock(rig, "hair_2", [(-0.40, 0.04, 0.74), (-0.66, 0.07, 0.72), (-0.76, 0.08, 0.36), (-0.70, 0.06, 0.06)], 0.11, [0.6, 1.0, 0.9, 0.1], ol)
    # 3: round bob
    _cap(rig, "hair_3", ol, 1.02)
    fringe("hair_3", ((-0.31, 0.46, 0.0), (-0.16, 0.47, 0.0), (0.0, 0.48, 0.0), (0.16, 0.47, 0.0), (0.31, 0.46, 0.0)))
    _temples(rig, "hair_3", ol, 0.05, 0.075)
    for angle in range(100, 261, 20):
        a = math.radians(angle)
        x, y = math.cos(a) * 0.38 - 0.02, math.sin(a) * 0.41
        _lock(rig, "hair_3", [(x * 0.9, y * 0.9, 0.46), (x * 1.08, y * 1.08, 0.20), (x * 0.92, y * 0.92, 0.0)], 0.105, [1, 1.1, 0.35], ol)

    # 4: twin tails, tied high on both sides
    _cap(rig, "hair_4", ol)
    fringe("hair_4", ((-0.29, 0.46, -0.02), (-0.13, 0.49, -0.02), (0.13, 0.49, 0.02), (0.29, 0.46, 0.02)))
    _temples(rig, "hair_4", ol, 0.14, 0.05)
    for sign in (-1, 1):
        rig.add("hair_4", torus("f2a7b5", (-0.16, sign * 0.40, 0.68), 0.085, 0.036, (sign * -55, 0, 0), parent=rig.hair, outline=ol))
        _lock(rig, "hair_4", [(-0.14, sign * 0.36, 0.66), (-0.24, sign * 0.62, 0.74), (-0.32, sign * 0.72, 0.42), (-0.30, sign * 0.66, 0.06), (-0.42, sign * 0.72, -0.20)],
              0.13, [0.6, 1.0, 1.1, 0.8, 0.1], ol)
        _lock(rig, "hair_4", [(-0.20, sign * 0.40, 0.70), (-0.36, sign * 0.58, 0.62), (-0.44, sign * 0.62, 0.30), (-0.48, sign * 0.56, 0.02)], 0.10, [0.6, 1.0, 0.9, 0.1], ol)
    # 5: one thick braid down the back
    _cap(rig, "hair_5", ol)
    fringe("hair_5", ((-0.30, 0.45, 0.05), (-0.14, 0.48, 0.07), (0.04, 0.50, 0.08), (0.24, 0.48, 0.05)), 0.09)
    _temples(rig, "hair_5", ol, 0.08, 0.055)
    for i, (x, z, size) in enumerate(((-0.44, 0.34, 0.15), (-0.50, 0.17, 0.145), (-0.53, 0.0, 0.135), (-0.54, -0.16, 0.12), (-0.55, -0.30, 0.10))):
        rig.add("hair_5", ball(NEUTRAL, (x, 0.035 * (-1) ** i, z), (size * 0.85, size * 1.1, size * 0.8), (12 * (-1) ** i, 0, 0), parent=rig.hair, outline=ol))
    rig.add("hair_5", torus("9fd6c8", (-0.56, 0, -0.39), 0.055, 0.03, parent=rig.hair, outline=ol))
    _lock(rig, "hair_5", [(-0.56, 0, -0.38), (-0.59, 0.01, -0.48), (-0.64, 0, -0.60)], 0.085, [0.6, 1, 0.1], ol)
    # 6: wild spikes, swept back (the crown lies flat under a hat)
    for name in ("hair_6", "hair_6_hat"):
        _cap(rig, name, ol)
        fringe(name, ((-0.30, 0.47, -0.08), (-0.10, 0.52, 0.09), (0.14, 0.51, 0.10), (0.30, 0.46, 0.06)), 0.095)
        _temples(rig, name, ol, 0.22, 0.06)
        for x, y, z, back, up in ((0.16, -0.10, 0.76, 0.12, 0.34), (0.12, 0.18, 0.76, 0.16, 0.30), (-0.06, -0.24, 0.74, 0.26, 0.26), (-0.10, 0.04, 0.80, 0.26, 0.34),
                                  (-0.10, 0.28, 0.70, 0.28, 0.22), (-0.28, -0.14, 0.64, 0.38, 0.22), (-0.28, 0.16, 0.64, 0.38, 0.18), (-0.34, 0.0, 0.46, 0.42, 0.06),
                                  (-0.32, -0.24, 0.42, 0.34, 0.02), (-0.32, 0.24, 0.40, 0.34, 0.0), (-0.32, 0.08, 0.24, 0.30, -0.10), (-0.30, -0.12, 0.22, 0.30, -0.10)):
            if name == "hair_6_hat" and z > 0.6:
                continue
            _lock(rig, name, [(x, y, z - 0.10), (x - back * 0.35, y * 1.15, z + up * 0.45), (x - back, y * 1.35, z + up)], 0.125, [1.0, 0.95, 0.06], ol)
    # 7: a cloud of curls
    for name in ("hair_7", "hair_7_hat"):
        _cap(rig, name, ol, 1.02)
        for y, z in ((-0.34, 0.60), (-0.20, 0.68), (-0.04, 0.71), (0.13, 0.69), (0.29, 0.62)):
            rig.add(name, ball(NEUTRAL, (0.34 - abs(y) * 0.35, y, z), 0.115, parent=rig.hair, outline=ol))
        for ring, (z, wide, count, size) in enumerate(((0.92, 0.18, 5, 0.17), (0.76, 0.40, 9, 0.165), (0.54, 0.50, 10, 0.16), (0.32, 0.50, 9, 0.155), (0.12, 0.43, 7, 0.14))):
            if name == "hair_7_hat" and z > 0.6:
                continue
            for i in range(count):
                a = math.radians(360.0 * i / count + ring * 23)
                x, y = math.cos(a) * wide - 0.06, math.sin(a) * wide
                if z < 0.7 and x > 0.10:
                    continue  # leaves the face open
                rig.add(name, ball(NEUTRAL, (x, y, z), size, parent=rig.hair, outline=ol))


def main():
    out = sys.argv[1]
    wanted = sys.argv[2:]
    scene = reset((FRAME, FRAME), ORTHO, 1.055, samples=14, pitch=5)
    rig = Rig()
    build(rig)
    if not wanted:
        save_blend("hero")
    body = rig.parts["body"]
    with tempfile.TemporaryDirectory() as temp:
        for part, objects in rig.parts.items():
            if wanted and part not in wanted:
                continue
            if part == "face":
                for obj in (o for others in rig.parts.values() for o in others):
                    obj.hide_render = obj not in body
                    obj.is_holdout = obj in body
                os.makedirs(out, exist_ok=True)
                render_faces(rig, FRAMES, FRAME, out, temp)
                continue
            sheet = Image.new("RGBA", (FRAME * COLUMNS, FRAME * ROWS))
            for index, frame in enumerate(FRAMES):
                rig.apply(frame)
                for other in rig.parts.values():
                    for obj in other:
                        obj.hide_render = True
                for obj in body:
                    obj.hide_render = False
                    obj.is_holdout = part != "body"
                for obj in objects:
                    obj.hide_render = False
                    if part == "body":
                        obj.is_holdout = False
                path = os.path.join(temp, "f.png")
                render(path)
                with Image.open(path) as image:
                    sheet.paste(image, ((index % COLUMNS) * FRAME, (index // COLUMNS) * FRAME))
            os.makedirs(out, exist_ok=True)
            if part in gear_wear.CLOTHES:
                pack(sheet)
            sheet.save(os.path.join(out, part + ".png"), optimize=True)
            print("rendered", part, flush=True)
    del scene


if __name__ == "__main__":
    main()
