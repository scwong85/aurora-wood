"""Designs for everything worn: hats, capes, shields and clothes. Names end in the tier, e.g. top_heavy_4.

Colour keys are the same as in gear_weapons.py: near-white and grey take the item's tint, gold its trim, pink its gem.
From tier 3 on the three armour families part ways: heavy wears plate, cloth a robe, light a long coat.
"""
import math

import bmesh
import bpy

from gear_weapons import D, GEM, GOLD, GRIP, N, OLT, bladed
from toon import ball, box, cone, curve, extrude, torus, tube

IVORY = "ffe2ac"  # feathers and horns keep their own colour


def feather(color, at, angle, length, width, parent, y=0.0, lean=0.0, outline=OLT):
    """A flat plume in the XZ plane of its joint. `lean` tips it outwards."""
    obj = bladed(color, [(0, width * 0.4), (length * 0.35, width), (length * 0.75, width * 0.75), (length, 0)], (0, 0), angle, ridge=0.35, outline=outline)
    obj.rotation_euler = (math.radians(lean), 0, 0)
    obj.location = (at[0], y, at[1])
    obj.parent = parent
    return obj


def fan(at, y, side, start, step, sizes, width, parent, colors, lean=12):
    """A wing of several feathers on one side of the body."""
    return [feather(colors[i % len(colors)], at, start + step * i, size, width, parent, y=y + side * 0.012 * i, lean=-side * lean) for i, size in enumerate(sizes)]


def stud(at, size, parent, bezel=True):
    """A gem facing the front and the camera."""
    made = [ball(GEM, at, size, parent=parent, outline=0.014)]
    made.append(ball("ffffff", (at[0] + size * 0.55, at[1] - size * 0.62, at[2] + size * 0.5), size * 0.24, parent=parent, outline=0, flat=True))
    if bezel:
        made.append(torus(GOLD, (at[0] - size * 0.15, at[1], at[2]), size * 1.12, size * 0.34, (0, 90, 0), parent=parent, outline=0.014))
    return made


# ---- Hats: the head is a ball of about 0.43 around (0, 0, 0.36), hair reaches 0.47 ------------------
def hat_straw(p, ol):
    return [cone(N, (-0.03, 0, 0.625), 0.70, 0.62, 0.05, parent=p, outline=ol, bevel=0.02),
            cone(N, (-0.03, 0, 0.77), 0.43, 0.33, 0.28, parent=p, outline=ol, bevel=0.08),
            tube("d9604a", (-0.03, 0, 0.675), 0.435, 0.08, parent=p, outline=0.012)]


def hat_cap(p, ol):
    return [ball(N, (-0.05, 0, 0.60), (0.47, 0.485, 0.33), parent=p, outline=ol),
            ball(N, (0.36, 0, 0.60), (0.26, 0.34, 0.05), parent=p, outline=ol)]


def hat_helmet(p, ol):
    return [ball(N, (-0.03, 0, 0.64), (0.485, 0.505, 0.35), parent=p, outline=ol),
            torus(D, (-0.03, 0, 0.58), 0.485, 0.045, parent=p, outline=ol, scale=(1, 1.04, 1)),
            tube(D, (0.40, 0, 0.72), 0.115, 0.10, (0, 68, 0), parent=p, outline=ol, bevel=0.02),
            ball("fff2a8", (0.43, 0, 0.735), 0.075, parent=p, outline=0, flat=True)]


def crest(color, p, height, x0=0.30, x1=-0.46, base=0.86, depth=0.09, spikes=5):
    """A fin along the middle of a helmet, front to back."""
    points = []
    for i in range(spikes * 2 + 1):
        s = i / (spikes * 2)
        x = x0 + (x1 - x0) * s
        dome = base + 0.10 * math.sin(math.pi * (0.25 + s * 0.62)) - 0.26 * max(0, s - 0.6)
        points.append((x - (0.07 if i % 2 else 0), dome + height * (0.45 + 0.75 * math.sin(math.pi * (0.12 + 0.72 * s))) * (1.0 if i % 2 else 0.72)))
    points += [(x1 + 0.12, base - 0.32), (x0 - 0.05, base - 0.16)]
    return extrude(color, points, depth, parent=p, outline=OLT, bevel=0.018)


def hat_heavy_2(p, ol):
    made = [ball(N, (-0.03, 0, 0.65), (0.49, 0.51, 0.36), parent=p, outline=ol),
            torus(D, (-0.03, 0, 0.58), 0.49, 0.05, parent=p, outline=ol, scale=(1, 1.04, 1)),
            curve(GOLD, [(0.46, 0, 0.60), (0.38, 0, 0.86), (0.0, 0, 1.01), (-0.36, 0, 0.88), (-0.51, 0, 0.60)], 0.04, parent=p, outline=0.016)]
    for s in (-1, 1):
        made.append(ball(GOLD, (0.02, s * 0.5, 0.57), 0.06, parent=p, outline=0.016))
        made.append(cone(N, (0.0, s * 0.475, 0.36), 0.07, 0.12, 0.30, parent=p, scale=(1.1, 0.45, 1), outline=OLT, bevel=0.02))
    return made


def horn(p, side, reach, thick, color=IVORY):
    s = side
    return curve(color, [(0.05, s * 0.44, 0.66), (0.08, s * (0.60 + 0.12 * reach), 0.74), (0.12, s * (0.66 + 0.16 * reach), 0.86 + 0.18 * reach), (0.22, s * (0.56 + 0.12 * reach), 1.0 + 0.42 * reach)],
                 thick, [1.25, 1.1, 0.75, 0.05], parent=p, outline=OLT)


def helm(p, ol):
    made = [ball(N, (-0.03, 0, 0.655), (0.50, 0.52, 0.365), parent=p, outline=ol),
            torus(GOLD, (-0.03, 0, 0.59), 0.50, 0.05, parent=p, outline=0.018, scale=(1, 1.04, 1)),
            extrude(N, [(0, 0.02), (0.14, 0.0), (0.05, -0.09), (0, -0.13), (-0.05, -0.09), (-0.14, 0.0)], 0.05, (0.48, 0, 0.62), (-8, 0, 90), parent=p, outline=OLT, bevel=0.012)]
    for s in (-1, 1):  # cheek guards
        made.append(extrude(N, [(-0.17, 0.10), (0.20, 0.10), (0.21, -0.12), (0.10, -0.30), (-0.06, -0.24), (-0.17, -0.06)], 0.05, (0.04, s * 0.485, 0.46), (0, 0, s * 5), parent=p, outline=OLT, bevel=0.015))
        made.append(curve(GOLD, [(0.24, s * 0.52, 0.36), (0.15, s * 0.525, 0.18), (-0.01, s * 0.525, 0.24)], 0.02, parent=p, outline=0.012))
    return made


