#!/usr/bin/env python3
"""Repairs the Heavy's walks (Slice 5 chunk 3).

- Left: row 2 repeats row 1, with the same leg on top. In each picture the leg
  that is the far one is made darker, so one can see that the legs change
  places. The far leg swings in 2 and lands in 3; in 4 and 5 it carries him
  while the near one swings, and in 6 and 1 it is behind.
- Up: picture 6 repeats picture 3, the left foot ahead. It gets the legs of
  picture 3, mirrored.

Down needs no repair. Reads `source/heavy_walk_left_painted.png` and
`..._up_painted.png`, writes `source/heavy_walk_left.png` and `..._up.png`.

    python3 tools/sprites/heavy_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways
FAR = 0.6             # how bright the far leg is
NEAR = 1.3            # picture 5's near leg was painted as a far one

# Left: picture -> [(brightness, the leg's outline in cell px)].
LEGS = {
    1: [(FAR, [(228, 262), (233, 262), (239, 284), (250, 285), (268, 283), (272, 300), (276, 318),
               (281, 340), (281, 392), (258, 398), (234, 397), (234, 380), (242, 365), (232, 335),
               (226, 318), (228, 312)])],
    3: [(FAR, [(144, 281), (153, 281), (161, 262), (167, 262), (168, 290), (171, 306), (180, 305),
               (183, 309), (183, 330), (172, 350), (164, 392), (95, 392), (95, 350), (130, 350),
               (132, 320), (130, 290)])],
    4: [(FAR, [(152, 283), (163, 281), (165, 285), (165, 302), (175, 306), (180, 314), (186, 317),
               (201, 320), (207, 335), (204, 350), (209, 380), (205, 386), (140, 388), (140, 365),
               (165, 352), (160, 330), (146, 315), (147, 295)])],
    5: [(FAR, [(224, 262), (228, 262), (231, 287), (259, 287), (255, 298), (256, 390), (235, 398),
               (194, 398), (194, 385), (205, 376), (212, 362), (211, 350), (209, 334), (203, 325),
               (203, 309), (210, 300), (214, 283)]),
        (NEAR, [(160, 286), (169, 283), (172, 300), (180, 303), (186, 313), (196, 318), (203, 318),
                (203, 326), (208, 335), (211, 362), (204, 375), (198, 380), (192, 370), (198, 345),
                (180, 334), (157, 310)])],
    6: [(FAR, [(228, 284), (242, 283), (248, 288), (253, 289), (279, 282), (283, 300), (290, 308),
               (304, 335), (321, 360), (311, 380), (306, 394), (265, 394), (265, 375), (275, 365),
               (255, 341), (236, 325), (233, 316), (228, 312)])],
}

# Up: from the seat of his trousers down, between the plates at his hips.
SEAT, PLATES = 260, 286        # the plates end above PLATES
MIDDLE = 417                   # twice the x between his legs
SEAT_X, LEGS_X = 142, 138      # the box's left side, above and below PLATES


def cell(sheet, picture):
    y, x = (picture - 1) // 3 * CELL, (picture - 1) % 3 * CELL
    return sheet[y:y + CELL, x:x + CELL]


def left(painted):
    out = painted.copy()
    for picture, legs in LEGS.items():
        img = cell(painted, picture).astype(np.float32)
        for bright, outline in legs:
            mask = Image.new("L", (CELL, CELL))
            ImageDraw.Draw(mask).polygon(outline, fill=255)
            leg = np.asarray(mask.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255
            img[..., :3] *= (1 + (bright - 1) * leg)[..., None]
        cell(out, picture)[:] = img.round().clip(0, 255).astype(np.uint8)
    return out


def up(painted):
    out = painted.copy()
    legs, to = cell(painted, 3), cell(out, 6)
    for top, bottom, x in (SEAT, PLATES, SEAT_X), (PLATES, CELL, LEGS_X):
        box = slice(top, bottom), slice(x, MIDDLE - x + 1)
        to[box] = legs[box][:, ::-1]
    return out


REPAIRS = {"heavy_walk_left": left, "heavy_walk_up": up}


def made(name):
    painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
    assert painted.shape[:2] == (2 * CELL, 3 * CELL), name
    return REPAIRS[name](painted)


def main():
    for name in REPAIRS:
        Image.fromarray(made(name)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
