"""Renders worn gear that moves as one rigid piece, and the data the engine needs to pose it.

Usage: python gear.py stills OUT [name ...]   one picture per weapon, e.g. sword_4
       python gear.py views OUT [name ...]    hats, capes and shields from the few angles the poses need
       python gear.py icons OUT [name ...]    inventory pictures of weapons, hats, tops, capes and shields
       python gear.py poses OUT               poses.json: where each piece sits on each of the 96 frames
       python gear.py masks OUT               gear_mask.png: where the body covers a weapon or a hat

Clothes bend with the arms and legs, so hero.py still renders them as full sheets.
"""
import json
import math
import os
import sys
import tempfile

import bpy
from mathutils import Matrix, Quaternion, Vector
from PIL import Image, ImageChops, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gear_weapons as weapons  # noqa: E402
import costumes  # noqa: E402
import hero  # noqa: E402
from toon import ball, box, empty, pack, render, reset  # noqa: E402

DETAIL = 72  # picture pixels per world unit; the 160 px frames have 51.2
PER_UNIT = hero.FRAME / hero.ORTHO
CENTER_Z, PITCH = 1.055, 5
VIEW_STEP = {"head": 7.0, "chest": 7.0, "fore": 15.0}  # degrees a piece may be off before it needs a picture of its own
JOINTS = {"head": lambda rig: rig.head, "chest": lambda rig: rig.chest, "fore": lambda rig: rig.fore["l"]}


def camera_matrix():
    bpy.context.view_layer.update()
    return bpy.context.scene.camera.matrix_world.inverted()


def on_frame(world, point):
    """World point to pixels from the middle of the 160 px frame, y down."""
    spot = world @ Vector(point)
    return Vector((spot.x * PER_UNIT, -spot.y * PER_UNIT))


def joint_poses(rig, name):
    """Groups the 96 poses of a joint into a few views. Returns the pose to render per view and [view, turn, x, y] per frame."""
    joint, step = JOINTS[name](rig), VIEW_STEP[name]
    views, frames = [], []
    for index, frame in enumerate(hero.FRAMES):
        rig.apply(frame)
        seen = camera_matrix() @ joint.matrix_world
        rotation, spot = seen.to_quaternion(), on_frame(seen, (0, 0, 0))
        best = None
        for number, (_, known) in enumerate(views):
            change = rotation @ known.inverted()
            twist = Quaternion((change.w, 0, 0, change.z))
            if twist.magnitude < 0.01:
                continue
            twist.normalize()
            swing = math.degrees((change @ twist.inverted()).angle)
            swing = min(swing, 360 - swing)
            turn = math.degrees(2 * math.atan2(twist.z, twist.w))
            turn = (turn + 180) % 360 - 180
            if swing < step and abs(turn) < 40 and (best is None or swing + abs(turn) * 0.1 < best[0]):
                best = (swing + abs(turn) * 0.1, number, turn)
        if best is None:
            views.append((index, rotation))
            best = (0, len(views) - 1, 0.0)
        frames.append([best[1], round(-best[2], 1), round(spot.x, 1), round(spot.y, 1)])
    return [index for index, _ in views], frames


def make_rig(only):
    reset((hero.FRAME, hero.FRAME), hero.ORTHO, CENTER_Z, samples=14, pitch=PITCH)
    rig = hero.Rig()
    hero.GEAR = only
    hero.build(rig)
    return rig


def hide_all(rig):
    for objects in rig.parts.values():
        for obj in objects:
            obj.hide_render = True
            obj.is_holdout = False


def picture(size, scale=DETAIL):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.camera.data.ortho_scale = max(size) / scale
    with tempfile.TemporaryDirectory() as temp:
        render(os.path.join(temp, "f.png"))
        with Image.open(os.path.join(temp, "f.png")) as image:
            return image.copy()


def load_manifest(out):
    path = os.path.join(out, "poses.json")
    return json.load(open(path)) if os.path.exists(path) else {}