def hat_heavy_3(p, ol):
    made = helm(p, ol) + [crest(GEM, p, 0.17)]
    made.append(curve(GOLD, [(0.45, 0, 0.62), (0.36, 0, 0.87), (0.0, 0, 1.01), (-0.36, 0, 0.87), (-0.51, 0, 0.60)], 0.045, parent=p, outline=0.016))
    for s in (-1, 1):
        made.append(horn(p, s, 0.15, 0.075))
        made.append(tube(GOLD, (0.05, s * 0.52, 0.665), 0.105, 0.05, (90 - s * 25, 0, 0), parent=p, outline=0.016))
    return made + stud((0.475, 0, 0.68), 0.065, p)


def hat_heavy_4(p, ol):
    made = helm(p, ol) + [crest(GEM, p, 0.27, x0=0.24, x1=-0.58, spikes=6, depth=0.10)]
    for i, (x, z, a, size) in enumerate(((0.47, 0.60, 82, 0.34), (0.42, 0.60, 84, 0.26))):  # crown points on the brow
        for s in ((0,) if i == 0 else (-1, 1)):
            made.append(feather(GOLD, (x - 0.02 * i, z), a, size, 0.075, p, y=s * 0.22, lean=-s * 14))
    for s in (-1, 1):
        made.append(horn(p, s, 0.75, 0.10))
        made.append(tube(GOLD, (0.05, s * 0.53, 0.67), 0.13, 0.055, (90 - s * 25, 0, 0), parent=p, outline=0.016))
        made += fan((-0.02, 0.62), s * 0.55, s, 118, 19, (0.50, 0.46, 0.38, 0.28), 0.075, p, (IVORY, GOLD), lean=24)
        made += [ball(GEM, (0.0, s * 0.565, 0.60), 0.065, parent=p, outline=0.016)]
    return made + stud((0.50, 0, 0.70), 0.085, p)


def brim(p, ol, radius, z=0.60, color=N, edge=None, sag=0.0):
    made = [cone(color, (-0.03, 0, z), radius, radius * 0.9, 0.05, parent=p, outline=ol, bevel=0.02)]
    if edge:
        made.append(torus(edge, (-0.03, 0, z - 0.01), radius, 0.028, parent=p, outline=0.016))
    return made


def star(color, at, size, p, turn=0.0, axis="y"):
    points = []
    for i in range(10):
        a = math.radians(90 + 36 * i)
        r = size * (1.0 if i % 2 == 0 else 0.46)
        points.append((math.cos(a) * r, math.sin(a) * r))
    return extrude(color, points, size * 0.4, at, (0, 0, turn), parent=p, outline=0.014, bevel=0.01)


def hat_wizard(p, ol):
    return brim(p, ol, 0.68) + [
        cone(N, (-0.05, 0, 0.80), 0.42, 0.24, 0.40, (0, -8, 0), parent=p, outline=ol),
        cone(N, (-0.15, 0, 1.07), 0.25, 0.02, 0.36, (0, -42, 0), parent=p, outline=ol),
        tube(GOLD, (-0.03, 0, 0.655), 0.425, 0.08, parent=p, outline=0.012),
        ball("ffe58a", (0.30, -0.16, 0.86), 0.06, parent=p, outline=0.012, flat=True)]


def pointed(p, points, radius, taper, ol):
    return curve(N, points, radius, taper, parent=p, outline=ol)


def hat_cloth_3(p, ol):
    made = brim(p, ol, 0.76, edge=GOLD)
    made.append(pointed(p, [(-0.03, 0, 0.58), (-0.05, 0, 0.86), (-0.16, 0, 1.12), (-0.40, 0, 1.24), (-0.56, 0, 1.06)], 0.42, [1.0, 0.78, 0.48, 0.24, 0.03], ol))
    made.append(tube(GEM, (-0.03, 0, 0.665), 0.435, 0.10, parent=p, outline=0.014))
    made += [torus(GOLD, (-0.03, 0, 0.72), 0.42, 0.022, parent=p, outline=0.012), star(GOLD, (0.36, -0.22, 0.86), 0.12, p, 58)]
    made += [star(GOLD, (-0.57, 0, 0.98), 0.085, p, 50), torus(GOLD, (-0.13, 0, 1.02), 0.265, 0.024, (0, -24, 0), parent=p, outline=0.012)]
    return made + stud((0.41, 0, 0.70), 0.07, p)


def hat_cloth_4(p, ol):
    made = brim(p, ol, 0.86, edge=GOLD) + [torus(GEM, (-0.03, 0, 0.63), 0.70, 0.016, parent=p, outline=0.008)]
    made.append(pointed(p, [(-0.03, 0, 0.56), (-0.03, 0, 0.90), (-0.10, 0, 1.20), (-0.34, 0, 1.46), (-0.62, 0, 1.36)], 0.45, [1.0, 0.80, 0.52, 0.28, 0.03], ol))
    made.append(tube(GEM, (-0.03, 0, 0.67), 0.46, 0.12, parent=p, outline=0.014))
    made += [torus(GOLD, (-0.03, 0, 0.735), 0.45, 0.028, parent=p, outline=0.012), torus(GOLD, (-0.07, 0, 1.06), 0.315, 0.026, (0, -14, 0), parent=p, outline=0.012),
             torus(GOLD, (-0.20, 0, 1.31), 0.19, 0.024, (0, -44, 0), parent=p, outline=0.012)]
    # A crescent moon in front, and a tilted ring with stars around the point.
    points = [(math.cos(a) * 0.17, math.sin(a) * 0.17) for a in [math.radians(200 + 25 * i) for i in range(10)]]
    made.append(curve(GOLD, [(0.42, -0.16 + x * 0.85, 0.92 + z) for x, z in points], 0.045, [0.1, 0.6, 0.9, 1.1, 1.2, 1.2, 1.1, 0.9, 0.6, 0.1], parent=p, outline=0.016))
    made.append(torus(GOLD, (-0.10, 0, 1.14), 0.56, 0.02, (16, -18, 0), parent=p, outline=0.012))
    for angle, size in ((-75, 0.10), (-150, 0.08), (20, 0.09), (110, 0.08)):
        a = math.radians(angle)
        x, y = math.cos(a) * 0.56, math.sin(a) * 0.56
        made.append(star(GEM if angle in (-75, 110) else GOLD, (-0.10 + x * 0.95, y * 0.96, 1.14 + x * 0.31 + y * 0.27), size, p, 50))
    for s in (-1, 1):
        made += fan((-0.10, 0.64), s * 0.44, s, 140, 20, (0.42, 0.36, 0.28), 0.07, p, (IVORY, GOLD), lean=20)
    made.append(ball(GEM, (-0.66, 0, 1.30), 0.07, parent=p, outline=0.016))
    return made + stud((0.44, 0, 0.72), 0.09, p)


def plume(color, p, side, length, lift, radius=0.085, start=(0.0, 0.66)):
    s = side
    return curve(color, [(start[0], s * 0.44, start[1]), (-0.22 * length, s * 0.52, 0.72 + 0.32 * lift), (-0.52 * length, s * 0.52, 0.78 + 0.42 * lift), (-0.86 * length, s * 0.46, 0.66 + 0.24 * lift)],
                 radius, [0.35, 1.15, 1.0, 0.06], parent=p, outline=OLT)


