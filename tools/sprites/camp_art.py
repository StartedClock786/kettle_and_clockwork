#!/usr/bin/env python3
"""
camp_art.py - paints the camp's pictures: the fire's stones and logs, its flame
(6 frames) and the flat kettle pad that leads to camp (8 frames). Sizes are
picture px (4 to an art px, 2 to a world px).
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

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


PAD = (288, 160)             # one frame; the middle of the pad is at (144, 72)
PAD_FRAMES = 8
PAD_FLAT = 0.46              # a circle on the ground is this much flatter


def on_pad(points):
    """Points drawn flat round (0, 0), laid on the pad's top."""
    return [(144 + x, 72 + y * PAD_FLAT) for x, y in points]


def pad_ring(r, n=72):
    return on_pad(oval(0, 0, r, r, n))


def pad_frame(glow):
    """A low round pad set in the ground, a copper kettle inlaid in its middle:
    the way to camp. [glow], 0 to 1, is how warm its inlay burns."""
    c = Canvas(*PAD)
    brass, brass_dark = (206, 160, 78), (126, 84, 38)
    warm = tuple(round(a + (b - a) * glow) for a, b in zip((196, 92, 34), (255, 196, 92)))

    # The stone it is set in, its front edge, then the brass rim.
    c.shape([(x, y + 15) for x, y in pad_ring(130)], (92, 84, 78), (48, 42, 40), 4, 26, 5)
    c.shape(pad_ring(130), (132, 124, 114), (94, 87, 80), 3, 30, 6)
    c.shape([(x, y + 5) for x, y in pad_ring(112)], brass_dark, (74, 48, 26), 3)
    c.shape(pad_ring(112), brass, brass_dark, 3, 18, 7)
    for x, y in on_pad(oval(0, 0, 102, 102, 16))[:-1]:
        c.shape(oval(x, y, 3.6, 2.6, 10), (250, 222, 146), brass_dark, 1.5)
    # The plate, and the glowing ring let into it.
    c.shape(pad_ring(91), (52, 44, 44), (72, 60, 56), 3, 20, 8)
    halo = soft(PAD, pad_ring(84), (255, 140, 44, round(50 + 70 * glow)), 9)
    c.img.alpha_composite(halo)
    c.line(pad_ring(79), 5.5, warm + (255,))
    c.shape(pad_ring(74), (46, 39, 40), (64, 53, 50), 2, 20, 9)

    # The kettle: handle, spout, body, lid.
    copper, dark = (226, 146, 88), (150, 80, 46)
    edge = (30, 21, 18, 255)
    c.line(on_pad(oval(-2, -14, 33, 42, 30, 0.5, 1.0)), 9, edge)
    c.line(on_pad(oval(-2, -14, 33, 42, 30, 0.5, 1.0)), 5, copper + (255,))
    c.shape(on_pad([(26, 18), (42, -6), (46, -26), (60, -26), (58, -4), (38, 36)]), copper, dark, 2.5)
    c.shape(on_pad(oval(-2, 16, 42, 37)), copper, dark, 2.5, 12, 11)
    c.line(on_pad(oval(-2, -4, 32, 13, 24, 0.04, 0.46)), 2.5, dark + (255,))
    c.shape(on_pad(oval(-2, -22, 7, 9, 16)), copper, dark, 2)
    return c.done()


def pad():
    """The pad with its inlay glowing slowly up and down."""
    w, h = PAD
    strip = Image.new("RGBA", (w * PAD_FRAMES, h))
    for f in range(PAD_FRAMES):
        strip.paste(pad_frame(0.5 - 0.5 * math.cos(math.tau * f / PAD_FRAMES)), (w * f, 0))
    return strip


def build():
    """Prop name -> its picture."""
    return {"campfire_base": base(), "campfire_flame": flame(), "camp_pad": pad()}
