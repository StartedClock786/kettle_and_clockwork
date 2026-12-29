#!/usr/bin/env python3
"""Repairs the Gunslinger's two six-picture side walks (29 Dec 2026).

The generator repeated half of the walk: on the right sheet the same leg stands
in all six pictures, on the left sheet picture 4 is picture 1 again. Both sheets
have the same leg poses in the same places, so a wrong picture keeps its own
body, coat and revolver and gets the legs of the other sheet, flipped. Then the
far leg is made darker in every picture, and the strap is on his right thigh.

Reads `source/gunslinger_walk_<side>_6_painted.png` and writes
`source/gunslinger_walk_<side>_6.png`.

    python3 tools/sprites/gunslinger_walk.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways
FAR_SHADE = 0.68      # how bright the far leg is
LEFT, RIGHT = "left", "right"

# All positions are in a cell in which he faces right: the left sheet's cells
# are flipped first. Pictures are counted from 1.

# picture -> whose legs it gets: (sheet, picture, shift), and the outline of
# what is replaced: under his hand and revolver, in front of the coat's back.
REPAIRS = {
    RIGHT: {
        1: ((LEFT, 1, (0, -2)), [
            (199, 257), (163, 333), (138, 317), (110, 317), (110, 400), (330, 400), (330, 322),
            (296, 318), (281, 306), (261, 279), (249, 274), (239, 269), (229, 259), (215, 260)]),
        4: ((RIGHT, 1, (0, 0)), None),
        5: ((LEFT, 5, (0, -3)), [
            (191, 258), (163, 334), (140, 318), (110, 318), (110, 400), (330, 400), (330, 322),
            (293, 319), (277, 306), (257, 280), (245, 274), (235, 269), (225, 260), (212, 260)]),
        6: ((LEFT, 6, (1, -2)), [
            (199, 258), (177, 336), (146, 322), (110, 322), (110, 400), (330, 400), (330, 322),
            (296, 319), (281, 306), (261, 279), (249, 274), (239, 269), (229, 259), (215, 260)]),
    },
    LEFT: {},
}

# On the right sheet, picture -> where the strap goes on the near thigh.
STRAPS = {1: ((208, 285), (242, 270)), 5: ((192, 274), (215, 277)), 6: ((225, 260), (213, 283))}
# Picture 5's borrowed far leg wears it too: box, and how far down is plain cloth.
STRAP_OFF = {5: ((212, 266, 237, 280), 15)}
# On the left sheet, picture 4's near leg was painted as the far one.
LIGHTER = {4: 1.4}

# picture -> the far leg.
FAR = {
    1: [(110, 314), (140, 316), (163, 333), (196, 258), (203, 258), (212, 290), (216, 318),
        (200, 320), (194, 392), (110, 392)],
    2: [(200, 285), (199, 392), (110, 392), (110, 318), (140, 318), (163, 333), (184, 285)],
    3: [(222, 256), (224, 300), (221, 325), (218, 345), (219, 357), (235, 366), (262, 366),
        (262, 345), (250, 330), (270, 300), (262, 268), (245, 256)],
    4: [(216, 256), (243, 262), (262, 310), (312, 330), (312, 395), (236, 395), (227, 322),
        (217, 290)],
    5: [(212, 252), (212, 300), (204, 317), (197, 330), (194, 392), (264, 392), (264, 362),
        (232, 345), (233, 320), (237, 256)],
    6: [(184, 262), (197, 262), (212, 290), (220, 309), (208, 335), (202, 350), (212, 361),
        (240, 367), (246, 372), (246, 392), (178, 392), (184, 330)],
}


def cells(side):
    sheet = Image.open(SOURCE / f"gunslinger_walk_{side}_6_painted.png").convert("RGBA")
    assert sheet.size == (3 * CELL, 2 * CELL), side
    out = {}
    for i in range(6):
        x, y = i % 3 * CELL, i // 3 * CELL
        one = sheet.crop((x, y, x + CELL, y + CELL))
        out[i + 1] = ImageOps.mirror(one) if side == LEFT else one
    return out


def area(points, blur=0.0):
    m = Image.new("L", (CELL, CELL), 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    return m.filter(ImageFilter.GaussianBlur(blur)) if blur else m


def with_legs(body, legs, shift, outline):
    moved = Image.new("RGBA", body.size)
    moved.paste(legs, shift)
    return Image.composite(moved, body, area(outline))


def shade(img, points, light=FAR_SHADE):
    a = np.asarray(img).astype(np.float32)
    share = np.asarray(area(points, 1.5)).astype(np.float32) / 255
    rgb = a[..., :3]
    # Not the coat's lining behind the leg.
    share = share * (rgb[..., 0] < 2.1 * rgb[..., 1] + 14)
    a[..., :3] = rgb * (1 - (1 - light) * share)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def strap_off(img, box, down):
    x0, y0, x1, y1 = box
    img.paste(img.crop((x0, y0 + down, x1, y1 + down)), (x0, y0))


def strap_on(img, ends):
    """A leather strap from one edge of the trousers to the other."""
    big = Image.new("RGBA", (CELL * 4, CELL * 4))
    d = ImageDraw.Draw(big)
    line = [(x * 4, y * 4) for x, y in ends]
    d.line(line, fill=(22, 14, 16, 255), width=36)
    d.line(line, fill=(86, 54, 36, 255), width=22)
    strap = big.resize(img.size, Image.LANCZOS)
    rgb = np.asarray(img).astype(int)
    cloth = (rgb[..., :3].max(2) - rgb[..., :3].min(2) < 26) & (rgb[..., 3] > 200)
    a = np.asarray(strap).copy()
    a[..., 3] = (a[..., 3] * cloth).astype(np.uint8)
    img.alpha_composite(Image.fromarray(a))


def main():
    painted = {side: cells(side) for side in (LEFT, RIGHT)}
    for side, pictures in painted.items():
        sheet = Image.new("RGBA", (3 * CELL, 2 * CELL))
        for n, one in pictures.items():
            if n in REPAIRS[side]:
                (whose, which, shift), outline = REPAIRS[side][n]
                legs = painted[whose][which]
                one = legs if outline is None else with_legs(one, legs, shift, outline)
            if side == RIGHT and n in STRAP_OFF:
                strap_off(one, *STRAP_OFF[n])
            one = shade(one, FAR[n])
            if side == RIGHT and n in STRAPS:
                strap_on(one, STRAPS[n])
            if side == LEFT and n in LIGHTER:
                one = shade(one, FAR[1], LIGHTER[n])
            if side == LEFT:
                one = ImageOps.mirror(one)
            sheet.paste(one, ((n - 1) % 3 * CELL, (n - 1) // 3 * CELL))
        sheet.save(SOURCE / f"gunslinger_walk_{side}_6.png")


if __name__ == "__main__":
    main()