def hat_light_2(p, ol):
    return hat_cap(p, ol) + [plume(IVORY, p, -1, 0.85, 1.0, 0.075), torus(GOLD, (-0.04, 0, 0.60), 0.482, 0.028, parent=p, outline=0.014),
                             ball(GOLD, (0.0, -0.49, 0.64), 0.06, parent=p, outline=0.016)]


def rakish(p, ol, radius, edge):
    """A wide ranger's hat with the brim turned up on both sides."""
    made = [cone(N, (-0.03, 0, 0.78), 0.45, 0.35, 0.34, parent=p, outline=ol, bevel=0.10)]
    disc = cone(N, (-0.03, 0, 0.62), radius, radius * 0.96, 0.05, parent=p, outline=ol, vertices=48)
    rim = torus(edge, (-0.03, 0, 0.62), radius, 0.028, parent=p, outline=0.016)
    for obj in (disc, rim):  # bend the sides up and draw the front to a point
        if obj is disc:
            edit = bmesh.new()
            edit.from_mesh(obj.data)
            for _ in range(2):
                bmesh.ops.inset_region(edit, faces=[f for f in edit.faces if len(f.verts) > 8], thickness=radius * 0.3)
            edit.to_mesh(obj.data)
            edit.free()
        for v in obj.data.vertices:
            side = abs(v.co.y) / radius
            v.co.z += 0.34 * side ** 2.4 - 0.05 * max(0, v.co.x) / radius
            v.co.y *= 1.0 - 0.18 * side
            v.co.x *= 1.0 + (0.12 if v.co.x > 0 else 0.0) * (1 - side)
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
    return made + [disc, rim, tube(GEM, (-0.03, 0, 0.72), 0.452, 0.09, parent=p, outline=0.014), torus(edge, (-0.03, 0, 0.77), 0.44, 0.022, parent=p, outline=0.012)]


def hat_light_3(p, ol):
    made = rakish(p, ol, 0.70, GOLD)
    made += [plume(IVORY, p, -1, 1.0, 1.35, 0.10), plume(GEM, p, -1, 0.8, 0.75, 0.075, (-0.04, 0.66))]
    return made + [ball(GOLD, (0.02, -0.53, 0.76), 0.075, parent=p, outline=0.016), ball(GEM, (0.05, -0.58, 0.77), 0.045, parent=p, outline=0.01)]


def hat_light_4(p, ol):
    made = rakish(p, ol, 0.80, GOLD)
    for s in (-1, 1):
        made += fan((-0.02, 0.78), s * 0.56, s, 112, 17, (0.66, 0.64, 0.56, 0.46, 0.34), 0.085, p, (IVORY, GOLD), lean=16)
        made += [ball(GOLD, (0.02, s * 0.62, 0.80), 0.095, parent=p, outline=0.016), ball(GEM, (0.06, s * 0.67, 0.81), 0.06, parent=p, outline=0.012)]
    made += [plume(GEM, p, -1, 1.25, 1.0, 0.11, (-0.1, 0.74)), plume(GEM, p, 1, 1.05, 1.5, 0.10, (-0.1, 0.74))]
    made.append(feather(GOLD, (0.41, 0.70), 80, 0.38, 0.09, p))
    for s in (-1, 1):
        made.append(feather(GOLD, (0.38, 0.70), 84, 0.26, 0.07, p, y=s * 0.15, lean=-s * 18))
    return made + stud((0.47, 0, 0.74), 0.085, p)


def lit_antlers(p, start, reach, height, thick, back=-0.10):
    """Golden antlers with a light on every point, like the stag's."""
    made = []
    for s in (-1, 1):
        x, y, z = start
        beam = [(x, s * y, z), (x + back * 0.8, s * (y + reach * 0.45), z + height * 0.38), (x + back, s * (y + reach * 0.9), z + height * 0.72), (x + back * 0.2, s * (y + reach), z + height)]
        made.append(curve(GOLD, beam, thick, [1.3, 1.1, 0.9, 0.3], parent=p, outline=OLT))
        for (a, b, c), (dx, dy, dz) in ((beam[1], (0.20, 0.03, 0.17)), (beam[1], (-0.18, 0.06, 0.16)), (beam[2], (0.15, 0.12, 0.10)), (beam[2], (-0.17, 0.06, 0.18))):
            tip = (a + dx, b + s * dy, c + dz)
            made.append(curve(GOLD, [(a, b, c), (a + dx * 0.6, b + s * dy * 0.7, c + dz * 0.35), tip], thick * 0.72, [1.1, 0.9, 0.3], parent=p, outline=0.016))
            made.append(ball(GEM, tip, thick * 1.05, parent=p, outline=0.014))
        made.append(ball(GEM, beam[3], thick * 1.35, parent=p, outline=0.016))
    return made


def ray_ring(p, at, radius, rays=10, tilt=8):
    """A standing ring of light with rays, seen from the front."""
    made = [torus(GOLD, at, radius, 0.026, (0, 90 - tilt, 0), parent=p, outline=0.014), torus(GEM, (at[0] - 0.01, at[1], at[2]), radius * 0.87, 0.015, (0, 90 - tilt, 0), parent=p, outline=0.006)]
    for i in range(rays):
        a = math.tau * i / rays
        obj = bladed(GEM if i % 2 else GOLD, [(0, 0.022), (radius * 0.16, 0.036), (radius * (0.52 if i % 2 == 0 else 0.34), 0)], (0, 0), math.degrees(a), ridge=0.4, outline=0.015)
        obj.rotation_euler = (0, math.radians(tilt), math.radians(90))
        obj.location = (at[0] + math.sin(a) * radius * 1.04 * math.sin(math.radians(tilt)), at[1] + math.cos(a) * radius * 1.04, at[2] + math.sin(a) * radius * 1.04)
        obj.parent = p
        made.append(obj)
    return made


def hat_heavy_5(p, ol):
    return hat_heavy_4(p, ol) + lit_antlers(p, (0.06, 0.30, 0.86), 0.52, 0.74, 0.056)


def hat_cloth_5(p, ol):
    return hat_cloth_4(p, ol) + ray_ring(p, (-0.24, 0, 0.98), 0.62, 12) + lit_antlers(p, (0.02, 0.36, 0.72), 0.40, 0.46, 0.042)


def hat_light_5(p, ol):
    return hat_light_4(p, ol) + lit_antlers(p, (0.14, 0.26, 0.86), 0.36, 0.60, 0.046) + ray_ring(p, (-0.20, 0, 0.92), 0.44, 8)


# ---- Capes: hang from the shoulders behind the body --------------------------------------------------
def cloth(color, points, p, ol, x=-0.19, tilt=14, depth=0.05, z=0.13):
    """A sheet that hangs from the shoulders and leans back by `tilt` degrees."""
    return extrude(color, points, depth, (x, 0, z), (tilt, 0, 90), 0.015, parent=p, outline=ol)


