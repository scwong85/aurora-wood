"""Costume designs: worn over the real gear, for looks only. Each has a hat, a top, a bottom (with its shoes) and a cape.

These keep the colours painted here, because the game does not tint them (`painted` in gear.gdshader).
Importing this file adds the designs to the tables of gear_wear.py, so hero.py and gear.py render them by name.
"""
import math

import bmesh
import bpy

import gear_wear
from gear_wear import OLT, brim, cloth, feather, hem, plume, star
from toon import ball, box, cone, curve, extrude, finish, torus, tube


# ---- Helpers ---------------------------------------------------------------------------------------
def sheer(obj, alpha):
    """Makes a piece see-through, for nets and glass."""
    material = obj.data.materials[0].copy()
    tree = material.node_tree
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    paint = out.inputs["Surface"].links[0].from_socket
    mix = tree.nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    tree.links.new(tree.nodes.new("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1])
    tree.links.new(paint, mix.inputs[2])
    tree.links.new(mix.outputs[0], out.inputs["Surface"])
    obj.data.materials[0] = material
    return obj


def around(count, radius, z, start=0, y_scale=1.0):
    """Points on a ring, with the angle of each."""
    for i in range(count):
        a = math.radians(start + 360 * i / count)
        yield a, (math.cos(a) * radius, math.sin(a) * radius * y_scale, z)


def tufts(color, parent, at, radius, count, length, width=0.04, down=True, spread=0.5, start=0):
    """Straw or fur that sticks out all around a cuff or a collar."""
    made = []
    for i, (a, (x, y, z)) in enumerate(around(count, radius, at[2], start)):
        size = length * (1.0, 0.75, 0.9)[i % 3]
        way = -1 if down else 1
        tip = (at[0] + x * (1 + spread), at[1] + y * (1 + spread), z + way * size)
        made.append(curve(color, [(at[0] + x, at[1] + y, z), ((at[0] + x + tip[0]) / 2, (at[1] + y + tip[1]) / 2, z + way * size * 0.45), tip], width, [1.0, 0.9, 0.1], parent=parent, outline=0.014))
    return made


def fluff(color, parent, at, radius, size, count=11, y_scale=1.0, outline=OLT):
    return [ball(color, (at[0] + x, at[1] + y, z), size, parent=parent, outline=outline, segments=18) for _, (x, y, z) in around(count, radius, at[2], y_scale=y_scale)]


def flower(petals, heart, at, size, angle, parent, rise=0.4):
    """Five round petals that face away from the head."""
    a = math.radians(angle)
    side, up = (-math.sin(a), math.cos(a), 0), (-math.cos(a) * rise, -math.sin(a) * rise, 1.0)
    made = []
    for i in range(5):
        b = math.radians(90 + 72 * i)
        spot = [at[k] + size * (math.cos(b) * side[k] + math.sin(b) * up[k]) for k in range(3)]
        made.append(ball(petals, spot, size * 0.66, parent=parent, outline=0.016, segments=16))
    middle = [at[k] + size * 0.42 * (math.cos(a), math.sin(a), rise)[k] for k in range(3)]
    return made + [ball(heart, middle, size * 0.46, parent=parent, outline=0.01, segments=16)]


def trousers(rig, ol, color, shin=None):
    made = [ball(color, (0, 0, 0.02), (0.185, 0.215, 0.15), parent=rig.hips, outline=ol)]
    for side in "rl":
        made += [cone(color, (0, 0, -0.12), 0.112, 0.118, 0.30, parent=rig.leg[side], outline=ol, bevel=0.03),
                 cone(shin or color, (0, 0, -0.06), 0.112, 0.102, 0.17, parent=rig.shin[side], outline=ol, bevel=0.03)]
    return made


def boots(rig, ol, color, sole, high=0.0, wide=0.0):
    made = []
    for side in "rl":
        shin = rig.shin[side]
        made += [ball(color, (0.055, 0, -0.235), (0.165 + wide, 0.112 + wide, 0.095 + wide * 0.5), parent=shin, outline=ol),
                 cone(color, (0, 0, -0.165 + high / 2), 0.110 + wide, 0.118 + wide, 0.12 + high, parent=shin, outline=ol, bevel=0.03),
                 box(sole, (0.05, 0, -0.31), (0.31 + wide * 2, 0.2 + wide * 2, 0.035), parent=shin, outline=0.012, bevel=0.015)]
    return made


def sleeves(rig, ol, color, fore=None, wide=0.0):
    made = []
    for side in "rl":
        made += [cone(color, (0, 0, -0.075), 0.095 + wide, 0.094 + wide * 0.6, 0.22, parent=rig.arm[side], outline=ol, bevel=0.04),
                 cone(fore or color, (0, 0, -0.06), 0.108 + wide, 0.088 + wide * 0.8, 0.19, parent=rig.fore[side], outline=ol, bevel=0.03)]
    return made


def mitts(rig, ol, color, size=0.106):
    return [ball(color, (0, 0, -0.01), size, parent=rig.hand[side], outline=ol) for side in "rl"]


def trunk(rig, ol, color, low=0.232, length=0.42):
    return [cone(color, (0, 0, 0.15 - length / 2), low, 0.168, length, parent=rig.chest, scale=(0.9, 1, 1), outline=ol, bevel=0.05)]


def bell(rig, ol, color, length, flare, top=0.20, z=0.10, trim=None):
    """A skirt at the hips, with a sleeve on each thigh so it follows wide steps."""
    made = [cone(color, (0, 0, z - length / 2), flare, top, length, parent=rig.hips, scale=(0.92, 1, 1), outline=ol, bevel=0.03)]
    for side in "rl":
        made.append(cone(color, (0, 0, -length * 0.36), flare * 0.62, 0.13, length * 0.72, parent=rig.leg[side], outline=ol, bevel=0.03))
    if trim:
        made.append(torus(trim, (0, 0, z + 0.015 - length), flare, 0.03, parent=rig.hips, scale=(0.92, 1, 1), outline=0.014))
    return made


def disc(color, at, size, parent, depth=0.05, outline=0.014, tilt=0):
    """A round spot that shows on both sides of a cape."""
    return tube(color, at, size, depth, (0, 90 - tilt, 0), parent=parent, outline=outline)


# ---- Blossom Dance: crown of flowers, laced bodice, petal skirt --------------------------------------
ROSE, BLUSH, LEAF, MILK, POLLEN = "e0708c", "f8c4cc", "5a9a62", "fbf0dc", "f4c04e"


def hat_blossom(p, ol):
    made = [torus(LEAF, (-0.03, 0, 0.66), 0.455, 0.05, (0, -10, 0), parent=p, outline=OLT, scale=(1, 1.04, 1))]
    row = ((-14, ROSE, 0.115), (-52, MILK, 0.095), (24, MILK, 0.095), (-88, BLUSH, 0.10), (60, BLUSH, 0.10), (-124, ROSE, 0.095), (96, ROSE, 0.095), (-162, MILK, 0.09), (134, MILK, 0.09), (170, BLUSH, 0.09))
    for angle, color, size in row:
        a = math.radians(angle)
        x = -0.03 + math.cos(a) * 0.46
        made += flower(color, POLLEN if color != POLLEN else MILK, (x, math.sin(a) * 0.48, 0.66 + 0.17 * math.cos(a)), size, angle, p)
    for angle in (-33, 6, -70, 42, -106, 78):  # leaves between the flowers
        a = math.radians(angle)
        made.append(ball(LEAF, (-0.03 + math.cos(a) * 0.48, math.sin(a) * 0.5, 0.74 + 0.17 * math.cos(a)), (0.05, 0.05, 0.10), (math.degrees(-math.sin(a) * 0.5), math.degrees(math.cos(a) * 0.5), 0), parent=p, outline=0.014, segments=16))
    for y, color, reach in ((-0.10, ROSE, 0.55), (0.06, MILK, 0.42)):
        made.append(curve(color, [(-0.47, y, 0.60), (-0.62, y * 1.6, 0.34), (-0.58, y * 2.2, 0.10), (-0.72, y * 2.6, 0.60 - reach - 0.28)], 0.05, [0.8, 1.0, 1.0, 0.5], parent=p, outline=0.016))
    return made


def top_blossom(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, LEAF, 0.215) + [torus(MILK, (0, 0, 0.12), 0.135, 0.05, parent=chest, outline=OLT)]
    made.append(extrude(MILK, [(-0.075, 0.11), (0.075, 0.11), (0.045, -0.20), (-0.045, -0.20)], 0.03, (0.205, 0, 0), (-12, 0, 90), parent=chest, outline=0.012, bevel=0.01))
    made += [curve(ROSE, [(0.215 + (0.05 - z) * 0.16, -0.06, z), (0.235 + (0.05 - z) * 0.16, 0.06, z - 0.05)], 0.016, parent=chest, outline=0.008) for z in (0.06, -0.01, -0.08)]
    made += bell(rig, ol, BLUSH, 0.46, 0.40, 0.19)
    made += fluff(BLUSH, hips, (0, 0, -0.345), 0.375, 0.075, 16)
    made.append(cone(ROSE, (0, 0, -0.02), 0.335, 0.20, 0.25, parent=hips, scale=(0.92, 1, 1), outline=ol, bevel=0.03))
    for a, (x, y, z) in around(9, 0.315, -0.135, 20):  # the upper skirt ends in petals
        made.append(ball(ROSE, (x * 0.94, y, z), (0.10, 0.10, 0.125), parent=hips, outline=OLT, segments=18))
    made.append(tube(MILK, (0, 0, -0.20), 0.222, 0.07, parent=chest, scale=(0.93, 1, 1), outline=0.014))
    for s in (-1, 1):  # the bow at the back
        made.append(ball(MILK, (-0.27, s * 0.11, -0.17), (0.06, 0.12, 0.085), (s * 20, 0, 0), parent=chest, outline=OLT))
        made.append(curve(MILK, [(-0.25, s * 0.03, -0.20), (-0.36, s * 0.10, -0.34), (-0.44, s * 0.13, -0.54)], 0.045, [0.8, 1.1, 0.8], parent=chest, outline=0.016))
    made += flower(MILK, POLLEN, (0.19, -0.13, -0.17), 0.045, -40, chest)
    for side in "rl":
        made += [ball(MILK, (0, 0, -0.02), (0.145, 0.14, 0.13), parent=rig.arm[side], outline=ol), torus(ROSE, (0, 0, -0.125), 0.095, 0.024, parent=rig.arm[side], outline=0.014),
                 cone(MILK, (0, 0, -0.075), 0.082, 0.082, 0.16, parent=rig.fore[side], outline=ol, bevel=0.02), torus(LEAF, (0, 0, -0.13), 0.088, 0.026, parent=rig.fore[side], outline=0.014)]
    return made


def bottom_blossom(rig, ol):
    made = trousers(rig, ol, MILK) + boots(rig, ol, ROSE, "8a4a52")
    return made + [torus(BLUSH, (0, 0, -0.105), 0.115, 0.03, parent=rig.shin[side], outline=0.014) for side in "rl"]


def cape_blossom(p, ol):
    """A shawl with a scalloped edge and two long ribbons."""
    made = [cloth(LEAF, [(-0.24, 0.02), (0.24, 0.02), (0.44, -0.34), (0.22, -0.46), (0, -0.52), (-0.22, -0.46), (-0.44, -0.34)], p, ol, tilt=20)]
    a = math.radians(20)
    for y, z in ((-0.41, -0.33), (-0.28, -0.42), (-0.14, -0.48), (0, -0.51), (0.14, -0.48), (0.28, -0.42), (0.41, -0.33)):
        made.append(ball(MILK, (-0.19 + z * math.sin(a), y, 0.13 + z * math.cos(a)), 0.072, parent=p, outline=OLT, segments=18))
    for s, color in ((-1, ROSE), (1, BLUSH)):
        made.append(curve(color, [(-0.26, s * 0.12, 0.05), (-0.46, s * 0.30, -0.22), (-0.44, s * 0.36, -0.52), (-0.60, s * 0.46, -0.78)], 0.062, [0.7, 1.1, 1.0, 0.7], parent=p, outline=OLT))
    return made


# ---- Opening Night: tailcoat, ruffles and a tall hat -------------------------------------------------
PLUM, INKY, CREAM, BRASS, WINE = "7d3557", "3b3550", "fbf0dc", "e2ac45", "c24d5c"


def hat_opening(p, ol):
    made = [cone(INKY, (-0.04, 0, 0.86), 0.36, 0.42, 0.52, (0, -7, 0), parent=p, outline=ol, bevel=0.03), tube(PLUM, (-0.02, 0, 0.71), 0.378, 0.13, (0, -7, 0), parent=p, outline=0.016)]
    rim = torus(INKY, (-0.03, 0, 0.62), 0.50, 0.055, parent=p, outline=ol)
    plate = tube(INKY, (-0.03, 0, 0.62), 0.50, 0.05, parent=p, outline=ol)
    for obj in (rim, plate):  # the brim curls up at the sides
        for v in obj.data.vertices:
            v.co.z += 0.30 * v.co.y ** 2 - 0.10 * v.co.x ** 2
    made += [rim, plate] + flower(CREAM, BRASS, (0.20, -0.33, 0.76), 0.085, -58, p, 0.2)
    made.append(plume(WINE, p, -1, 0.65, 1.5, 0.075, (0.02, 0.72)))
    return made


def top_opening(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, PLUM, 0.235)
    made.append(extrude(CREAM, [(-0.10, 0.13), (0.10, 0.13), (0.075, -0.17), (0, -0.25), (-0.075, -0.17)], 0.03, (0.20, 0, 0), (-15, 0, 90), parent=chest, outline=0.012, bevel=0.01))
    for i, (z, size) in enumerate(((0.10, 0.075), (0.03, 0.085), (-0.035, 0.065))):  # ruffles
        made.append(ball(CREAM, (0.205 + 0.015 * i, 0, z), (0.05, size, 0.045), parent=chest, outline=0.016))
    made.append(ball(WINE, (0.235, 0, 0.115), 0.036, parent=chest, outline=0.014))
    for s in (-1, 1):
        made.append(extrude(INKY, [(-0.055, 0.14), (0.05, 0.15), (0.06, 0.0), (0.0, -0.16), (-0.035, -0.02)], 0.035, (0.185, s * 0.125, 0), (-14, 0, 90 - s * 24), parent=chest, outline=0.016, bevel=0.01))
        made += [ball(BRASS, (0.225, s * 0.115, z), 0.024, parent=chest, outline=0.01) for z in (-0.12, -0.19)]
        # Two long tails behind, cut away in front
        tail = [(0.0, 0.12), (0.25 * s, 0.12), (0.27 * s, -0.12), (0.24 * s, -0.44), (0.15 * s, -0.60), (0.05 * s, -0.44), (0.0, -0.12)]
        made.append(extrude(PLUM, tail, 0.05, (-0.17, 0, 0.02), (17, 0, 90), parent=hips, outline=ol, bevel=0.012))
        a = math.radians(17)
        made.append(curve(BRASS, [(-0.205 + z * math.sin(a), y, 0.02 + z * math.cos(a)) for y, z in tail[2:6]], 0.020, parent=hips, outline=0.012))
        made.append(extrude(PLUM, [(-0.18, 0.12), (0.07, 0.12), (0.02, -0.04), (-0.20, -0.34)], 0.045, (0.0, s * 0.21, 0.02), (s * 12, 0, 0), parent=hips, outline=ol, bevel=0.012))
    made += [torus(INKY, (0, 0, 0.14), 0.14, 0.045, parent=chest, outline=OLT)] + sleeves(rig, ol, PLUM)
    for side, s in (("r", -1), ("l", 1)):
        made += [ball(PLUM, (0, s * 0.01, 0.02), (0.128, 0.12, 0.10), parent=rig.arm[side], outline=ol), torus(BRASS, (0, s * 0.03, -0.005), 0.122, 0.02, (s * 18, 0, 0), parent=rig.arm[side], outline=0.012),
                 cone(INKY, (0, 0, -0.105), 0.122, 0.112, 0.08, parent=rig.fore[side], outline=0.018, bevel=0.01)]
        made += fluff(CREAM, rig.fore[side], (0, 0, -0.158), 0.075, 0.045, 8, outline=0.014)
    return made + mitts(rig, ol, CREAM, 0.098)


def bottom_opening(rig, ol):
    made = trousers(rig, ol, INKY) + boots(rig, ol, "2c2636", "57422f")
    for side, s in (("r", -1), ("l", 1)):
        made += [curve(BRASS, [(0.0, s * 0.125, 0.02), (0.02, s * 0.128, -0.12), (0.0, s * 0.12, -0.24)], 0.018, parent=rig.leg[side], outline=0.012),
                 cone(CREAM, (0.015, 0, -0.175), 0.135, 0.116, 0.10, parent=rig.shin[side], outline=OLT, bevel=0.02), ball("2c2636", (0.02, s * 0.13, -0.175), 0.022, parent=rig.shin[side], outline=0)]
    return made


def cape_opening(p, ol):
    """A short evening cape with a stiff collar and a wine-red lining."""
    edge = [(-0.44, -0.44), (-0.22, -0.52), (0, -0.55), (0.22, -0.52), (0.44, -0.44)]
    shape = [(-0.24, 0.03), (0.24, 0.03), (0.37, -0.20)] + edge[::-1] + [(-0.37, -0.20)]
    made = [cloth(INKY, shape, p, ol, tilt=26), cloth(WINE, [(y * 0.92, z * 0.93) for y, z in shape], p, 0, x=-0.158, tilt=26, depth=0.02), hem(BRASS, edge, p, x=-0.19, tilt=26, radius=0.034)]
    for s in (-1, 1):
        made.append(extrude(INKY, [(-0.17, 0.0), (0.07, 0.0), (0.03, 0.10), (-0.16, 0.24)], 0.04, (-0.02, s * 0.195, 0.10), (-s * 20, 0, s * 12), parent=p, outline=OLT, bevel=0.012))
        made.append(ball(BRASS, (0.09, s * 0.20, 0.10), 0.045, parent=p, outline=0.014))
    return made


# ---- Honey Keeper: veil, smock and a hive on the back -------------------------------------------------
STRAW, SMOCK, HONEY, HIDE, WICKER = "f1d48a", "f7edd4", "eaa22f", "a8683c", "d9a45a"


def bee(at, size, parent, y=1):
    x, dy, z = at
    made = [ball(HONEY, at, (size * 1.3, size, size), parent=parent, outline=0.014, segments=16)]
    made += [torus("3b2a24", (x + size * k, dy, z), size * 0.93, size * 0.22, (0, 90, 0), parent=parent, outline=0) for k in (-0.35, 0.3)]
    return made + [ball("ffffff", (x - size * 0.2, dy + s * size * 0.75, z + size * 1.1), (size * 0.6, size * 0.45, size * 0.9), (s * -35, 0, 0), parent=parent, outline=0.012, segments=14) for s in (-1, 1)]


def hat_honey(p, ol):
    made = brim(p, ol, 0.70, 0.66, STRAW) + [ball(STRAW, (-0.03, 0, 0.70), (0.42, 0.43, 0.32), parent=p, outline=ol), tube(HONEY, (-0.03, 0, 0.735), 0.428, 0.10, parent=p, outline=0.014)]
    made += [torus("d8b565", (-0.03, 0, 0.695), r, 0.012, parent=p, outline=0) for r in (0.52, 0.62)]
    net = cone("ffffff", (-0.03, 0, 0.32), 0.60, 0.66, 0.62, parent=p, outline=0, vertices=48)
    edit = bmesh.new()  # an open tube, without its lids
    edit.from_mesh(net.data)
    bmesh.ops.delete(edit, geom=[f for f in edit.faces if len(f.verts) > 8], context="FACES")
    edit.to_mesh(net.data)
    edit.free()
    made.append(sheer(net, 0.17))
    for i in range(14):  # a few threads, so the net can be read
        a = math.radians(360 * i / 14)
        made.append(sheer(curve("ffffff", [(-0.03 + math.cos(a) * 0.66, math.sin(a) * 0.66, 0.63), (-0.03 + math.cos(a) * 0.60, math.sin(a) * 0.60, 0.02)], 0.008, parent=p, outline=0), 0.4))
    made.append(torus(SMOCK, (-0.03, 0, 0.015), 0.60, 0.035, parent=p, outline=OLT))
    return made + bee((0.22, -0.40, 0.93), 0.075, p)


def top_honey(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, SMOCK, 0.245) + bell(rig, ol, SMOCK, 0.34, 0.31, 0.22) + [torus(SMOCK, (0, 0, 0.13), 0.135, 0.055, parent=chest, outline=OLT)]
    # A leather apron with a comb stitched on the pocket
    made.append(extrude(HONEY, [(-0.12, 0.07), (0.12, 0.07), (0.16, -0.16), (0.20, -0.36), (0.12, -0.45), (-0.12, -0.45), (-0.20, -0.36), (-0.16, -0.16)], 0.035, (0.225, 0, 0), (-15, 0, 90), parent=chest, outline=OLT, bevel=0.012))
    for y, z in ((-0.045, -0.27), (0.045, -0.27), (0.0, -0.345)):
        made.append(tube("fbe08a", (0.252 - z * 0.27, y, z), 0.045, 0.03, (0, 75, 0), parent=chest, outline=0.012, scale=1.0))
    made += [curve(HIDE, [(0.215, s * 0.10, 0.06), (0.13, s * 0.17, 0.15), (-0.10, s * 0.15, 0.15)], 0.024, parent=chest, outline=0.012) for s in (-1, 1)]
    made.append(tube(HIDE, (0, 0, -0.17), 0.247, 0.055, parent=chest, scale=(0.93, 1, 1), outline=0.014))
    made += sleeves(rig, ol, SMOCK, wide=0.02)
    for side in "rl":  # long gauntlets
        made += [cone(HIDE, (0, 0, -0.085), 0.10, 0.135, 0.17, parent=rig.fore[side], outline=ol, bevel=0.015), torus("c98a55", (0, 0, 0.0), 0.135, 0.024, parent=rig.fore[side], outline=0.014)]
    return made + mitts(rig, ol, HIDE, 0.108)


def bottom_honey(rig, ol):
    made = trousers(rig, ol, "b98d5c") + boots(rig, ol, "6b7f4a", "4a4030", high=0.09)
    return made + [torus("8aa05f", (0, 0, -0.02), 0.118, 0.028, parent=rig.shin[side], outline=0.014) for side in "rl"]


def cape_honey(p, ol):
    """A wicker hive, carried like a basket. Two of its bees came along."""
    at = (-0.44, 0, -0.33)
    made = [torus(WICKER if i % 2 == 0 else "c58e45", (at[0], 0, at[2] + 0.095 * i), r, 0.066, parent=p, outline=OLT) for i, r in enumerate((0.25, 0.265, 0.26, 0.235, 0.185, 0.11))]
    made += [ball(WICKER, (at[0], 0, 0.20), (0.10, 0.10, 0.08), parent=p, outline=OLT), tube(WICKER, (at[0], 0, -0.10), 0.24, 0.40, parent=p, outline=0)]
    made += [ball("4a2f22", (at[0] - 0.24, 0, -0.18), (0.09, 0.085, 0.075), parent=p, outline=0.014)]
    made += [curve(HIDE, [(-0.20, s * 0.15, 0.10), (-0.05, s * 0.19, 0.16), (0.06, s * 0.18, 0.14)], 0.034, parent=p, outline=0.014) for s in (-1, 1)]
    return made + bee((-0.70, -0.28, 0.14), 0.075, p) + bee((-0.76, 0.16, -0.22), 0.065, p) + bee((-0.40, 0.42, -0.02), 0.065, p)


# ---- Field Watcher: a scarecrow and the crow that is not afraid of it ---------------------------------
SACK, FELT, HAY, TEAL, BRICK = "cfa873", "8b6a49", "f3cf62", "4f8f8c", "b9503f"


def hat_field(p, ol):
    made = [cone(FELT, (-0.05, 0, 0.82), 0.42, 0.27, 0.40, (0, -6, 0), parent=p, outline=ol, bevel=0.05), cone(FELT, (-0.17, 0.02, 1.07), 0.27, 0.13, 0.24, (0, -42, 0), parent=p, outline=ol, bevel=0.05)]
    disc_ = tube(FELT, (-0.03, 0, 0.62), 0.70, 0.05, parent=p, outline=ol)
    edit = bmesh.new()
    edit.from_mesh(disc_.data)
    for _ in range(2):
        bmesh.ops.inset_region(edit, faces=[f for f in edit.faces if len(f.verts) > 8], thickness=0.17)
    edit.to_mesh(disc_.data)
    edit.free()
    for v in disc_.data.vertices:  # an old brim that sags in waves
        r = math.hypot(v.co.x, v.co.y)
        a = math.atan2(v.co.y, v.co.x)
        v.co.z += (0.07 * math.sin(a * 3 + 0.6) - 0.04) * (r / 0.7) ** 2
        grow = 1 + 0.05 * math.sin(a * 7) * (r > 0.5)
        v.co.x, v.co.y = v.co.x * grow, v.co.y * grow
    made += [disc_, tube(BRICK, (-0.03, 0, 0.70), 0.425, 0.10, (0, -6, 0), parent=p, outline=0.014)]
    made.append(box(TEAL, (0.27, -0.23, 0.90), (0.05, 0.16, 0.15), (0, -20, -40), parent=p, outline=0.014, bevel=0.01))
    for angle in (-100, -128, -152, 100, 128, 152, 180):
        a = math.radians(angle)
        x, y = math.cos(a), math.sin(a)
        made.append(curve(HAY, [(x * 0.38, y * 0.40, 0.60), (x * 0.52, y * 0.54, 0.48), (x * 0.58, y * 0.60, 0.28)], 0.045, [1, 0.9, 0.1], parent=p, outline=0.014))
    # The crow, on the near side of the brim
    at = (0.05, -0.48, 0.76)
    made += [ball("3a3f58", at, (0.15, 0.10, 0.11), (0, -14, 0), parent=p, outline=OLT), ball("3a3f58", (at[0] + 0.13, at[1], at[2] + 0.12), 0.085, parent=p, outline=OLT),
             cone(HAY, (at[0] + 0.245, at[1], at[2] + 0.115), 0.036, 0.0, 0.11, (0, 90, 0), parent=p, outline=0.014), ball("ffffff", (at[0] + 0.165, at[1] - 0.07, at[2] + 0.145), 0.024, parent=p, outline=0, flat=True),
             ball("1d1a26", (at[0] + 0.175, at[1] - 0.088, at[2] + 0.145), 0.013, parent=p, outline=0, flat=True)]
    made += [feather("3a3f58", (at[0] - 0.08, at[2] - 0.01), angle, 0.23, 0.045, p, y=at[1]) for angle in (176, 192)] + [feather("50577a", (at[0] + 0.06, at[2] + 0.02), 196, 0.20, 0.05, p, y=at[1] - 0.09)]
    return made


def ragged(rig, ol, color, radius, z, count, parent):
    """A hem of uneven points."""
    made = []
    for i, (a, (x, y, _)) in enumerate(around(count, radius, 0)):
        size = (0.16, 0.10, 0.13)[i % 3]
        made.append(extrude(color, [(-0.085, 0.05), (0.085, 0.05), (0.05, -size * 0.6), (0.0, -size), (-0.06, -size * 0.45)], 0.035, (x * 0.93, y, z), (-8, 0, math.degrees(a) + 90), parent=parent, outline=0.018, bevel=0.008))
    return made


def top_field(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, SACK, 0.245) + [cone(SACK, (0, 0, -0.02), 0.285, 0.21, 0.22, parent=hips, scale=(0.92, 1, 1), outline=ol, bevel=0.02)] + ragged(rig, ol, SACK, 0.272, -0.12, 11, hips)
    made += tufts(HAY, chest, (0, 0, 0.13), 0.13, 12, 0.10, 0.034, spread=0.9)
    made += [box(TEAL, (0.215, -0.085, -0.02), (0.04, 0.13, 0.12), (0, -13, -18), parent=chest, outline=0.014, bevel=0.01), box(BRICK, (0.20, 0.115, -0.10), (0.04, 0.10, 0.10), (0, -13, 24), parent=chest, outline=0.014, bevel=0.01)]
    made += [curve("6b4a34", [(0.255, -0.13, z), (0.262, -0.04, z - 0.005)], 0.010, parent=chest, outline=0) for z in (0.02, -0.06)]
    made.append(torus("e8d9b0", (0, 0, -0.185), 0.232, 0.034, parent=chest, scale=(0.93, 1, 1), outline=0.016))
    made += [ball("e8d9b0", (0.235, -0.06, -0.185), 0.05, parent=chest, outline=0.014), curve("e8d9b0", [(0.24, -0.06, -0.19), (0.30, -0.09, -0.30), (0.30, -0.08, -0.40)], 0.024, [1, 1, 1.5], parent=chest, outline=0.014)]
    made += sleeves(rig, ol, SACK, wide=0.022)
    for side, s in (("r", -1), ("l", 1)):
        made += [box(BRICK if s < 0 else TEAL, (0.02, s * 0.115, -0.06), (0.11, 0.04, 0.10), (s * 4, 0, 0), parent=rig.arm[side], outline=0.014, bevel=0.01), torus("e8d9b0", (0, 0, -0.135), 0.115, 0.02, parent=rig.fore[side], outline=0.012)]
        made += tufts(HAY, rig.fore[side], (0, 0, -0.14), 0.09, 9, 0.12, 0.030, spread=0.75)
    return made


def bottom_field(rig, ol):
    made = trousers(rig, ol, "5f7f9c") + boots(rig, ol, "7a4f38", "4a352a")
    for side, s in (("r", -1), ("l", 1)):
        made += [box(HAY if s < 0 else BRICK, (0.105, 0, -0.03), (0.04, 0.12, 0.12), (0, 0, 0), parent=rig.shin[side], outline=0.014, bevel=0.01)]
        made += tufts(HAY, rig.shin[side], (0, 0, -0.12), 0.095, 9, 0.09, 0.028, spread=0.6)
    return made


def cape_field(p, ol):
    """An old checked blanket."""
    edge = [(-0.42, -0.60), (-0.32, -0.74), (-0.20, -0.62), (-0.08, -0.80), (0.05, -0.66), (0.18, -0.78), (0.30, -0.62), (0.42, -0.70)]
    made = [cloth(BRICK, [(-0.24, 0.02), (0.24, 0.02), (0.36, -0.30)] + edge[::-1] + [(-0.36, -0.30)], p, ol, tilt=17)]
    a = math.radians(17)
    for y in (-0.20, 0.0, 0.20):
        made.append(curve("7c3038", [(-0.19 + z * math.sin(a), y * (1 - z * 0.6), 0.13 + z * math.cos(a)) for z in (0.0, -0.3, -0.62)], 0.036, parent=p, outline=0))
    for z, wide in ((-0.16, 0.29), (-0.36, 0.36), (-0.55, 0.39)):
        made.append(curve(HAY, [(-0.19 + z * math.sin(a), y, 0.13 + z * math.cos(a)) for y in (-wide, 0, wide)], 0.033, parent=p, outline=0))
    made += [torus(BRICK, (0, 0, 0.14), 0.16, 0.055, parent=p, outline=OLT), ball(TEAL, (0.16, 0, 0.13), 0.05, parent=p, outline=0.014)]
    return made


# ---- Lantern Moth: wings, a soft collar and feelers ----------------------------------------------------
DUSK, DOWN, WING, EMBER, SHADE = "6a5798", "f6ead6", "e6c79c", "e58a54", "473a6e"


def hat_moth(p, ol):
    made = [torus(DUSK, (-0.05, 0, 0.62), 0.455, 0.045, (0, -34, 0), parent=p, outline=OLT, scale=(1, 1.04, 1))]
    made += [ball(DOWN, (0.25, y, 0.90 - abs(y) * 0.35), size, parent=p, outline=OLT, segments=18) for y, size in ((0, 0.10), (-0.15, 0.085), (0.15, 0.085))]
    made.append(ball("ffd873", (0.335, 0, 0.90), 0.05, parent=p, outline=0.014, flat=True))
    for s in (-1, 1):  # feathery feelers that curl outwards
        line = [(0.20, s * 0.13, 0.94), (0.22, s * 0.22, 1.14), (0.18, s * 0.38, 1.30), (0.10, s * 0.58, 1.33)]
        made.append(curve(SHADE, line, 0.026, [1.2, 1, 0.9, 0.7], parent=p, outline=0.016))
        for i in range(8):
            t = 0.22 + i * 0.105
            at = min(int(t * 3), 2)
            f = t * 3 - at
            x, y, z = (line[at][k] + (line[at + 1][k] - line[at][k]) * f for k in range(3))
            size = 0.13 * math.sin(math.pi * (0.2 + i * 0.095))
            for way in (1, -1):
                lean = (1 - t) * way
                made.append(curve(WING, [(x, y, z), (x, y + s * size * (0.35 + lean), z + size * way * (0.35 + t))], 0.018, [1, 0.5], parent=p, outline=0.012))
        made.append(ball(EMBER, line[-1], 0.045, parent=p, outline=0.014))
    return made


def top_moth(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, DUSK, 0.215) + bell(rig, ol, DUSK, 0.50, 0.37, 0.19)
    made += fluff(DOWN, hips, (0, 0, -0.39), 0.35, 0.072, 15)
    for i, (a, (x, y, z)) in enumerate(around(8, 0.30, -0.24, 10)):  # moons on the hem
        made.append(ball(WING if i % 2 else EMBER, (x * 0.96, y * 1.03, z), (0.055, 0.055, 0.055), parent=hips, outline=0.012, segments=18))
    made += [tube(SHADE, (0, 0, -0.17), 0.222, 0.09, parent=chest, scale=(0.93, 1, 1), outline=0.014)]
    made += fluff(DOWN, chest, (0.01, 0, 0.09), 0.185, 0.095, 12, 1.1) + fluff(DOWN, chest, (0.01, 0, 0.0), 0.19, 0.07, 12, 1.05)
    # A little lantern at the belt
    at = (0.21, -0.17, -0.33)
    made += [curve(SHADE, [(0.19, -0.14, -0.18), (at[0], at[1], at[2] + 0.09)], 0.014, parent=chest, outline=0.010), tube("ffd873", at, 0.06, 0.11, parent=chest, outline=0.016), cone(SHADE, (at[0], at[1], at[2] + 0.075), 0.075, 0.02, 0.05, parent=chest, outline=0.014),
             tube(SHADE, (at[0], at[1], at[2] - 0.065), 0.066, 0.025, parent=chest, outline=0.012), ball("fff6cf", (at[0] + 0.03, at[1] - 0.04, at[2]), 0.032, parent=chest, outline=0, flat=True)]
    for side in "rl":
        made += [cone(DUSK, (0, 0, -0.075), 0.105, 0.10, 0.22, parent=rig.arm[side], outline=ol, bevel=0.04), cone(DUSK, (0, 0, -0.055), 0.145, 0.088, 0.17, parent=rig.fore[side], outline=ol, bevel=0.02)]
        made += fluff(DOWN, rig.fore[side], (0, 0, -0.135), 0.115, 0.052, 10, outline=0.016)
    return made


def bottom_moth(rig, ol):
    made = trousers(rig, ol, SHADE) + boots(rig, ol, "8d6fb0", "473a6e")
    for side in "rl":
        made += fluff(DOWN, rig.shin[side], (0, 0, -0.09), 0.10, 0.045, 9, outline=0.016)
    return made


def cape_moth(p, ol):
    """Two pairs of wings with moon-shaped eyes."""
    made = []
    for s in (-1, 1):
        lower = [(0.05, 0.02), (0.36, -0.06), (0.64, -0.24), (0.70, -0.50), (0.56, -0.74), (0.38, -0.84), (0.24, -0.70), (0.10, -0.42)]
        upper = [(0.05, -0.06), (0.12, 0.14), (0.44, 0.42), (0.84, 0.60), (1.12, 0.58), (1.16, 0.34), (1.02, 0.02), (0.74, -0.18), (0.38, -0.26)]
        for shape, color, x, tilt in ((lower, EMBER, -0.24, 16), (upper, WING, -0.20, 10)):
            made.append(cloth(SHADE, [(y * s, z) for y, z in shape], p, ol, x=x, tilt=tilt, z=0.06))
            mid = (sum(y for y, _ in shape) / len(shape), sum(z for _, z in shape) / len(shape))
            made.append(cloth(color, [((mid[0] + (y - mid[0]) * 0.80) * s, mid[1] + (z - mid[1]) * 0.80) for y, z in shape], p, 0, x=x, tilt=tilt, depth=0.075, z=0.06))
            spot = (0.82, 0.26) if shape is upper else (0.45, -0.44)
            a = math.radians(tilt)
            at = (x + spot[1] * math.sin(a), spot[0] * s, 0.06 + spot[1] * math.cos(a))
            size = 0.165 if shape is upper else 0.12
            made += [disc(SHADE, at, size, p, 0.10, 0), disc("ffd873" if shape is upper else DOWN, at, size * 0.68, p, 0.115, 0), disc(DUSK, at, size * 0.34, p, 0.13, 0)]
    return made


# ---- First Snow: everything a long winter road asks for ------------------------------------------------
PINE, FUR, RUST, NAVY, WOOL = "3f8a94", "f8f4ea", "e07a4a", "43527a", "f0b85a"


def hat_snow(p, ol):
    made = [ball(PINE, (-0.04, 0, 0.62), (0.49, 0.505, 0.40), parent=p, outline=ol)]
    made += [curve("2f6b76", [(-0.02 + math.cos(a) * 0.49, math.sin(a) * 0.50, 0.66), (-0.03 + math.cos(a) * 0.36, math.sin(a) * 0.37, 0.90), (-0.04, 0, 1.02)], 0.016, parent=p, outline=0) for a in [math.radians(d) for d in range(-160, 181, 40)]]
    made += [ball(FUR, (-0.04, 0, 1.06), 0.125, parent=p, outline=ol)]
    for a, (x, y, z) in around(15, 0.465, 0.62, y_scale=1.05):  # a thick roll of fur, higher in front
        made.append(ball(FUR, (-0.04 + x, y, z + 0.09 * math.cos(a)), 0.115, parent=p, outline=OLT, segments=18))
    for s in (-1, 1):  # ear flaps
        made += [ball(PINE, (-0.02, s * 0.49, 0.36), (0.16, 0.055, 0.21), parent=p, outline=OLT), ball(FUR, (0.0, s * 0.47, 0.15), (0.10, 0.06, 0.07), parent=p, outline=OLT),
                 curve(RUST, [(0.0, s * 0.49, 0.12), (0.03, s * 0.50, 0.0), (0.02, s * 0.47, -0.10)], 0.024, [1, 1, 1.4], parent=p, outline=0.014), ball(RUST, (0.02, s * 0.47, -0.12), 0.05, parent=p, outline=0.014)]
    # Goggles pushed up on the fur
    for y in (-0.15, 0.13):
        made += [tube(RUST, (0.47, y, 0.79), 0.115, 0.08, (0, 66, y * -60), parent=p, outline=OLT), tube("a9e2ee", (0.495, y, 0.80), 0.082, 0.08, (0, 66, y * -60), parent=p, outline=0), ball("ffffff", (0.545, y - 0.03, 0.84), 0.024, parent=p, outline=0, flat=True)]
    return made


def top_snow(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = [ball(PINE, (0, 0, z), (r * 0.95, r, 0.10), parent=chest, outline=ol) for z, r in ((0.05, 0.215), (-0.07, 0.245), (-0.19, 0.265))]  # quilted rolls
    made += [cone(PINE, (0, 0, -0.05), 0.31, 0.24, 0.24, parent=hips, scale=(0.93, 1, 1), outline=ol, bevel=0.03)] + fluff(FUR, hips, (0, 0, -0.175), 0.285, 0.078, 14)
    for side in "rl":
        made.append(cone(PINE, (0, 0, -0.09), 0.16, 0.13, 0.18, parent=rig.leg[side], outline=ol, bevel=0.03))
    made += [curve(FUR, [(0.215, 0.02, 0.06), (0.262, 0.02, -0.07), (0.285, 0.02, -0.20), (0.30, 0.02, -0.38)], 0.038, parent=chest, outline=0.014)]
    made += [curve(WOOL, [(0.245 - z * 0.12, -0.07, z), (0.27 - z * 0.12, 0.02, z), (0.245 - z * 0.12, 0.11, z)], 0.022, parent=chest, outline=0.012) for z in (-0.06, -0.18)]
    # A long scarf, thrown over the shoulder
    made += [torus(RUST, (0.01, 0, 0.125), 0.185, 0.075, (0, -4, 0), parent=chest, outline=OLT), curve(RUST, [(-0.12, -0.12, 0.13), (-0.34, -0.20, 0.10), (-0.56, -0.26, -0.04), (-0.78, -0.24, 0.02)], 0.078, [0.9, 1.0, 1.1, 1.0], parent=chest, outline=OLT)]
    made += [torus(WOOL, at, 0.080, 0.022, (0, turn, 20), parent=chest, outline=0) for at, turn in (((-0.45, -0.235, 0.035), 62), ((-0.66, -0.25, -0.02), 95))]
    made += [curve(RUST, [(-0.78, -0.24 + d, 0.02), (-0.88, -0.24 + d * 2.2, 0.0 + d * 0.5)], 0.024, [1, 0.6], parent=chest, outline=0.012) for d in (-0.05, 0.0, 0.05)]
    for side in "rl":
        arm, fore = rig.arm[side], rig.fore[side]
        made += [ball(PINE, (0, 0, -0.01), (0.135, 0.13, 0.10), parent=arm, outline=ol), ball(PINE, (0, 0, -0.12), (0.12, 0.118, 0.085), parent=arm, outline=ol), ball(PINE, (0, 0, -0.045), (0.122, 0.12, 0.085), parent=fore, outline=ol)]
        made += fluff(FUR, fore, (0, 0, -0.115), 0.085, 0.052, 8, outline=0.016)
    return made + mitts(rig, ol, RUST, 0.115)


def bottom_snow(rig, ol):
    made = trousers(rig, ol, NAVY) + boots(rig, ol, "9a6a48", "5a4030", high=0.05, wide=0.015)
    for side in "rl":
        shin = rig.shin[side]
        made += fluff(FUR, shin, (0, 0, -0.045), 0.10, 0.056, 9, outline=0.016)
        made += [curve(WOOL, [(0.125, -0.06, z), (0.145, 0, z - 0.015), (0.125, 0.06, z)], 0.015, parent=shin, outline=0) for z in (-0.12, -0.17)]
    return made


def cape_snow(p, ol):
    """A rucksack with a rolled blanket, a pair of snowshoes and a tin cup."""
    made = [ball("b5804f", (-0.38, 0, -0.10), (0.18, 0.24, 0.26), parent=p, outline=ol), ball("9a6a48", (-0.42, 0, 0.03), (0.17, 0.25, 0.13), parent=p, outline=ol), ball("c9935d", (-0.55, 0, -0.17), (0.08, 0.14, 0.11), parent=p, outline=OLT)]
    made += [tube(WOOL, (-0.38, 0, 0.24), 0.125, 0.66, (90, 0, 0), parent=p, outline=ol, bevel=0.03)]
    made += [torus(RUST, (-0.38, y, 0.24), 0.126, 0.024, (90, 0, 0), parent=p, outline=0.012) for y in (-0.17, 0.17)] + [torus("d9973c", (-0.38, s * 0.33, 0.24), 0.06, 0.016, (90, 0, 0), parent=p, outline=0) for s in (-1, 1)]
    for s in (-1, 1):  # snowshoes on both sides
        x, y = -0.44, s * 0.32
        made.append(torus("8a5a38", (x, y, -0.12), 0.135, 0.026, (90 - s * 8, 0, 0), (1, 1.9, 1), parent=p, outline=0.016))
        made += [curve("e8d9b0", [(x - 0.12, y, -0.12 + d), (x + 0.12, y, -0.12 + d)], 0.012, parent=p, outline=0.006) for d in (-0.13, 0.0, 0.13)] + [curve("e8d9b0", [(x, y, 0.13), (x, y, -0.37)], 0.012, parent=p, outline=0.006)]
        made.append(curve("9a6a48", [(-0.22, s * 0.15, 0.08), (-0.04, s * 0.20, 0.17), (0.06, s * 0.19, 0.12)], 0.036, parent=p, outline=0.014))
    return made + [tube("b9c7d6", (-0.60, -0.17, -0.36), 0.055, 0.09, (0, 14, 0), parent=p, outline=0.016)]


# ---- Deep Bell: a copper helmet and heavy boots ---------------------------------------------------------
COPPER, CANVAS, GLEAM, KELP, LEAD = "cf7f4c", "557a72", "eec25a", "3c5a5c", "8a93a3"


def hat_diver(p, ol):
    middle, r = (-0.02, 0, 0.40), 0.62
    shell = ball(COPPER, middle, r, parent=p, outline=0, segments=56)
    look = math.radians(-13)
    way = (math.cos(look), math.sin(look), -0.10)
    edit = bmesh.new()
    edit.from_mesh(shell.data)
    faces = [f for f in edit.faces if f.calc_center_median().normalized().dot(way) > 0.755 or f.calc_center_median().z < -0.47]
    bmesh.ops.delete(edit, geom=faces, context="FACES")
    edit.to_mesh(shell.data)
    edit.free()
    thick = shell.modifiers.new("Thick", "SOLIDIFY")
    thick.thickness, thick.offset = 0.03, 1
    made = [finish(shell, COPPER, outline=ol, parent=p)]
    deep = 0.77 * r  # the brass ring of the front window
    ring = (middle[0] + way[0] * deep, middle[1] + way[1] * deep, middle[2] + way[2] * deep)
    made.append(torus(GLEAM, ring, 0.415, 0.06, (0, 96, math.degrees(look)), parent=p, outline=OLT))
    for i in range(10):
        a = math.radians(36 * i + 18)
        side, up = math.cos(a) * 0.415, math.sin(a) * 0.415
        made.append(ball(COPPER, (ring[0] + 0.055 - math.sin(look) * side, ring[1] + math.cos(look) * side, ring[2] + up), 0.028, parent=p, outline=0.010, segments=14))
    for s in (-1, 1):  # a small window on each side
        at = (-0.10, s * 0.60, 0.44)
        made += [torus(GLEAM, at, 0.17, 0.045, (90, 0, 0), parent=p, outline=OLT), tube("8fd6d9", (at[0], s * 0.615, at[2]), 0.16, 0.06, (90, 0, 0), parent=p, outline=0), ball("ffffff", (at[0] + 0.05, s * 0.65, at[2] + 0.06), (0.045, 0.012, 0.03), parent=p, outline=0, flat=True)]
        made += [curve(GLEAM, [(at[0] - 0.15, s * 0.66, at[2] + d), (at[0] + 0.15, s * 0.66, at[2] + d)], 0.014, parent=p, outline=0.008) for d in (-0.05, 0.05)]
    made += [torus(GLEAM, (-0.02, 0, -0.06), 0.42, 0.06, parent=p, outline=OLT), tube(GLEAM, (-0.06, 0, 1.03), 0.10, 0.10, parent=p, outline=OLT, bevel=0.02), torus(LEAD, (-0.06, 0, 1.13), 0.085, 0.028, (90, 0, 0), parent=p, outline=0.016)]
    return made


def top_diver(rig, ol):
    chest, hips = rig.chest, rig.hips
    made = trunk(rig, ol, CANVAS, 0.25) + [cone(CANVAS, (0, 0, 0.0), 0.265, 0.235, 0.18, parent=hips, scale=(0.93, 1, 1), outline=ol, bevel=0.03)]
    made += [cone(COPPER, (0, 0, 0.055), 0.285, 0.18, 0.17, parent=chest, scale=(0.9, 1.05, 1), outline=ol, bevel=0.03), torus(GLEAM, (0, 0, -0.025), 0.285, 0.03, parent=chest, scale=(0.9, 1.05, 1), outline=0.016)]
    made += [ball(GLEAM, (x * 0.87, y * 1.02, 0.02), 0.028, parent=chest, outline=0.010, segments=14) for _, (x, y, _) in around(8, 0.27, 0, 10)]
    made += [tube("6b4a34", (0, 0, -0.19), 0.255, 0.06, parent=chest, scale=(0.93, 1, 1), outline=0.014)] + [box(LEAD, (x * 0.95, y, -0.205), (0.09, 0.11, 0.11), (0, 0, math.degrees(a)), parent=chest, outline=0.016, bevel=0.02) for a, (x, y, _) in around(7, 0.25, 0, 0)]
    made += [curve("e8d9b0", [(0.24, -0.10, -0.03), (0.275, -0.02, -0.12), (0.24, 0.10, -0.18)], 0.024, parent=chest, outline=0.012)]
    made += sleeves(rig, ol, CANVAS, wide=0.022)
    for side in "rl":
        made += [torus(KELP, (0, 0, z), 0.112, 0.016, parent=rig.arm[side], outline=0) for z in (-0.06, -0.12)] + [torus(GLEAM, (0, 0, -0.13), 0.108, 0.034, parent=rig.fore[side], outline=0.016)]
    return made + mitts(rig, ol, "c0563f", 0.118)


def bottom_diver(rig, ol):
    made = trousers(rig, ol, CANVAS) + boots(rig, ol, COPPER, LEAD, wide=0.028)
    for side in "rl":
        shin = rig.shin[side]
        made += [cone(CANVAS, (0, 0, -0.045), 0.145, 0.12, 0.13, parent=shin, outline=ol, bevel=0.03), torus(GLEAM, (0, 0, -0.115), 0.140, 0.03, parent=shin, outline=0.016), ball(GLEAM, (0.17, 0, -0.245), (0.085, 0.11, 0.075), parent=shin, outline=0.016)]
        made.append(ball(KELP, (0.09, 0, 0.0), (0.06, 0.09, 0.09), parent=shin, outline=0.014))
    return made


def cape_diver(p, ol):
    """Two bottles of air with a hose, and a bell for whoever comes home."""
    made = []
    for s in (-1, 1):
        made += [tube(COPPER, (-0.37, s * 0.17, -0.12), 0.145, 0.46, parent=p, outline=ol, bevel=0.03), ball(COPPER, (-0.37, s * 0.17, 0.10), (0.145, 0.145, 0.11), parent=p, outline=ol), tube(GLEAM, (-0.37, s * 0.17, 0.23), 0.045, 0.09, parent=p, outline=0.016)]
        made += [torus(GLEAM, (-0.37, s * 0.17, z), 0.146, 0.026, parent=p, outline=0.014) for z in (-0.28, 0.02)]
        made.append(curve(KELP, [(-0.37, s * 0.17, 0.26), (-0.44, s * 0.34, 0.42), (-0.30, s * 0.50, 0.36), (-0.12, s * 0.42, 0.14)], 0.040, parent=p, outline=OLT))
        made.append(curve("6b4a34", [(-0.22, s * 0.15, 0.10), (-0.05, s * 0.20, 0.16), (0.06, s * 0.19, 0.12)], 0.034, parent=p, outline=0.014))
    return made + [cone(GLEAM, (-0.40, 0, -0.42), 0.10, 0.045, 0.13, parent=p, outline=OLT, bevel=0.02), ball(LEAD, (-0.40, 0, -0.49), 0.035, parent=p, outline=0.012)]


NAMES = ("blossom", "opening", "honey", "field", "moth", "snow", "diver")
PIECES = {part + n for n in NAMES for part in ("hat_", "cape_", "top_", "bottom_")}
for prefix, table in (("hat_", gear_wear.HATS), ("cape_", gear_wear.CAPES), ("top_", gear_wear.CLOTHES), ("bottom_", gear_wear.CLOTHES)):
    table.update({prefix + n: globals()[prefix + n] for n in NAMES})
