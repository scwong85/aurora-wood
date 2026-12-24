"""The hero's faces: every expression x every animation frame, packed into one small atlas.

`build_face` lays flat eyes, brows and mouths on the head. `render_faces` renders only the area around the face,
drops back views, and writes:
  face.png   one row of small cells per expression and block of frames
  face.json  the grid, the expression names, and per frame where the cell goes (null = no face to be seen)
             and which expression the pose itself wears
"""
import json
import math
import os

import bpy
from PIL import Image

from toon import curve, finish, render

INK = "2e1e2c"
IRIS = "8a5fa8"
WHITE = "ffffff"
BLUSH = "ff9d8f"
LIP = "7a2430"
TEETH = "fff4ea"
TONGUE = "e8776d"
SWEAT = "9fe0ff"
TURN = -14  # degrees the face sits towards the camera on the round head
HEAD = (((0, 0, 0.36), (0.40, 0.43, 0.385)), ((0.03, 0, 0.25), (0.355, 0.37, 0.27)))  # the two balls of the head

NAMES = ["calm", "half", "shut", "hurt", "fierce", "shout", "happy", "worried", "tired", "out"]
COLUMNS = 24


def skin_point(y, z, lift):
    """The point on the head at `y` sideways along the face and `z` up, `lift` above the skin."""
    angle = y / 0.40 + math.radians(TURN)
    dx, dy = math.cos(angle), math.sin(angle)
    reach = 0.0
    for (cx, _, cz), (rx, ry, rz) in HEAD:
        rest = 1 - ((z - cz) / rz) ** 2
        if rest <= 0:
            continue
        a, b, c = (dx / rx) ** 2 + (dy / ry) ** 2, -2 * dx * cx / rx ** 2, (cx / rx) ** 2 - rest
        reach = max(reach, (-b + math.sqrt(b * b - 4 * a * c)) / (2 * a))
    return (dx * (reach + lift), dy * (reach + lift), z)