def hem(color, points, p, x=-0.215, tilt=14, radius=0.024, z=0.13):
    """A trim that follows the lower edge of a cape."""
    a = math.radians(tilt)
    line = [(x + zz * math.sin(a), y, z + zz * math.cos(a)) for y, zz in points]
    return curve(color, line, radius, parent=p, outline=0.014)


def collar(p, ol, color=N, minor=0.045):
    return [torus(color, (0, 0, 0.14), 0.15, minor, parent=p, outline=ol)]


SMALL_CAPE = [(-0.19, 0.0), (0.19, 0.0), (0.27, -0.35), (0.33, -0.66), (0.16, -0.62), (0, -0.70), (-0.16, -0.62), (-0.33, -0.66), (-0.27, -0.35)]


def cape(p, ol):
    return [extrude(N, SMALL_CAPE, 0.05, (-0.19, 0, 0.13), (0, 14, 90), 0.015, parent=p, outline=ol)] + collar(p, ol) + [ball(GOLD, (0.15, 0, 0.12), 0.04, parent=p, outline=0.012)]


def cape_2(p, ol):
    edge = [(-0.36, -0.70), (-0.18, -0.65), (0, -0.74), (0.18, -0.65), (0.36, -0.70)]
    return [cloth(N, [(-0.21, 0.0), (0.21, 0.0), (0.30, -0.35)] + edge[::-1] + [(-0.30, -0.35)], p, ol), hem(GOLD, edge, p, x=-0.19, radius=0.034)] + collar(p, ol, minor=0.055) + [
        ball(GOLD, (0.16, 0, 0.12), 0.05, parent=p, outline=0.012)]


def cape_3(p, ol):
    edge = [(-0.50, -0.80), (-0.34, -0.72), (-0.17, -0.84), (0, -0.75), (0.17, -0.84), (0.34, -0.72), (0.50, -0.80)]
    made = [cloth(N, [(-0.25, 0.02), (0.25, 0.02), (0.40, -0.35)] + edge[::-1] + [(-0.40, -0.35)], p, ol, tilt=20), hem(GOLD, edge, p, x=-0.19, tilt=20, radius=0.036)]
    made.append(cloth(D, [(-0.27, 0.04), (0.27, 0.04), (0.37, -0.22), (0.18, -0.30), (0, -0.24), (-0.18, -0.30), (-0.37, -0.22)], p, ol, x=-0.235, tilt=20))
    for i in range(9):  # fur collar
        a = math.radians(70 + 220 * i / 8)
        made.append(ball(IVORY, (math.cos(a) * 0.21, math.sin(a) * 0.25, 0.15), 0.092, parent=p, outline=OLT))
    return made + stud((0.17, 0, 0.12), 0.055, p)


def cape_4(p, ol):
    edge = [(-0.74, -0.70), (-0.60, -0.88), (-0.42, -0.80), (-0.30, -0.98), (-0.13, -0.86), (0, -1.0), (0.13, -0.86), (0.30, -0.98), (0.42, -0.80), (0.60, -0.88), (0.74, -0.70)]
    made = [cloth(N, [(-0.27, 0.05), (0.27, 0.05), (0.50, -0.28)] + edge[::-1] + [(-0.50, -0.28)], p, ol, tilt=27), hem(GOLD, edge, p, x=-0.19, tilt=27, radius=0.042)]
    made.append(cloth(GEM, [(-0.26, 0.05), (0.26, 0.05), (0.47, -0.28)] + [(y * 0.93, z * 0.93) for y, z in edge[::-1]] + [(-0.47, -0.28)], p, 0, x=-0.155, tilt=27, depth=0.02))
    inner = [(-0.50, -0.52), (-0.33, -0.62), (-0.17, -0.55), (0, -0.68), (0.17, -0.55), (0.33, -0.62), (0.50, -0.52)]
    made += [cloth(GEM, [(-0.27, 0.05), (0.27, 0.05), (0.42, -0.25)] + inner[::-1] + [(-0.42, -0.25)], p, ol, x=-0.24, tilt=27), hem(GOLD, inner, p, x=-0.27, tilt=27)]
    for s in (-1, 1):  # wing-like lapels rise behind the shoulders
        for i, (size, angle) in enumerate(((0.62, 58), (0.62, 38), (0.54, 18), (0.42, -2))):
            obj = bladed((IVORY, GOLD)[i % 2], [(0, 0.04), (size * 0.4, 0.10), (size * 0.75, 0.075), (size, 0)], (0, 0), angle if s == 1 else 180 - angle, ridge=0.3, outline=OLT)
            obj.rotation_euler = (0, 0, math.radians(90 + s * 16))
            obj.location = (-0.21 - 0.02 * i, s * 0.16, 0.10)
            obj.parent = p
            made.append(obj)
    for i in range(9):
        a = math.radians(70 + 220 * i / 8)
        made.append(ball(IVORY, (math.cos(a) * 0.23, math.sin(a) * 0.28, 0.16), 0.105, parent=p, outline=OLT))
    return made + stud((0.19, 0, 0.12), 0.07, p)


def cape_5(p, ol):
    """The great cape with a night sky of lights and a ring of rays between the shoulders."""
    made = cape_4(p, ol) + ray_ring(p, (-0.34, 0, 0.34), 0.40, 12, 12)
    for y, z in ((-0.40, -0.44), (-0.16, -0.40), (0.12, -0.48), (0.38, -0.40), (-0.28, -0.72), (0.02, -0.74), (0.30, -0.70)):
        a = math.radians(27)
        made.append(star(GOLD, (-0.30 + z * math.sin(a), y, 0.13 + z * math.cos(a)), 0.055, p, 90))
    return made


# ---- Shields: strapped to the far forearm ---------------------------------------------------------
AT = (0.06, 0.12, 0.02)


def both_faces(make):
    """Trim on the inside too, because the camera often sees the back of the shield."""
    return [o for y in (0.075, 0.165) for o in make(y)]


def shield(p, ol):
    return [tube(N, AT, 0.27, 0.06, (90, 0, 0), parent=p, outline=ol, bevel=0.02),
            torus(D, AT, 0.27, 0.035, (90, 0, 0), parent=p, outline=ol),
            ball(GOLD, (0.06, 0.16, 0.02), (0.08, 0.05, 0.08), parent=p, outline=ol)]


def shield_2(p, ol):
    made = [tube(N, AT, 0.32, 0.06, (90, 0, 0), parent=p, outline=ol, bevel=0.02), torus(GOLD, AT, 0.32, 0.036, (90, 0, 0), parent=p, outline=ol)]
    return made + both_faces(lambda y: [torus(D, (AT[0], y, AT[2]), 0.19, 0.022, (90, 0, 0), parent=p, outline=0.012), ball(GOLD, (AT[0], y, AT[2]), (0.09, 0.05, 0.09), parent=p, outline=0.016)])