def save_manifest(out, data):
    lines = []
    for key in sorted(data):
        if isinstance(data[key], dict) and key == "pieces":
            rows = ",\n".join("    %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":"))) for k, v in sorted(data[key].items()))
            lines.append('  "pieces": {\n%s\n  }' % rows)
        else:
            lines.append("  %s: %s" % (json.dumps(key), json.dumps(data[key], separators=(",", ":"))))
    with open(os.path.join(out, "poses.json"), "w") as file:
        file.write("{\n" + ",\n".join(lines) + "\n}\n")


def stills(out, wanted):
    os.makedirs(out, exist_ok=True)
    manifest = load_manifest(out)
    for kind in weapons.WEAPONS:
        for tier in weapons.tiers(kind):
            name = "%s_%d" % (kind, tier)
            if wanted and name not in wanted and kind not in wanted:
                continue
            reset((400, 400), 400 / DETAIL, 0, samples=24, pitch=0)
            weapons.build(kind, tier)
            image = picture((400, 400))
            left, top, right, bottom = image.getchannel("A").getbbox()
            pad = 10  # room for the glow
            area = (left - pad, top - pad, right + pad, bottom + pad)
            pack(image.crop(area)).save(os.path.join(out, name + ".png"), optimize=True)
            manifest.setdefault("pieces", {})[name] = {"pivot": [200 - area[0], 200 - area[1]], "tip": round((right - 200) / DETAIL, 2)}
            print("still", name, image.crop(area).size, flush=True)
    save_manifest(out, manifest)


def views(out, wanted):
    os.makedirs(out, exist_ok=True)
    manifest = load_manifest(out)
    rig = make_rig(["hat", "cape", "shield"])
    body = rig.parts["body"]
    camera = bpy.context.scene.camera
    for prefix, joint_name, scale in (("hat_", "head", 1.0), ("cape", "chest", 1.0), ("shield", "fore", 1.0)):
        joint = JOINTS[joint_name](rig)
        shots, _ = joint_poses(rig, joint_name)
        for name in [n for n in rig.parts if n.startswith(prefix)]:
            if wanted and name not in wanted:
                continue
            images = []
            for index in shots:
                rig.apply(hero.FRAMES[index])
                hide_all(rig)
                for obj in rig.parts[name]:
                    obj.hide_render = False
                for obj in body:
                    if prefix == "hat_" and obj.parent == joint:
                        obj.hide_render = False
                        obj.is_holdout = True
                bpy.context.view_layer.update()
                home = camera.location.copy()
                tilt = math.radians(PITCH)
                spot = joint.matrix_world.translation
                camera.location = (spot.x, spot.y - 20 * math.cos(tilt), spot.z + 20 * math.sin(tilt))
                images.append(picture((320, 320), PER_UNIT * scale))
                camera.location = home
            boxes = [i.getchannel("A").getbbox() or (160, 160, 161, 161) for i in images]
            area = (min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2, max(b[2] for b in boxes) + 2, max(b[3] for b in boxes) + 2)
            columns = 4
            rows = math.ceil(len(images) / columns)
            size = (area[2] - area[0], area[3] - area[1])
            sheet = Image.new("RGBA", (size[0] * columns, size[1] * rows))
            for i, image in enumerate(images):
                sheet.paste(image.crop(area), ((i % columns) * size[0], (i // columns) * size[1]))
            pack(sheet).save(os.path.join(out, name + ".png"), optimize=True)
            manifest.setdefault("pieces", {})[name] = {"pivot": [160 - area[0], 160 - area[1]], "cells": [columns, rows], "joint": joint_name}
            print("views", name, len(images), size, flush=True)
    save_manifest(out, manifest)


def poses(out):
    manifest = load_manifest(out)
    rig = make_rig([])
    for name in JOINTS:
        shots, manifest[name] = joint_poses(rig, name)
        print(name, len(shots), "views", shots)
    hand = []
    for frame in hero.FRAMES:
        rig.apply(frame)
        seen = camera_matrix() @ rig.hand["r"].matrix_world
        spot = on_frame(seen, (0, 0, -0.01))
        along, up = on_frame(seen, (1, 0, -0.01)) - spot, on_frame(seen, (0, 0, -1.01)) - spot
        hand.append([round(v, 1) for v in (*along, *up, *spot)])
    manifest["hand"] = hand
    manifest["detail"] = {"stills": DETAIL, "views": PER_UNIT}
    save_manifest(out, manifest)


def masks(out):
    """Red: the body over a held weapon. Green: the same without the fist, for claws. Blue: arms over a hat. Half size."""
    rig = make_rig([])
    card = box("ffffff", (0, 0, 0), (5, 0.004, 5), outline=0, bevel=0, parent=rig.hand["r"])
    head = ball("ffffff", (-0.03, 0, 0.5), (0.5, 0.52, 0.5), parent=rig.head, outline=0)
    hair = ball("ffffff", (-0.03, 0, 0.40), (0.45, 0.475, 0.42), parent=rig.head, outline=0)
    cell = hero.FRAME // 2
    sheet = Image.new("RGB", (cell * hero.COLUMNS, cell * hero.ROWS))
    for index, frame in enumerate(hero.FRAMES):
        rig.apply(frame)
        layers = []
        for layer in range(3):
            hide_all(rig)
            card.hide_render, head.hide_render, hair.hide_render = layer == 2, layer != 2, layer == 2
            card.is_holdout = head.is_holdout = True
            for obj in rig.parts["body"]:
                on_head = obj.parent == rig.head
                obj.hide_render = (layer == 1 and obj.parent == rig.hand["r"]) or (layer == 2 and on_head)
            cover = picture((hero.FRAME, hero.FRAME), PER_UNIT).getchannel("A").resize((cell, cell), Image.BOX)
            layers.append(cover.point(lambda v: round(v / 85) * 85))  # few levels pack small
        sheet.paste(Image.merge("RGB", layers), ((index % hero.COLUMNS) * cell, (index // hero.COLUMNS) * cell))
    sheet.save(os.path.join(out, "gear_mask.png"), optimize=True)


# ---- Icons ---------------------------------------------------------------------------------------
ICON = 96


def fit(image, margin=3):
    """Crops to the drawing, without stray specks, and centres it on a square icon."""
    small = image.getchannel("A").resize((160, 160), Image.BOX).point(lambda v: 255 if v > 30 else 0)
    parts = []
    todo = {(x, y) for y in range(160) for x in range(160) if small.getpixel((x, y))}
    while todo:
        edge = [todo.pop()]
        part = list(edge)
        while edge:
            x, y = edge.pop()
            near = {(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)} & todo
            todo -= near
            edge += near
            part += near
        parts.append(part)
    keep = Image.new("L", (160, 160))
    for part in parts:
        if len(part) > max(map(len, parts)) * 0.006:
            for spot in part:
                keep.putpixel(spot, 255)
    keep = keep.filter(ImageFilter.MaxFilter(3)).resize(image.size, Image.NEAREST)
    image.putalpha(ImageChops.multiply(image.getchannel("A"), keep))
    image = image.crop(image.getchannel("A").getbbox())
    image.thumbnail((ICON - 2 * margin, ICON - 2 * margin), Image.LANCZOS)
    icon = Image.new("RGBA", (ICON, ICON))
    icon.paste(image, ((ICON - image.width) // 2, (ICON - image.height) // 2))
    return icon


def even_outline(size, scale):
    """Sets the outline to about two icon pixels, however far the piece is zoomed."""
    image = picture(size, scale)
    left, top, right, bottom = image.getchannel("A").getbbox()
    factor = 2.1 / (0.026 * scale * (ICON - 6) / max(right - left, bottom - top))
    for obj in bpy.context.scene.objects:
        shell = obj.modifiers.get("Outline") if obj.type == "MESH" else None
        if shell:
            shell.thickness *= factor


def icons(out, wanted):
    os.makedirs(out, exist_ok=True)
    skip = lambda name: bool(wanted) and not any(name.startswith(w) for w in wanted)
    # Weapons: tilted towards the upper right, long hafts cut short so the head fills the slot.
    shown = {"spear": 1.0, "staff": 1.0, "greatsword": 1.75, "axe": 0.85, "mace": 0.85}
    for kind in weapons.WEAPONS:
        for tier in weapons.tiers(kind):
            name = "%s_%d" % (kind, tier)
            if skip(name) or kind == "vane":  # not an item
                continue
            reset((400, 400), 400 / DETAIL, 0, samples=24, pitch=0)
            objects = weapons.build(kind, tier)
            grip = empty("grip")
            for obj in objects:
                obj.parent = grip
            grip.rotation_euler = (0, math.radians({"bow": 50, "crossbow": 140, "claw": -30}.get(kind, -45)), 0)
            even_outline((480, 480), 160)
            image = picture((480, 480), 160)
            if kind in ("bow", "crossbow"):
                image = image.transpose(Image.FLIP_LEFT_RIGHT) if kind == "bow" else image
            box_ = image.getchannel("A").getbbox()
            if kind in shown:  # keep the business end, which points to the upper right
                size = int(shown[kind] * 125 * (0.98, 1.04, 1.12, 1.45, 1.62, 2.4)[tier - 1])
                box_ = (max(box_[0], box_[2] - size), box_[1], box_[2], min(box_[3], box_[1] + size))
            pack(fit(image.crop(box_))).save(os.path.join(out, name + ".png"), optimize=True)
            print("icon", name, flush=True)
    hero.build_hair = lambda *_: None  # not in the picture, and slow to build
    tables = (hero.gear_wear.CLOTHES, hero.gear_wear.HATS, hero.gear_wear.CAPES, hero.gear_wear.SHIELDS)
    # props.py draws gloves, shoes and trousers, and the oldest designs.
    names = [n for table in tables for n in table if (n[-1].isdigit() or n in costumes.PIECES) and n.split("_")[0] in ("hat", "top", "cape", "shield") and not skip(n)]
    stance = {"top": dict(arm_r=10, arm_l=-6, out_r=38, out_l=38, elbow_r=10, elbow_l=10, yaw=-8), "cape": dict(turn=1, yaw=-30), "shield": dict(yaw=195, arm_l=0, elbow_l=0, out_l=0)}
    for name in names:
        reset((hero.FRAME, hero.FRAME), hero.ORTHO, CENTER_Z, samples=24, pitch=PITCH)
        rig = hero.Rig()
        hero.GEAR = []
        hero.build(rig)
        for table, joint in zip(tables, (rig, rig.head, rig.chest, rig.fore["l"])):
            if name in table:
                rig.add(name, *table[name](joint, 0.026))
        slot = name.split("_")[0]
        rig.apply(hero.pose(**stance.get(slot, {})))
        hide_all(rig)
        for obj in rig.parts[name]:
            obj.hide_render = False
        for obj in rig.parts["body"]:
            if slot == "hat" and obj.parent == rig.head:
                obj.hide_render = False
                obj.is_holdout = True
        even_outline((640, 640), 170)
        pack(fit(picture((640, 640), 170))).save(os.path.join(out, name + ".png"), optimize=True)
        print("icon", name, flush=True)


if __name__ == "__main__":
    job, folder, names = sys.argv[1], sys.argv[2], sys.argv[3:]
    if job in ("stills", "views", "icons"):
        {"stills": stills, "views": views, "icons": icons}[job](folder, names)
    else:
        {"poses": poses, "masks": masks}[job](folder)