def patch(rig, color, points, lift, flat=True):
    """A flat shape on the skin: `points` go round its edge as (y, z)."""
    middle = (sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points))
    rings = 4
    vertices = [skin_point(*middle, lift)]
    for ring in range(1, rings + 1):
        share = ring / rings
        vertices += [skin_point(middle[0] + (y - middle[0]) * share, middle[1] + (z - middle[1]) * share, lift) for y, z in points]
    n = len(points)
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    for ring in range(rings - 1):
        low, high = 1 + ring * n, 1 + (ring + 1) * n
        faces += [(low + i, high + i, high + (i + 1) % n, low + (i + 1) % n) for i in range(n)]
    mesh = bpy.data.meshes.new("patch")
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new("patch", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return finish(obj, color, outline=0, flat=flat, parent=rig.head)


def oval(rig, color, y, z, wide, tall, lift, cut=None, tilt=0.0):
    """An oval, optionally cut off above `cut` (height, with `tilt` as slope) for eyelids."""
    points = []
    for step in range(28):
        a = step * math.tau / 28
        py, pz = y + math.cos(a) * wide, z + math.sin(a) * tall
        if cut is not None:
            pz = min(pz, cut + (py - y) * tilt)
        points.append((py, pz))
    return patch(rig, color, points, lift)


def stroke(rig, points, width=0.02, color=INK, taper=None, lift=0.012):
    return curve(color, [skin_point(y, z, lift) for y, z in points], width, taper, parent=rig.head, outline=0, flat=True)


def build_face(rig):
    faces = {name: [] for name in NAMES}

    def wear(names, *objects):
        for name in names.split():
            faces[name] += objects

    def everyone(*objects):
        for name in NAMES:
            faces[name] += objects

    z = 0.285
    for side in (-1, 1):  # -1 is the eye nearer to the camera
        y = side * 0.165
        out = lambda d: y + side * d  # d > 0 points away from the nose
        # Open eyes: dark oval, coloured lower half, one big and one small light, lash corner.
        def eye(names, cut=None, tilt=0.0, tall=0.118, low=0.0):
            c = None if cut is None else z + cut
            made = [oval(rig, INK, y, z + low, 0.071, tall, 0.004, c, side * tilt),
                    oval(rig, IRIS, y, z + low - tall * 0.42, 0.048, tall * 0.44, 0.008, c, side * tilt),
                    oval(rig, WHITE, y - 0.022, z + low + tall * 0.36, 0.027, tall * 0.29, 0.012, None if c is None else c - 0.022, side * tilt),
                    oval(rig, WHITE, y + 0.028, z + low - tall * 0.5, 0.013, 0.016, 0.012)]
            wear(names, *made)
        eye("calm")
        wear("calm", stroke(rig, [(out(0.030), z + 0.112), (out(0.066), z + 0.092), (out(0.090), z + 0.060)], 0.014, taper=[0.7, 1, 0.5]))
        eye("half", cut=0.02)
        wear("half", stroke(rig, [(out(-0.074), z + 0.018), (y, z + 0.034), (out(0.086), z + 0.012)], 0.018))
        wear("shut", stroke(rig, [(out(-0.070), z - 0.012), (y, z - 0.055), (out(0.082), z - 0.010)], 0.021))
        eye("fierce shout", cut=0.075, tilt=0.55, tall=0.112)
        wear("fierce shout", stroke(rig, [(out(-0.095), z + 0.062), (out(0.0), z + 0.120), (out(0.095), z + 0.172)], 0.024, taper=[1.15, 1, 0.5]))
        # Wince: the eyes squeeze into arrows that point at the nose.
        wear("hurt", stroke(rig, [(out(0.078), z + 0.070), (out(0.02), z + 0.028), (out(-0.062), z - 0.012)], 0.026),
             stroke(rig, [(out(-0.062), z - 0.012), (out(0.02), z - 0.040), (out(0.078), z - 0.074)], 0.026),
             stroke(rig, [(out(-0.075), z + 0.098), (out(0.0), z + 0.142), (out(0.085), z + 0.150)], 0.018, taper=[1.1, 1, 0.5]))
        wear("happy", stroke(rig, [(out(-0.078), z - 0.040), (y, z + 0.052), (out(0.082), z - 0.040)], 0.025))
        # Low health: heavy upper lids and brows that rise towards the nose.
        eye("worried", cut=0.055, tilt=-0.35, tall=0.108, low=-0.01)
        wear("worried", stroke(rig, [(out(-0.074), z + 0.082), (out(0.005), z + 0.066), (out(0.084), z + 0.026)], 0.016))
        wear("worried tired", stroke(rig, [(out(-0.078), z + 0.168), (out(0.0), z + 0.140), (out(0.085), z + 0.092)], 0.020, taper=[1.1, 1, 0.5]))
        wear("tired", stroke(rig, [(out(-0.070), z - 0.004), (y, z - 0.046), (out(0.082), z - 0.026)], 0.021))
        for a in (-1, 1):
            wear("out", stroke(rig, [(y - 0.062, z - a * 0.070), (y, z), (y + 0.062, z + a * 0.070)], 0.026))
        everyone(oval(rig, BLUSH, side * 0.262, 0.150, 0.048, 0.026, 0.004))
    # Mouths
    low = 0.130
    wear("calm half shut", stroke(rig, [(-0.056, low + 0.014), (0, low - 0.012), (0.056, low + 0.014)], 0.016, LIP))
    wear("fierce", stroke(rig, [(-0.062, low - 0.014), (0.0, low + 0.008), (0.062, low - 0.014)], 0.018, LIP))
    bowl = lambda wide, top, deep: [(-wide, top), (-wide * 0.4, top + 0.006), (wide * 0.4, top + 0.006), (wide, top)] + [
        (math.cos(a) * wide, top + math.sin(a) * deep) for a in [-math.pi * k / 10 for k in range(1, 10)]]
    wear("happy", patch(rig, LIP, bowl(0.084, low + 0.032, 0.092), 0.006), oval(rig, TONGUE, 0, low - 0.032, 0.044, 0.020, 0.010))
    wear("shout", oval(rig, LIP, 0, low, 0.080, 0.076, 0.006), oval(rig, TEETH, 0, low + 0.048, 0.054, 0.016, 0.010),
         oval(rig, TONGUE, 0, low - 0.042, 0.046, 0.022, 0.010))
    # Gritted teeth
    box = [(-0.086, low + 0.028), (0, low + 0.040), (0.086, low + 0.028), (0.090, low - 0.034), (0, low - 0.044), (-0.090, low - 0.034)]
    wear("hurt", patch(rig, LIP, box, 0.005), patch(rig, TEETH, [(y * 0.76, low + (v - low) * 0.52) for y, v in box], 0.009))
    wear("worried tired", stroke(rig, [(-0.064, low - 0.016), (-0.026, low + 0.014), (0.020, low - 0.012), (0.064, low + 0.010)], 0.017, LIP),
         patch(rig, SWEAT, [(-0.312, 0.445), (-0.284, 0.385), (-0.290, 0.350), (-0.318, 0.338), (-0.346, 0.350), (-0.352, 0.385)], 0.012))
    wear("out", oval(rig, LIP, 0, low - 0.004, 0.044, 0.040, 0.006))
    rig.faces = faces
    seen = []
    for group in faces.values():
        seen += [obj for obj in group if obj not in seen]
    rig.add("face", *seen)


def render_faces(rig, frames, size, out, temp, wanted=None, names=None):
    """`wanted` limits the frames for drafts; the others stay empty."""
    names = names or NAMES
    shots, boxes = {}, {}
    for index, frame in enumerate(frames):
        if frame["turn"] or (wanted and index not in wanted):
            continue
        rig.apply(frame)
        for name in names:
            for obj in rig.parts["face"]:
                obj.hide_render = obj not in rig.faces[name]
            path = os.path.join(temp, "f.png")
            render(path)
            with Image.open(path) as image:
                shot = image.convert("RGBA")
            box = shot.getchannel("A").point(lambda a: 255 if a > 12 else 0).getbbox()
            if box:
                shots[name, index] = shot
                old = boxes.get(index, box)
                boxes[index] = (min(old[0], box[0]), min(old[1], box[1]), max(old[2], box[2]), max(old[3], box[3]))
    cell = max(max(b[2] - b[0], b[3] - b[1]) for b in boxes.values()) + 2
    blocks = -(-len(frames) // COLUMNS)
    sheet = Image.new("RGBA", (cell * COLUMNS, cell * blocks * len(names)))
    spots = []
    for index in range(len(frames)):
        if index not in boxes:
            spots.append(None)
            continue
        box = boxes[index]
        left, top = (box[0] + box[2] - cell) // 2, (box[1] + box[3] - cell) // 2
        spots.append([left + cell / 2 - size / 2, top + cell / 2 - size / 2])
        for row, name in enumerate(names):
            if (name, index) in shots:
                sheet.paste(shots[name, index].crop((left, top, left + cell, top + cell)),
                            (index % COLUMNS * cell, (row * blocks + index // COLUMNS) * cell))
    # 64 colours look the same and make the lossless texture a quarter of the size.
    sheet = sheet.quantize(64, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).convert("RGBA")
    sheet.save(os.path.join(out, "face.png"), optimize=True)
    with open(os.path.join(out, "face.json"), "w") as file:
        json.dump({"columns": COLUMNS, "blocks": blocks, "names": names, "spots": spots, "poses": [f["eyes"] for f in frames]}, file)
    print("faces", len(shots), "cell", cell, flush=True)
