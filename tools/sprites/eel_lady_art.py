#!/usr/bin/env python3
"""The parts of the eel lady's catch that are not figures (Eel Lady Plan,
part 1): the river fish, the same fish hanging in her hands, her basket on the ground, and the front of the basket
on her head, which hides the lower half of the fish that lie in it; and (part 2)
her net in the air.

Used by build_art.py. Two painted sheets are prepared first:

    python3 tools/sprites/eel_lady_art.py

reads `source/fish_eel_painted.png` and writes `source/fish_eel.png`: its left
row is the right row flipped (both painted strides bent the same way), and it
is lighter, because the painted one was as dark as the river. It also reads
`source/eel_seller_net_painted.png` and writes `source/eel_seller_net.png`: the
flying net, painted close to her fingers, gets a row of its own below.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import sprite_cleanup

SOURCE = Path(__file__).parent / "source"
DETAIL = 4
# How long each fish is, in picture px. The game makes each one a little smaller
# or bigger (RiverFish.SIZES); the lengths are also in citizen_catch.gd.
FISH = {"fish_eel": 104, "fish_trout": 96, "fish_roach": 44}
WAYS = ("right", "left", "up", "down")
FISH_FRAME = 32 * DETAIL
# The fish out of the water (fish_held.png), a row each: where she grips them,
# as a share of their length, and where that is in the frame.
HELD = ("fish_eel", "fish_trout", "fish_roach")
GRIP = 0.2
GRIP_AT = (64, 40)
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
# The net sheet: where picture 3 is, with her and the net, how high she is there
# (standing, picture 1), and how much of that the game shows.
THROW = (740, 30, 1248, 420)
NET_HER = 349
NET_STANDS = 176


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


def part_net(sheet):
    """The painted net sheet with the flying net moved to a row below."""
    x0, y0, x1, y1 = THROW
    box = sheet[y0:y1, x0:x1]
    lab, n = nd.label(box[..., 3] >= 64)
    sizes = nd.sum(box[..., 3] >= 64, lab, range(1, n + 1))
    her = 1 + int(np.argmax(sizes))
    # Soft edges go with whatever is nearest.
    near = nd.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
    hers = lab[tuple(near)] == her
    net, woman = box.copy(), box.copy()
    net[hers] = 0
    woman[~hers] = 0
    out = np.zeros((sheet.shape[0] + y1 - y0, sheet.shape[1], 4), np.uint8)
    out[:sheet.shape[0]] = sheet
    out[y0:y1, x0:x1] = woman
    out[sheet.shape[0]:, x0:x1] = net
    out[out[..., 3] == 0] = 0
    return out


def flying_net():
    """The net alone, in the middle of its frame, at her scale."""
    sheet = np.asarray(Image.open(SOURCE / "eel_seller_net.png").convert("RGBA"))
    x0, y0, x1, y1 = sprite_cleanup.slice_sheet(sheet)[2][0]
    small = sprite_cleanup.shrink_soft(sheet[y0:y1, x0:x1], NET_HER / NET_STANDS)
    frame, clipped, _ = sprite_cleanup.place(small, FISH_FRAME, FISH_FRAME, 0, "center", DETAIL)
    assert not clipped
    return Image.fromarray(frame)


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


def held(name):
    """3 pictures: hanging, and struggling to either side. The place where she
    grips the fish is the same in all of them."""
    sheet = np.asarray(Image.open(SOURCE / "fish_held.png").convert("RGBA"))
    row = sprite_cleanup.slice_sheet(sheet)[HELD.index(name)]
    long = row[0][3] - row[0][1]
    out = Image.new("RGBA", (3 * FISH_FRAME, FISH_FRAME))
    for i, (x0, y0, x1, y1) in enumerate(row):
        small = sprite_cleanup.shrink_soft(sheet[y0:y1, x0:x1], long / FISH[name])
        down = round(GRIP * FISH[name])
        xs = np.where(small[down - 1:down + 2, :, 3].max(0) > 127)[0]
        at = (i * FISH_FRAME + GRIP_AT[0] - round((xs[0] + xs[-1] + 1) / 2), GRIP_AT[1] - down)
        assert at[0] >= i * FISH_FRAME and at[0] + small.shape[1] <= (i + 1) * FISH_FRAME, name
        out.paste(Image.fromarray(small), at)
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
        out[name]["held"] = held(name)
    out["eel_basket"] = ground_basket()
    out["eel_net"] = {"idle": flying_net()}
    walks = people / "eel_seller_empty"
    out["eel_seller_rim"] = {"walk_" + way: head_rim(Image.open(walks / f"eel_seller_empty_walk_{way}.png"))
                             for way in WAYS}
    return out


def sources():
    return ["source/%s.png" % n for n in list(FISH) + ["eel_seller_catch", "eel_seller_net", "fish_held"]]


def main():
    painted = np.array(Image.open(SOURCE / "fish_eel_painted.png").convert("RGBA"))
    Image.fromarray(repair_eel(painted)).save(SOURCE / "fish_eel.png")
    painted = np.array(Image.open(SOURCE / "eel_seller_net_painted.png").convert("RGBA"))
    Image.fromarray(part_net(painted)).save(SOURCE / "eel_seller_net.png")


if __name__ == "__main__":
    main()
