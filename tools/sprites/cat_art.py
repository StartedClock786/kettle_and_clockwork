#!/usr/bin/env python3
"""The street cats of the Wharf (Missing Art doc, "Street animals"), the cork
float one of them plays with, and the hidden cache's box with the cat on it.

Only the grey tabby is painted. The other cats are the same strips in other
colours ([COATS]): the fur is nearly grey, so its brightness alone says which
colour of the new coat it gets, while eyes, nose, ears and the black outline
keep theirs.

Used by build_art.py. The walking sheet is prepared first:

    python3 tools/sprites/cat_art.py

reads `source/cat_walk_painted.png` and writes `source/cat_walk.png`. From the
side both painted strides are the same, so what tells them apart is which legs
are the far, darker ones, as for the citizens (people_steps.py). From behind, the
small dark spot under the tail is painted over.
"""
from pathlib import Path

import numpy as np
from PIL import Image

import sprite_cleanup

SOURCE = Path(__file__).parent / "source"
DETAIL = 4
CELL_W, CELL_H = 288, 288
RIGHT = 2
FAR_SHADE = 0.68      # how bright a far leg is
BLEND = 16            # px over which that shade comes in, below its line
LEGS_FROM = 178       # where the legs begin, from the top of a side cell
# The edges between the four legs of a stride at three heights of the cell, for
# a cat facing right: back leg | front one of the hind pair | near foreleg |
# far foreleg, which is stretched forward.
LEG_LINES = {178: (74, 124, 176), 205: (66, 124, 180), 232: (56, 110, 186)}
FAR_LEGS = (1, 3)     # in the second picture; the other two in the third
# The spot in the back view: middle and radius in each cell, and where the fur
# that covers it is taken from, below.
SPOT_RADIUS = 9
SPOT_FROM = 17

# Coat -> colours from the darkest stripe to the palest fur, at the brightness
# (0 to 255) each belongs to. Under the first one it is the outline.
COATS = {
    "cat_ginger": [(34, (30, 20, 16)), (72, (140, 66, 22)), (118, (205, 116, 46)),
                   (150, (230, 152, 82)), (205, (252, 224, 184))],
    "cat_black": [(34, (11, 11, 12)), (72, (30, 30, 32)), (118, (43, 42, 45)),
                  (150, (58, 57, 60)), (205, (98, 96, 98))],
    "cat_cream": [(34, (38, 31, 26)), (72, (186, 150, 108)), (118, (226, 200, 160)),
                  (150, (242, 224, 192)), (205, (255, 248, 232))],
    "cat_brown": [(34, (22, 17, 14)), (72, (52, 36, 26)), (118, (138, 101, 69)),
                  (150, (170, 130, 92)), (205, (222, 194, 156))],
}
# Fur has less colour than this (the largest minus the smallest channel), and
# more than the second number is an eye, a nose or an ear.
FUR, NOT_FUR = 30, 46

# A cork float of the flying net, on `eel_seller_net.png`: its box.
FLOAT = (1119, 986, 1134, 1007)
FLOAT_FRAME = 16 * DETAIL
# The cache's box: width in picture px, and its frame in art px, with the
# ground line 4 above its foot.
BOX = 120
BOX_FRAME = (40, 48)
BOX_FEET = 44
BOX_STATES = (("idle", 0, 0), ("open", 0, 1), ("shut", 1, 0))
# Where the sleeping cat lies on the shut box: the middle of its foot, from the
# middle of the box and from its top.
CAT_ON_BOX = (2, 33)


# ---------------------------------------------------------------- walk
def shade_legs(img, dark):
    """[img], a stride facing right, with the legs [dark] in the shade."""
    ys, xs = np.mgrid[0:CELL_H, 0:CELL_W]
    rows = sorted(LEG_LINES)
    lines = [np.interp(np.arange(CELL_H), rows, [LEG_LINES[r][k] for r in rows]) for k in range(3)]
    leg = sum((xs > line[:, None]).astype(int) for line in lines)
    share = np.isin(leg, dark) * np.clip((ys - LEGS_FROM) / BLEND, 0, 1)
    out = img.astype(np.float32)
    out[..., :3] *= (1 - (1 - FAR_SHADE) * share)[..., None]
    return out.astype(np.uint8)


def clean_back(img):
    """The back view without the spot under the tail."""
    out = img.copy()
    body = img[120:190, 60:230].astype(int)
    solid = body[..., 3] > 200
    dark = solid & (body[..., :3].max(2) < 70)
    # The darkest round place in the middle of the body.
    columns = np.where(img[150, :, 3] > 200)[0]
    middle = int((columns[0] + columns[-1]) / 2)
    best, at = -1, (0, 0)
    for y in range(28, 55):
        for x in range(middle - 60 - 10, middle - 60 + 11):
            n = dark[y - 4:y + 5, x - 4:x + 5].sum()
            if n > best:
                best, at = n, (y + 120, x + 60)
    cy, cx = at
    ys, xs = np.mgrid[0:CELL_H, 0:CELL_W]
    far = np.hypot(ys - cy, xs - cx)
    share = np.clip((SPOT_RADIUS - far) / 3, 0, 1)[..., None]
    fur = np.roll(img, -SPOT_FROM, 0)
    out[..., :3] = (img[..., :3] * (1 - share) + fur[..., :3] * share).astype(np.uint8)
    return out


