#!/usr/bin/env python3
"""The parts of the eel lady's catch that are not figures (Eel Lady Plan,
part 1): the river fish, her basket on the ground, and the front of the basket
on her head, which hides the lower half of the fish that lie in it.

Used by build_art.py. The eel's painted sheet is repaired first:

    python3 tools/sprites/eel_lady_art.py

reads `source/fish_eel_painted.png` and writes `source/fish_eel.png`: its left
row is the right row flipped (both painted strides bent the same way), and it
is lighter, because the painted one was as dark as the river.
"""
from pathlib import Path

import numpy as np
from PIL import Image

import sprite_cleanup

SOURCE = Path(__file__).parent / "source"
DETAIL = 4
# How long each fish is, in picture px (Missing Art doc).
FISH = {"fish_eel": 104, "fish_trout": 72, "fish_roach": 44}
WAYS = ("right", "left", "up", "down")
FISH_FRAME = 32 * DETAIL
EEL_GAMMA = 0.62      # under 1 is lighter; the dark back gains the most

# The basket on her head, in picture px of the game's strips.
HEAD_BASKET = 97      # how wide it is
OPENING = (44.4, 7.1) # half the inner edge of its opening
OPENING_DOWN = 10.5   # from the basket's top to the middle of the opening
BASKET_DOWN = 38      # from its top to its lowest point
# The basket on the ground: where it is on the catch sheet, and its opening.
GROUND = (327, 1002, 537, 1111)
GROUND_OPENING = (432, 1040, 94, 27)
GROUND_FRAME = (32 * DETAIL, 16 * DETAIL)


def repair_eel(sheet):
    out = sheet.copy()
    rows = sprite_cleanup.slice_sheet(sheet)
    height = rows[2][0][1] - 190              # where the third row's band begins
    first, second = slice(0, 190), slice(190, height + 190)
    out[second] = 0
    band = sheet[first]
    for x0, y0, x1, y1 in rows[0]:
        out[190 + y0:190 + y1, x0:x1] = band[y0:y1, x0:x1][:, ::-1]
    # Every colour keeps its hue; only the near-black outline stays as it is.
    rgb = out[..., :3].astype(np.float32)
    light = rgb.max(2) / 255.0
    gain = np.maximum(light, 1e-3) ** (EEL_GAMMA - 1)
    gain = 1 + (gain - 1) * np.clip((light - 0.08) / 0.12, 0, 1)
    out[..., :3] = np.clip(rgb * gain[..., None], 0, 255).astype(np.uint8)
    out[out[..., 3] == 0] = 0
    return out


def in_front(shape, cx, cy, a, b):
    """True under the front edge of an opening: a half ellipse, and everything
    beside it from its middle down."""
    y, x = np.mgrid[0:shape[0], 0:shape[1]] + 0.5
    inside = np.clip(1 - ((x - cx) / a) ** 2, 0, None)
    return y >= cy + b * np.sqrt(inside)


def fish(name):
    """way -> a strip of 3 pictures, the fish's middle in the middle."""
    sheet = np.asarray(Image.open(SOURCE / f"{name}.png").convert("RGBA"))
    rows = sprite_cleanup.slice_sheet(sheet)
    x0, _, x1, _ = rows[0][0]
    scale = (x1 - x0) / FISH[name]
    out = {}
    for way, row in zip(WAYS, rows):
        frames = []
        for x0, y0, x1, y1 in row:
            small = sprite_cleanup.shrink_soft(sheet[y0:y1, x0:x1], scale)
            frame, clipped, _ = sprite_cleanup.place(small, FISH_FRAME, FISH_FRAME, 0, "center", DETAIL)
            assert not clipped, name
            frames.append(frame)
        out[way] = Image.fromarray(np.concatenate(frames, axis=1))
    return out


def ground_basket():
    """The whole basket, and only what is in front of the fish in it."""
    x0, y0, x1, y1 = GROUND
    sheet = np.asarray(Image.open(SOURCE / "eel_seller_catch.png").convert("RGBA"))
    crop = sheet[y0:y1, x0:x1]
    cx, cy, a, b = GROUND_OPENING
    front = crop.copy()
    front[~in_front(crop.shape, cx - x0, cy - y0, a, b)] = 0
    scale = (x1 - x0) / HEAD_BASKET
    out = {}
    for state, picture in (("idle", crop), ("front", front)):
        small = sprite_cleanup.shrink_soft(picture, scale)
        frame = Image.new("RGBA", GROUND_FRAME)
        frame.paste(Image.fromarray(small), ((GROUND_FRAME[0] - small.shape[1]) // 2,
                                             GROUND_FRAME[1] - small.shape[0]))
        out[state] = frame
    return out


def basket_spot(frame):
    """(middle, top) of the basket on her head in one picture of a strip."""
    solid = frame[..., 3] > 127
    top = int(np.where(solid.any(1))[0][0])
    xs = np.where(solid[top:top + 14].any(0))[0]
    return (xs[0] + xs[-1] + 1) / 2, top


def head_rim(strip):
    """A strip like [strip], but only the front of the basket on her head."""
    strip = np.asarray(strip)
    size = strip.shape[0]
    out = strip.copy()
    for i in range(strip.shape[1] // size):
        frame = out[:, i * size:(i + 1) * size]
        cx, top = basket_spot(frame)
        front = in_front(frame.shape, cx, top + OPENING_DOWN, *OPENING)
        front[top + BASKET_DOWN:] = False
        frame[~front] = 0
    return Image.fromarray(out)


def build(people):
    """name -> {state: picture} for assets/props. [people] is the folder with
    the figures' finished strips."""
    out = {}
    for name in FISH:
        out[name] = {"swim_" + way: strip for way, strip in fish(name).items()}
    out["eel_basket"] = ground_basket()
    walks = people / "eel_seller_empty"
    out["eel_seller_rim"] = {"walk_" + way: head_rim(Image.open(walks / f"eel_seller_empty_walk_{way}.png"))
                             for way in WAYS}
    return out


def sources():
    return ["source/%s.png" % n for n in list(FISH) + ["eel_seller_catch"]]


def main():
    painted = np.array(Image.open(SOURCE / "fish_eel_painted.png").convert("RGBA"))
    Image.fromarray(repair_eel(painted)).save(SOURCE / "fish_eel.png")


if __name__ == "__main__":
    main()
