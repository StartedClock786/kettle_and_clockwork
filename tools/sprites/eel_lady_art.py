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
flying net, painted close to her fingers, gets a row of its own below. And
`source/eel_seller_basket_painted.png` -> `source/eel_seller_basket.png`: the
basket she sets down was painted too small, so the one that stands on the ground
takes its place, behind her hands.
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

# The sheet on which she sets the basket down: 6 pictures, the last without it.
# Per picture: the left end and the top of the basket that replaces the painted
# one, how high it is (from above one looks deeper into it the lower it is), and
# loose boxes round the near hand and round the fingers on the back rim.
SET_HER = 340         # how high she is painted, standing
SET_BASKET = round(HEAD_BASKET * SET_HER / 176)
SET = [
    ((59, 6), 78, [(84, 26, 120, 84)], []),
    ((593, 90), 80, [(596, 114, 658, 160)], []),
    ((1019, 171), 84, [(1000, 192, 1070, 234)], [(1052, 168, 1124, 189)]),
    ((183, 626), 88, [(166, 640, 226, 684)], [(214, 622, 288, 647)]),
    ((613, 641), 92, [(596, 658, 657, 700)], [(642, 636, 717, 662)]),
]
# Where she stands on it, per picture (x, y), in the painted px of the sheet.
SET_FEET = [(146, 410), (562, 410), (978, 410), (146, 826), (562, 826), (978, 826)]
SET_FRAME = (96 * DETAIL, 64 * DETAIL)
# The lowest point of the basket in each picture, picture px over her feet; the
# strips with its front end there (SET_LOW in citizen_catch.gd).
SET_LOW = [168, 124, 80, 57, 48]
SET_RIM_HIGH = 24 * DETAIL
FEET = 60 * DETAIL
# The net alone (eel_net_parts.png): folded, as it lies in the basket, and
# hanging from its knot, as on the rack and in her hands. Widths and lengths in
# picture px.
FOLDED = 66
HANGING = 104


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


def skin(img):
    """Her hands: lighter and pinker than wicker, with their outline."""
    r, g, b = (img[..., i].astype(np.float32) for i in range(3))
    lit = (img[..., 3] > 127) & (r > 95) & (r - g > 26) & (b > g * 0.7)
    lab, n = nd.label(nd.binary_opening(nd.binary_closing(lit, iterations=1), iterations=1))
    sizes = nd.sum(lit, lab, range(1, n + 1))
    return nd.binary_dilation(np.isin(lab, 1 + np.where(sizes > 60)[0]), iterations=2)


def set_down(painted):
    """(the sheet with the bigger basket, and per picture only what is in front
    of the fish in it), all as big as [painted]."""
    x0, y0, x1, y1 = GROUND
    basket = np.asarray(Image.open(SOURCE / "eel_seller_catch.png").convert("RGBA"))[y0:y1, x0:x1]
    whole, fronts = Image.fromarray(painted), []
    for (left, top), high, near, far in SET:
        front = Image.new("RGBA", whole.size)
        fronts.append(front)
        size = (SET_BASKET, high)
        # Premultiplied, so no dark or light seam at its edge.
        new = sprite_cleanup.shrink_soft(basket, (x1 - x0) / SET_BASKET)
        new = np.asarray(Image.fromarray(new).resize(size, Image.LANCZOS))
        hands = np.zeros(painted.shape[:2], bool)
        behind = hands.copy()
        for boxes, mask in ((near, hands), (far, behind)):
            for a, b, c, d in boxes:
                mask[b:d, a:c] = skin(painted[b:d, a:c])
        layer = Image.new("RGBA", whole.size)
        layer.paste(Image.fromarray(new), (left, top))
        whole.alpha_composite(layer)
        cx, cy, a, b = GROUND_OPENING
        wide, tall = size[0] / (x1 - x0), high / (y1 - y0)
        part = new.copy()
        part[~in_front(new.shape, (cx - x0) * wide, (cy - y0) * tall, a * wide, b * tall)] = 0
        layer = Image.new("RGBA", whole.size)
        layer.paste(Image.fromarray(part), (left, top))
        front.alpha_composite(layer)
        for mask, on in ((behind, [whole]), (hands, [whole, front])):
            hand = painted.copy()
            hand[~mask] = 0
            for picture in on:
                picture.alpha_composite(Image.fromarray(hand))
    return np.array(whole), fronts


def set_strips():
    """state -> the front of the basket in each of the first 5 pictures, as wide
    as her own picture's frame, its lower edge SET_LOW over her feet."""
    painted = np.array(Image.open(SOURCE / "eel_seller_basket_painted.png").convert("RGBA"))
    _, fronts = set_down(painted)
    by = SET_HER / 176
    out = {}
    for i in range(len(SET)):
        x, y = SET_FEET[i]
        # A box of whole picture px round her, so nothing moves by a part of one.
        a, b = round(x - SET_FRAME[0] / 2 * by), round(y - FEET * by)
        box = fronts[i].crop((a, b, a + round(SET_FRAME[0] * by), b + round(SET_FRAME[1] * by)))
        small = sprite_cleanup.shrink_soft(np.asarray(box), by)
        frame = Image.new("RGBA", SET_FRAME)
        frame.paste(Image.fromarray(small), (0, 0))
        foot = FEET - SET_LOW[i]
        out[f"set_{i + 1}"] = frame.crop((0, foot - SET_RIM_HIGH, SET_FRAME[0], foot))
    return out


def net_parts():
    """Her net folded, and hanging with its knot in the middle, HANGING over the frame's foot."""
    sheet = np.asarray(Image.open(SOURCE / "eel_net_parts.png").convert("RGBA"))
    (folded, hanging), = sprite_cleanup.slice_sheet(sheet)
    out = {}
    for state, (x0, y0, x1, y1), by in (("folded", folded, (folded[2] - folded[0]) / FOLDED),
                                        ("hanging", hanging, (hanging[3] - hanging[1]) / HANGING)):
        small = sprite_cleanup.shrink_soft(sheet[y0:y1, x0:x1], by)
        frame = Image.new("RGBA", (FISH_FRAME, FISH_FRAME))
        middle = small.shape[1] // 2
        if state == "hanging":
            xs = np.where(small[:5, :, 3].max(0) > 127)[0]
            middle = int(xs[0] + xs[-1] + 1) // 2
        frame.paste(Image.fromarray(small), (FISH_FRAME // 2 - middle, FISH_FRAME - small.shape[0]))
        out[state] = frame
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
    out["eel_net_parts"] = net_parts()
    out["eel_seller_set_rim"] = set_strips()
    walks = people / "eel_seller_empty"
    out["eel_seller_rim"] = {"walk_" + way: head_rim(Image.open(walks / f"eel_seller_empty_walk_{way}.png"))
                             for way in WAYS}
    return out


def sources():
    return ["source/%s.png" % n for n in list(FISH) + ["eel_seller_catch", "eel_seller_net", "fish_held",
                                                      "eel_seller_basket_painted", "eel_net_parts"]]


def main():
    painted = np.array(Image.open(SOURCE / "fish_eel_painted.png").convert("RGBA"))
    Image.fromarray(repair_eel(painted)).save(SOURCE / "fish_eel.png")
    painted = np.array(Image.open(SOURCE / "eel_seller_net_painted.png").convert("RGBA"))
    Image.fromarray(part_net(painted)).save(SOURCE / "eel_seller_net.png")
    painted = np.array(Image.open(SOURCE / "eel_seller_basket_painted.png").convert("RGBA"))
    Image.fromarray(set_down(painted)[0]).save(SOURCE / "eel_seller_basket.png")


if __name__ == "__main__":
    main()