def kite(k):
    return [(x * k, z * k) for x, z in ((-0.30, 0.30), (0, 0.40), (0.30, 0.30), (0.33, 0.02), (0.22, -0.28), (0, -0.52), (-0.22, -0.28), (-0.33, 0.02))]


def big_shield(p, ol, k, wings):
    made = [extrude(GOLD, kite(k), 0.07, AT, parent=p, outline=ol, bevel=0.02), extrude(N, kite(k * 0.86), 0.10, AT, parent=p, outline=0.014, bevel=0.02)]
    made += both_faces(lambda y: [
        extrude(GOLD, [(x * k, z * k) for x, z in ((-0.05, 0.27), (0, 0.32), (0.05, 0.27), (0.05, 0.07), (0.22, 0.05), (0.22, -0.03), (0.05, -0.05), (0, -0.40), (-0.05, -0.05), (-0.22, -0.03), (-0.22, 0.05), (-0.05, 0.07))],
                0.03, (AT[0], y, AT[2]), parent=p, outline=0.012, bevel=0.01),
        ball(GEM, (AT[0], y, AT[2] + 0.01), (0.09 * k, 0.06, 0.09 * k), parent=p, outline=0.016)])
    for s in (-1, 1):
        for i in range(wings):
            a = 38 - i * 24
            made.append(feather((IVORY, GOLD)[i % 2], (AT[0] + s * 0.24 * k, AT[2] + 0.18 * k - 0.05 * i), a if s == 1 else 180 - a, 0.40 - 0.05 * i, 0.07, p, y=AT[1]))
    return made


def shield_3(p, ol):
    return big_shield(p, ol, 1.0, 0)


def shield_4(p, ol):
    return big_shield(p, ol, 1.22, 4) + [feather(GOLD, (AT[0], AT[2] + 0.42), 90, 0.22, 0.08, p, y=AT[1])]


# ---- Clothes --------------------------------------------------------------------------------------
def shield_5(p, ol):
    made = shield_4(p, ol)
    for i in range(12):
        a = 30 * i
        x, z = math.cos(math.radians(a)) * 0.46, math.sin(math.radians(a)) * 0.50
        made.append(feather(GEM if i % 2 else GOLD, (AT[0] + x, AT[2] + z - 0.04), a, 0.24 if i % 2 else 0.17, 0.045, p, y=AT[1] - 0.05))
    return made + [torus(GOLD, (AT[0], AT[1] - 0.05, AT[2] - 0.04), 0.49, 0.024, (90, 0, 0), parent=p, outline=0.014)]


def crowned(rig, ol, make):
    """A fifth-step coat: the fourth step with a ring of rays behind it and crystals growing from the shoulders."""
    made = make(rig, ol, True) + ray_ring(rig.chest, (-0.30, 0, 0.16), 0.46, 12, 6)
    for side, s in (("r", -1), ("l", 1)):
        for i, (angle, size) in enumerate(((64, 0.34), (88, 0.42), (114, 0.32))):
            made.append(feather(GEM, (0.05 - 0.06 * i, 0.06), angle, size, 0.06, rig.arm[side], y=s * 0.10, lean=-s * 30))
    return made


def top_shirt(rig, ol):
    made = [cone(N, (0, 0, -0.06), 0.232, 0.165, 0.42, parent=rig.chest, scale=(0.88, 1, 1), outline=ol, bevel=0.05),
            tube(D, (0, 0, -0.20), 0.225, 0.05, parent=rig.chest, scale=(0.9, 1, 1), outline=0.012),
            torus(N, (0, 0, 0.13), 0.115, 0.04, parent=rig.chest, outline=ol)]
    for side in "rl":
        made.append(cone(N, (0, 0, -0.07), 0.098, 0.082, 0.19, parent=rig.arm[side], outline=ol, bevel=0.04))
    return made


def top_coat(rig, ol):
    made = [cone(N, (0, 0, -0.10), 0.272, 0.172, 0.52, parent=rig.chest, scale=(0.9, 1, 1), outline=ol, bevel=0.05),
            torus(D, (0, 0, 0.135), 0.13, 0.055, parent=rig.chest, outline=ol),
            tube("6e4a32", (0, 0, -0.17), 0.245, 0.06, parent=rig.chest, scale=(0.92, 1, 1), outline=0.012),
            box(GOLD, (0.225, 0, -0.17), (0.03, 0.08, 0.075), parent=rig.chest, outline=0.01, bevel=0.01)]
    made += [ball(GOLD, (0.19 - z * 0.25, 0, z), 0.022, parent=rig.chest, outline=0.008) for z in (0.04, -0.06)]
    for side in "rl":
        made += sleeve(rig, side, ol) + [ball(D, (0, 0, 0.0), 0.108, parent=rig.arm[side], outline=ol)]
    return made


def sleeve(rig, side, ol, color=N):
    return [cone(color, (0, 0, -0.075), 0.095, 0.094, 0.22, parent=rig.arm[side], outline=ol, bevel=0.04),
            cone(color, (0, 0, -0.06), 0.108, 0.088, 0.19, parent=rig.fore[side], outline=ol, bevel=0.03)]


def front(rig, z, tilt=0.25):
    """A point on the chest surface at height z."""
    return (0.205 - z * tilt, 0, z)


