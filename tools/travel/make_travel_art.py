#!/usr/bin/env python3
"""Draws the travel menu's pictures into assets/travel/.

    python3 tools/travel/make_travel_art.py

stop_<stop id>.png    810 x 510, the picture beside a stop's name
region_<scene id>.png 144 x 144, the icon on a region's tab

They stand in for painted art: put a painted picture of the same name there and
the menu shows it. Take that name out of this script then, or it is drawn over.
Needs: pip install cairocffi numpy pillow
"""
import math
import random
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "assets" / "travel"
W, H = 810, 510
BRASS = (0.83, 0.62, 0.28)
LIT = (1.0, 0.76, 0.36)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Pic:
    def __init__(self, seed, top, low, glow_at=(0.5, 0.62), glow=(1.0, 0.68, 0.34)):
        self.r = random.Random(seed)
        self.top, self.low = top, low
        self.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
        self.c = cairo.Context(self.s)
        g = cairo.LinearGradient(0, 0, 0, H * 0.75)
        g.add_color_stop_rgb(0, *top)
        g.add_color_stop_rgb(1, *low)
        self.c.set_source(g)
        self.c.paint()
        self.glow(glow_at[0] * W, glow_at[1] * H, 420, glow, 0.6)
        for _ in range(16):
            x, y = self.r.uniform(-80, W), self.r.uniform(10, H * 0.42)
            self.cloud(x, y, self.r.uniform(120, 300), self.r.uniform(8, 20))

    def cloud(self, x, y, w, h):
        c = self.c
        c.save()
        c.translate(x + w / 2, y)
        c.scale(w / 2, h)
        g = cairo.RadialGradient(0, 0, 0, 0, 0, 1)
        col = mix(self.low, (1, 1, 1), 0.15)
        g.add_color_stop_rgba(0, *col, 0.28)
        g.add_color_stop_rgba(1, *col, 0)
        c.set_source(g)
        c.arc(0, 0, 1, 0, 7)
        c.fill()
        c.restore()

    def glow(self, x, y, rad, col=LIT, a=0.8):
        g = cairo.RadialGradient(x, y, 0, x, y, rad)
        g.add_color_stop_rgba(0, *col, a)
        g.add_color_stop_rgba(0.4, *col, a * 0.35)
        g.add_color_stop_rgba(1, *col, 0)
        self.c.set_source(g)
        self.c.rectangle(x - rad, y - rad, rad * 2, rad * 2)
        self.c.fill()

    def tone(self, d):
        """Colour of a layer: d 0 = far (sky haze) .. 1 = near (almost black)."""
        return mix(mix(self.low, self.top, 0.45), (0.035, 0.035, 0.05), d)

    def poly(self, pts, col):
        self.c.set_source_rgb(*col)
        self.c.move_to(*pts[0])
        for p in pts[1:]:
            self.c.line_to(*p)
        self.c.close_path()
        self.c.fill()

    def rect(self, x, y, w, h, col, a=1.0):
        self.c.set_source_rgba(*col, a)
        self.c.rectangle(x, y, w, h)
        self.c.fill()

    def line(self, pts, col, w=2.0, a=1.0):
        self.c.set_source_rgba(*col, a)
        self.c.set_line_width(w)
        self.c.move_to(*pts[0])
        for p in pts[1:]:
            self.c.line_to(*p)
        self.c.stroke()

    def ring(self, x, y, rad, col, w=2.0, a=1.0):
        self.c.set_source_rgba(*col, a)
        self.c.set_line_width(w)
        self.c.new_sub_path()
        self.c.arc(x, y, rad, 0, math.tau)
        self.c.stroke()

    def disc(self, x, y, rad, col, a=1.0):
        self.c.set_source_rgba(*col, a)
        self.c.arc(x, y, rad, 0, math.tau)
        self.c.fill()

    def mist(self, y, h, a=0.35):
        col = mix(self.low, (1, 0.95, 0.88), 0.2)
        g = cairo.LinearGradient(0, y - h, 0, y + h)
        g.add_color_stop_rgba(0, *col, 0)
        g.add_color_stop_rgba(0.5, *col, a)
        g.add_color_stop_rgba(1, *col, 0)
        self.c.set_source(g)
        self.c.rectangle(0, y - h, W, h * 2)
        self.c.fill()

    def window(self, x, y, w, h, arch=False):
        self.glow(x + w / 2, y + h / 2, h * 2.0, LIT, 0.35)
        self.c.set_source_rgb(*LIT)
        if arch:
            self.c.move_to(x, y + h)
            self.c.line_to(x, y + w / 2)
            self.c.arc(x + w / 2, y + w / 2, w / 2, math.pi, math.tau)
            self.c.line_to(x + w, y + h)
            self.c.close_path()
        else:
            self.c.rectangle(x, y, w, h)
        self.c.fill()
        dark = (0.12, 0.08, 0.06)
        self.line([(x + w / 2, y), (x + w / 2, y + h)], dark, 1.6)
        self.line([(x, y + h * 0.55), (x + w, y + h * 0.55)], dark, 1.6)

    def house(self, x, base, w, h, d, windows=True, lean=0.0):
        col = self.tone(d)
        roof = w * 0.62
        e = w * 0.09
        self.poly([(x, base), (x + lean, base - h), (x + w + lean, base - h), (x + w, base)], col)
        self.poly([(x - e + lean, base - h), (x + w / 2 + lean * 1.4, base - h - roof),
                   (x + w + e + lean, base - h)], mix(col, (0, 0, 0), 0.22))
        self.line([(x - e + lean, base - h), (x + w / 2 + lean * 1.4, base - h - roof)],
                  mix(col, LIT, 0.22), 1.8)
        cx = x + w * 0.72 + lean
        self.rect(cx, base - h - roof * 0.92, w * 0.1, roof * 0.6, mix(col, (0, 0, 0), 0.3))
        if windows:
            ww, wh = w * 0.15, w * 0.22
            for row in range(max(1, int(h / (wh * 2.1)))):
                for k in (0.2, 0.62):
                    if self.r.random() < 0.68:
                        self.window(x + w * k + lean * 0.7, base - h + wh * 0.6 + row * wh * 1.9, ww, wh)
        return cx + w * 0.05, base - h - roof * 0.92

    def smoke(self, x, y, n=9, a=0.2):
        for i in range(n):
            t = i / n
            self.glow(x + 60 * t * t + math.sin(i) * 7, y - 100 * t, 12 + 30 * t,
                      mix(self.low, (1, 1, 1), 0.3), a * (1 - t))

    def crenels(self, x, y, w, col, n, h=14):
        s = w / (2 * n - 1)
        for i in range(n):
            self.rect(x + i * 2 * s, y - h, s, h + 1, col)

    def tower(self, x, base, w, h, d, spire=0.0, lit=True):
        col = self.tone(d)
        self.rect(x, base - h, w, h, col)
        self.rect(x - w * 0.1, base - h, w * 1.2, h * 0.06, mix(col, (0, 0, 0), 0.25))
        self.rect(x, base - h, 2.5, h, mix(col, LIT, 0.25))
        if spire:
            self.poly([(x - w * 0.14, base - h), (x + w / 2, base - h - spire),
                       (x + w * 1.14, base - h)], mix(col, (0, 0, 0), 0.25))
            self.line([(x - w * 0.14, base - h), (x + w / 2, base - h - spire)], mix(col, LIT, 0.3), 2)
        else:
            self.crenels(x - w * 0.1, base - h, w * 1.2, col, 5, w * 0.14)
        if lit:
            self.window(x + w * 0.39, base - h * 0.8, w * 0.22, w * 0.4, True)

    def flag(self, x, y, h, col=(0.55, 0.12, 0.12)):
        self.line([(x, y), (x, y - h)], (0.1, 0.09, 0.09), 3)
        self.poly([(x, y - h), (x + h * 0.62, y - h * 0.86), (x + h * 0.45, y - h * 0.72),
                   (x + h * 0.62, y - h * 0.56), (x, y - h * 0.5)], col)

    def lamp(self, x, base, h):
        k = (0.06, 0.055, 0.06)
        self.line([(x, base), (x, base - h)], k, 5)
        self.poly([(x - 9, base - h), (x - 6, base - h - 22), (x + 6, base - h - 22), (x + 9, base - h)], LIT)
        self.poly([(x - 11, base - h - 21), (x, base - h - 34), (x + 11, base - h - 21)], k)
        self.glow(x, base - h - 10, 80, LIT, 0.6)

    def ground(self, y, d=0.9):
        g = cairo.LinearGradient(0, y, 0, H)
        g.add_color_stop_rgb(0, *self.tone(d - 0.2))
        g.add_color_stop_rgb(1, *self.tone(1.0))
        self.c.set_source(g)
        self.c.rectangle(0, y, W, H - y)
        self.c.fill()

    def cobbles(self, y):
        yy, step = y + 8.0, 9.0
        while yy < H:
            x = self.r.uniform(-30, 0)
            while x < W:
                w = step * self.r.uniform(1.6, 3.0)
                self.line([(x, yy), (x + w * 0.8, yy)], mix(self.low, LIT, 0.4), 1.6,
                          self.r.uniform(0.04, 0.22))
                x += w
            yy += step
            step *= 1.17

    def city(self, y, d, n=16, lo=20, hi=80):
        """A far roofline."""
        for i in range(n):
            w = self.r.uniform(40, 74)
            x = i * W / n - 14
            h = self.r.uniform(lo, hi)
            col = self.tone(d)
            self.rect(x, y - h, w, h + 170, col)
            self.poly([(x - 4, y - h), (x + w / 2, y - h - w * 0.55), (x + w + 4, y - h)], col)
            if self.r.random() < 0.5:
                self.rect(x + w * 0.4, y - h * 0.7, 4, 6, LIT, 0.75)

    def gear(self, x, y, rad, col, teeth=16, hole=0.55):
        c = self.c
        c.set_source_rgb(*col)
        c.new_sub_path()
        for i in range(teeth * 4):
            a = i * math.tau / (teeth * 4)
            rr = rad if i % 4 < 2 else rad * 0.87
            c.line_to(x + rr * math.cos(a), y + rr * math.sin(a))
        c.close_path()
        c.new_sub_path()
        c.arc_negative(x, y, rad * hole, math.tau, 0)
        c.close_path()
        c.fill()
        for i in range(5):
            a = i * math.tau / 5 + 0.3
            self.line([(x, y), (x + rad * 0.7 * math.cos(a), y + rad * 0.7 * math.sin(a))], col, rad * 0.11)
        self.disc(x, y, rad * 0.17, col)

    def save(self, name):
        self.s.flush()
        a = np.frombuffer(self.s.get_data(), np.uint8).reshape(H, W, 4)[:, :, 2::-1]
        im = Image.fromarray(a.copy())
        soft = im.filter(ImageFilter.GaussianBlur(9))
        x = np.asarray(im, np.float32) * 0.86 + np.asarray(soft, np.float32) * 0.24
        rng = np.random.default_rng(7)
        coarse = Image.fromarray(rng.integers(0, 255, (H // 5, W // 5), np.uint8)).resize((W, H), 3)
        x += ((np.asarray(coarse, np.float32) - 127) * 0.045)[:, :, None]
        x += rng.normal(0, 2.6, (H, W, 1))
        yy, xx = np.mgrid[0:H, 0:W]
        v = 1.06 - 0.55 * (((xx / W - 0.5) * 1.35) ** 2 + ((yy / H - 0.5) * 1.35) ** 2)
        x = np.clip(x * v[:, :, None], 0, 255).astype(np.uint8)
        Image.fromarray(x).save(OUT / f"stop_{name}.png")


def wharf():
    p = Pic(3, (0.09, 0.14, 0.21), (0.50, 0.48, 0.44), (0.62, 0.55))
    p.city(270, 0.22, 18, 30, 95)
    p.mist(270, 60, 0.5)
    cliff = p.tone(0.6)
    p.poly([(0, 120), (90, 112), (120, 128), (330, 128), (352, 140), (392, 340), (0, 350)], cliff)
    for i in range(6):
        p.line([(0, 150 + i * 34), (120, 156 + i * 34)], p.tone(0.75), 3)
        p.line([(300, 156 + i * 34), (352 + i * 7, 158 + i * 34)], p.tone(0.75), 3)
    g = cairo.LinearGradient(0, 126, 0, 350)
    g.add_color_stop_rgb(0, 0.52, 0.64, 0.70)
    g.add_color_stop_rgb(1, 0.86, 0.91, 0.92)
    p.c.set_source(g)
    p.c.rectangle(122, 126, 178, 226)
    p.c.fill()
    for i in range(70):
        x = p.r.uniform(124, 298)
        y = p.r.uniform(126, 260)
        p.line([(x, y), (x + p.r.uniform(-2, 2), y + p.r.uniform(40, 100))],
               p.r.choice([(1, 1, 1), (0.32, 0.44, 0.52)]), p.r.uniform(1, 4), 0.35)
    p.house(430, 352, 92, 80, 0.62)
    x, y = p.house(520, 352, 78, 112, 0.7, lean=5)
    p.smoke(x, y)
    p.house(596, 352, 104, 72, 0.62, lean=-4)
    water = cairo.LinearGradient(0, 345, 0, H)
    water.add_color_stop_rgb(0, 0.34, 0.41, 0.44)
    water.add_color_stop_rgb(1, 0.05, 0.08, 0.12)
    p.c.set_source(water)
    p.c.rectangle(0, 346, W, H)
    p.c.fill()
    for i in range(120):
        yy = p.r.uniform(352, H)
        ww = (yy - 330) * p.r.uniform(0.2, 0.7)
        xx = p.r.uniform(0, W)
        warm = 430 < xx < 720
        p.line([(xx, yy), (xx + ww, yy)], LIT if warm else (0.75, 0.84, 0.88), 1.8, 0.22)
    for i in range(8):
        p.glow(125 + i * 25, 350, 52, (0.92, 0.96, 0.97), 0.42)
    k = p.tone(0.95)
    # The raised drawbridge.
    p.rect(738, 190, 34, 180, k)
    p.crenels(732, 190, 46, k, 3, 10)
    p.poly([(716, 368), (642, 178), (654, 172), (732, 362)], k)
    p.line([(740, 205), (650, 178)], k, 3)
    p.window(748, 226, 13, 24, True)
    # The quay, its posts and a moored barge.
    p.rect(400, 404, W, 16, k)
    for x in range(416, W, 62):
        p.rect(x, 392, 11, 90, k)
    p.poly([(120, 430), (340, 430), (316, 466), (146, 466)], k)
    p.rect(168, 402, 72, 30, k)
    p.window(182, 410, 13, 12)
    p.line([(286, 432), (286, 330)], k, 5)
    p.lamp(470, 404, 62)
    p.lamp(660, 404, 62)
    p.save("citadel_wharf")


def bakers_row():
    p = Pic(8, (0.15, 0.12, 0.20), (0.72, 0.47, 0.32), (0.42, 0.62))
    p.city(270, 0.2, 18, 30, 90)
    p.mist(280, 60, 0.4)
    for x, w, h, d, l in [(-20, 118, 178, 0.66, 3), (98, 104, 130, 0.55, -3), (560, 108, 142, 0.55, 2),
                          (662, 170, 196, 0.68, -4)]:
        a, b = p.house(x, 390, w, h, d, True, l)
        p.smoke(a, b)
    a, b = p.house(214, 390, 128, 116, 0.62, True)
    p.smoke(a, b, 12, 0.35)
    p.ground(388, 0.85)
    p.cobbles(390)
    # Shop awnings.
    for x in (6, 112, 224, 570):
        for i in range(6):
            c = (0.60, 0.20, 0.15) if i % 2 else (0.80, 0.68, 0.50)
            p.poly([(x + i * 15, 330), (x + 15 + i * 15, 330), (x + 12 + i * 17, 350), (x - 5 + i * 17, 350)], c)
        p.window(x + 18, 354, 52, 26)
    # The mill and its wheel.
    k = p.tone(0.92)
    p.rect(390, 214, 120, 180, p.tone(0.78))
    p.poly([(376, 216), (450, 136), (524, 216)], p.tone(0.92))
    p.window(414, 236, 20, 28)
    p.window(464, 236, 20, 28)
    cx, cy = 450, 356
    p.ring(cx, cy, 92, k, 9)
    p.ring(cx, cy, 72, k, 5)
    for i in range(16):
        a = i * math.tau / 16
        p.line([(cx, cy), (cx + 90 * math.cos(a), cy + 90 * math.sin(a))], k, 4)
        ca, sa = math.cos(a), math.sin(a)
        p.line([(cx + 74 * ca - 9 * sa, cy + 74 * sa + 9 * ca), (cx + 101 * ca - 5 * sa, cy + 101 * sa + 5 * ca)], k, 7)
    p.disc(cx, cy, 14, BRASS)
    p.c.rectangle(330, 428, 240, 90)
    p.c.set_source_rgb(0.16, 0.22, 0.29)
    p.c.fill()
    for i in range(40):
        x, y = p.r.uniform(332, 540), p.r.uniform(430, 505)
        p.line([(x, y), (x + 26, y)], (0.85, 0.75, 0.62), 1.6, 0.35)
    p.rect(322, 422, 256, 9, k)
    p.lamp(290, 432, 96)
    p.lamp(622, 432, 96)
    p.save("citadel_bakers_row")


def garrison():
    p = Pic(12, (0.12, 0.14, 0.19), (0.58, 0.46, 0.40), (0.5, 0.68))
    p.city(250, 0.2, 14, 20, 70)
    p.mist(262, 50, 0.45)
    wall = p.tone(0.58)
    p.rect(0, 238, W, 160, wall)
    p.crenels(-10, 238, W + 20, wall, 22, 18)
    for i in range(90):
        x, y = p.r.uniform(0, W), p.r.uniform(252, 380)
        p.line([(x, y), (x + p.r.uniform(12, 28), y)], p.tone(0.8), 2, 0.5)
    for x in (30, 178, 588, 736):
        p.window(x + 10, 288, 17, 32, True)
    p.tower(268, 398, 86, 262, 0.72)
    p.tower(456, 398, 86, 262, 0.72)
    p.rect(350, 208, 110, 190, p.tone(0.72))
    p.crenels(350, 208, 110, p.tone(0.72), 5, 14)
    p.glow(405, 370, 130, LIT, 0.7)
    p.c.set_source_rgb(0.95, 0.66, 0.30)
    p.c.move_to(368, 398)
    p.c.line_to(368, 318)
    p.c.arc(405, 318, 37, math.pi, math.tau)
    p.c.line_to(442, 398)
    p.c.fill()
    for i in range(5):
        p.line([(376 + i * 14.5, 284), (376 + i * 14.5, 352)], p.tone(1), 4)
    for y in (300, 324, 346):
        p.line([(368, y), (442, y)], p.tone(1), 4)
    p.flag(311, 126, 82)
    p.flag(499, 126, 82)
    for x in (110, 240, 556, 680):
        p.poly([(x, 252), (x + 34, 252), (x + 34, 330), (x + 17, 346), (x, 330)], (0.42, 0.10, 0.11))
        p.ring(x + 17, 288, 9, BRASS, 3)
    p.ground(396, 0.88)
    # The steps up to the gate.
    for i in range(7):
        y = 396 + i * 15
        p.rect(330 - i * 20, y, 150 + i * 40, 15, mix(p.tone(0.7), (0, 0, 0), i * 0.07))
        p.line([(330 - i * 20, y), (480 + i * 20, y)], LIT, 1.8, 0.35)
    for x in (188, 622):
        p.poly([(x - 20, 420), (x + 20, 420), (x + 11, 444), (x - 11, 444)], p.tone(1))
        p.line([(x, 440), (x - 15, 492)], p.tone(1), 5)
        p.line([(x, 440), (x + 15, 492)], p.tone(1), 5)
        p.glow(x, 404, 105, (1, 0.55, 0.2), 0.85)
        p.poly([(x - 15, 421), (x - 9, 392), (x - 3, 403), (x + 2, 374), (x + 9, 400), (x + 15, 421)], (1, 0.78, 0.35))
    p.save("citadel_garrison")


def bureau():
    p = Pic(21, (0.13, 0.18, 0.23), (0.66, 0.60, 0.48), (0.5, 0.6))
    p.city(262, 0.18, 16, 30, 90)
    p.mist(270, 60, 0.45)
    for x in (-24, 634):
        p.rect(x, 210, 200, 190, p.tone(0.5))
        p.rect(x - 8, 200, 216, 14, p.tone(0.66))
        for r in range(3):
            for i in range(5):
                if p.r.random() < 0.75:
                    p.window(x + 18 + i * 36, 226 + r * 52, 17, 32)
    b = p.tone(0.55)
    p.rect(196, 196, 418, 204, b)
    p.poly([(176, 198), (405, 96), (634, 198)], p.tone(0.66))
    p.line([(176, 198), (405, 96), (634, 198)], mix(b, LIT, 0.45), 3)
    p.rect(176, 196, 458, 16, p.tone(0.75))
    p.ring(405, 162, 23, BRASS, 5)
    p.line([(405, 162), (405, 147)], BRASS, 3)
    p.line([(405, 162), (416, 166)], BRASS, 3)
    p.glow(405, 330, 220, LIT, 0.45)
    for i in range(6):
        p.window(232 + i * 62.5, 252, 30, 92, True)
    for i in range(7):
        x = 208 + i * 62.5
        p.rect(x - 10, 214, 21, 186, p.tone(0.8))
        p.rect(x - 10, 214, 4, 186, mix(p.tone(0.6), LIT, 0.4))
        p.rect(x - 15, 212, 31, 9, p.tone(0.85))
    p.ground(396, 0.82)
    p.cobbles(400)
    # The Founders' Fountain.
    k = p.tone(0.97)
    p.c.save()
    p.c.translate(405, 456)
    p.c.scale(1, 0.24)
    p.disc(0, 0, 138, k)
    p.disc(0, -14, 122, (0.42, 0.55, 0.60))
    p.c.restore()
    p.rect(393, 348, 24, 104, k)
    p.poly([(340, 372), (470, 372), (438, 392), (372, 392)], k)
    p.poly([(388, 350), (396, 306), (405, 294), (414, 306), (422, 350)], k)
    p.disc(405, 290, 9, k)
    for s in (-1, 1):
        for j in range(5):
            p.c.set_source_rgba(0.9, 0.95, 0.96, 0.6)
            p.c.set_line_width(2.4)
            p.c.move_to(405 + s * (44 + j * 5), 374)
            p.c.curve_to(405 + s * (70 + j * 8), 372, 405 + s * (78 + j * 9), 410, 405 + s * (80 + j * 9), 448)
            p.c.stroke()
    p.lamp(150, 450, 112)
    p.lamp(660, 450, 112)
    # Forms, blowing about as usual.
    for i in range(15):
        x, y, a = p.r.uniform(60, 760), p.r.uniform(130, 420), p.r.uniform(0, 3)
        p.c.save()
        p.c.translate(x, y)
        p.c.rotate(a)
        p.rect(-7, -5, 14, 10, (0.95, 0.90, 0.78), 0.85)
        p.c.restore()
    p.save("citadel_bureau")


def gilded():
    p = Pic(33, (0.16, 0.13, 0.24), (0.86, 0.62, 0.40), (0.5, 0.58), (1, 0.8, 0.45))
    p.city(258, 0.15, 14, 30, 80)
    p.mist(268, 60, 0.45)
    b = p.tone(0.5)
    p.rect(130, 246, 550, 154, b)
    p.rect(120, 236, 570, 14, p.tone(0.68))
    p.rect(316, 204, 178, 196, p.tone(0.6))
    p.rect(306, 196, 198, 13, p.tone(0.74))
    gold = cairo.LinearGradient(320, 0, 490, 0)
    gold.add_color_stop_rgb(0, 0.98, 0.78, 0.40)
    gold.add_color_stop_rgb(0.45, 0.72, 0.48, 0.20)
    gold.add_color_stop_rgb(1, 0.26, 0.17, 0.12)

    def dome(x, y, rad):
        p.c.save()
        p.c.translate(x, y)
        p.c.scale(rad / 85, rad / 85)
        p.c.translate(-405, 0)
        p.c.set_source(gold)
        p.c.move_to(320, 0)
        p.c.curve_to(320, -110, 390, -112, 405, -140)
        p.c.curve_to(420, -112, 490, -110, 490, 0)
        p.c.fill()
        for t in (-0.55, 0, 0.55):
            p.c.set_source_rgba(0.2, 0.12, 0.08, 0.5)
            p.c.set_line_width(2.5)
            p.c.move_to(405 + t * 85, 0)
            p.c.curve_to(405 + t * 90, -85, 405 + t * 40, -110, 405, -130)
            p.c.stroke()
        p.c.restore()
        p.line([(x, y - rad * 1.6), (x, y - rad * 2.0)], BRASS, 3)
        p.disc(x, y - rad * 2.02, max(3, rad * 0.06), LIT)
    dome(405, 197, 78)
    for x in (168, 642):
        p.rect(x - 34, 218, 68, 180, p.tone(0.6))
        dome(x, 219, 36)
    for i in range(12):
        x = 214 + i * 35
        if 306 < x < 490:
            continue
        p.window(x, 266, 17, 42, True)
        p.window(x, 334, 17, 42, True)
    for i in range(4):
        p.window(334 + i * 40, 226, 21, 50, True)
    p.window(386, 316, 38, 84, True)
    p.ground(396, 0.8)
    p.poly([(370, 398), (440, 398), (560, H), (250, H)], mix(p.tone(0.4), LIT, 0.22))
    # Clipped hedges and topiary.
    k = (0.07, 0.11, 0.09)
    for s in (-1, 1):
        for i in range(4):
            x = 405 + s * (104 + i * 52 + i * i * 13)
            y = 418 + i * 23
            r = 15 + i * 6
            p.rect(x - 3, y - r * 2, 6, r * 3, k)
            for j, q in enumerate((1.0, 0.74, 0.48)):
                p.disc(x, y - r * (0.4 + j * 1.35), r * q, k)
                p.c.set_source_rgba(1, 0.78, 0.45, 0.35)
                p.c.set_line_width(2)
                p.c.arc(x, y - r * (0.4 + j * 1.35), r * q - 1, math.pi * 1.1, math.pi * 1.7)
                p.c.stroke()
        p.poly([(405 + s * 62, 412), (405 + s * 405, 412), (405 + s * 405, 432), (405 + s * 72, 426)], k)
    p.lamp(296, 470, 104)
    p.lamp(514, 470, 104)
    p.save("citadel_gilded")


def outer_ward():
    p = Pic(41, (0.08, 0.10, 0.19), (0.40, 0.37, 0.46), (0.5, 0.45), (0.95, 0.72, 0.52))
    p.disc(612, 92, 33, (0.94, 0.90, 0.78))
    p.glow(612, 92, 180, (0.94, 0.88, 0.74), 0.45)
    p.tower(372, 330, 66, 262, 0.28, 74)
    p.tower(292, 330, 52, 196, 0.28, 58)
    p.tower(468, 330, 52, 206, 0.28, 58)
    p.mist(258, 80, 0.4)
    w = p.tone(0.55)
    p.rect(0, 250, W, 152, w)
    p.crenels(-8, 250, W + 16, w, 20, 18)
    p.tower(28, 402, 82, 208, 0.64, 72)
    p.tower(700, 402, 82, 208, 0.64, 72)
    p.tower(238, 402, 98, 262, 0.76, 92)
    p.tower(474, 402, 98, 262, 0.76, 92)
    g = p.tone(0.76)
    p.rect(330, 196, 150, 206, g)
    p.crenels(330, 196, 150, g, 6, 15)
    p.window(376, 214, 15, 27, True)
    p.window(420, 214, 15, 27, True)
    p.glow(405, 366, 170, LIT, 0.65)
    p.c.set_source_rgb(0.90, 0.58, 0.26)
    p.c.move_to(355, 402)
    p.c.line_to(355, 312)
    p.c.arc(405, 312, 50, math.pi, math.tau)
    p.c.line_to(455, 402)
    p.c.fill()
    k = p.tone(1)
    for i in range(7):
        x = 361 + i * 14.7
        top = 312 - math.sqrt(max(0, 50 ** 2 - (x - 405) ** 2))
        p.line([(x, top), (x, 338)], k, 4.5)
        p.poly([(x - 4, 337), (x + 4, 337), (x, 349)], k)
    for y in (290, 312, 332):
        p.line([(357, y), (453, y)], k, 4)
    p.ground(400, 0.86)
    p.cobbles(404)
    for s in (-1, 1):
        for i in range(3):
            x = 405 + s * (90 + i * 62)
            p.line([(x, 420 + i * 18), (x, 356 + i * 8)], k, 5)
            p.glow(x, 350 + i * 8, 62, (1, 0.6, 0.25), 0.75)
            p.poly([(x - 6, 357 + i * 8), (x, 332 + i * 8), (x + 6, 357 + i * 8)], (1, 0.8, 0.4))
    p.save("citadel_outer_ward")


def keep():
    p = Pic(55, (0.10, 0.09, 0.14), (0.55, 0.40, 0.26), (0.5, 0.42), (1, 0.74, 0.36))
    p.tower(26, 420, 96, 262, 0.35, 92)
    p.tower(688, 420, 96, 262, 0.35, 92)
    p.mist(300, 90, 0.4)
    far, near = (0.34, 0.24, 0.14), (0.24, 0.16, 0.10)
    p.gear(170, 226, 84, far, 18)
    p.gear(646, 214, 94, far, 20)
    b = p.tone(0.78)
    p.rect(238, 150, 334, 290, b)
    p.poly([(220, 152), (300, 62), (510, 62), (590, 152)], p.tone(0.9))
    p.line([(220, 152), (300, 62), (510, 62), (590, 152)], mix(b, LIT, 0.4), 3)
    p.rect(380, 18, 50, 46, p.tone(0.9))
    p.poly([(370, 20), (405, -28), (440, 20)], p.tone(0.95))
    for x in (238, 552):
        p.rect(x, 150, 20, 290, p.tone(0.95))
    cx, cy, R = 405, 216, 126
    p.glow(cx, cy, 300, LIT, 0.5)
    p.disc(cx, cy, R + 15, (0.22, 0.14, 0.07))
    p.ring(cx, cy, R + 9, BRASS, 9)
    f = cairo.RadialGradient(cx, cy, 8, cx, cy, R)
    f.add_color_stop_rgb(0, 1.0, 0.92, 0.70)
    f.add_color_stop_rgb(1, 0.87, 0.63, 0.31)
    p.c.set_source(f)
    p.c.arc(cx, cy, R, 0, math.tau)
    p.c.fill()
    ink = (0.16, 0.09, 0.05)
    p.ring(cx, cy, R - 7, ink, 2)
    p.ring(cx, cy, R - 36, ink, 2)
    for i in range(60):
        a = i * math.tau / 60
        q = R - (18 if i % 5 == 0 else 12)
        p.line([(cx + (R - 7) * math.cos(a), cy + (R - 7) * math.sin(a)),
                (cx + q * math.cos(a), cy + q * math.sin(a))], ink, 1.5)
    # Tally marks for hours: the clock counts.
    for i in range(12):
        a = i * math.tau / 12
        p.c.save()
        p.c.translate(cx + (R - 26) * math.sin(a), cy - (R - 26) * math.cos(a))
        p.c.rotate(a)
        n = i % 5 or 5
        for j in range(min(n, 4)):
            p.line([(-7 + j * 4.6, -7), (-7 + j * 4.6, 7)], ink, 2.4)
        if n == 5:
            p.line([(-11, 5), (10, -5)], ink, 2.4)
        p.c.restore()
    p.gear(cx, cy, 44, (0.42, 0.26, 0.12), 14)
    for a, l, w in ((-2.2, 66, 9), (-0.95, 96, 6)):
        p.line([(cx - 16 * math.cos(a), cy - 16 * math.sin(a)), (cx + l * math.cos(a), cy + l * math.sin(a))], ink, w)
    p.disc(cx, cy, 10, BRASS)
    p.gear(264, 372, 58, near, 14)
    p.gear(560, 366, 66, near, 16)
    for x in (300, 510):
        for i in range(13):
            y = 352 + i * 13
            p.c.save()
            p.c.translate(x, y)
            p.c.scale(0.62 if i % 2 else 0.3, 1)
            p.ring(0, 0, 9, BRASS, 4)
            p.c.restore()
    p.glow(405, 420, 110, LIT, 0.6)
    p.window(374, 368, 62, 76, True)
    p.ground(440, 0.92)
    for i in range(5):
        p.rect(350 - i * 26, 440 + i * 14, 110 + i * 52, 14, mix(p.tone(0.72), (0, 0, 0), i * 0.1))
        p.line([(350 - i * 26, 440 + i * 14), (460 + i * 26, 440 + i * 14)], LIT, 1.8, 0.4)
    p.save("citadel_keep")


def camp():
    p = Pic(64, (0.05, 0.09, 0.15), (0.20, 0.27, 0.32), (0.5, 0.75), (0.95, 0.55, 0.25))
    for _ in range(90):
        p.disc(p.r.uniform(0, W), p.r.uniform(0, 210), p.r.uniform(0.6, 1.8), (0.95, 0.95, 0.85), p.r.uniform(0.3, 0.9))
    p.tower(600, 300, 28, 124, 0.14, 40, False)
    p.tower(640, 300, 34, 164, 0.14, 50, False)
    p.tower(686, 300, 26, 112, 0.14, 36, False)
    for d, y, n, h0 in ((0.35, 330, 26, 100), (0.62, 372, 18, 172)):
        for i in range(n):
            x = i * W / (n - 1) + p.r.uniform(-14, 14)
            h = h0 * p.r.uniform(0.7, 1.15)
            if d > 0.5 and 200 < x < 640:
                h *= 0.42
            for j in range(4):
                w = h * (0.34 - j * 0.07)
                t = y - h * (0.2 * j + 0.42)
                p.poly([(x - w, y - h * 0.2 * j), (x, t - h * 0.05), (x + w, y - h * 0.2 * j)], p.tone(d))
        p.mist(y - 6, 40, 0.35)
    p.ground(372, 0.8)
    # The tent, lit from inside.
    p.poly([(96, 432), (204, 262), (330, 432)], (0.42, 0.29, 0.19))
    p.poly([(204, 262), (330, 432), (380, 408), (256, 250)], (0.26, 0.18, 0.14))
    p.glow(214, 400, 100, LIT, 0.5)
    p.poly([(178, 432), (206, 306), (244, 432)], (0.98, 0.70, 0.32))
    p.poly([(178, 432), (206, 306), (196, 432)], (0.55, 0.37, 0.22))
    k = (0.05, 0.045, 0.05)
    fx, fy = 470, 442
    p.glow(fx, fy - 20, 330, (1, 0.55, 0.2), 0.75)
    for s in (-1, 1):
        p.line([(fx + s * 86, fy + 14), (fx + s * 4, 268)], k, 8)
    p.line([(fx, 270), (fx, 316)], k, 3)
    for x, h, w in ((-24, 46, 17), (20, 54, 17), (-2, 78, 24)):
        p.c.set_source_rgb(*((1, 0.55, 0.16) if w < 20 else (1, 0.82, 0.38)))
        p.c.move_to(fx + x - w, fy)
        p.c.curve_to(fx + x - w, fy - h * 0.5, fx + x - 3, fy - h * 0.6, fx + x, fy - h)
        p.c.curve_to(fx + x + 5, fy - h * 0.55, fx + x + w, fy - h * 0.5, fx + x + w, fy)
        p.c.fill()
    for i in range(3):
        p.line([(fx - 52, fy + 4 + i * 6), (fx + 52, fy + 14 - i * 6)], (0.16, 0.09, 0.06), 11)
    # The kettle.
    p.c.save()
    p.c.translate(fx, 344)
    p.c.scale(1, 0.84)
    p.disc(0, 0, 37, (0.38, 0.25, 0.11))
    p.c.restore()
    p.c.set_source_rgba(1, 0.75, 0.35, 0.9)
    p.c.set_line_width(4)
    p.c.arc(fx, 344, 32, 0.4, 2.4)
    p.c.stroke()
    p.line([(fx + 30, 344), (fx + 58, 322)], (0.38, 0.25, 0.11), 10)
    p.c.arc(fx, 324, 28, math.pi, math.tau)
    p.c.set_source_rgb(*k)
    p.c.set_line_width(5)
    p.c.stroke()
    p.smoke(fx + 60, 316, 12, 0.5)
    for _ in range(26):
        p.disc(fx + p.r.uniform(-60, 80), p.r.uniform(230, 420), p.r.uniform(1, 2.4), (1, 0.7, 0.3), 0.8)
    p.save("camp")


# --- icons: brass inlay on dark enamel ---

def icon(name, draw):
    n = 144
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n)
    c = cairo.Context(s)
    g = cairo.LinearGradient(0, 0, n, n)
    g.add_color_stop_rgb(0, 0.98, 0.82, 0.47)
    g.add_color_stop_rgb(0.5, 0.80, 0.58, 0.26)
    g.add_color_stop_rgb(1, 0.58, 0.38, 0.17)
    c.set_source(g)
    c.set_line_width(5)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    draw(c)
    s.write_to_png(str(OUT / f"region_{name}.png"))


def citadel_icon(c):
    for x, w, t in ((22, 20, 74), (102, 20, 74), (46, 18, 54), (80, 18, 54)):
        c.rectangle(x, t, w, 122 - t)
        c.fill()
        c.move_to(x - 4, t - 3)
        c.line_to(x + w / 2, t - 27)
        c.line_to(x + w + 4, t - 3)
        c.fill()
    c.rectangle(61, 40, 22, 82)
    c.fill()
    c.move_to(55, 38)
    c.line_to(72, 10)
    c.line_to(89, 38)
    c.fill()
    c.rectangle(16, 104, 112, 18)
    c.fill()
    c.set_operator(cairo.OPERATOR_CLEAR)
    c.arc(72, 56, 8, 0, 7)
    c.fill()
    c.move_to(63, 123)
    c.line_to(63, 104)
    c.arc(72, 104, 9, math.pi, math.tau)
    c.line_to(81, 123)
    c.fill()


def camp_icon(c):
    c.save()
    c.translate(68, 88)
    c.scale(1, 0.82)
    c.arc(0, 0, 38, 0, 7)
    c.restore()
    c.fill()
    c.set_line_width(12)
    c.move_to(98, 88)
    c.line_to(124, 62)
    c.stroke()
    c.set_line_width(7)
    c.arc(68, 62, 29, math.pi, math.tau)
    c.stroke()
    c.arc(68, 54, 6, 0, 7)
    c.fill()
    c.set_line_width(4)
    c.move_to(118, 46)
    c.curve_to(108, 36, 130, 30, 118, 16)
    c.stroke()


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for draw_stop in (wharf, bakers_row, garrison, bureau, gilded, outer_ward, keep, camp):
        draw_stop()
    icon("citadel", citadel_icon)
    icon("camp", camp_icon)
