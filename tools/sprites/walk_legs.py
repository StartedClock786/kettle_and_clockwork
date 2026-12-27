#!/usr/bin/env python3
"""Repairs the Walker's front and back walk sheets (Slice 5 chunk 3).

The generator drew one step twice, so three of the 12 pictures show the wrong
foot. Each gets the legs of another picture, mirrored, under its own body: the
body and the club stay in the right hand. Reads the painted sheets
`source/<name>_painted.png` and writes `source/<name>.png`.

    python3 tools/sprites/walk_legs.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

SOURCE = Path(__file__).parent / "source"
CELL_X = [172, 512, 853]   # the middle of each column of figures
CELL_Y = [0, 512]          # the top of each row
HEM = 374                  # px under the row's top: just below the tunic
REACH = 72                 # px to each side of the middle that hold the legs
# sheet -> (picture to repair, picture whose legs it gets), counted from 1
REPAIRS = {
    "walker_walk_down": [(4, 1)],
    "walker_walk_up": [(1, 4), (6, 3)],
}


def legs(sheet, picture):
    """The strip under the hem, and the legs' two outer edges at its top."""
    x = CELL_X[(picture - 1) % 3]
    y = CELL_Y[(picture - 1) // 3] + HEM
    box = (slice(y, y + 512 - HEM), slice(x - REACH, x + REACH))
    alpha = sheet[box][..., 3] >= 128
    middle = REACH
    row = alpha[0]
    left = middle - 1
    while row[:left].any() and (row[left - 1] or row[max(0, left - 12):left].any()):
        left -= 1
    right = middle
    while right < 2 * REACH - 1 and (row[right + 1] or row[right + 1:right + 12].any()):
        right += 1
    return box, left, right


def main():
    for name, repairs in REPAIRS.items():
        painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
        out = painted.copy()
        for to, source in repairs:
            box, left, right = legs(painted, to)
            from_box, from_left, from_right = legs(painted, source)
            mirrored = painted[from_box][:, ::-1]
            # Line the mirrored legs up with the ones they replace.
            shift = round((left + right) / 2 - (2 * REACH - 1 - (from_left + from_right) / 2))
            part = np.zeros_like(mirrored)
            a, b = max(0, shift), min(2 * REACH, 2 * REACH + shift)
            part[:, a:b] = mirrored[:, a - shift:b - shift]
            out[box] = clear_legs(painted[box], part)
        Image.fromarray(out).save(SOURCE / f"{name}.png")


def clear_legs(old, new):
    """[new] legs in place of the old ones; anything else in the strip (the
    club) stays."""
    from scipy import ndimage as nd
    def main_part(img):
        labels, _ = nd.label(img[..., 3] > 0, np.ones((3, 3)))
        keep = np.unique(labels[:3, REACH - 40:REACH + 40])
        return np.isin(labels, keep[keep > 0])
    out = old.copy()
    out[main_part(old)] = 0
    mask = main_part(new)
    out[mask] = new[mask]
    return out


if __name__ == "__main__":
    main()