def plate(rig, ol, big):
    chest = rig.chest
    made = [cone(N, (0, 0, -0.03), 0.225, 0.185, 0.38, parent=chest, scale=(0.95, 1.05, 1), outline=ol, bevel=0.06),
            ball(N, (0.045, 0, 0.0), (0.21, 0.215, 0.135), parent=chest, outline=ol),
            torus(GOLD, (0, 0, 0.14), 0.135, 0.05, parent=chest, outline=0.018),
            tube(GOLD, (0, 0, -0.20), 0.24, 0.06, parent=chest, scale=(0.95, 1.03, 1), outline=0.014)]
    for y in ((-0.13, 0.13) if not big else (-0.15, 0.0, 0.15)):  # hanging plates
        made.append(extrude(N, [(-0.085, 0.03), (0.085, 0.03), (0.09, -0.15), (0, -0.22 if not big else -0.27), (-0.09, -0.15)], 0.045, (0.205 if y else 0.235, y, -0.23), (-20, 0, 90), parent=chest, outline=OLT, bevel=0.012))
        if big:
            made.append(curve(GOLD, [(0.30 if y else 0.33, y - 0.085, -0.37), (0.35 if y else 0.38, y, -0.475), (0.30 if y else 0.33, y + 0.085, -0.37)], 0.018, parent=chest, outline=0.012))
    for s in (-1, 1):
        made.append(extrude(N, [(-0.12, 0.03), (0.12, 0.03), (0.13, -0.16), (0, -0.23 if not big else -0.29), (-0.13, -0.16)], 0.045, (0.0, s * 0.225, -0.23), (s * 20, 0, 0), parent=chest, outline=OLT, bevel=0.012))
    made.append(curve(GOLD, [(0.215, -0.17, 0.05), (0.255, 0, -0.07), (0.215, 0.17, 0.05)], 0.024 + 0.006 * big, parent=chest, outline=0.012))
    made += stud((0.255, 0, -0.01), 0.05 + 0.018 * big, chest)
    made += stud((0.245, 0, -0.20), 0.036 + 0.01 * big, chest, bezel=False)
    for side, s in (("r", -1), ("l", 1)):
        arm = rig.arm[side]
        made += sleeve(rig, side, ol, D)
        size = 0.150 if not big else 0.185
        made.append(ball(N, (0.0, s * 0.03, 0.015), (size * 1.05, size, size * 0.86), parent=arm, outline=ol))
        made.append(torus(GOLD, (0.0, s * 0.03, -0.025), size, 0.024, (s * 12, 0, 0), (1.05, 1, 1), parent=arm, outline=0.014))
        if big:
            made.append(ball(N, (0.0, s * 0.02, -0.075), (0.15, 0.135, 0.09), parent=arm, outline=OLT))
            made.append(curve(GOLD, [(0.0, s * 0.10, 0.10), (0.0, s * 0.20, 0.20), (0.0, s * 0.25, 0.36)], 0.06, [1.1, 0.8, 0.05], parent=arm, outline=OLT))
            for x in (-0.12, 0.12):
                made.append(curve(GOLD, [(x * 0.6, s * 0.10, 0.09), (x * 1.0, s * 0.18, 0.15), (x * 1.3, s * 0.22, 0.25)], 0.045, [1.1, 0.8, 0.05], parent=arm, outline=OLT))
            made.append(ball(GEM, (0.07, s * 0.165, 0.05), 0.055, parent=arm, outline=0.014))
    if big:
        for s in (-1, 1):  # a high gorget
            made.append(extrude(GOLD, [(-0.10, 0.0), (0.12, 0.0), (0.10, 0.10), (-0.02, 0.13), (-0.13, 0.20)], 0.035, (0.0, s * 0.175, 0.13), (-s * 14, 0, s * 8), parent=chest, outline=OLT, bevel=0.01))
    return made


def skirt(rig, ol, length, flare, split=False):
    """A long hem: a wide cone at the hips plus a sleeve on each thigh, so it follows wide steps."""
    made = [cone(N, (0, 0, 0.10 - length / 2), flare, 0.20, length, parent=rig.hips, scale=(0.92, 1, 1), outline=ol, bevel=0.03)]
    for side in "rl":
        made.append(cone(N, (0, 0, -length * 0.36), flare * 0.62, 0.13, length * 0.72, parent=rig.leg[side], outline=ol, bevel=0.03))
        made.append(torus(GOLD, (0, 0, -length * 0.70), flare * 0.62, 0.02, parent=rig.leg[side], outline=0.012))
    made.append(torus(GOLD, (0, 0, 0.115 - length), flare, 0.026, parent=rig.hips, scale=(0.92, 1, 1), outline=0.014))
    return made


def robe(rig, ol, big):
    chest = rig.chest
    made = [cone(N, (0, 0, -0.06), 0.225, 0.17, 0.42, parent=chest, scale=(0.9, 1, 1), outline=ol, bevel=0.05)]
    made += skirt(rig, ol, 0.44 if not big else 0.50, 0.31 if not big else 0.36)
    made += [tube(GEM, (0, 0, -0.17), 0.235, 0.09, parent=chest, scale=(0.93, 1, 1), outline=0.014),
             torus(GOLD, (0, 0, -0.12), 0.225, 0.018, parent=chest, scale=(0.93, 1, 1), outline=0.012)]
    # Tabard down the front
    made.append(extrude(GOLD if big else D, [(-0.075, 0.0), (0.075, 0.0), (0.10, -0.30), (0, -0.38), (-0.10, -0.30)], 0.03, (0.215, 0, -0.20), (-18, 0, 90), parent=chest, outline=0.016, bevel=0.01))
    if big:
        made.append(extrude(N, [(-0.05, -0.02), (0.05, -0.02), (0.07, -0.28), (0, -0.34), (-0.07, -0.28)], 0.035, (0.222, 0, -0.20), (-18, 0, 90), parent=chest, outline=0, bevel=0.01))
        made.append(star(GOLD, (0.325, 0, -0.41), 0.055, chest, 90))
    made += [curve(GOLD, [(0.15, s * 0.10, 0.12), (0.225, 0.0, -0.02), (0.245, 0, -0.14)], 0.02, parent=chest, outline=0.012) for s in (-1, 1)]
    for side, s in (("r", -1), ("l", 1)):
        made.append(cone(N, (0, 0, -0.075), 0.105, 0.10, 0.22, parent=rig.arm[side], outline=ol, bevel=0.04))
        wide = 0.155 if not big else 0.195
        made.append(cone(N, (0, 0, -0.06), wide, 0.09, 0.21 if not big else 0.23, parent=rig.fore[side], outline=ol, bevel=0.02))
        made.append(torus(GOLD, (0, 0, -0.16 if not big else -0.17), wide, 0.024, parent=rig.fore[side], outline=0.014))
        if big:
            made.append(torus(GEM, (0, 0, -0.10), 0.158, 0.014, parent=rig.fore[side], outline=0.008))
    if big:  # shoulder mantle with points, and a fan collar
        made.append(cone(D, (0, 0, 0.045), 0.33, 0.15, 0.17, parent=chest, scale=(0.88, 1.08, 1), outline=ol, bevel=0.03))
        made.append(torus(GOLD, (0, 0, -0.035), 0.33, 0.026, parent=chest, scale=(0.88, 1.08, 1), outline=0.014))
        for s in (-1, 1):
            made.append(curve(GOLD, [(0.0, s * 0.30, 0.04), (-0.02, s * 0.42, 0.09), (-0.04, s * 0.50, 0.22)], 0.055, [1.1, 0.8, 0.05], parent=chest, outline=OLT))
            made.append(ball(GEM, (0.05, s * 0.34, 0.04), 0.05, parent=chest, outline=0.014))
            for i, a in enumerate((104, 126, 148)):
                made.append(feather((GOLD, IVORY)[i % 2], (-0.06, 0.12), a, 0.34 - 0.05 * i, 0.075, chest, y=s * 0.16, lean=-s * 26))
        made += stud((0.27, 0, 0.0), 0.062, chest)
    else:
        made += [torus(D, (0, 0, 0.135), 0.13, 0.055, parent=chest, outline=ol)] + stud((0.215, 0, 0.06), 0.045, chest)
    return made


