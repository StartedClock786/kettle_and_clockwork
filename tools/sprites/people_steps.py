#!/usr/bin/env python3
"""Repairs the second step on the citizens' sheets (Slice 5 chunk 6).

A sheet has 4 rows (front, back, right, left) of 3 pictures: standing, one
step, the other step. The generator often drew the same step twice, or turned
the figure to the side. Such a third picture is made again from the second one:

- "legs": front and back. Everything under the line y is mirrored, so the other
  foot is in front; the body above it stays as painted. "blend" fades one into
  the other over so many px, for a line that runs through cloth.
- "far": from the side both strides have the same outline. What tells them
  apart is which leg is the far one, so that one is darker: the back leg in the
  second picture, the front leg in the third. "body" says whose body the third
  picture has: 2, or 3 where its own is good (the bargee's arms swing).
- "flip": the whole row is that other row, flipped, after its repair.

Reads `source/<name>_painted.png` and writes `source/<name>.png`.

    python3 tools/sprites/people_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

SOURCE = Path(__file__).parent / "source"
CELL = 288            # px from one picture to the next, both ways
FRONT, BACK, RIGHT, LEFT = range(4)
FAR_SHADE = 0.66      # how bright the far leg is
BLEND = 14            # px over which that shade comes in, below its line

# sheet -> row -> what to do. "y" is counted from the top of the row's cells:
# just under what hangs over the legs (hands, waistcoat, nightshirt).
REPAIRS = {
    "citizen_eel_seller": {
        RIGHT: {"far": 222, "body": 2},
        LEFT: {"far": 222, "body": 2},   # its third picture faced right
    },
    "eel_seller_empty": {
        RIGHT: {"far": 222, "body": 2},
        LEFT: {"flip": RIGHT},           # its third picture faced right
    },
    "citizen_mudlark": {
        FRONT: {"legs": 203}, BACK: {"legs": 203},
        RIGHT: {"far": 190, "body": 2}, LEFT: {"far": 190, "body": 2},
    },
    "mudlark_bare": {
        RIGHT: {"far": 190, "body": 3}, LEFT: {"far": 190, "body": 3},
    },
    "citizen_bargee": {
        FRONT: {"legs": 196, "blend": 16}, BACK: {"legs": 196, "blend": 16},
        RIGHT: {"far": 205, "body": 3}, LEFT: {"far": 205, "body": 3},
    },
    "citizen_net_mender": {
        RIGHT: {"far": 222, "body": 2}, LEFT: {"far": 222, "body": 2},
    },
    "citizen_dock_clerk": {
        FRONT: {"legs": 190}, BACK: {"legs": 190},
        RIGHT: {"far": 195, "body": 2}, LEFT: {"far": 195, "body": 2},
    },
    "citizen_night_wanderer": {
        FRONT: {"legs": 233},
        RIGHT: {"far": 225, "body": 2}, LEFT: {"far": 225, "body": 2},
    },
    "citizen_queuer": {
        RIGHT: {"far": 217, "body": 2}, LEFT: {"far": 217, "body": 2},
    },
    "citizen_market_shopper": {
        RIGHT: {"far": 236, "body": 2}, LEFT: {"far": 236, "body": 2},
    },
    "miller": {
        RIGHT: {"far": 224, "body": 2}, LEFT: {"far": 224, "body": 3},
    },
    "agnes": {
        RIGHT: {"far": 226, "body": 2}, LEFT: {"far": 226, "body": 3},
    },
    "minnow": {
        FRONT: {"legs": 228, "blend": 14}, BACK: {"legs": 234, "blend": 14},
        RIGHT: {"far": 226, "body": 2}, LEFT: {"far": 226, "body": 2},
    },
}


def cell(sheet, row, picture):
    y, x = row * CELL, (picture - 1) * CELL
    return sheet[y:y + CELL, x:x + CELL]


def mirror_legs(img, y, blend=0):
    """[img] with everything under [y] mirrored about the middle of what is
    there at that line, so the edges meet."""
    xs = np.where(img[y, :, 3] >= 128)[0]
    ends = xs[0] + xs[-1]
    out = img.copy()
    out[y:] = 0
    for x in range(CELL):
        if 0 <= ends - x < CELL:
            out[y:, x] = img[y:, ends - x]
    for i in range(blend):
        both = (img[y + i, :, 3] == 255) & (out[y + i, :, 3] == 255)
        share = (i + 1) / (blend + 1)
        mix = img[y + i] * (1 - share) + out[y + i] * share
        out[y + i][both] = mix[both].astype(np.uint8)
    return out


def shade_far(img, y, front_is_far, facing_right):
    """[img] with one of its two legs darker below [y]."""
    out = img.astype(np.float32)
    solid = img[..., 3] >= 128
    # The legs part where the lowest gap between them is.
    xs = np.where(solid[y:].any(0))[0]
    low = solid[CELL - 60:CELL - 30]
    columns = np.arange(xs[0], xs[-1] + 1)
    middle = (xs[0] + xs[-1]) / 2
    near = columns[np.abs(columns - middle) < 30]
    empty = [x for x in near if not low[:, x].any()]
    split = np.mean(empty) if empty else middle
    x = np.arange(CELL)
    right_leg = np.clip((x - split) / 6 + 0.5, 0, 1)
    far = right_leg if front_is_far == facing_right else 1 - right_leg
    down = np.clip((np.arange(CELL) - y) / BLEND, 0, 1)
    out[..., :3] *= (1 - (1 - FAR_SHADE) * far[None, :] * down[:, None])[..., None]
    return np.clip(out, 0, 255).astype(np.uint8)


def repair(sheet, rows):
    out = sheet.copy()
    for row, job in rows.items():
        if "flip" in job:
            for picture in (1, 2, 3):
                cell(out, row, picture)[:] = cell(out, job["flip"], picture)[:, ::-1]
            continue
        second = cell(sheet, row, 2)
        if "legs" in job:
            cell(out, row, 3)[:] = mirror_legs(second, job["legs"], job.get("blend", 0))
            continue
        body = cell(sheet, row, job["body"])
        cell(out, row, 2)[:] = shade_far(second, job["far"], False, row == RIGHT)
        cell(out, row, 3)[:] = shade_far(body, job["far"], True, row == RIGHT)
    return out


def main():
    for name, rows in REPAIRS.items():
        painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
        assert painted.shape[:2] == (4 * CELL, 3 * CELL), name
        Image.fromarray(repair(painted, rows)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
