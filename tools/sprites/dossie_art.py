#!/usr/bin/env python3
"""Makes Dossie roll (Slice 5 chunk 6).

On her painted sheet the wheel never turns: from the side its spokes are the same
in all three pictures, and from the front and back the third picture steers. So:

- from the side: the leaning picture three times, its wheel turned by a third of
  the way to the next spoke each time. The clean wheel is the lower half of the
  standing one, which no fork covers, laid over itself upside down.
- from the front and back: the standing picture, tilted a little to one side and to
  the other, as someone who balances on one wheel.

Reads `source/dossie.png` and writes `source/dossie_roll.png` (4 rows: front, back,
right, left; standing, then rolling; from the front and back the first of those is
the standing one again, which comes between the two tilts), and how she stands once
the tour is over (HeritageTour's choice): `dossie_truth.png` with a black flag, and
`dossie_lies.png`, winking.

    python3 tools/sprites/dossie_art.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SOURCE = Path(__file__).parent / "source"
CELL = 288
FRONT, BACK, RIGHT, LEFT = range(4)
SPOKES = 8
TURNS = 3             # pictures from one spoke to the next
TILT = 3.0            # degrees to either side
RADIUS = 34           # of the wheel, in sheet px, with its outline
CLEAR = 37            # what is taken away of the painted one
# Middle of the wheel in its cell: standing, and leaning (picture 2).
HUBS = {RIGHT: ((144.0, 244.5), (128.5, 244.5)), LEFT: ((144.0, 244.5), (160.0, 244.5))}
FORK_TOP = {RIGHT: (135.5, 205), LEFT: (152.5, 205)}   # where the fork meets the body, leaning
FORK_HALF = 7.5
HUB_CAP = 9.5
FINE = 4              # turned at this many times the size, so the spokes stay sharp


def cell(sheet, row, picture):
    y, x = row * CELL, (picture - 1) * CELL
    return sheet[y:y + CELL, x:x + CELL]


def turned(img, degrees, middle):
    """[img] turned about [middle], with clean edges."""
    big = Image.fromarray(img).convert("RGBa").resize((img.shape[1] * FINE,) * 2, Image.LANCZOS)
    big = big.rotate(degrees, Image.BICUBIC, center=(middle[0] * FINE, middle[1] * FINE))
    return np.array(big.resize((img.shape[1],) * 2, Image.BOX).convert("RGBA"))


def reach(middle):
    """How far each px of a cell is from [middle]."""
    y, x = np.mgrid[0:CELL, 0:CELL] + 0.5
    return np.hypot(x - middle[0], y - middle[1])


def over(under, top):
    a = Image.fromarray(under)
    a.alpha_composite(Image.fromarray(top))
    out = np.array(a)
    out[out[..., 3] == 0] = 0
    return out


def clean_wheel(standing, hub):
    """The wheel alone, without the fork over it, in the middle of a cell."""
    wheel = standing.copy()
    wheel[reach(hub) > RADIUS] = 0
    wheel[:int(hub[1])] = 0
    wheel = np.array(Image.fromarray(wheel).transform((CELL, CELL), Image.AFFINE,
        (1, 0, hub[0] - CELL / 2, 0, 1, hub[1] - CELL / 2), Image.BICUBIC))
    wheel[:CELL // 2] = 0
    return over(turned(wheel, 180, (CELL / 2, CELL / 2)), wheel)


def rolling(sheet, row):
    stands, leans = HUBS[row]
    wheel = clean_wheel(cell(sheet, row, 1), stands)
    body = cell(sheet, row, 2).copy()
    far = reach(leans)
    # The fork in front of the wheel, down to the hub's cap.
    (x0, y0), (x1, y1) = FORK_TOP[row], leans
    y, x = np.mgrid[0:CELL, 0:CELL] + 0.5
    along = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0))
                    / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
    fork = np.hypot(x - x0 - along * (x1 - x0), y - y0 - along * (y1 - y0)) <= FORK_HALF
    keep = (far > CLEAR) | fork | (far <= HUB_CAP) | (y < leans[1] - RADIUS + 1)
    body[~keep] = 0
    out = []
    for i in range(TURNS):
        way = -1 if row == RIGHT else 1          # clockwise when she goes right
        spun = turned(wheel, way * i * 360 / SPOKES / TURNS, (CELL / 2, CELL / 2))
        spun = np.array(Image.fromarray(spun).transform((CELL, CELL), Image.AFFINE,
            (1, 0, CELL / 2 - leans[0], 0, 1, CELL / 2 - leans[1]), Image.BICUBIC))
        out.append(over(spun, body))
    return out


def balancing(sheet, row):
    stand = cell(sheet, row, 1)
    foot = (CELL / 2, float(np.where(stand[..., 3].max(1) > 127)[0][-1]))
    return [turned(stand, way * TILT, foot) for way in (1, -1)]


def reds(img):
    r, g, b = (img[..., i].astype(int) for i in range(3))
    return (r > 1.6 * g) & (r > 1.5 * b) & (img[..., 3] > 0)


def black_flag(sheet):
    """Her flag, not her sash: red, and higher than her chest."""
    out = sheet.copy()
    for row in range(4):
        band = out[row * CELL:row * CELL + 100]
        found, _ = nd.label(reds(band))
        red = nd.binary_closing(found == 1 + np.argmax(np.bincount(found.ravel())[1:]), iterations=2)
        grey = band[..., :3].mean(2, keepdims=True) * 0.55
        band[..., :3][red] = np.repeat(grey, 3, 2).astype(np.uint8)[red]
    return out


def wink(sheet):
    """From the front, the lid is down over one eye."""
    out = Image.fromarray(sheet)
    d = ImageDraw.Draw(out)
    x, y = WINK
    d.ellipse((x - 8, y - 8, x + 8, y + 8), fill=(176, 130, 55))
    d.arc((x - 8, y - 10, x + 8, y + 4), 15, 165, fill=(30, 20, 14), width=3)
    return np.array(out)


WINK = (159.5, 94.5)  # the middle of that eye


def roll(sheet):
    rows = [[cell(sheet, row, 1)] * 2 + balancing(sheet, row) for row in (FRONT, BACK)] \
        + [[cell(sheet, row, 1)] + rolling(sheet, row) for row in (RIGHT, LEFT)]
    out = np.zeros((4 * CELL, (TURNS + 1) * CELL, 4), np.uint8)
    for r, row in enumerate(rows):
        for i, pic in enumerate(row):
            out[r * CELL:(r + 1) * CELL, i * CELL:(i + 1) * CELL] = pic
    return out


def sheets():
    painted = np.array(Image.open(SOURCE / "dossie.png").convert("RGBA"))
    standing = painted[:, :CELL]
    return {"dossie_roll": roll(painted), "dossie_truth": black_flag(standing),
            "dossie_lies": wink(standing)}


def main():
    for name, sheet in sheets().items():
        Image.fromarray(sheet).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