def longcoat(rig, ol, big):
    chest, hips = rig.chest, rig.hips
    made = [cone(N, (0, 0, -0.07), 0.238, 0.172, 0.44, parent=chest, scale=(0.9, 1, 1), outline=ol, bevel=0.05),
            tube(GRIP, (0, 0, -0.17), 0.245, 0.065, parent=chest, scale=(0.93, 1, 1), outline=0.014),
            box(GOLD, (0.228, 0, -0.17), (0.03, 0.10, 0.09), parent=chest, outline=0.014, bevel=0.012),
            curve(GRIP, [(0.05, -0.20, 0.10), (0.20, -0.06, 0.0), (0.235, 0.09, -0.14)], 0.032, parent=chest, outline=0.014),
            ball(GOLD, (0.215, -0.03, -0.015), 0.034, parent=chest, outline=0.012)]
    drop = 0.50 if not big else 0.64
    # Coat tails: two behind, two at the sides, open at the front
    for s in (-1, 1):
        tail = [(-0.02 * s, 0.10), (0.25 * s, 0.10), (0.33 * s, -drop * 0.6), (0.26 * s, -drop), (0.10 * s, -drop * 0.80), (0.015 * s, -drop * 0.62)]
        made.append(extrude(N, tail, 0.05, (-0.17, 0, 0.02), (24, 0, 90), parent=hips, outline=ol, bevel=0.012))
        a = math.radians(24)
        line = [(-0.20 + z * math.sin(a), y, 0.02 + z * math.cos(a)) for y, z in tail[2:]]
        made.append(curve(GOLD, line, 0.022, parent=hips, outline=0.012))
        flap = [(-0.13, 0.10), (0.13, 0.10), (0.17, -drop * 0.42), (0.02, -drop * (0.70 if big else 0.62)), (-0.17, -drop * 0.55)]
        made.append(extrude(N, flap, 0.045, (0.01, s * 0.215, 0.02), (s * 16, 0, 0), parent=hips, outline=ol, bevel=0.012))
        b = math.radians(16)
        made.append(curve(GOLD, [(0.01 + x, s * (0.235 - z * math.sin(b)), 0.02 + z * math.cos(b)) for x, z in flap[2:]], 0.020, parent=hips, outline=0.012))
    for side, s in (("r", -1), ("l", 1)):
        arm = rig.arm[side]
        made += sleeve(rig, side, ol)
        made.append(torus(GOLD, (0, 0, -0.145), 0.106, 0.02, parent=rig.fore[side], outline=0.012))
        layers = 2 if not big else 4
        for i in range(layers):  # overlapping leather leaves on the shoulder
            size = (0.19 if not big else 0.27) - 0.02 * i
            obj = bladed((N, GOLD, IVORY, GOLD)[i] if big else (N, D)[i], [(0, 0.09), (size * 0.45, 0.115 if not big else 0.125), (size, 0)], (0, 0), 0, ridge=0.5, outline=OLT)
            obj.rotation_euler = (math.radians(90), math.radians((18 if not big else 6) + i * (28 if not big else 24)), math.radians(90 * s))
            obj.location = (0.0, s * -0.02, 0.09 - 0.035 * i)
            obj.parent = arm
            made.append(obj)
        if big:
            made.append(ball(GEM, (0.07, s * 0.06, 0.085), 0.05, parent=arm, outline=0.014))
    if big:  # scarf flying behind, high collar and a brooch
        made.append(torus(GEM, (0, 0, 0.145), 0.155, 0.068, parent=chest, outline=OLT))
        for y, length in ((-0.10, 0.62), (0.06, 0.50)):
            made.append(curve(GEM, [(-0.12, y, 0.14), (-0.34, y * 1.3, 0.16), (-0.34 - length * 0.4, y * 1.6, 0.02), (-0.30 - length, y * 1.4, 0.08)], 0.07, [0.8, 1.0, 1.1, 0.08], parent=chest, outline=OLT))
        made += [curve(GOLD, [(0.16, s * 0.12, 0.08), (0.225, s * 0.06, -0.03), (0.235, s * 0.05, -0.13)], 0.02, parent=chest, outline=0.012) for s in (-1, 1)]
        made += stud((0.205, 0, 0.075), 0.06, chest)
    else:
        made.append(cone(D, (0, 0, 0.10), 0.215, 0.13, 0.12, parent=chest, scale=(0.9, 1.05, 1), outline=ol, bevel=0.03))
        made += stud((0.20, 0, 0.085), 0.042, chest)
    return made


def bottom(rig, ol):
    made = [ball(N, (0, 0, 0.02), (0.185, 0.215, 0.15), parent=rig.hips, outline=ol)]
    for side in "rl":
        made += [cone(N, (0, 0, -0.12), 0.112, 0.118, 0.30, parent=rig.leg[side], outline=ol, bevel=0.03),
                 cone(N, (0, 0, -0.06), 0.112, 0.102, 0.17, parent=rig.shin[side], outline=ol, bevel=0.03)]
    return made


def top_coat_2(rig, ol):
    """The coat with piping, a short mantle and shoulder caps."""
    made = top_coat(rig, ol)
    made.append(torus(GOLD, (0, 0, -0.35), 0.272, 0.024, parent=rig.chest, scale=(0.9, 1, 1), outline=0.014))
    made += [curve(GOLD, [(0.17, s * 0.10, 0.10), (0.225, s * 0.045, -0.03), (0.245, s * 0.045, -0.14)], 0.016, parent=rig.chest, outline=0.012) for s in (-1, 1)]
    for side, s in (("r", -1), ("l", 1)):
        made.append(ball(N, (0, s * 0.02, 0.02), (0.135, 0.125, 0.10), parent=rig.arm[side], outline=OLT))
        made.append(torus(GOLD, (0, s * 0.02, -0.02), 0.128, 0.018, (s * 10, 0, 0), parent=rig.arm[side], outline=0.012))
        made.append(torus(GOLD, (0, 0, -0.145), 0.108, 0.018, parent=rig.fore[side], outline=0.012))
    return made


def bottom_2(rig, ol):
    made = bottom(rig, ol)
    for side, s in (("r", -1), ("l", 1)):
        made.append(curve(GOLD, [(0.0, s * 0.125, 0.02), (0.02, s * 0.128, -0.12), (0.0, s * 0.12, -0.24)], 0.016, parent=rig.leg[side], outline=0.012))
        made.append(torus(D, (0, 0, -0.10), 0.112, 0.022, parent=rig.shin[side], outline=0.012))
    return made


def shoes_2(rig, ol):
    made = shoes(rig, ol)
    for side in "rl":
        made.append(cone(N, (0, 0, -0.135), 0.110, 0.126, 0.13, parent=rig.shin[side], outline=ol, bevel=0.02))
        made.append(torus(GOLD, (0, 0, -0.08), 0.124, 0.02, parent=rig.shin[side], outline=0.012))
        made.append(box(GOLD, (0.115, 0, -0.17), (0.03, 0.07, 0.05), parent=rig.shin[side], outline=0.012, bevel=0.01))
    return made


def gloves_2(rig, ol):
    made = gloves(rig, ol)
    for side, s in (("r", -1), ("l", 1)):
        made.append(cone(N, (0, 0, -0.12), 0.098, 0.115, 0.10, parent=rig.fore[side], outline=ol, bevel=0.015))
        made.append(torus(GOLD, (0, 0, -0.075), 0.113, 0.018, parent=rig.fore[side], outline=0.012))
    return made


