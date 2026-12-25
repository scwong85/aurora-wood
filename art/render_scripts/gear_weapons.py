"""Weapon designs in six tiers: simple, fine, heroic, legendary, mythic, radiant.

A weapon is flat and rigid, so one still picture per design is enough: the engine moves it with the hand. Every design
points along +X with the fist at the origin. Colour keys: near-white and grey parts take the item's tint, GOLD parts its
trim colour and GEM parts its gem colour. See scripts/player/gear.gdshader.
"""
import math

import bpy

from toon import ball, box, curve, extrude, finish, torus, tube, _place

N = "f2efe9"  # tinted by the item
D = "8f8a86"  # tinted, darker
GOLD = "f2c14b"  # trim colour
GEM = "ff3da6"  # gem colour
WOOD = "a8763f"
GRIP = "5a4038"
OL = 0.026
OLT = 0.02
WEAPONS = ["sword", "greatsword", "dagger", "axe", "mace", "spear", "wand", "staff", "bow", "crossbow", "claw", "vane"]
FIRST = {"greatsword": 2, "mace": 2, "spear": 2, "crossbow": 2}  # no item below level 20 uses these, so tier 1 is skipped


def tiers(kind):
    """Axes end at the fifth step: no late weapon is an axe."""
    if kind == "vane":  # folded and open
        return range(1, 3)
    return range(FIRST.get(kind, 1), 6 if kind == "axe" else 7)


def spin(x, z, angle):
    a = math.radians(angle)
    return x * math.cos(a) - z * math.sin(a), x * math.sin(a) + z * math.cos(a)


