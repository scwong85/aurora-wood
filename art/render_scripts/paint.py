"""Paints everything that is not a 3D render: tilesets, parallax layers, effects and UI frames.

Usage: python paint.py ASSETS_DIR [tiles] [backgrounds] [fx] [ui] [region ...]
Shapes are drawn at 4x and reduced, colours come from the region palettes below.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4
INK = (62, 42, 46)

THEMES = {
    "village": dict(sky=("8fd3f0", "dff3e6"), far=("a9d3c4", "8fc2b2"), mid=("8ac07a", "6fab66"), near=("5f9f58", "4b8a4d"),
                    grass=("8ed65e", "6fbf4a", "4f9b3c"), dirt=("b98556", "a27047", "8a5c3a"), wood=("c08b55", "9a6a3e")),
    "meadow": dict(sky=("ffcf8f", "fff1cf"), far=("e8c08f", "d9a878"), mid=("c9c26a", "adb055"), near=("8fa64a", "758f40"),
                   grass=("c4dc5a", "a3c243", "7b9c34"), dirt=("c48a58", "a87049", "8d5b3b"), wood=("c99659", "a27242")),
    "mine": dict(sky=("1f2540", "39406b"), far=("353c62", "2d3356"), mid=("2c3150", "252a45"), near=("20243b", "1a1d31"),
                 grass=("8b93b5", "6f7799", "565d7c"), dirt=("5d6382", "4c5270", "3e435e"), wood=("8f6a4a", "6e4e36")),
    "swamp": dict(sky=("86b8ad", "e9edc4"), far=("a3c4ae", "88b09c"), mid=("6f9f84", "578a72"), near=("3f6e60", "32594f"),
                  grass=("a5c95a", "7fa845", "567f3a"), dirt=("7d6a58", "675547", "524338"), wood=("9a8060", "766048")),
    "snow": dict(sky=("1d2c5c", "86b5dc"), far=("7f9fd0", "6787bd"), mid=("7fa3cf", "5f84b6"), near=("41649a", "334f80"),
                 grass=("ffffff", "e3f1fb", "b5d2ea"), dirt=("7d93b8", "667ca4", "52668c"), wood=("a87c56", "85603f")),
}
BARE = {"mine", "snow"}  # regions without grass tufts


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def canvas(w, h, color=(0, 0, 0, 0)):
    image = Image.new("RGBA", (w * SS, h * SS), color)
    return image, ImageDraw.Draw(image)


def reduce(image):
    # Resize premultiplied so transparent edges do not pick up dark fringes.
    data = np.asarray(image).astype(np.float32)
    alpha = data[..., 3:4] / 255
    pre = Image.fromarray(np.uint8(np.concatenate([data[..., :3] * alpha, data[..., 3:4]], -1) + 0.5), "RGBA")
    small = np.asarray(pre.resize((image.width // SS, image.height // SS), Image.LANCZOS)).astype(np.float32)
    a = np.maximum(small[..., 3:4], 1) / 255
    return Image.fromarray(np.uint8(np.clip(np.concatenate([small[..., :3] / a, small[..., 3:4]], -1), 0, 255)), "RGBA")


def save(image, *path):
    target = os.path.join(ROOT, *path)
    os.makedirs(os.path.dirname(target), exist_ok=True)
    image.save(target, optimize=True)


def sc(*values):
    return [v * SS for v in values]


def blob(draw, x, y, rx, ry, color):
    draw.ellipse(sc(x - rx, y - ry, x + rx, y + ry), fill=color)


# ---- Tilesets: 6x4 tiles of 64 px --------------------------------------------------------------

def tileset(theme):
    p = THEMES[theme]
    grass, dirt, wood = ([rgb(c) for c in p[k]] for k in ("grass", "dirt", "wood"))
    t = 64
    sheet = Image.new("RGBA", (t * 6, t * 4))
    rnd = random.Random(theme)

    def earth(column, top):
        image, draw = canvas(t, t, dirt[1])
        for _ in range(9):
            x, y, r = rnd.uniform(6, 58), rnd.uniform(26 if top else 6, 58), rnd.uniform(3, 8)
            # Keep stones clear of seams so neighbouring tiles always join.
            x, y = min(max(x, r + 2), t - r - 2), min(max(y, r + 2), t - r - 2)
            blob(draw, x, y + 1.5, r, r * 0.72, dirt[2])
            blob(draw, x, y, r, r * 0.68, mix(dirt[1], dirt[0], rnd.uniform(0.35, 1)))
        left, right = column in (0, 5), column in (4, 5)
        for flag, x0, x1 in ((left, 0, 4), (right, t - 4, t)):
            if flag:
                draw.rectangle(sc(x0 - 1, 0, x1, t), fill=INK + (255,))
                draw.rectangle(sc(*((4, 0, 9, t) if x0 == 0 else (t - 9, 0, t - 4, t))), fill=dirt[2])
        if top:
            # Turf cap with a scalloped lower edge.
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 17 + (i % 3) * 2.2 + 1.8, 6.5, 7.5, mix(dirt[2], INK + (255,), 0.35))
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 16 + (i % 3) * 2.2, 6, 7, grass[2])
            draw.rectangle(sc(0, 0, t, 15), fill=grass[1])
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 13 + (i % 3) * 1.6, 5.4, 5, grass[1])
            draw.rectangle(sc(0, 0, t, 6), fill=grass[0])
            draw.rectangle(sc(0, 0, t, 2.6), fill=INK + (255,))
        return reduce(image)

    def plank(column):
        image, draw = canvas(t, t)
        left, right = column in (0, 5), column in (4, 5)
        x0, x1 = 3 if left else -8, t - 3 if right else t + 8
        draw.rounded_rectangle(sc(x0, 0, x1, 27), radius=7 * SS, fill=INK + (255,))
        draw.rounded_rectangle(sc(x0 + 2.6, 2.6, x1 - 2.6, 24.4), radius=5 * SS, fill=wood[1])
        draw.rounded_rectangle(sc(x0 + 2.6, 2.6, x1 - 2.6, 18), radius=5 * SS, fill=wood[0])
        draw.rectangle(sc(max(x0 + 6, 0), 2.6, min(x1 - 6, t), 8), fill=grass[1])
        draw.rectangle(sc(max(x0 + 6, 0), 2.6, min(x1 - 6, t), 5), fill=grass[0])
        for i in range(8):
            x = i * 8 + 4
            if (not left or x > 9) and (not right or x < t - 9):
                blob(draw, x, 8, 3.6, 2.4 + i % 3, grass[1])
        seam = 20 + column * 9
        if not left and not right:
            draw.rectangle(sc(seam, 13, seam + 2, 24.4), fill=mix(wood[1], INK + (255,), 0.4))
        return reduce(image)

    for column in range(6):
        sheet.paste(earth(column, True), (column * t, 0))
        sheet.paste(earth(column, False), (column * t, t))
        sheet.paste(plank(column), (column * t, 2 * t))

    image, draw = canvas(t, t)  # ladder
    for x in (12, 44):
        draw.rectangle(sc(x, -2, x + 9, t + 2), fill=INK + (255,))
        draw.rectangle(sc(x + 2.2, -2, x + 6.8, t + 2), fill=wood[0])
    for y in (9, 41):
        draw.rounded_rectangle(sc(9, y, 56, y + 11), radius=4 * SS, fill=INK + (255,))
        draw.rounded_rectangle(sc(11.2, y + 2.2, 53.8, y + 8.8), radius=3 * SS, fill=mix(wood[0], (255, 255, 255, 255), 0.18))
    sheet.paste(reduce(image), (0, 3 * t))
    for column, knot in ((1, False), (2, True)):
        image, draw = canvas(t, t)
        draw.rectangle(sc(26, 0 if not knot else 8, 38, t), fill=INK + (255,))
        draw.rectangle(sc(28.2, 0 if not knot else 8, 35.8, t), fill=(214, 184, 128, 255))
        for y in range(0, t, 8):
            draw.line(sc(28, y + 6, 36, y + 1), fill=(168, 132, 82, 255), width=2 * SS)
        if knot:
            blob(draw, 32, 9, 12, 9, INK + (255,))
            blob(draw, 32, 8.4, 9.6, 6.8, (214, 184, 128, 255))
        sheet.paste(reduce(image), (column * t, 3 * t))
    for column in (3, 4, 5):  # tufts rising above the surface
        image, draw = canvas(t, t)
        if theme not in BARE or column == 4:
            for _ in range(7 if theme not in BARE else 3):
                x, h, lean = rnd.uniform(6, 58), rnd.uniform(6, 15), rnd.uniform(-4, 4)
                draw.polygon(sc(x - 3.4, t, x + lean, t - h - 2, x + 3.4, t), fill=grass[2])
                draw.polygon(sc(x - 2, t, x + lean, t - h, x + 2, t), fill=grass[rnd.randint(0, 1)])
        sheet.paste(reduce(image), (column * t, 3 * t))
    save(sheet, "tilesets", theme + ".png")


# ---- Parallax layers: tile horizontally -------------------------------------------------------------

BW, BH = 1600, 1000


def wave(seed, width, terms, amplitude):
    """Smooth periodic curve, so layers wrap without a seam."""
    rnd = random.Random(seed)
    x = np.arange(width) / width * math.tau
    y = sum(np.sin(x * k + rnd.uniform(0, math.tau)) * rnd.uniform(0.5, 1) / k ** 0.7 for k in terms)
    return y / np.abs(y).max() * amplitude


def ridge(seed, base, amplitude, terms, top, bottom, rim=None):
    line = base + wave(seed, BW, terms, amplitude)
    yy = np.arange(BH)[:, None]
    depth = np.clip((yy - line[None, :]) / 300, 0, 1)[..., None]
    color = np.array(top[:3]) * (1 - depth) + np.array(bottom[:3]) * depth
    if rim is not None:
        edge = np.clip(1 - np.abs(yy - line[None, :] - 5) / 7, 0, 1)[..., None] * 0.7
        color = color * (1 - edge) + np.array(rim[:3]) * edge
    alpha = np.clip(yy - line[None, :], 0, 1) * 255
    image = np.dstack([color, alpha])
    return Image.fromarray(np.uint8(image), "RGBA"), line


def wrapped(layer, draw_at, x, width):
    """Calls draw_at for x and its wrapped copy near the edge."""
    draw_at(x)
    if x + width > BW:
        draw_at(x - BW)
    if x - width < 0:
        draw_at(x + BW)


def stamp(layer, art, x, y):
    for offset in (-BW, 0, BW):
        px = int(x - art.width / 2 + offset)
        if px + art.width > 0 and px < BW:
            layer.alpha_composite(art, (max(px, 0), int(y - art.height)), (max(-px, 0), 0))


def round_tree(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.35))
    s = size
    draw.rectangle(sc(s * 0.45, s * 0.75, s * 0.55, s * 1.35), fill=trunk)
    for x, y, r in ((0.5, 0.42, 0.36), (0.28, 0.6, 0.25), (0.72, 0.6, 0.25), (0.5, 0.68, 0.28)):
        blob(draw, x * s, y * s, r * s, r * s * 0.95, shade)
    for x, y, r in ((0.44, 0.36, 0.27), (0.25, 0.56, 0.17), (0.66, 0.54, 0.16)):
        blob(draw, x * s, y * s, r * s, r * s * 0.9, leaf)
    return reduce(image)


def pine(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.6))
    s = size
    draw.rectangle(sc(s * 0.46, s * 1.2, s * 0.54, s * 1.6), fill=trunk)
    for i in range(4):
        y, w = s * (0.05 + i * 0.3), s * (0.22 + i * 0.085)
        draw.polygon(sc(s * 0.5 - w, y + s * 0.5, s * 0.5, y, s * 0.5 + w, y + s * 0.5), fill=shade)
        draw.polygon(sc(s * 0.5 - w * 0.8, y + s * 0.43, s * 0.5, y, s * 0.5 + w * 0.1, y + s * 0.43), fill=leaf)
    return reduce(image)


def willow(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.35))
    s, rnd = size, random.Random(size)
    draw.polygon(sc(s * 0.42, s * 1.35, s * 0.47, s * 0.5, s * 0.55, s * 0.5, s * 0.6, s * 1.35), fill=trunk)
    for tone, reach in ((shade, 1.0), (leaf, 0.8)):
        for x, y, r in ((0.5, 0.32, 0.3), (0.26, 0.42, 0.2), (0.74, 0.42, 0.2)):
            blob(draw, x * s, y * s, r * s * reach, r * s * 0.8 * reach, tone)
        for i in range(13):
            x = s * (0.1 + 0.8 * i / 12)
            drop = s * reach * (0.62 + 0.3 * rnd.random() + 0.2 * abs(i / 6 - 1))
            draw.rounded_rectangle(sc(x - s * 0.035, s * 0.4, x + s * 0.035, drop), radius=s * 0.03 * SS, fill=tone)
    return reduce(image)


def aurora(sky, rnd):
    """Soft vertical curtains of light over a starry sky."""
    draw = ImageDraw.Draw(sky)
    for _ in range(150):
        x, y, r = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.45), rnd.uniform(0.8, 2.2)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=(235, 244, 255, 255))
    light = np.asarray(sky).astype(np.float32)
    yy = np.arange(BH)[:, None]
    for i, (color, base) in enumerate((("4fe0a8", 300), ("7ff0d8", 390), ("a98cff", 210))):
        line = base + wave("aurora%d" % i, BW, (1, 2, 3), 70)
        strands = 0.72 + 0.28 * np.sin(np.arange(BW) / BW * math.tau * (40 + i * 13) + wave("s%d" % i, BW, (1, 2, 5), 9))
        above = (line[None, :] - yy) / 210
        glow = np.where(above >= 0, np.clip(1 - above, 0, 1) ** 1.6, np.clip(1 + above * 7, 0, 1)) * strands[None, :] * 0.62
        light[..., :3] += (np.array(rgb(color)[:3]) - light[..., :3]) * glow[..., None]
    return Image.fromarray(np.uint8(np.clip(light, 0, 255)), "RGBA")


def cloud(width, color, shade):
    image, draw = canvas(width, width // 2)
    w = width
    for tone, dy in ((shade, 0.02), (color, -0.015)):
        for x, y, r in ((0.2, 0.36, 0.11), (0.36, 0.27, 0.16), (0.56, 0.24, 0.18), (0.75, 0.33, 0.13)):
            blob(draw, x * w, (y + dy) * w, r * w, r * w * 0.82, tone)
        draw.rounded_rectangle(sc(0.1 * w, (0.33 + dy) * w, 0.88 * w, (0.46 + dy) * w), radius=0.06 * w * SS, fill=tone)
    return reduce(image)


def backgrounds(theme):
    p = THEMES[theme]
    tone = {k: [rgb(c) for c in p[k]] for k in ("sky", "far", "mid", "near")}
    rnd = random.Random(theme + "bg")
    t = np.linspace(0, 1, BH)[:, None, None]
    sky = np.array(tone["sky"][0][:3]) * (1 - t) + np.array(tone["sky"][1][:3]) * t
    sky = Image.fromarray(np.uint8(np.dstack([np.broadcast_to(sky, (BH, BW, 3)), np.full((BH, BW), 255)])), "RGBA")
    if theme == "mine":
        draw = ImageDraw.Draw(sky)
        for _ in range(90):
            x, y, r = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.8), rnd.uniform(1, 2.6)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=mix(tone["sky"][1], rgb("9fe3ff"), rnd.uniform(0.3, 0.9)))
    elif theme == "snow":
        sky = aurora(sky, rnd)
    else:
        glow = Image.new("RGBA", sky.size)
        draw = ImageDraw.Draw(glow)
        for r, a in ((250, 40), (170, 60), (100, 220)):
            draw.ellipse((1180 - r, 230 - r, 1180 + r, 230 + r), fill=(255, 250, 220, a))
        sky.alpha_composite(glow.filter(ImageFilter.GaussianBlur(7)))
        for i in range(9):
            w = rnd.randint(170, 340)
            stamp(sky, cloud(w, (255, 255, 255, 235), mix(tone["sky"][0], (255, 255, 255, 255), 0.55)), rnd.uniform(0, BW), rnd.uniform(170, 520))
    save(sky.convert("RGB"), "backgrounds", theme + "_sky.png")

    if theme == "mine":
        return cave(tone, rnd)
    pale = (255, 255, 255, 255)
    far, line = ridge(theme + "f2", 560, 80, (1, 2, 3, 5), mix(tone["far"][0], tone["sky"][1], 0.55), tone["sky"][1])
    front, line = ridge(theme + "f1", 650, 60, (1, 2, 4), tone["far"][0], tone["far"][1], mix(tone["far"][0], pale, 0.25))
    for i in range(26):
        x = rnd.uniform(0, BW)
        size = rnd.randint(34, 58)
        if theme == "swamp":
            stamp(front, willow(size * 2, mix(tone["far"][1], pale, 0.1), mix(tone["far"][1], tone["mid"][1], 0.35), tone["far"][1]), x, line[int(x) % BW] + 12)
            continue
        stamp(front, pine(size, mix(tone["far"][1], pale, 0.1), mix(tone["far"][1], tone["mid"][1], 0.35), tone["far"][1]), x, line[int(x) % BW] + 12)
    far.alpha_composite(front)
    if theme == "swamp":
        haze(far, 640, 0.75)
    save(far, "backgrounds", theme + "_far.png")

    mid, line = ridge(theme + "m", 730, 46, (1, 2, 3, 5), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.3))
    for i in range(20):
        x = rnd.uniform(0, BW)
        make = {"swamp": willow, "snow": pine}.get(theme) or (round_tree if rnd.random() < 0.7 else pine)
        art = make(rnd.randint(80, 130) + (40 if theme == "swamp" else 0), mix(tone["mid"][0], pale, 0.6 if theme == "snow" else 0.12), mix(tone["mid"][1], tone["near"][1], 0.3), mix(tone["near"][1], INK + (255,), 0.3))
        stamp(mid, art, x, line[int(x) % BW] + 16)
    hills, _ = ridge(theme + "m2", 800, 26, (1, 3, 4), mix(tone["mid"][0], tone["mid"][1], 0.4), tone["mid"][1], mix(tone["mid"][0], pale, 0.2))
    mid.alpha_composite(hills)
    if theme == "swamp":
        haze(mid, 800, 0.6)
    save(mid, "backgrounds", theme + "_mid.png")

    near = Image.new("RGBA", (BW, BH))
    line = 890 + wave(theme + "n", BW, (1, 2, 5), 22)
    for i in range(34):
        x = i * BW / 34 + rnd.uniform(-12, 12)
        size = rnd.randint(90, 150)
        make = pine if theme == "snow" else round_tree
        art = make(size, mix(tone["near"][0], pale, 0.35 if theme == "snow" else 0), tone["near"][1], tone["near"][1])
        stamp(near, art, x, line[int(x) % BW] + size * (1.0 if theme == "snow" else 0.75))
    ground, _ = ridge(theme + "n", 905, 18, (1, 2, 5), tone["near"][0], tone["near"][1])
    near.alpha_composite(ground)
    save(near, "backgrounds", theme + "_near.png")


def haze(layer, center, strength):
    """A band of mist that only covers what is already painted."""
    data = np.asarray(layer).astype(np.float32).copy()
    yy = np.arange(BH)[:, None] - (center + wave("haze%d" % center, BW, (1, 2, 3), 26))[None, :]
    amount = np.exp(-(yy / 90) ** 2)[..., None] * strength
    data[..., :3] += (np.array((236, 243, 220)) - data[..., :3]) * amount
    layer.paste(Image.fromarray(np.uint8(np.clip(data, 0, 255)), "RGBA"))


def cave(tone, rnd):
    pale = rgb("8f9fd6")
    for name, base, roof, teeth, size in (("far", 640, 210, 26, 90), ("mid", 760, 150, 18, 130), ("near", 890, 70, 12, 170)):
        top, bottom = tone[name]
        layer, line = ridge("cave" + name, base, 45, (1, 2, 3, 5), top, bottom, mix(top, pale, 0.25))
        ceiling, edge = ridge("roof" + name, BH - roof, 40, (1, 2, 4), top, bottom, mix(top, pale, 0.2))
        ceiling = ceiling.transpose(Image.FLIP_TOP_BOTTOM)
        for up in (True, False):
            for i in range(teeth):
                x = rnd.uniform(0, BW)
                h, w = rnd.uniform(0.5, 1.3) * size, rnd.uniform(0.16, 0.3) * size
                art, draw = canvas(int(w * 2) + 4, int(h) + 4)
                shape = (0, 0, w * 2, 0, w, h) if up else (0, h, w * 2, h, w, 0)
                draw.polygon(sc(*shape), fill=mix(top, bottom, 0.4))
                draw.polygon(sc(*((w * 0.25, 0, w * 0.9, 0, w, h * 0.95) if up else (w * 0.25, h, w * 0.9, h, w, h * 0.05))), fill=mix(top, pale, 0.12))
                art = reduce(art)
                if up:
                    stamp(ceiling, art, x, BH - edge[int(x) % BW] + h - 6)
                else:
                    stamp(layer, art, x, line[int(x) % BW] + 10)
        layer.alpha_composite(ceiling)
        glow = Image.new("RGBA", layer.size)
        draw = ImageDraw.Draw(glow)
        for i in range(10 if name != "near" else 5):
            x, y = rnd.uniform(40, BW - 40), 0
            y = line[int(x)] + 6
            color = rgb(rnd.choice(("6fd8ff", "9fb0ff", "7ff0d8")), 200)
            for k in (-1, 0, 1):
                h = rnd.uniform(14, 34) * (1.3 if name == "mid" else 1)
                draw.polygon((x + k * 9 - 6, y, x + k * 14, y - h, x + k * 9 + 6, y), fill=color)
        layer.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)))
        layer.alpha_composite(glow)
        save(layer, "backgrounds", "mine_" + name + ".png")


# ---- Effects: 6 frames of 128 px, near-white for tinting -----------------------------------------------

def fx_sheet(name, painter, frames=6, size=128):
    sheet = Image.new("RGBA", (size * frames, size))
    for i in range(frames):
        image, draw = canvas(size, size)
        painter(draw, i / (frames - 1), i)
        sheet.paste(reduce(image), (i * size, 0))
    save(sheet, "sprites", "fx", name + ".png")


def ring_points(cx, cy, rx, ry, a0, a1, n=40):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * rx, cy + math.sin(a0 + (a1 - a0) * i / n) * ry) for i in range(n + 1)]


def crescent(draw, cx, cy, r, a0, a1, thick, color):
    outer = ring_points(cx, cy, r, r * 0.8, a0, a1)
    inner = []
    for i, (x, y) in enumerate(ring_points(cx, cy, r, r * 0.8, a0, a1)):
        k = 1 - thick * math.sin(math.pi * i / 40)
        inner.append((cx + (x - cx) * k, cy + (y - cy) * k))
    draw.polygon([(x * SS, y * SS) for x, y in outer + inner[::-1]], fill=color)


def star(draw, x, y, r, color, points=4, inner=0.32, turn=0.0):
    shape = []
    for i in range(points * 2):
        a = math.pi * i / points + turn
        k = r if i % 2 == 0 else r * inner
        shape.append(((x + math.sin(a) * k) * SS, (y - math.cos(a) * k) * SS))
    draw.polygon(shape, fill=color)


def fx():
    white, soft = (255, 255, 255), (232, 232, 238)

    def slash(d, t, i):
        a1 = -2.3 + 3.6 * min(1, t * 1.6 + 0.15)
        a0 = -2.3 + 3.3 * max(0, t * 1.5 - 0.45)
        fade = int(255 * (1 - max(0, t - 0.55) / 0.5))
        crescent(d, 52, 64, 58, a0, a1, 0.55, soft + (int(fade * 0.65),))
        crescent(d, 52, 64, 54, a0, a1, 0.32, white + (fade,))

    def impact(d, t, i):
        fade = int(255 * (1 - t) ** 0.6)
        star(d, 64, 64, 22 + 42 * t, soft + (int(fade * 0.7),), 8, 0.42 - 0.2 * t, 0.2)
        star(d, 64, 64, 16 + 34 * t, white + (fade,), 8, 0.4 - 0.25 * t)

    def hit(d, t, i):
        fade = int(255 * (1 - t))
        star(d, 64, 64, 18 + 30 * t, white + (fade,), 4, 0.25)
        for k in range(6):
            a = k * math.tau / 6 + 0.4
            blob(d, 64 + math.cos(a) * (14 + 40 * t), 64 + math.sin(a) * (14 + 40 * t), 5 * (1 - t) + 0.5, 5 * (1 - t) + 0.5, soft + (fade,))

    def spark(d, t, i):
        rnd = random.Random(i + 3)
        fade = int(255 * (1 - t * 0.8))
        for k in range(5):
            a = k * math.tau / 5 + i * 0.5
            x, y, points = 64, 64, [(64, 64)]
            for s in range(4):
                x += math.cos(a + rnd.uniform(-0.8, 0.8)) * (7 + 8 * t)
                y += math.sin(a + rnd.uniform(-0.8, 0.8)) * (7 + 8 * t)
                points.append((x, y))
            d.line([(px * SS, py * SS) for px, py in points], fill=white + (fade,), width=int(4 * SS * (1 - t * 0.6)), joint="curve")
        blob(d, 64, 64, 12 * (1 - t), 12 * (1 - t), white + (fade,))

    def flame(d, t, i):
        rnd = random.Random(9)
        for k in range(16):
            a = k * math.tau / 16
            dist = (20 + 34 * t) * rnd.uniform(0.6, 1.1)
            r = (16 - 12 * t) * rnd.uniform(0.7, 1.2)
            x, y = 64 + math.cos(a) * dist, 70 + math.sin(a) * dist * 0.6 - t * 18
            blob(d, x, y, r, r * 1.2, soft + (int(200 * (1 - t)),))
        for k in range(9):
            a = k * math.tau / 9 + 0.3
            dist = (10 + 34 * t) * rnd.uniform(0.6, 1.0)
            r = (15 - 12 * t) * rnd.uniform(0.6, 1.0)
            blob(d, 64 + math.cos(a) * dist, 70 + math.sin(a) * dist * 0.6 - t * 24, r, r * 1.25, white + (int(255 * (1 - t)),))

    def frost(d, t, i):
        fade = int(255 * (1 - t) ** 0.7)
        for k in range(6):
            a = k * math.tau / 6
            for s in (0.5, 1.0):
                x, y = 64 + math.sin(a) * 46 * s * (0.4 + 0.7 * t), 64 - math.cos(a) * 46 * s * (0.4 + 0.7 * t)
                star(d, x, y, 13 - 5 * s, white + (fade,), 4, 0.35, a)
        star(d, 64, 64, 20 * (1 - t * 0.6), soft + (fade,), 6, 0.4)

    def venom(d, t, i):
        slash(d, t, i)
        rnd = random.Random(2)
        for k in range(8):
            x, y = 64 + rnd.uniform(-34, 40), 56 + rnd.uniform(-26, 20) + t * 30
            r = rnd.uniform(3, 7) * (1 - t * 0.7)
            blob(d, x, y, r, r, white + (int(230 * (1 - t)),))

    def rising(shape):
        def paint(d, t, i):
            rnd = random.Random(5)
            fade = int(255 * math.sin(math.pi * min(1, t * 0.85 + 0.12)))
            for k in range(9):
                x = 64 + rnd.uniform(-38, 38)
                y = 106 - rnd.uniform(0, 34) - t * 52
                shape(d, x, y, rnd.uniform(5, 10) * (1 - t * 0.4), fade)
            for r in (0, 1):
                w = 46 - r * 9
                d.arc(sc(64 - w, 96 - w * 0.25, 64 + w, 96 + w * 0.25), 0, 360, fill=soft + (int(fade * 0.8),), width=3 * SS)
        return paint

    def plus(d, x, y, r, a):
        d.rounded_rectangle(sc(x - r, y - r * 0.34, x + r, y + r * 0.34), radius=2 * SS, fill=white + (a,))
        d.rounded_rectangle(sc(x - r * 0.34, y - r, x + r * 0.34, y + r), radius=2 * SS, fill=white + (a,))

    def shadow(d, t, i):
        fade = int(210 * (1 - t))
        for k in range(5):
            blob(d, 64 - k * 13 * (0.6 + t), 66, 22 - k * 3, (30 - k * 3) * (1 - t * 0.3), (soft if k else white) + (int(fade * (1 - k * 0.17)),))

    def levelup(d, t, i):
        fade = int(255 * (1 - t) ** 0.7)
        for k in range(12):
            a = k * math.tau / 12 + t
            d.line(sc(64 + math.cos(a) * 14, 64 + math.sin(a) * 14, 64 + math.cos(a) * (24 + 38 * t), 64 + math.sin(a) * (24 + 38 * t)), fill=soft + (fade,), width=4 * SS)
        for k in range(6):
            a = k * math.tau / 6 - t
            star(d, 64 + math.cos(a) * (18 + 34 * t), 64 + math.sin(a) * (18 + 34 * t), 11, white + (fade,), 5, 0.45)

    for name, painter in dict(slash=slash, impact=impact, hit=hit, spark=spark, flame=flame, frost=frost, venom=venom, heal=rising(plus),
                              aura=rising(lambda d, x, y, r, a: star(d, x, y, r * 1.3, white + (a,))), shadow=shadow, levelup=levelup).items():
        fx_sheet(name, painter)

    def portal(d, t, i):
        turn = i * math.tau / 6 / 3
        for rx, ry, color in ((40, 56, (52, 96, 140, 255)), (36, 52, (92, 178, 226, 255)), (28, 43, (150, 222, 246, 255)), (18, 30, (222, 248, 255, 255))):
            blob(d, 64, 66, rx, ry, color)
        for k in range(3):
            a = turn + k * math.tau / 3
            pts = [(64 + math.cos(a + s * 0.32) * (30 - s * 3.2), 66 + math.sin(a + s * 0.32) * (46 - s * 5)) for s in range(9)]
            d.line([(x * SS, y * SS) for x, y in pts], fill=(255, 255, 255, 210), width=5 * SS, joint="curve")
        for k in range(5):
            a = turn * 1.5 + k * math.tau / 5
            star(d, 64 + math.cos(a) * 46, 66 + math.sin(a) * 58, 5, (255, 246, 200, 255))

    fx_sheet("portal", portal)

    def single(name, w, h, painter):
        image, draw = canvas(w, h)
        painter(draw)
        save(reduce(image), "sprites", "fx", name + ".png")

    ink = INK + (255,)

    def arrow(d):
        d.line(sc(5, 10, 38, 10), fill=ink, width=6 * SS)
        d.line(sc(6, 10, 38, 10), fill=(214, 176, 120, 255), width=3 * SS)
        d.polygon(sc(33, 2, 47, 10, 33, 18, 36, 10), fill=ink)
        d.polygon(sc(36, 5.5, 44, 10, 36, 14.5, 38, 10), fill=(255, 255, 255, 255))
        for s in (-1, 1):
            d.polygon(sc(1, 10 + 8 * s, 9, 10 + 8 * s, 15, 10, 6, 10), fill=ink)
            d.polygon(sc(4, 10 + 6 * s, 8, 10 + 6 * s, 12, 10, 7, 10), fill=(255, 255, 255, 255))

    def bolt(d):
        for r, a in ((11, 90), (8.5, 170)):
            d.polygon(sc(2, 14, 34, 14 - r, 34, 14 + r), fill=(255, 255, 255, a // 2))
            blob(d, 34, 14, r, r, (235, 235, 255, a))
        blob(d, 34, 14, 6, 6, (255, 255, 255, 255))

    def throwing_star(d):
        star(d, 14, 14, 13.5, ink, 4, 0.42)
        star(d, 14, 14, 10, (255, 255, 255, 255), 4, 0.4)
        blob(d, 14, 14, 2.6, 2.6, ink)

    def orb(d):
        blob(d, 14, 14, 13, 13, (255, 255, 255, 90))
        blob(d, 14, 14, 10, 10, ink)
        blob(d, 14, 14, 8, 8, (240, 240, 240, 255))
        blob(d, 11.5, 11, 3, 3, (255, 255, 255, 255))

    single("arrow", 48, 20, arrow)
    single("bolt", 46, 28, bolt)
    single("spark_shot", 28, 28, orb)
    single("star", 28, 28, throwing_star)
    single("orb", 28, 28, orb)

    def root(d):
        d.polygon(sc(4, 160, 18, 60, 48, 2, 78, 60, 92, 160), fill=ink)
        d.polygon(sc(10, 160, 23, 62, 48, 13, 73, 62, 86, 160), fill=(138, 94, 66, 255))
        d.polygon(sc(16, 160, 28, 66, 47, 20, 44, 160), fill=(176, 126, 88, 255))
        for x, y in ((8, 110), (88, 94), (82, 128)):
            s = -1 if x < 48 else 1
            d.polygon(sc(48 + s * 30, y + 16, x + s * 6, y - 14, 48 + s * 36, y + 32), fill=ink)

    def acorn(d):
        blob(d, 24, 30, 17, 19, ink)
        blob(d, 24, 30, 14.2, 16.2, (214, 150, 78, 255))
        blob(d, 19, 28, 4, 7, (240, 190, 120, 255))
        d.pieslice(sc(3, 2, 45, 40), 180, 360, fill=ink)
        d.pieslice(sc(6, 5, 42, 37), 180, 360, fill=(124, 82, 58, 255))
        d.rectangle(sc(22, 0, 27, 6), fill=ink)

    def shock(d):
        for x, h in ((12, 20), (30, 34), (52, 46), (76, 34), (92, 18)):
            d.polygon(sc(x - 13, 50, x - 6, 50 - h, x + 13, 50), fill=ink)
        for x, h in ((12, 20), (30, 34), (52, 46), (76, 34), (92, 18)):
            d.polygon(sc(x - 9, 50, x - 5, 56 - h, x + 9, 50), fill=(224, 158, 92, 255))
        for x in (20, 44, 68, 88):
            blob(d, x, 48, 9, 5, (240, 214, 176, 230))

    single("hazard_root", 96, 160, root)
    single("hazard_acorn", 48, 50, acorn)
    single("hazard_wave", 104, 54, shock)

    def geyser(d):
        for inset, color in ((0, ink), (3.5, (86, 178, 200, 255)), (12, (150, 220, 232, 255))):
            d.polygon(sc(6 + inset, 160, 26 + inset * 0.6, 50, 22 + inset * 0.6, 22, 74 - inset * 0.6, 22, 70 - inset * 0.6, 50, 90 - inset, 160), fill=color)
        for x, y, r in ((22, 22, 17), (48, 15, 14), (74, 22, 17), (10, 38, 8), (86, 36, 8), (30, 150, 14), (66, 150, 14)):
            blob(d, x, y, r, r * 0.86, ink)
        for x, y, r in ((22, 22, 14), (48, 15, 11), (74, 22, 14), (10, 38, 5.5), (86, 36, 5.5), (30, 150, 11), (66, 150, 11)):
            blob(d, x, y, r, r * 0.84, (228, 248, 250, 255))
        for x in (40, 54):
            d.line(sc(x, 50, x - 3, 128), fill=(232, 250, 252, 255), width=4 * SS)

    def bubble(d):
        blob(d, 24, 25, 22, 22, ink)
        blob(d, 24, 25, 19, 19, (112, 196, 216, 255))
        blob(d, 24, 27, 14, 13, (158, 224, 236, 255))
        blob(d, 17, 17, 6, 4.5, (255, 255, 255, 255))
        blob(d, 32, 34, 2.6, 2.6, (255, 255, 255, 255))

    def tide(d):
        d.polygon(sc(2, 52, 8, 24, 26, 6, 52, 3, 74, 14, 102, 52), fill=ink)
        d.polygon(sc(6, 52, 12, 26, 28, 10, 51, 7, 71, 17, 95, 52), fill=(86, 178, 200, 255))
        d.polygon(sc(26, 52, 24, 34, 36, 22, 52, 21, 66, 30, 80, 52), fill=(150, 220, 232, 255))
        for x, y, r in ((12, 24, 9), (24, 12, 9), (40, 8, 9), (56, 9, 8), (20, 34, 6)):
            blob(d, x, y, r, r * 0.85, ink)
        for x, y, r in ((12, 24, 6.4), (24, 12, 6.4), (40, 8, 6.4), (56, 9, 5.6), (20, 34, 4)):
            blob(d, x, y, r, r * 0.84, (236, 250, 252, 255))

    def ice(d):
        for x, w, h in ((22, 17, 92), (74, 17, 104), (48, 24, 156)):
            d.polygon(sc(x - w, 160, x - w * 0.8, 160 - h * 0.72, x, 160 - h, x + w * 0.8, 160 - h * 0.72, x + w, 160), fill=ink)
            d.polygon(sc(x - w + 4, 160, x - w * 0.8 + 4, 163 - h * 0.72, x, 166 - h, x + w * 0.8 - 4, 163 - h * 0.72, x + w - 4, 160), fill=(140, 200, 240, 255))
            d.polygon(sc(x - w + 4, 160, x - w * 0.8 + 4, 163 - h * 0.72, x, 166 - h, x - 2, 160), fill=(222, 244, 255, 255))

    def icicle(d):
        d.polygon(sc(8, 4, 40, 4, 25, 49, 22, 49), fill=ink)
        d.polygon(sc(12, 7, 36, 7, 23.5, 43), fill=(140, 200, 240, 255))
        d.polygon(sc(12, 7, 24, 7, 23, 41), fill=(226, 246, 255, 255))

    def frostwave(d):
        for x, h in ((12, 24), (30, 40), (54, 50), (78, 38), (94, 20)):
            d.polygon(sc(x - 14, 54, x - 10, 54 - h, x + 13, 54), fill=ink)
        for x, h in ((12, 24), (30, 40), (54, 50), (78, 38), (94, 20)):
            d.polygon(sc(x - 10, 54, x - 8, 61 - h, x + 9, 54), fill=(150, 208, 244, 255))
            d.polygon(sc(x - 10, 54, x - 8, 61 - h, x - 2, 54), fill=(232, 248, 255, 255))

    single("hazard_geyser", 96, 160, geyser)
    single("hazard_bubble", 48, 48, bubble)
    single("hazard_tide", 104, 54, tide)
    single("hazard_ice", 96, 160, ice)
    single("hazard_icicle", 48, 52, icicle)
    single("hazard_frostwave", 104, 54, frostwave)

    y, x = np.mgrid[-1:1:128j, -1:1:128j]
    falloff = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.8
    save(Image.fromarray(np.uint8(np.dstack([np.full((128, 128, 3), 255), falloff * 255])), "RGBA"), "sprites", "fx", "glow.png")


# ---- UI frames (nine-patch) ------------------------------------------------------------------------------

def ui():
    ink = INK + (255,)

    def frame(name, size, radius, layers, extra=None):
        image, draw = canvas(size, size)
        for inset, color in layers:
            draw.rounded_rectangle(sc(inset, inset, size - inset - 0.25, size - inset - 0.25), radius=max(1, radius - inset) * SS, fill=color)
        if extra:
            extra(draw)
        save(reduce(image), "ui", name + ".png")

    wood, wood_dark, wood_light = rgb("b07a48"), rgb("8a5a34"), rgb("cf9a62")
    paper, paper_edge = rgb("fbeecb"), rgb("ecd5a2")

    def nails(d):
        for x in (10, 86):
            for y in (10, 86):
                blob(d, x, y, 4, 4, ink)
                blob(d, x, y - 0.4, 2.8, 2.8, rgb("ffd98a"))

    frame("panel", 96, 20, [(0, ink), (2.5, wood_dark), (4, wood), (15, ink), (17, paper_edge), (20, paper)], nails)
    frame("card", 48, 12, [(0, rgb("cfae78")), (2, rgb("fff8e4"))])
    for state, top, bottom, edge in (("normal", "b9804a", "95622f", "3e2a2e"), ("hover", "d0965a", "a97038", "3e2a2e"), ("pressed", "7f9a4a", "64803a", "3e2a2e"), ("disabled", "b5a48c", "a08f78", "8b7b68")):
        image, draw = canvas(48, 40)
        draw.rounded_rectangle(sc(0, 0, 47.7, 39.7), radius=12 * SS, fill=rgb(edge))
        draw.rounded_rectangle(sc(2.5, 2.5, 45.2, 37.2), radius=9.5 * SS, fill=rgb(bottom))
        draw.rounded_rectangle(sc(2.5, 2.5, 45.2, 32.5), radius=9.5 * SS, fill=rgb(top))
        draw.rounded_rectangle(sc(7, 5, 41, 8), radius=1.5 * SS, fill=mix(rgb(top), (255, 255, 255, 255), 0.35))
        save(reduce(image), "ui", "button_" + state + ".png")
    for name, inner, edge in (("slot", "ead7ac", "7a5636"), ("slot_hover", "fff3cf", "b9804a")):
        frame(name, 48, 10, [(0, rgb(edge)), (3, mix(rgb(inner), ink, 0.12)), (5, rgb(inner))])
    image, draw = canvas(48, 48)
    draw.rounded_rectangle(sc(1, 1, 46.7, 46.7), radius=12 * SS, outline=rgb("ffd257"), width=4 * SS)
    save(reduce(image), "ui", "focus.png")
    # App icon: a night sky with an aurora over a tree
    image, draw = canvas(256, 256)
    draw.rounded_rectangle(sc(0, 0, 255, 255), radius=56 * SS, fill=rgb("24365a"))
    for i, color in enumerate(("4fd6a5", "6fe0c9", "8fb8ff")):
        points = [(x, 80 + i * 20 + math.sin(x / 30 + i) * 14) for x in range(22, 236, 6)]
        for k in range(22):
            draw.line([(x * SS, (y - k * 2) * SS) for x, y in points], fill=rgb(color, max(20, 200 - k * 9)), width=3 * SS)
    draw.pieslice(sc(-30, 180, 286, 330), 180, 360, fill=rgb("3f7d4a"))
    result = reduce(image)
    tree = round_tree(140, rgb("8ee06a"), rgb("4fa050"), rgb("7a5236"))
    result.alpha_composite(tree, (58, 42))
    mask, draw = canvas(256, 256)
    draw.rounded_rectangle(sc(0, 0, 255, 255), radius=56 * SS, fill=(255, 255, 255, 255))
    result.putalpha(ImageChops.multiply(result.getchannel("A"), reduce(mask).getchannel("A")))
    save(result, "ui", "icon.png")


if __name__ == "__main__":
    ROOT = sys.argv[1]
    parts = sys.argv[2:] or ["tiles", "backgrounds", "fx", "ui"]
    regions = [part for part in parts if part in THEMES] or list(THEMES)
    if "tiles" in parts:
        for region in regions:
            tileset(region)
    if "backgrounds" in parts:
        for region in regions:
            backgrounds(region)
    if "fx" in parts:
        fx()
    if "ui" in parts:
        ui()