def repair(sheet):
    out = sheet.copy()

    def cell(row, i):
        return out[row * CELL_H:(row + 1) * CELL_H, i * CELL_W:(i + 1) * CELL_W]
    for i in range(3):
        cell(1, i)[:] = clean_back(cell(1, i))
    others = [k for k in range(4) if k not in FAR_LEGS]
    stride = cell(RIGHT, 1).copy()
    cell(RIGHT, 1)[:] = shade_legs(stride, FAR_LEGS)
    cell(RIGHT, 2)[:] = shade_legs(stride, others)
    # The left strides are the right ones flipped, so the legs are the same.
    for i in range(3):
        cell(RIGHT + 1, i)[:] = cell(RIGHT, i)[:, ::-1]
    return out


# ---------------------------------------------------------------- coats
def coat(strip, colours):
    """[strip] of the grey cat in other colours."""
    rgb = strip[..., :3].astype(np.float32)
    light = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    colour = rgb.max(2) - rgb.min(2)
    fur = np.clip((NOT_FUR - colour) / (NOT_FUR - FUR), 0, 1)[..., None]
    at = [0] + [c[0] for c in colours] + [255]
    new = np.stack([np.interp(light, at, [0] + [c[1][k] for c in colours] + [255]) for k in range(3)], -1)
    out = strip.copy()
    out[..., :3] = np.clip(rgb * (1 - fur) + new * fur, 0, 255).astype(np.uint8)
    return out


def coats(animals):
    """cat -> {animation: strip}, from the grey one's finished strips in the
    folder [animals]."""
    out = {}
    for name, colours in COATS.items():
        out[name] = {p.stem[len("cat_grey_"):]: Image.fromarray(coat(np.asarray(Image.open(p).convert("RGBA")), colours))
                     for p in sorted((animals / "cat_grey").glob("cat_grey_*.png"))}
    return out


# ---------------------------------------------------------------- things
def cork_float():
    """One float, cut off its net, its foot on the ground line."""
    x0, y0, x1, y1 = FLOAT
    cut = np.asarray(Image.open(SOURCE / "eel_seller_net.png").convert("RGBA").crop(FLOAT)).copy()
    h, w = cut.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w] + 0.5
    # A rounded block: what is left of the net at its corners goes.
    far = (np.abs(xs - w / 2) / (w / 2)) ** 4 + (np.abs(ys - h / 2) / (h / 2)) ** 4
    cut[..., 3] = (cut[..., 3] * np.clip((1.1 - far) * 5, 0, 1)).astype(np.uint8)
    lying = Image.fromarray(cut).transpose(Image.ROTATE_90)
    frame = Image.new("RGBA", (FLOAT_FRAME, FLOAT_FRAME))
    frame.paste(lying, ((FLOAT_FRAME - lying.width) // 2, FLOAT_FRAME - 2 * DETAIL - lying.height))
    return frame


def cache_box(animals):
    """The box closed, open, nailed shut, and shut with the grey cat asleep on
    it, the same cat that walks about at night."""
    sheet = np.asarray(Image.open(SOURCE / "cache.png").convert("RGBA"))
    rows = sprite_cleanup.slice_sheet(sheet)
    scale = (rows[0][0][2] - rows[0][0][0]) / BOX
    size = (BOX_FRAME[0] * DETAIL, BOX_FRAME[1] * DETAIL)
    out = {}
    for state, r, i in BOX_STATES:
        x0, y0, x1, y1 = rows[r][i]
        small = Image.fromarray(sprite_cleanup.shrink_soft(sheet[y0:y1, x0:x1], scale))
        frame = Image.new("RGBA", size)
        frame.paste(small, ((size[0] - small.width) // 2, BOX_FEET * DETAIL - small.height))
        out[state] = frame
        if state == "shut":
            top = BOX_FEET * DETAIL - small.height
    cat = Image.open(animals / "cat_grey" / "cat_grey_sleep_right.png").convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    box = cat.getchannel("A").point(lambda a: 255 if a > 127 else 0).getbbox()
    cat = cat.crop(box)
    both = out["shut"].copy()
    both.alpha_composite(cat, (size[0] // 2 + CAT_ON_BOX[0] - cat.width // 2, top + CAT_ON_BOX[1] - cat.height))
    out["cat"] = both
    return out


def props(animals):
    """name -> {state: picture} for assets/props."""
    return {"cork_float": {"idle": cork_float()}, "cache": cache_box(animals)}


def sources():
    return ["source/%s.png" % n for n in ("cache", "eel_seller_net")]


def main():
    painted = np.array(Image.open(SOURCE / "cat_walk_painted.png").convert("RGBA"))
    assert painted.shape[:2] == (4 * CELL_H, 3 * CELL_W)
    Image.fromarray(repair(painted)).save(SOURCE / "cat_walk.png")


if __name__ == "__main__":
    main()