def bladed(color, profile, at=(0, 0), angle=0.0, y=0.0, ridge=0.85, outline=OL, parent=None, rotation=(0, 0, 0)):
    """A blade with a raised middle, so its two halves catch the light differently. profile: (x, half width) from hilt to tip."""
    vertices, rows = [], []
    for x, w in profile:
        if w == 0:  # a point
            sx, sz = spin(x, 0, angle)
            rows.append([len(vertices)] * 4)
            vertices.append((at[0] + sx, y, at[1] + sz))
            continue
        row = []
        for px, pz, py in ((x, w, 0.0), (x, 0.0, -max(w * ridge, 0.004)), (x, -w, 0.0), (x, 0.0, max(w * ridge, 0.004))):
            sx, sz = spin(px, pz, angle)
            row.append(len(vertices))
            vertices.append((at[0] + sx, y + py, at[1] + sz))
        rows.append(row)
    faces = [tuple(row) for row in (rows[0], rows[-1]) if len(set(row)) == 4]
    for a, b in zip(rows, rows[1:]):
        faces += [tuple(dict.fromkeys((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))) for i in range(4)]
    mesh = bpy.data.meshes.new("blade")
    mesh.from_pydata(vertices, [], faces)
    import bmesh
    edit = bmesh.new()
    edit.from_mesh(mesh)
    bmesh.ops.remove_doubles(edit, verts=edit.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(edit, faces=edit.faces)
    edit.to_mesh(mesh)
    edit.free()
    obj = bpy.data.objects.new("blade", mesh)
    bpy.context.scene.collection.objects.link(obj)
    if rotation != (0, 0, 0):
        _place(obj, (0, 0, 0), rotation, 1.0)
    return finish(obj, color, outline=outline, smooth=False, parent=parent)


def leaf(color, at, angle, length, width, **kw):
    """A feather, thorn or petal growing from `at`."""
    return bladed(color, [(0, width * 0.45), (length * 0.4, width), (length * 0.75, width * 0.62), (length, 0)], at, angle, **kw)


def gem(at, size, y=-0.12, bezel=True, outline=0.012, long=1.0, color=GEM):
    x, z = at
    made = [ball(color, (x, y, z), (size * long, size * 0.6, size), outline=outline),
            ball("ffffff", (x - size * 0.3, y - size * 0.62, z + size * 0.35), (size * 0.24, 0.01, size * 0.24), outline=0, flat=True)]
    if bezel:
        made.append(torus(GOLD, (x, y + 0.02, z), size * 1.18, size * 0.3, (90, 0, 0), (long, 1, 1), outline=outline))
    return made


def crystal(at, angle, length, width, y=-0.05):
    return bladed(GEM, [(0, width * 0.3), (length * 0.3, width), (length, 0)], at, angle, y=y, outline=0.014)


def rod(color, x0, x1, radius, outline=OL):
    return tube(color, ((x0 + x1) / 2, 0, 0), radius, x1 - x0, (0, 90, 0), outline=outline)


def bands(xs, radius, width=0.035, color=GOLD):
    return [tube(color, (x, 0, 0), radius, width, (0, 90, 0), outline=0.014) for x in xs]


def ribbon(at, length, sway=1.0):
    x, z = at
    return [curve(GEM, [(x, 0.03, z), (x - length * 0.35, 0.03, z - 0.10 * sway), (x - length * 0.7, 0.03, z - 0.03 * sway), (x - length, 0.03, z - 0.16 * sway)],
                  0.024, [0.8, 1.3, 1.1, 0.1], outline=0.014)]


# ---- Blades --------------------------------------------------------------------------------------
def blade(t, length, width, start, ornament):
    grow = [1.0, 1.12, 1.3, 1.52, 1.68][t - 1]
    L, w, s, o = length * grow, width * [1.0, 1.15, 1.5, 1.85, 2.05][t - 1], start, ornament * [1.0, 1.05, 1.12, 1.25, 1.32][t - 1]
    shape = [
        [(0, w), (L, w * 0.9), (L + width * 1.9, 0)],
        [(0, w * 1.05), (L * 0.12, w * 0.85), (L * 0.8, w * 1.08), (L + width * 2.4, 0)],
        [(0, w * 1.15), (L * 0.14, w * 0.74), (L * 0.3, w * 0.8), (L * 0.76, w * 1.22), (L + width * 2.8, 0)],
        [(0, w * 0.9), (L * 0.10, w * 0.9), (L * 0.13, w * 1.62), (L * 0.27, w * 0.8), (L * 0.32, w * 1.3), (L * 0.44, w * 0.8), (L * 0.78, w * 1.18), (L + width * 3.2, 0)],
        [(0, w * 0.9), (L * 0.08, w * 0.9), (L * 0.10, w * 1.85), (L * 0.24, w * 0.8), (L * 0.28, w * 1.5), (L * 0.42, w * 0.78), (L * 0.46, w * 1.2), (L * 0.56, w * 0.86), (L * 0.8, w * 1.22), (L + width * 3.6, 0)],
    ][t - 1]
    out = []
    if t == 5:  # a second, glowing blade shows as a bright edge around the steel
        out.append(bladed(GEM, [(x * 1.035 - 0.01, (v + width * 0.42) if v else 0) for x, v in shape[1:]], (s, 0), y=0.08))
        out.append(bladed(N, shape, (s, 0), outline=0.012))
    else:
        out.append(bladed(N, shape, (s, 0)))
    front = -w * 1.7
    if t == 2:
        out.append(bladed(D, [(0.02, w * 0.26), (L * 0.62, w * 0.2), (L * 0.7, 0)], (s, 0), y=front, outline=0))
    if t >= 3:
        out.append(bladed(GOLD, [(0.0, w * 0.42), (L * 0.5, w * 0.2), (L * 0.66, 0)], (s, 0), y=front, outline=0.01))
    if t >= 4:
        for i, x in enumerate((0.36, 0.50, 0.63)):
            out.append(bladed(GEM, [(-0.045 * o, 0), (0, 0.03 * o), (0.06 * o, 0)], (s + L * x, 0), y=front - 0.1, outline=0.01))
    # Guard
    g = s - 0.01
    if t == 1:
        out.append(box("b98a4a", (g, 0, 0), (0.06, 0.16, 0.25 * o), outline=OL, bevel=0.02))
    elif t == 2:
        for z in (-1, 1):
            out.append(curve(GOLD, [(g, -0.03, 0), (g - 0.005, -0.03, z * 0.10 * o), (g + 0.06 * o, -0.03, z * 0.17 * o)], 0.036, [1.2, 1, 0.8], outline=OLT))
        out += gem((g, 0), 0.032, bezel=False, color="ffffff")
    else:
        count = {3: 2, 4: 3, 5: 4}[t]
        for z in (-1, 1):
            for i in range(count):
                out.append(leaf(GOLD, (g + 0.01, z * 0.02), z * (80 - i * 19 + (count - 2) * 6), (0.23 + 0.03 * count - i * 0.035) * o, 0.042 * o, y=-0.03 - 0.03 * i, outline=OLT))
        out += gem((g, 0), 0.05 * o, y=-0.2)
    # Grip and pommel
    back = -0.09 - 0.03 * t - (0.06 if ornament > 1.2 else 0.0)
    out.append(rod(WOOD if t == 1 else GRIP, back, s - 0.02, 0.034))
    if t >= 2:
        out += bands([back + 0.03] + ([back + 0.09] if t >= 4 else []), 0.042)
    if t == 1:
        out.append(ball("b98a4a", (back, 0, 0), 0.045, outline=OL))
    elif t == 2:
        out.append(ball(GOLD, (back, 0, 0), 0.05, outline=OLT))
    else:
        out.append(leaf(GOLD, (back + 0.02, 0), 180, 0.13 * o, 0.05 * o, outline=OLT))
        out += gem((back, 0), 0.036 * o, bezel=False)
    if t >= 4:
        out += ribbon((back - 0.01, -0.01), 0.24 * o)
    if t == 5:
        out.append(torus(GOLD, (g + 0.03, 0.05, 0), 0.19 * o, 0.014, (90, 0, 0), outline=0.012))
        for z in (-1, 1):
            # The upper one floats further out, or it would cover the hero's mouth.
            out.append(crystal((s + L * (0.92 if z > 0 else 0.30), z * w * (2.2 if z > 0 else 3.0)), z * 10, 0.17 * o, 0.028 * o))
            out.append(crystal((s + L * 0.62, z * w * 2.6), z * 7, 0.12 * o, 0.022 * o))
    return out


def sword(t):
    return blade(t, 0.60, 0.062, 0.11, 1.0)


def greatsword(t):
    return blade(t, 0.84, 0.10, 0.15, 1.4)


def dagger(t):
    return blade(t, 0.32, 0.052, 0.08, 0.72)


# ---- Hafted --------------------------------------------------------------------------------------
def crescent(color, x, side, reach, spread, notch, y=0.0, depth=0.09, outline=OL, inset=0.0):
    """An axe head growing from the haft at `x` to `side` (1 up, -1 down)."""
    points = [(-0.075 + inset, 0.0)]
    tip = math.radians(spread)
    points.append((-math.sin(tip) * reach * 0.52, math.cos(tip) * reach * 0.62 + 0.03))
    for i in range(9):
        a = -tip + 2 * tip * i / 8
        r = reach * (1.0 + (0.10 if i in (0, 8) else 0.0)) - inset
        if notch and i in (3, 5):
            r *= 0.88
        points.append((math.sin(a) * r, math.cos(a) * r))
    points.append((math.sin(tip) * reach * 0.52, math.cos(tip) * reach * 0.62 + 0.03))
    points.append((0.075 - inset, 0.0))
    points = [(px, pz * side) for px, pz in points]
    return extrude(color, points, depth, (x, y, 0), outline=outline, bevel=0.028 if depth > 0.05 else 0.01)


def haft(t, x0, x1, radius=0.034):
    out = [rod({1: WOOD, 2: WOOD, 3: GRIP, 4: GRIP, 5: GRIP}[t], x0, x1, radius)]
    if t >= 2:
        out += bands([x0 + 0.04, x0 + (x1 - x0) * 0.62], radius + 0.009)
    if t >= 3:
        out.append(leaf(GOLD, (x0 + 0.03, 0), 180, 0.10 + 0.02 * t, 0.045, outline=OLT))
    if t >= 4:
        out += bands([x0 + (x1 - x0) * 0.66, 0.10], radius + 0.014, 0.025)
        out += gem((x0 + 0.03, 0), 0.034, bezel=False)
        out += ribbon((x0 + 0.02, -0.01), 0.24)
    return out


def axe(t):
    x = [0.55, 0.57, 0.60, 0.66, 0.70][t - 1]
    reach = [0.31, 0.35, 0.38, 0.46, 0.51][t - 1]
    out = haft(t, -0.14 - 0.03 * t, x + 0.09)
    if t == 5:
        for side in (-1, 1):
            out.append(crescent(GEM, x, side, reach + 0.045, 47, True, y=0.05))
    out.append(crescent(N, x, -1, reach, 38 + t * 2, t >= 4))
    if t == 1:
        return out + [box(D, (x, 0, 0), (0.12, 0.12, 0.11), outline=OLT, bevel=0.02)]
    if t == 2:
        out.append(leaf(N, (x, 0.03), 90, 0.2, 0.06))
        out.append(box(GOLD, (x, 0, 0), (0.17, 0.14, 0.12), outline=OLT, bevel=0.02))
        return out
    out.append(crescent(N, x, 1, reach * (0.8 if t == 3 else 1.0), 38 + t * 2, t >= 4))
    for side in (-1, 1):
        size = reach * (0.8 if t == 3 and side == 1 else 1.0)
        out.append(crescent(GOLD, x, side, size * 0.56, 40, False, y=-0.05, depth=0.03, outline=0.012, inset=0.015))
        if t >= 4:
            out.append(bladed(GEM, [(-0.05, 0), (0, 0.03), (0.07, 0)], (x, side * reach * 0.68), side * 90, y=-0.12, outline=0.01))
    out.append(leaf(N if t == 3 else GOLD, (x + 0.05, 0), 0, 0.16 + 0.05 * (t - 2), 0.055 + 0.01 * (t - 3), y=-0.02))
    if t >= 4:
        for z in (-1, 1):
            for i in range(t - 2):
                out.append(leaf(GOLD, (x - 0.09, z * 0.02), z * (118 + i * 24), 0.2 - i * 0.03, 0.036, y=-0.06, outline=OLT))
    if t == 5:
        for z in (-1, 1):
            out.append(crystal((x + 0.30, z * 0.12), z * 22, 0.17, 0.032))
    return out + gem((x, 0), 0.05 + 0.012 * (t - 2), y=-0.16)


def mace(t):
    x = [0.60, 0.61, 0.64, 0.70, 0.74][t - 1]
    w, h = [(0.24, 0.36), (0.26, 0.42), (0.30, 0.50), (0.34, 0.60), (0.37, 0.66)][t - 1]
    out = haft(t, -0.14 - 0.03 * t, x + 0.1, 0.038)
    if t == 5:
        for z in (-1, 1):
            out.append(box(GEM, (x, 0.05, z * h * 0.44), (w + 0.11, 0.2, 0.16), outline=OL, bevel=0.04))
    out.append(box(N, (x, 0, 0), (w, 0.23, h), outline=OL, bevel=0.05))
    if t == 1:
        return out + [box(D, (x, 0, 0), (0.09, 0.25, h + 0.02), outline=0.012, bevel=0.02)]
    for z in (-1, 1):
        out.append(box(GOLD if t >= 3 else D, (x, -0.02, z * (h * 0.5 - 0.055)), (w + 0.045, 0.27, 0.075), outline=0.016, bevel=0.02))
        if t >= 3:
            out.append(bladed(N, [(0, w * 0.34), (0.05, w * 0.30), (0.10 + 0.02 * t, 0)], (x, z * h * 0.5), z * 90))
        if t >= 4:
            for side in (-1, 1):
                out.append(leaf(GOLD, (x + side * w * 0.42, z * (h * 0.5 - 0.05)), z * 90 - side * z * 34, 0.19, 0.045, y=-0.04, outline=OLT))
    if t == 2:
        return out + [box(GOLD, (x, -0.02, 0), (0.12, 0.25, 0.12), (0, 45, 0), outline=0.016, bevel=0.02)]
    out.append(box(GOLD, (x, -0.03, 0), (w * 0.62, 0.24, w * 0.62), (0, 45, 0), outline=0.016, bevel=0.02))
    out.append(leaf(GOLD, (x + w * 0.5, 0), 0, 0.10 + 0.035 * (t - 2), 0.06, outline=OLT))
    if t >= 4:
        for z in (-1, 1):
            for i in range(t - 2):
                out.append(leaf(GOLD, (x - w * 0.5, z * 0.03), z * (128 + i * 22), 0.24 - i * 0.03, 0.038, y=0.02, outline=OLT))
    if t == 5:
        for z in (-1, 1):
            out.append(crystal((x + w * 0.5 + 0.07, z * 0.16), z * 24, 0.16, 0.034))
    return out + gem((x, 0), 0.062 + 0.012 * (t - 2), y=-0.17)


def spear(t):
    x = [0.80, 0.78, 0.74, 0.72, 0.72][t - 1]
    out = haft(t, -0.44 - 0.02 * t, x + 0.03, 0.031)
    size = [1.0, 1.2, 1.5, 1.9, 2.1][t - 1]
    shape = [(-0.03, 0.03), (0.02, 0.078), (0.28, 0)] if t <= 2 else [(-0.03, 0.03), (0.05, 0.085), (0.12, 0.052), (0.19, 0.068), (0.34, 0)]
    if t == 5:
        out.append(bladed(GEM, [(a * size * 1.05, b * size + 0.035 if b else 0) for a, b in shape], (x, 0), y=0.06))
    out.append(bladed(N, [(a * size, b * size) for a, b in shape], (x, 0)))
    if t == 1:
        return out + bands([x - 0.04], 0.042, 0.06, D)
    out += bands([x - 0.04], 0.048, 0.08)
    if t == 2:
        for z in (-1, 1):
            out.append(leaf(GOLD, (x - 0.04, 0), z * 65, 0.16, 0.036, outline=OLT))
        return out + ribbon((x - 0.09, -0.03), 0.18)
    out.append(bladed(GOLD, [(0.02, 0.022 * size), (0.18 * size, 0)], (x, 0), y=-0.13, outline=0.01))
    for z in (-1, 1):
        out.append(curve(N, [(x - 0.03, 0, 0), (x + 0.02, 0, z * 0.13 * size), (x + 0.12 * size, 0, z * 0.16 * size), (x + 0.24 * size, 0, z * 0.12 * size)], 0.042, [0.9, 1.2, 1.0, 0.05], outline=OL))
        for i in range({3: 1, 4: 3, 5: 4}[t]):
            out.append(leaf(GOLD, (x - 0.07, z * 0.01), z * (96 + i * 22), (0.18 - i * 0.02) * size, 0.034 * size, y=-0.04, outline=OLT))
    if t == 5:
        out.append(torus(GOLD, (x - 0.02, 0.05, 0), 0.27, 0.014, (90, 0, 0), outline=0.012))
        for z in (-1, 1):
            out.append(crystal((x + 0.24, z * 0.36), z * 6, 0.18, 0.03))
    return out + ribbon((x - 0.12, -0.03), 0.30) + gem((x - 0.03, 0), 0.044 * (0.7 + 0.2 * t), y=-0.18)


# ---- Magic ---------------------------------------------------------------------------------------
def moon(color, at, radius, thick, opening=62, y=0.0, turn=0.0, outline=OL):
    """A crescent whose horns point along +X."""
    points = []
    for i in range(13):
        a = math.radians(turn + opening + (360 - 2 * opening) * i / 12)
        points.append((at[0] + math.cos(a) * radius, y, at[1] + math.sin(a) * radius))
    taper = [0.06 + math.sin(math.pi * i / 12) ** 0.8 for i in range(13)]
    return curve(color, points, thick, taper, outline=outline)


def orb(at, size, t):
    if t <= 2:
        return [ball(N, (at[0], 0, at[1]), size, outline=OL), ball("ffffff", (at[0] - size * 0.35, -size, at[1] + size * 0.4), (size * 0.2, 0.01, size * 0.2), outline=0, flat=True)]
    return gem(at, size, y=-0.02, bezel=False, outline=0.02)


def wand(t):
    x = [0.36, 0.40, 0.44, 0.50, 0.54][t - 1]
    out = [rod("7a5a4a" if t < 3 else N, -0.09 - 0.01 * t, x - 0.02, 0.028)]
    if t == 1:
        return out + orb((x, 0), 0.085, 1)
    out += bands([-0.06, 0.09, x - 0.12], 0.037)
    if t == 2:
        return out + orb((x, 0), 0.10, 2) + [torus(GOLD, (x, 0, 0), 0.14, 0.022, (90, 0, 0), outline=0.014)]
    out.append(leaf(GOLD, (-0.08, 0), 180, 0.10 + 0.01 * t, 0.04, outline=OLT))
    r = [0.16, 0.20, 0.23][t - 3]
    out.append(moon(GOLD, (x, 0), r, 0.032 + 0.004 * t, 50 if t == 3 else 66, outline=OLT))
    for z in (-1, 1):
        for i in range(t - 1):
            out.append(leaf(N if i % 2 == 0 else GOLD, (x - r * 0.75, z * 0.05), z * (62 + i * 30), (0.25 + 0.05 * (t - 3)) * (1.2 - i * 0.1), 0.05, y=0.05 + i * 0.01, outline=OLT))
    if t >= 4:
        out.append(crystal((x + r * 0.72, 0), 0, 0.17 + 0.03 * (t - 4), 0.045))
        out += ribbon((-0.10, -0.01), 0.2)
    if t == 5:
        out.append(torus(GOLD, (x, 0.08, 0), r + 0.12, 0.013, (90, 0, 0), outline=0.012))
        for a in (-52, 52, -100, 100):
            c = spin(r + 0.12, 0, a)
            out.append(crystal((x + c[0], c[1]), a, 0.11, 0.028))
    return out + orb((x, 0), [0.10, 0.125, 0.14][t - 3], t)


def staff(t):
    if t <= 2:
        out = haft(t, -0.44, 0.71)
        out.append(curve(WOOD, [(0.68, 0, 0), (0.82, 0, 0.17), (1.0, 0, 0.10), (0.98, 0, -0.06)], 0.04 + 0.004 * t, [1, 1, 0.8, 0.3], outline=OL))
        if t == 2:
            out.append(curve(GOLD, [(0.68, -0.02, 0), (0.76, -0.02, -0.12), (0.88, -0.02, -0.15)], 0.03, [1, 1, 0.1], outline=OLT))
            out += bands([0.66], 0.05, 0.06)
        return out + orb((0.86, 0.02), 0.09 + 0.012 * t, t)
    x, r = {3: (0.88, 0.20), 4: (0.93, 0.26), 5: (0.96, 0.29)}[t]
    out = [rod(N, -0.46, x - r, 0.034)] + bands([-0.42, -0.2, 0.12, 0.5, x - r - 0.03], 0.045)
    out.append(leaf(GOLD, (-0.42, 0), 180, 0.12, 0.05, outline=OLT))
    out.append(moon(GOLD, (x, 0), r, 0.044 + 0.004 * t, 48 if t == 3 else 40, outline=OLT))
    for z in (-1, 1):
        for i in range(t - 1):
            out.append(leaf(N if i % 2 == 0 else GOLD, (x - r * 0.8, z * 0.06), z * (58 + i * 27), (0.33 + 0.07 * (t - 3)) * (1.2 - i * 0.1), 0.06 + 0.005 * (t - 3), y=0.06 + i * 0.01, outline=OLT))
    if t >= 4:
        for a in (0, -26, 26):
            c = spin(r * 0.62, 0, a)
            out.append(crystal((x + c[0], c[1]), a, 0.27 if a == 0 else 0.19, 0.05 if a == 0 else 0.036, y=0.02 if a else -0.02))
        out += ribbon((x - r - 0.05, -0.03), 0.34)
    if t == 5:
        out.append(torus(GOLD, (x, 0.1, 0), r + 0.15, 0.015, (90, 0, 0), outline=0.012))
        for a in (-60, 60, -105, 105, -150, 150):
            c = spin(r + 0.15, 0, a)
            out.append(crystal((x + c[0], c[1]), a, 0.12, 0.032))
    return out + orb((x, 0), 0.11 + 0.018 * (t - 2), t)


# ---- Ranged: held upright, so limbs run along X and the front faces -Z -------------------------------
def bow(t):
    k = [1.0, 1.08, 1.2, 1.34, 1.42][t - 1]
    out = []
    for s in (-1, 1):
        if t <= 2:
            points = [(s * 0.02, 0, -0.06), (s * 0.26 * k, 0, -0.08), (s * 0.44 * k, 0, 0.04), (s * 0.50 * k, 0, 0.12)]
            out.append(curve(N, points, 0.04 + 0.003 * t, [1.1, 1, 0.8, 0.4], outline=OL))
            if t == 2:
                out.append(tube(GOLD, (s * 0.44 * k, 0, 0.045), 0.046, 0.05, (0, s * 45, 0), outline=0.014))
                out.append(tube(GOLD, (s * 0.12, 0, -0.075), 0.055, 0.04, (0, 90, 0), outline=0.014))
            continue
        out.append(curve(N, [(s * 0.02, 0, -0.05), (s * 0.20 * k, 0, -0.13), (s * 0.40 * k, 0, 0.0), (s * 0.47 * k, 0, 0.12), (s * 0.55 * k, 0, 0.10)], 0.052 + 0.003 * t, [1.1, 1.2, 0.9, 0.6, 0.1], outline=OL))
        a0 = 0 if s == 1 else 180
        down = lambda angle: a0 - s * angle
        for i in range({3: 2, 4: 4, 5: 4}[t]):
            out.append(leaf(GOLD, (s * (0.12 + i * 0.085) * k, -0.10 + i * 0.022), down(62 - i * 12), (0.17 + 0.035 * (t - 3)) * (1.0 + 0.06 * i), 0.04, y=0.05, outline=OLT))
        out.append(tube(GOLD, (s * 0.415 * k, 0, 0.02), 0.052, 0.05, (0, s * 55, 0), outline=0.014))
        if t >= 4:
            out += gem((s * 0.27 * k, -0.105), 0.03, y=-0.08, bezel=False)
            out.append(crystal((s * 0.50 * k, 0.10), a0 + s * 8, 0.17, 0.034))
        if t == 5:
            out.append(crystal((s * 0.14, -0.30), down(76), 0.17, 0.032))
            out.append(crystal((s * 0.33, -0.27), down(58), 0.13, 0.028))
    end = [0.49, 0.49, 0.46, 0.46, 0.46][t - 1] * k
    out.append(curve("fff6e0" if t < 4 else GEM, [(-end, 0, 0.11), (0, 0, 0.10), (end, 0, 0.11)], 0.009, outline=0.006, flat=True))
    out.append(tube(GRIP, (0, 0, -0.06), 0.05, 0.15, (0, 90, 0), outline=OL))
    if t >= 3:
        out += gem((0, -0.115), 0.045 + 0.006 * (t - 3), y=-0.06)
    return out


def crossbow(t):
    k = [1.0, 1.1, 1.25, 1.42, 1.5][t - 1]
    out = [box(N, (0, 0, -0.12 - 0.02 * (t - 1)), (0.10 + 0.008 * t, 0.10, 0.50 + 0.05 * (t - 1)), outline=OL, bevel=0.03)]
    front = -0.36 - 0.045 * (t - 1)
    prod = [(-0.33 * k, 0, front + 0.18), (-0.18 * k, 0, front + 0.04), (0, 0, front), (0.18 * k, 0, front + 0.04), (0.33 * k, 0, front + 0.18)]
    out.append(curve(D if t <= 2 else N, prod, 0.035 + 0.005 * (t - 1), [0.6, 1, 1.1, 1, 0.5], outline=OL))
    out.append(curve("fff6e0" if t < 4 else GEM, [(-0.32 * k, -0.08, front + 0.18), (0, -0.08, front + 0.23), (0.32 * k, -0.08, front + 0.18)], 0.01, outline=0.006, flat=True))
    if t == 1:
        return out
    out.append(box(GOLD, (0, -0.02, front + 0.02), (0.15, 0.12, 0.08), outline=0.016, bevel=0.02))
    out.append(box(GOLD, (0, -0.02, 0.10), (0.13, 0.12, 0.05), outline=0.016, bevel=0.02))
    if t == 2:
        return out
    out.append(leaf(N, (0, front), -90, 0.14 + 0.03 * (t - 3), 0.06))
    for s in (-1, 1):
        a0 = 0 if s == 1 else 180
        for i in range({3: 2, 4: 3, 5: 4}[t]):
            out.append(leaf(GOLD, (s * (0.09 + i * 0.09) * k, front + 0.01 + i * 0.045), a0 - s * (66 - i * 14), 0.17 + 0.035 * (t - 3), 0.04, y=0.05, outline=OLT))
        if t >= 4:
            out.append(crystal((s * 0.33 * k, front + 0.17), a0 + s * 40, 0.16, 0.034))
            out.append(leaf(GOLD, (s * 0.04, 0.12), a0 + s * 62, 0.16, 0.036, outline=OLT))
        if t == 5:
            out.append(crystal((s * 0.17, front - 0.16), a0 - s * 74, 0.17, 0.032))
    return out + gem((0, front + 0.02), 0.052 + 0.006 * (t - 3), y=-0.1)


def claw(t):
    k = [1.0, 1.15, 1.4, 1.65, 1.8][t - 1]
    out = [ball(D if t < 3 else N, (0.0, 0, 0.0), 0.112 + 0.006 * t, outline=OL), tube(D, (-0.09, 0, 0.0), 0.09 + 0.004 * t, 0.10, (0, 90, 0), outline=OL)]
    spread = [-0.075, 0.0, 0.075]
    for i, z in enumerate(spread):
        z *= 1.0 + 0.12 * (t - 1)
        base = (0.06, z * 1.1)
        if t < 3:
            out.append(curve(N, [(base[0], -0.1, base[1]), (0.22 * k, -0.1, z * 1.5 + 0.02), (0.36 * k, -0.1, z * 1.3 - 0.05)], 0.032, [1, 0.95, 0.08], outline=OLT))
        else:
            out.append(bladed(N, [(0, 0.034), (0.09 * k, 0.045), (0.24 * k, 0.034), (0.37 * k, 0)], base, z * 130 - 3, y=-0.12, outline=OLT))
            if t == 5:
                out.append(bladed(GEM, [(0.06, 0.06), (0.24 * k, 0.056), (0.41 * k, 0)], base, z * 130 - 3, y=-0.02, outline=OLT))
        out.append(ball(GOLD if t >= 2 else D, (0.075, -0.13, base[1]), 0.038 + 0.003 * t, outline=0.014))
    if t >= 2:
        out.append(tube(GOLD, (-0.13, 0, 0.0), 0.10 + 0.004 * t, 0.035, (0, 90, 0), outline=0.014))
    if t >= 3:
        for z in (-1, 1):
            for i in range(t - 2):
                out.append(leaf(GOLD, (-0.06, z * 0.09), z * (112 + i * 24), 0.17 + 0.025 * (t - 3), 0.042, y=-0.05, outline=OLT))
        out += gem((-0.02, 0), 0.045 + 0.006 * (t - 3), y=-0.13)
    if t >= 4:
        out += ribbon((-0.13, -0.05), 0.2)
    return out



# ---- The sixth step: weapons of the Aurora Wood ---------------------------------------------------
def antler(at, angle, length, side, y=0.03, thick=0.03):
    """A golden antler with a light on every point."""
    a = math.radians(angle)

    def spot(along, out):
        return (at[0] + math.cos(a) * along * length - math.sin(a) * out * length * side, y, at[1] + math.sin(a) * along * length + math.cos(a) * out * length * side)

    made = [curve(GOLD, [spot(0, 0), spot(0.35, 0.16), spot(0.7, 0.13), spot(1.0, 0.30)], thick, [1.3, 1.1, 0.9, 0.25], outline=OLT)]
    for along, out in ((0.38, 0.17), (0.68, 0.14)):
        made.append(curve(GOLD, [spot(along, out), spot(along + 0.05, out + 0.17), spot(along + 0.17, out + 0.30)], thick * 0.8, [1.1, 0.9, 0.2], outline=OLT))
    for along, out, size in ((1.02, 0.33, 0.044), (0.56, 0.49, 0.036), (0.86, 0.46, 0.036)):
        made.append(ball(GEM, spot(along, out), size, outline=0.013))
    return made


def halo(at, radius, points=8, y=0.09):
    """A ring of light with rays, behind everything else."""
    made = [torus(GOLD, (at[0], y, at[1]), radius, 0.018, (90, 0, 0), outline=0.013), torus(GEM, (at[0], y + 0.01, at[1]), radius * 0.86, 0.011, (90, 0, 0), outline=0.006)]
    for i in range(points):
        a = 360 / points * (i + 0.5)
        x, z = spin(radius * 1.04, 0, a)
        made.append(leaf(GOLD if i % 2 else GEM, (at[0] + x, at[1] + z), a, radius * (0.34 if i % 2 else 0.52), 0.028, y=y, outline=0.013))
    return made


def radiant(name):
    if name in ("sword", "greatsword", "dagger"):
        s, size = {"sword": (0.13, 1.0), "greatsword": (0.17, 1.3), "dagger": (0.10, 0.78)}[name]
        extra = halo((s, 0), 0.24 * size)
        for z in (-1, 1):
            extra += antler((s + 0.05, z * 0.10 * size), z * 16, 0.62 * size, z, thick=0.032 * size)
        return extra
    if name == "spear":
        extra = halo((0.70, 0), 0.32, 10)
        for z in (-1, 1):
            extra += antler((0.72, z * 0.10), z * 26, 0.60, z)
        return extra
    if name == "mace":
        extra = halo((0.74, 0), 0.50, 12, y=0.16)
        for z in (-1, 1):
            extra += antler((0.62, z * 0.36), z * 62, 0.40, -z)
        return extra
    if name in ("wand", "staff"):
        x, size = (0.52, 0.72) if name == "wand" else (0.86, 1.0)
        extra = halo((x, 0), 0.40 * size, 10)
        for z in (-1, 1):
            extra += antler((x - 0.12 * size, z * 0.14 * size), z * 34, 0.70 * size, z, thick=0.03 * size)
        return extra
    if name == "bow":
        extra = halo((0.08, 0), 0.17)
        for z in (-1, 1):
            extra += antler((0.10, z * 0.30), z * 60, 0.46, -z)
        return extra
    if name == "crossbow":
        extra = halo((0, -0.52), 0.20)
        for s in (-1, 1):
            extra += antler((s * 0.16, -0.50), -90 + s * 48, 0.42, s, thick=0.026)
        return extra
    extra = halo((-0.02, 0), 0.20)  # claw
    for z in (-1, 1):
        extra += antler((0.0, z * 0.14), z * 34, 0.46, z, thick=0.026)
    return extra


def vane(t):
    """The Windhover's blade, an old weathervane: 1 folded for speed, 2 with its feathers open. No item has this look: the
    job shows it instead of a dagger, in the colours painted here (`PaperDoll.hold`)."""
    slate, dark, russet, cream, steel, brass = "5f7898", "3d4d68", "b85f3a", "f3e6cb", "c4e4ec", "e8b85a"
    out = [curve(dark, [(-0.22, 0, 0), (0.09, 0, 0)], 0.036, outline=0.018)]
    out += [torus(cream, (x, 0, 0), 0.036, 0.011, (0, 72, 0), outline=0) for x in (-0.15, -0.08, -0.01)]
    out += [bladed(color, [(0, 0.02), (0.08, 0.055), (0.17, 0.045), (0.23, 0)], (-0.20, 0), angle, y=y, ridge=0.4, outline=0.014) for color, angle, y in ((russet, 156, -0.01), (russet, 204, -0.01), (cream, 180, -0.03))]
    out += [torus(brass, (0.13, 0, 0), 0.09, 0.026, (90, 0, 0), outline=0.012), ball("ffc24d", (0.13, 0, 0), 0.055, outline=0.01, flat=True)]
    for i in range(4):  # steel flight feathers along the back
        x, angle = 0.23 + 0.17 * i, 6 if t == 1 else 56 - 8 * i
        out.append(bladed((steel, slate)[i % 2], [(0, 0.02), (0.13, 0.055), (0.28, 0.045), (0.40, 0)], (x, 0.025), angle, y=0.012 * i, ridge=0.4, outline=0.016))
    out.append(bladed(steel, [(0.20, 0.048), (0.45, 0.062), (0.88, 0.056), (1.12, 0)], y=-0.04, ridge=0.5, outline=0.02))
    return out + [curve(brass, [(0.22, -0.08, 0), (0.88, -0.08, 0)], 0.011, outline=0)]


def build(name, tier):
    return globals()[name](min(tier, 5)) + (radiant(name) if tier == 6 else [])
