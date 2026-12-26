#!/usr/bin/env python3
"""
camp_art.py - the pictures of a camp: the fire's stones and logs, its flame
(6 frames) and the tent are painted here; the crates and barrels are cut from
source/wharf_kit.png. Sizes are picture px (4 to an art px, 2 to a world px).
"""
import math

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from sprite_cleanup import shrink_soft

SS = 3                       # drawn this much larger, then shrunk
OUTLINE = (24, 17, 14, 255)
FLAME_FRAMES = 6
CRATES, BARRELS = (12, 645, 120, 746), (145, 655, 253, 741)


class Canvas:
    def __init__(self, w, h):
        self.size = (w, h)
        self.img = Image.new("RGBA", (w * SS, h * SS))

    def shape(self, points, top, bottom, line=3.0, grain=0.0, seed=0):
        """An outlined polygon shaded from [top] down to [bottom]."""
        pts = [(x * SS, y * SS) for x, y in points]
        mask = Image.new("L", self.img.size)
        ImageDraw.Draw(mask).polygon(pts, fill=255)
        ys = [p[1] for p in pts]
        y0, y1 = min(ys), max(ys)
        h, w = self.img.size[1], self.img.size[0]
        t = np.clip((np.arange(h) - y0) / max(y1 - y0, 1), 0, 1)[:, None, None]
        rgb = np.asarray(top, float) * (1 - t) + np.asarray(bottom, float) * t
        rgb = np.repeat(rgb, w, axis=1)
        if grain:
            rng = np.random.RandomState(seed)
            for cell in (6, 22):
                small = rng.uniform(0, 255, (h // (cell * SS) + 2, w // (cell * SS) + 2))
                n = Image.fromarray(small.astype("uint8")).resize((w, h), Image.BICUBIC)
                rgb += ((np.asarray(n, float) / 255) - 0.5)[:, :, None] * grain
        layer = Image.fromarray(np.clip(rgb, 0, 255).astype("uint8")).convert("RGBA")
        layer.putalpha(mask)
        self.img.alpha_composite(layer)
        if line:
            self.line(points + [points[0]], line)

    def line(self, points, width, colour=OUTLINE):
        d = ImageDraw.Draw(self.img)
        r = width * SS / 2
        pts = [(x * SS, y * SS) for x, y in points]
        d.line(pts, fill=colour, width=round(width * SS), joint="curve")
        for x, y in pts:
            d.ellipse((x - r, y - r, x + r, y + r), fill=colour)

    def done(self):
        return shrink(self.img, self.size)


def shrink(img, size):
    """Smaller, without dark fringes on soft edges."""
    a = np.asarray(img, float)
    a[:, :, :3] *= a[:, :, 3:] / 255
    small = a.reshape(size[1], SS, size[0], SS, 4).mean(axis=(1, 3))
    alpha = np.maximum(small[:, :, 3:], 1e-6)
    small[:, :, :3] = np.clip(small[:, :, :3] * 255 / alpha, 0, 255)
    return Image.fromarray(np.round(small).astype("uint8"), "RGBA")


def blob(cx, cy, rx, ry, seed, n=11, rough=0.13):
    rng = np.random.RandomState(seed)
    k = 1 + rng.uniform(-rough, rough, n)
    return [(cx + rx * k[i] * math.cos(math.tau * i / n),
             cy + ry * k[i] * math.sin(math.tau * i / n)) for i in range(n)]


def base():
    """Stones, ash and logs. 192 x 128; the ground line is at y 112."""
    c = Canvas(192, 128)
    stones = [(math.tau * i / 12, i) for i in range(12)]

    def stone(a, i):
        x, y = 96 + 74 * math.cos(a), 82 + 24 * math.sin(a)
        c.shape(blob(x, y, 18, 13, 40 + i), (142, 134, 122), (62, 57, 54), 3, 34, i)

    for a, i in stones:
        if math.sin(a) < -0.01:
            stone(a, i)
    c.shape(blob(96, 84, 58, 19, 3, 18, 0.05), (48, 34, 28), (30, 22, 20), 0, 24, 9)
    for x0, y0, x1, y1 in ((44, 88, 124, 64), (148, 88, 68, 64), (96, 100, 98, 62)):
        dx, dy = x1 - x0, y1 - y0
        n = math.hypot(dx, dy)
        px, py = -dy / n * 8.5, dx / n * 8.5
        c.shape([(x0 + px, y0 + py), (x1 + px, y1 + py), (x1 - px, y1 - py), (x0 - px, y0 - py)],
                (134, 86, 50), (74, 44, 28), 3, 40, int(x0))
        c.shape(blob(x0, y0, 8.5, 8.5, int(x1), 12, 0.03), (206, 156, 96), (158, 106, 62), 3)
        c.line([(x1 - dx * 0.1, y1 - dy * 0.1), (x1, y1)], 9, (232, 98, 28, 255))
    for a, i in stones:
        if math.sin(a) >= -0.01:
            stone(a, i)
    return c.done()


def flame():
    """6 frames of 160 x 192; the flame's foot is at y 184."""
    w, h = 160, 192
    strip = Image.new("RGBA", (w * FLAME_FRAMES, h))
    layers = [  # half width, height, colour at the foot, colour at the tip
        (36, 146, (226, 74, 20), (176, 38, 16)),
        (27, 112, (255, 150, 34), (240, 98, 22)),
        (17, 76, (255, 222, 104), (255, 176, 48)),
        (8, 42, (255, 250, 214), (255, 232, 140)),
    ]
    for f in range(FLAME_FRAMES):
        t = math.tau * f / FLAME_FRAMES
        c = Canvas(w, h)
        for n, (hw, tall, foot, tip) in enumerate(layers):
            left, right = [], []
            tall *= 1 + 0.07 * math.sin(t + n * 1.3)
            for i in range(25):
                u = i / 24
                wide = hw * (1 - u) ** 0.75 * (0.3 + 1.5 * u * (1 - u) + 0.7 * min(u * 6, 1) ** 0.5)
                sway = (13 * u * u) * math.sin(t - u * 4.2 + n * 0.5)
                lick = 6 * u * math.sin(2 * t - u * 9 + n)
                y = 184 - tall * u
                a, b = 80 - wide + sway + lick, 80 + wide + sway - lick * 0.6
                if a > b:  # the edges never cross at the tip
                    a = b = (a + b) / 2
                left.append((a, y))
                right.append((b, y))
            c.shape(left + right[::-1], tip, foot, 3 if n == 0 else 0)
        # Side tongues and sparks.
        for k, (x, ht) in enumerate(((55, 58), (106, 70))):
            ht *= 1 + 0.2 * math.sin(t + 2.4 * k)
            tipx = x + 8 * math.sin(t + k * 2)
            c.shape([(x - 5, 180), (x - 9, 180 - ht * 0.4), (tipx, 180 - ht),
                     (x + 9, 180 - ht * 0.35), (x + 5, 180)], (240, 98, 22), (255, 176, 48), 0)
        for k in range(4):
            u = (f / FLAME_FRAMES + k / 4) % 1.0
            x = 80 + (k * 23 - 34) + 7 * math.sin(t + k)
            y, r = 118 - 108 * u, 3.4 * (1 - u) + 0.8
            c.shape(blob(x, y, r, r, k, 8, 0), (255, 214, 110), (255, 150, 40), 0)
        body = c.done()
        glow = Image.new("RGBA", (w, h), (255, 130, 30, 0))
        glow.putalpha(body.getchannel("A").filter(ImageFilter.GaussianBlur(9))
                      .point(lambda a: a * 45 // 100))
        glow.alpha_composite(body)
        strip.paste(glow, (w * f, 0))
    return strip


def tent():
    """A patched canvas tent, seen from the front. 384 x 256; ground at y 240."""
    c = Canvas(384, 256)
    for peg, eave in (((14, 236), (70, 160)), ((370, 236), (314, 160))):
        c.line([peg, eave], 3.5, (92, 74, 50, 255))
        c.line([(peg[0], peg[1] - 12), peg], 6)
    # Ridge pole, back slope, then the two front flaps round a dark opening.
    c.shape([(186, 10), (198, 10), (198, 60), (186, 60)], (150, 98, 56), (92, 58, 36), 3)
    c.shape([(192, 30), (352, 234), (32, 234)], (40, 28, 26), (20, 15, 16), 4)
    c.shape([(140, 232), (150, 212), (232, 212), (244, 232)], (134, 62, 48), (84, 36, 34), 3, 20, 5)
    c.shape([(154, 216), (158, 202), (196, 202), (200, 216)], (206, 192, 160), (150, 134, 104), 3)
    left = [(192, 26), (184, 92), (162, 160), (112, 236), (28, 236), (62, 176), (120, 100)]
    right = [(384 - x, y) for x, y in left]
    c.shape(left, (196, 172, 126), (122, 98, 68), 4, 16, 21)
    c.shape(right, (178, 154, 112), (104, 82, 58), 4, 16, 22)
    fold = (92, 72, 50, 255)
    for pts in ([(180, 60), (142, 140), (76, 226)], [(186, 74), (158, 146), (100, 224)]):
        c.line(pts, 2.5, fold)
        c.line([(384 - x, y) for x, y in pts], 2.5, fold)
    # Rolled-back edges tied with red cord.
    for s in (1, -1):
        def at(x, y):
            return (x, y) if s == 1 else (384 - x, y)
        c.line([at(162, 160), at(148, 154)], 7, (150, 48, 40, 255))
        # A patch with stitches.
        patch = [at(84, 186), at(112, 176), at(122, 200), at(94, 212)] if s == 1 else \
                [(262, 124), (288, 134), (280, 160), (254, 148)]
        c.shape(patch, (112, 116, 92) if s == 1 else (134, 70, 52),
                (82, 86, 68) if s == 1 else (100, 50, 40), 2.5, 24, 30 + s)
        for (ax, ay), (bx, by) in zip(patch, patch[1:] + patch[:1]):
            mx, my = (ax + bx) / 2, (ay + by) / 2
            n = math.hypot(bx - ax, by - ay)
            nx, ny = -(by - ay) / n * 4, (bx - ax) / n * 4
            c.line([(mx - nx, my - ny), (mx + nx, my + ny)], 1.8, (226, 210, 170, 255))
    # A brass lantern on the pole.
    c.line([(192, 34), (192, 58)], 3)
    c.shape([(182, 58), (202, 58), (206, 86), (178, 86)], (255, 226, 128), (244, 150, 44), 3.5)
    c.shape([(176, 86), (208, 86), (206, 93), (178, 93)], (206, 156, 66), (134, 92, 36), 3)
    c.shape([(180, 58), (192, 48), (204, 58)], (206, 156, 66), (134, 92, 36), 3)
    return c.done()


def prop(kit, box, size=(128, 128), ground=120):
    """A piece of the kit standing on the ground line, its loose specks gone."""
    crop = kit[box[1]:box[3], box[0]:box[2]]
    piece = Image.fromarray(shrink_soft(crop, 1.0))
    solid = piece.getchannel("A").point(lambda a: 255 if a > 100 else 0)
    core = solid.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(9))
    piece.putalpha(ImageChops.multiply(piece.getchannel("A"), core))
    piece = piece.crop(piece.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox())
    out = Image.new("RGBA", size)
    out.paste(piece, ((size[0] - piece.width) // 2, ground - piece.height))
    return out


def build(kit_path):
    """Prop name -> its picture."""
    kit = np.asarray(Image.open(kit_path).convert("RGBA"))
    return {"campfire_base": base(), "campfire_flame": flame(), "camp_tent": tent(),
            "camp_crates": prop(kit, CRATES), "camp_barrels": prop(kit, BARRELS)}
