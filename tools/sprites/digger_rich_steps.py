#!/usr/bin/env python3
"""
digger_rich_steps.py - finishes the Rich Digger's sheet.

- digger_rich.png: bursting out to the right he wore his monocle on the far eye;
  that picture is now the one to the left, flipped.
- digger_rich_mound.png: 6 pictures of his top hat gliding along on the mound. The
  painted hat is cut out and rocks and bobs a little; the earth it uncovers comes
  from the Digger's mound, which has the same shape.

Run it before build_art.py, and only after changing it:

    python3 tools/sprites/digger_rich_steps.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
CELL = (0, 60, 416, 236)        # the first mound, in both Diggers' sheets
HAT = (145, 84, 272, 178)       # his hat on it, brim and all
PIVOT = (208, 168)              # the middle of the brim, where it rocks
FRAMES = 6
ROCK = 5.0                      # degrees to each side
BOB = 4.0                       # px, up only


def _load(name):
    return Image.open(SOURCE / name).convert("RGBA")


def flipped_strike(sheet):
    """The strike to the left (row 5) flipped into the place of the one to the
    right (row 4). Both holes have their middle at x 623.5."""
    out = sheet.copy()
    left = sheet.crop((417, 997, 831, 1247)).transpose(Image.FLIP_LEFT_RIGHT)
    out.paste(left, (417, 748))
    return out


def hat_mask(sheet):
    """The hat in the first picture: black, grey and red, never earth or grass."""
    a = np.asarray(sheet).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hat = (a[..., 3] > 0) & (((b >= r - 6) & (b >= g - 6)) | ((r > 70) & (g < 0.5 * r) & (b > 0.8 * g)))
    box = np.zeros(hat.shape, bool)
    box[HAT[1]:HAT[3], HAT[0]:HAT[2]] = True
    hat = nd.binary_opening(hat & box, iterations=2)
    lab, n = nd.label(hat)
    hat = lab == 1 + int(np.argmax(nd.sum(hat, lab, range(1, n + 1))))
    hat = nd.binary_fill_holes(nd.binary_closing(hat, iterations=4))
    return nd.binary_dilation(hat, iterations=2) & box & (a[..., 3] > 0)


def mound_frames(sheet, plain):
    mask = hat_mask(sheet)
    a = np.asarray(sheet)
    hat = a.copy()
    hat[~mask] = 0
    bare = a.copy()
    under = nd.binary_dilation(mask, iterations=2)
    bare[under] = np.asarray(plain)[under]
    hat, bare = Image.fromarray(hat), Image.fromarray(bare)
    out = Image.new("RGBA", ((CELL[2] - CELL[0]) * FRAMES, CELL[3] - CELL[1]))
    for i in range(FRAMES):
        turn = math.tau * i / FRAMES
        # Back on the earth in the middle of every sway.
        rocked = hat.rotate(ROCK * math.sin(turn), Image.BICUBIC, center=PIVOT,
                            translate=(0, -round(BOB * abs(math.sin(turn)))))
        picture = bare.copy()
        picture.alpha_composite(rocked)
        out.paste(picture.crop(CELL), (i * (CELL[2] - CELL[0]), 0))
    return out


def made(name):
    sheet = _load("digger_rich_painted.png")
    if name == "digger_rich":
        return np.asarray(flipped_strike(sheet))
    return np.asarray(mound_frames(sheet, _load("digger.png")))


REPAIRS = ("digger_rich", "digger_rich_mound")

if __name__ == "__main__":
    for one in REPAIRS:
        Image.fromarray(made(one)).save(SOURCE / f"{one}.png")
        print(one)
