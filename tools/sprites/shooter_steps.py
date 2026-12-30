#!/usr/bin/env python3
"""Repairs the Shooter's walks (Slice 5 chunk 3).

- Left: row 2 repeats row 1, with the same leg on top. In each picture the leg
  that is the far one is made darker, so one can see that the legs change
  places. Played 2, 3, 1, 5, 6, 4 (sprites.json).
- Right: the left side, flipped.
- Front: every picture is flipped. On the painted sheet the musket, the pouch
  and the patch are on the other side than when he stands, aims and fires.

The back needs no repair. Reads `source/shooter_walk_left_painted.png` and
`..._down_painted.png`, writes `source/shooter_walk_left.png`, `..._right.png`
and `..._down.png`.

    python3 tools/sprites/shooter_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways
FAR = 0.6             # how bright the far leg is

# Left: picture -> the outline of its far leg, in cell px. It steps in 2,
# lands in 3, carries him in 1; then the other one does, and it is behind.
FAR_LEG = {
    2: [[(187, 279), (208, 282), (208, 312), (211, 336), (217, 340), (217, 346), (186, 338),
         (170, 322), (170, 308), (178, 314)],
        [(246, 331), (266, 336), (264, 358), (246, 384), (246, 362), (243, 354), (243, 338)]],
    3: [[(186, 275), (195, 281), (211, 283), (188, 312), (186, 334), (172, 352), (170, 370), (158, 396),
         (98, 380), (98, 358), (132, 358), (142, 336), (142, 318), (148, 299), (157, 296), (161, 303)]],
    1: [[(188, 278), (197, 281), (211, 284), (205, 300), (206, 336), (202, 350), (204, 394), (140, 398),
         (140, 376), (166, 366), (172, 340), (164, 330), (167, 312), (181, 318), (185, 298)]],
    5: [[(210, 282), (217, 281), (222, 306), (225, 318), (239, 315), (241, 301), (248, 312), (255, 312),
         (260, 330), (256, 352), (262, 400), (208, 404), (210, 386), (230, 374), (227, 358), (229, 341),
         (221, 332), (214, 300)]],
    6: [[(212, 282), (225, 281), (240, 320), (255, 314), (254, 301), (264, 312), (274, 309),
         (286, 318), (316, 370), (314, 402), (270, 402), (276, 372), (268, 348), (230, 318), (220, 296)]],
    4: [[(211, 283), (219, 281), (231, 319), (244, 315), (245, 301), (253, 313), (267, 309),
         (278, 318), (310, 370), (308, 402), (258, 402), (262, 372), (256, 350), (238, 338), (221, 306)]],
}


def cell(sheet, picture):
    y, x = (picture - 1) // 3 * CELL, (picture - 1) % 3 * CELL
    return sheet[y:y + CELL, x:x + CELL]


def left(painted):
    out = painted.copy()
    for picture, shapes in FAR_LEG.items():
        mask = Image.new("L", (CELL, CELL))
        for shape in shapes:
            ImageDraw.Draw(mask).polygon(shape, fill=255)
        far = np.asarray(mask.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255
        img = cell(painted, picture).astype(np.float32)
        img[..., :3] *= (1 + (FAR - 1) * far)[..., None]
        cell(out, picture)[:] = img.round().astype(np.uint8)
    return out


def flipped(sheet):
    """[sheet] with every picture flipped in its place."""
    out = sheet.copy()
    for picture in range(1, 7):
        cell(out, picture)[:] = cell(sheet, picture)[:, ::-1]
    return out


def right(painted):
    return flipped(left(painted))


# sheet to write -> the painted one, what to do with it
REPAIRS = {
    "shooter_walk_left": ("shooter_walk_left_painted", left),
    "shooter_walk_right": ("shooter_walk_left_painted", right),
    "shooter_walk_down": ("shooter_walk_down_painted", flipped),
}


def made(name):
    source, repair = REPAIRS[name]
    painted = np.array(Image.open(SOURCE / f"{source}.png").convert("RGBA"))
    assert painted.shape[:2] == (2 * CELL, 3 * CELL), source
    return repair(painted)


def main():
    for name in REPAIRS:
        Image.fromarray(made(name)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