def fancy_bottom(rig, ol, big):
    made = bottom(rig, ol)
    for side, s in (("r", -1), ("l", 1)):
        leg, shin = rig.leg[side], rig.shin[side]
        made.append(ball(N if big else D, (0.055, 0, 0.0), (0.095, 0.115, 0.10), parent=shin, outline=OLT))  # knee guard
        made.append(torus(GOLD, (0, 0, -0.075), 0.116, 0.022, parent=shin, outline=0.012))
        made.append(curve(GOLD, [(0.0, s * 0.125, 0.02), (0.02, s * 0.128, -0.12), (0.0, s * 0.12, -0.22)], 0.020, parent=leg, outline=0.012))
        if big:
            made.append(ball(GEM, (0.145, 0, 0.01), (0.03, 0.05, 0.05), parent=shin, outline=0.014))
            made.append(curve(GOLD, [(0.09, s * 0.05, 0.05), (0.12, s * 0.10, 0.10), (0.11, s * 0.15, 0.17)], 0.035, [1.1, 0.8, 0.05], parent=shin, outline=0.014))
            made.append(ball(N, (0.02, s * 0.03, -0.08), (0.135, 0.12, 0.13), parent=leg, outline=OLT))
            made.append(torus(GOLD, (0.02, s * 0.03, -0.13), 0.125, 0.018, parent=leg, outline=0.012))
    return made


def shoes(rig, ol):
    made = []
    for side in "rl":
        shin = rig.shin[side]
        made += [ball(N, (0.055, 0, -0.235), (0.165, 0.112, 0.095), parent=shin, outline=ol),
                 cone(N, (0, 0, -0.165), 0.108, 0.115, 0.12, parent=shin, outline=ol, bevel=0.03),
                 box(D, (0.05, 0, -0.31), (0.31, 0.2, 0.035), parent=shin, outline=0.012, bevel=0.015)]
    return made


def fancy_shoes(rig, ol, big):
    made = shoes(rig, ol)
    for side, s in (("r", -1), ("l", 1)):
        shin = rig.shin[side]
        made.append(cone(N, (0, 0, -0.115), 0.110, 0.135 + 0.015 * big, 0.17, parent=shin, outline=ol, bevel=0.02))
        made.append(torus(GOLD, (0, 0, -0.035), 0.135 + 0.015 * big, 0.024, parent=shin, outline=0.012))
        made.append(ball(GOLD, (0.165, 0, -0.235), (0.07, 0.085, 0.07), parent=shin, outline=0.016))
        if big:
            made.append(ball(GEM, (0.13, 0, -0.10), (0.03, 0.045, 0.055), parent=shin, outline=0.014))
            made += [feather((IVORY, GOLD, IVORY)[i], (-0.03, -0.12), 122 + i * 26, 0.27 - 0.035 * i, 0.055, shin, y=s * 0.12, lean=-s * 16) for i in range(3)]
            made.append(curve(GOLD, [(0.19, 0, -0.22), (0.25, 0, -0.19), (0.27, 0, -0.11)], 0.04, [1.1, 0.8, 0.05], parent=shin, outline=0.014))
    return made


def gloves(rig, ol):
    made = []
    for side in "rl":
        made += [ball(N, (0, 0, -0.01), 0.104, parent=rig.hand[side], outline=ol),
                 cone(N, (0, 0, 0.075), 0.088, 0.108, 0.08, parent=rig.hand[side], outline=ol, bevel=0.02)]
    return made


def fancy_gloves(rig, ol, big):
    made = []
    for side, s in (("r", -1), ("l", 1)):
        hand, fore = rig.hand[side], rig.fore[side]
        made += [ball(N, (0, 0, -0.01), 0.108, parent=hand, outline=ol), ball(GOLD, (0.035, s * 0.06, -0.035), (0.075, 0.055, 0.05), parent=hand, outline=0.014)]
        wide = 0.125 + 0.025 * big
        made.append(cone(N, (0, 0, -0.10), 0.098, wide, 0.15 + 0.02 * big, parent=fore, outline=ol, bevel=0.015))
        made.append(torus(GOLD, (0, 0, -0.03 + 0.01 * big), wide, 0.023, parent=fore, outline=0.012))
        if big:
            made.append(ball(GEM, (0.03, s * 0.115, -0.10), (0.05, 0.035, 0.05), parent=fore, outline=0.014))
            made += [feather((GOLD, IVORY)[i], (-0.04, -0.09), 78 + i * 30, 0.25 - 0.04 * i, 0.05, fore, y=s * 0.12, lean=-s * 24) for i in range(2)]
    return made


HATS = {"hat_" + n: globals()["hat_" + n] for n in ("straw", "cap", "helmet", "wizard", "heavy_2", "heavy_3", "heavy_4", "cloth_3", "cloth_4", "light_2", "light_3", "light_4", "heavy_5", "cloth_5", "light_5")}
CAPES = {"cape": cape, "cape_2": cape_2, "cape_3": cape_3, "cape_4": cape_4, "cape_5": cape_5}
SHIELDS = {"shield": shield, "shield_2": shield_2, "shield_3": shield_3, "shield_4": shield_4, "shield_5": shield_5}
CLOTHES = {
    "top_shirt": top_shirt, "top_coat": top_coat, "bottom": bottom, "shoes": shoes, "gloves": gloves,
    "top_heavy_3": lambda r, o: plate(r, o, False), "top_heavy_4": lambda r, o: plate(r, o, True),
    "top_cloth_3": lambda r, o: robe(r, o, False), "top_cloth_4": lambda r, o: robe(r, o, True),
    "top_light_3": lambda r, o: longcoat(r, o, False), "top_light_4": lambda r, o: longcoat(r, o, True),
    "top_heavy_5": lambda r, o: crowned(r, o, plate), "top_cloth_5": lambda r, o: crowned(r, o, robe), "top_light_5": lambda r, o: crowned(r, o, longcoat),
    "top_coat_2": top_coat_2, "bottom_2": bottom_2, "shoes_2": shoes_2, "gloves_2": gloves_2,
    "bottom_3": lambda r, o: fancy_bottom(r, o, False), "bottom_4": lambda r, o: fancy_bottom(r, o, True),
    "shoes_3": lambda r, o: fancy_shoes(r, o, False), "shoes_4": lambda r, o: fancy_shoes(r, o, True),
    "gloves_3": lambda r, o: fancy_gloves(r, o, False), "gloves_4": lambda r, o: fancy_gloves(r, o, True),
}


def build(rig, ol, only=None):
    """Adds every piece whose name starts with one of `only` (all of them by default)."""
    for table, joint in ((CLOTHES, rig), (HATS, rig.head), (CAPES, rig.chest), (SHIELDS, rig.fore["l"])):
        for name, make in table.items():
            if only is None or any(name.startswith(prefix) for prefix in only):
                rig.add(name, *make(joint, ol))
