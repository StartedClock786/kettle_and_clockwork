#!/usr/bin/env python3
"""
leaky_ledger.py - puts the Leaky Ledger's front together from the pieces on
source/wharf_kit.png. 448 x 256 picture px = 112 x 64 art px.
"""
from pathlib import Path

import numpy as np
from PIL import Image

from sprite_cleanup import shrink_soft

SIZE = (448, 256)
WALL_TOP = 112
# Where each piece lies on the kit: left, top, right, bottom.
WALL_LEFT, WALL_MID, WALL_RIGHT = (15, 139, 119, 241), (143, 139, 253, 240), (277, 139, 381, 241)
ROOF_LEFT, ROOF_HOLES, ROOF_DORMER = (1082, 22, 1190, 116), (292, 32, 380, 111), (953, 18, 1067, 112)
DOOR = (25, 270, 105, 373)
WINDOW = (417, 284, 464, 350)
SIGN = (818, 283, 929, 349)
BUCKET_A, BUCKET_B = (1226, 274, 1266, 363), (1289, 274, 1328, 362)


def build(kit_path):
    kit = np.asarray(Image.open(kit_path).convert("RGBA"))
    front = Image.new("RGBA", SIZE)

    def put(box, x, y, width, height=None):
        """The piece at [box], its top left at (x, y), [width] px wide."""
        crop = kit[box[1]:box[3], box[0]:box[2]]
        piece = Image.fromarray(shrink_soft(crop, crop.shape[1] / width))
        if height is not None:
            piece = piece.resize((piece.width, height), Image.LANCZOS)
        layer = Image.new("RGBA", SIZE)
        layer.paste(piece, (round(x), round(y)))
        front.alpha_composite(layer)

    wall = SIZE[1] - WALL_TOP
    put(WALL_MID, 146, WALL_TOP, 156, wall)
    put(WALL_LEFT, 6, WALL_TOP, 146, wall)
    put(WALL_RIGHT, 296, WALL_TOP, 146, wall)
    put(WINDOW, 62, 146, 62)
    put(WINDOW, 324, 146, 62)
    put(DOOR, 169, 118, 110, SIZE[1] - 118)
    put(ROOF_HOLES, 146, 3, 152, 126)
    put(ROOF_LEFT, 0, 0, 152, 130)
    put(ROOF_DORMER, 292, 0, 156, 130)
    put(BUCKET_A, 14, 112, 36)
    put(BUCKET_B, 130, 112, 36)
    put(BUCKET_A, 282, 112, 36)
    put(BUCKET_B, 396, 112, 36)
    put(SIGN, 172, 88, 104)
    return front


if __name__ == "__main__":
    here = Path(__file__).resolve().parent
    build(here / "source" / "wharf_kit.png").save(here / "source" / "leaky_ledger_front.png")
