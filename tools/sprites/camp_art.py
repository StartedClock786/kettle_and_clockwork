#!/usr/bin/env python3
"""
camp_art.py - paints the camp's pictures: the fire's stones and logs, its flame
(6 frames) and the giant kettle whose door leads to camp (6 frames). Sizes are
picture px (4 to an art px, 2 to a world px).
"""
import math

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 3                       # drawn this much larger, then shrunk
OUTLINE = (24, 17, 14, 255)
FLAME_FRAMES = 6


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


def soft(size, points, colour, blur):
    """A blurred polygon, for shine and shade."""
    layer = Image.new("L", (size[0] * SS, size[1] * SS))
    ImageDraw.Draw(layer).polygon([(x * SS, y * SS) for x, y in points], fill=colour[3])
    out = Image.new("RGBA", layer.size, colour[:3] + (0,))
    out.putalpha(layer.filter(ImageFilter.GaussianBlur(blur * SS)))
    return out


def oval(cx, cy, rx, ry, n=48, start=0.0, end=1.0):
    return [(cx + rx * math.cos(math.tau * (start + (end - start) * i / n)),
             cy + ry * math.sin(math.tau * (start + (end - start) * i / n))) for i in range(n + 1)]


KETTLE = (416, 384)          # one frame; the ground line is at y 360
KETTLE_FRAMES = 6


def kettle_body():
    """A giant copper kettle with a round door in its side: the way to camp."""
    c = Canvas(*KETTLE)
    copper, dark = (214, 128, 74), (104, 50, 34)
    brass, brass_dark = (226, 178, 84), (128, 84, 34)
    # The handle over the top, and the spout.
    c.line(oval(196, 118, 104, 92, 40, 0.5, 1.0), 25)
    c.line(oval(196, 118, 104, 92, 40, 0.5, 1.0), 18, (112, 70, 44, 255))
    c.line(oval(196, 115, 102, 90, 40, 0.56, 0.8), 5, (176, 118, 74, 255))
    c.shape([(308, 262), (344, 214), (358, 150), (392, 138), (404, 152), (384, 178), (374, 250),
             (330, 316)], copper, dark, 4, 14, 3)
    c.shape([(352, 152), (394, 132), (408, 150), (366, 170)], brass, brass_dark, 4)
    # Feet, then the round body.
    for x in (92, 300):
        c.shape([(x - 22, 330), (x + 22, 330), (x + 16, 360), (x - 16, 360)], brass, brass_dark, 4)
    body = [(196 + 150 * math.copysign(abs(math.cos(t)) ** 0.85, math.cos(t)),
             234 + 112 * math.copysign(abs(math.sin(t)) ** 0.85, math.sin(t)))
            for t in (math.tau * i / 72 for i in range(72))]
    c.shape(body, copper, dark, 5, 16, 7)
    mask = Image.new("L", c.img.size)
    ImageDraw.Draw(mask).polygon([(x * SS, y * SS) for x, y in body], fill=255)
    mask = mask.filter(ImageFilter.MinFilter(9))
    for layer in (soft(KETTLE, oval(330, 270, 60, 110), (60, 24, 24, 150), 22),
                  soft(KETTLE, oval(112, 178, 30, 44), (255, 214, 160, 190), 13),
                  soft(KETTLE, oval(104, 168, 8, 20), (255, 246, 224, 230), 4),
                  soft(KETTLE, oval(150, 330, 110, 10), (70, 110, 96, 120), 9)):
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        c.img.alpha_composite(layer)
    # A riveted band, the lid and its knob.
    c.line(oval(196, 160, 118, 22, 40, 0.02, 0.48), 15)
    c.line(oval(196, 160, 118, 22, 40, 0.02, 0.48), 10, brass + (255,))
    for x, y in oval(196, 160, 116, 22, 10, 0.05, 0.45):
        c.shape(oval(x, y, 3.4, 3.4, 10), (255, 232, 160), brass_dark, 1.5)
    c.shape(oval(196, 132, 76, 26), copper, dark, 4, 12, 9)
    c.shape(oval(196, 122, 58, 18), (232, 152, 96), (150, 80, 48), 3, 10, 10)
    c.shape(oval(196, 98, 15, 14), brass, brass_dark, 4)
    # The door: warm light inside, a brass ring, one half swung open.
    c.shape(oval(196, 290, 62, 66)[:], brass, brass_dark, 5)
    hole = oval(196, 292, 49, 54)
    c.shape(hole, (255, 206, 104), (212, 96, 32), 4)
    glow = soft(KETTLE, oval(196, 316, 26, 26), (255, 246, 196, 230), 12)
    c.img.alpha_composite(glow)
    c.shape([(147, 262), (118, 252), (112, 268), (110, 316), (118, 338), (150, 330)],
            (122, 76, 46), (70, 42, 28), 4, 26, 12)
    c.line([(114, 280), (147, 284)], 5, (54, 50, 52, 255))
    c.line([(113, 312), (148, 312)], 5, (54, 50, 52, 255))
    for x, y in oval(196, 290, 55.5, 60, 12)[:-1]:
        c.shape(oval(x, y, 3.6, 3.6, 10), (255, 236, 170), brass_dark, 1.5)
    # The doorstep, down to the ground line.
    c.shape([(146, 342), (246, 342), (262, 360), (130, 360)], (150, 142, 130), (84, 78, 72), 4, 30, 14)
    # A pressure gauge.
    c.shape(oval(290, 236, 21, 21), brass, brass_dark, 4)
    c.shape(oval(290, 236, 14, 14), (246, 238, 214), (206, 194, 164), 2)
    c.line([(290, 236), (298, 227)], 3, (170, 40, 30, 255))
    return c.done()


def kettle():
    """The kettle with steam from its spout, 6 frames."""
    w, h = KETTLE
    body = kettle_body()
    strip = Image.new("RGBA", (w * KETTLE_FRAMES, h))
    for f in range(KETTLE_FRAMES):
        steam = Canvas(w, h)
        for k in range(4):
            u = (f / KETTLE_FRAMES + k) / 4
            r = 7 + 17 * u
            x = 390 - 26 * u + 7 * math.sin(u * 7 + k)
            puff = blob(min(x, w - r - 4), 126 - 100 * u, r, r * 0.85, 60 + k, 12, 0.1)
            steam.shape(puff, (250, 248, 240), (206, 206, 204), 0)
        cloud = steam.done()
        fade = np.asarray(cloud, float).copy()
        fade[:, :, 3] *= np.clip((np.arange(h) - 4) / 110, 0, 0.85)[:, None]
        frame = body.copy()
        frame.alpha_composite(Image.fromarray(np.round(fade).astype("uint8"), "RGBA"))
        strip.paste(frame, (w * f, 0))
    return strip


def build():
    """Prop name -> its picture."""
    return {"campfire_base": base(), "campfire_flame": flame(), "camp_kettle": kettle()}
