#!/usr/bin/env python3
"""Signs, the camp gate, the Tally's chain, the drawbridge, the Goods Hoist and
the two boats of the Floodgate Wharf (Slice 5, chunk 5, task F), put together from
blocks. The quay's clutter is made of recipes: "things" in houses.json.

All sizes here are picture px, 2 to a world px. The scripts that show them say
the same sizes: Drawbridge, HoistArt, TallyChain, CampGateArch.
Used by build_art.py.
"""
from pathlib import Path

import numpy as np
from PIL import Image

import sprite_cleanup

SOURCE = Path(__file__).resolve().parent / "source"
DETAIL = 4
# The quay's planks in the ground atlas (ArtCatalog.TILES).
PLANKS = (0, 3 * 64, 4 * 2 * 64, 5 * 64)
# Each piece: its sheet and its box there (x, y, width, height).
ARROW = ("kit_posts", 38, 138, 271, 112)
MAP = ("kit_posts", 364, 80, 280, 226)
PAPER = ("kit_posts", 739, 63, 202, 260)
ROOF = ("kit_posts", 1032, 80, 287, 235)
CHAIN = ("kit_posts", 1144, 423, 65, 295)
HANGING = ("kit_posts", 44, 448, 249, 234)
BRACKET = ("kit_posts", 732, 461, 225, 227)
POST = ("kit_parts", 463, 418, 83, 299)
BEAM = ("kit_parts", 20, 155, 296, 71)
LANTERN = ("kit_details", 86, 442, 97, 222)
LEAF = ("drawbridge", 1071, 24, 159, 340)
GATE_POST = ("drawbridge", 45, 398, 279, 340)
IRON = ("drawbridge", 394, 547, 556, 43)
NOTICE = ("drawbridge", 1058, 464, 190, 210)
HOIST = {"idle": ("wharf_travel", 490, 442, 270, 373), "open": ("wharf_travel", 906, 442, 270, 373)}
STRAW = ("kit_goods", 326, 46, 212, 211)
CRATE = ("kit_goods", 39, 40, 210, 218)
BARREL = ("kit_goods", 642, 36, 155, 219)
SACK = ("kit_goods", 924, 39, 168, 213)
# Without the dark line at the cut sides, which would show at every joint.
BOW = ("kit_boats", 24, 86, 286, 262)
HULL = ("kit_boats", 364, 153, 281, 196)
# How far the bow stands up over the rail of the straight pieces.
BOW_UP = 262 - 196
# Frame width, height and ground line, in art px (ArtCatalog).
SIGN_FRAME, MAP_FRAME, NOTICE_FRAME, GATE_FRAME = (64, 48, 46), (56, 52, 50), (32, 48, 46), (160, 61, 59)
LEAF_FRAME, POST_FRAME, BOARD_FRAME, HOIST_FRAME = (44, 88, 86), (60, 72, 70), (48, 52, 50), (72, 96, 94)
CRATE_FRAME, BARGE_FRAME, SKIFF_FRAME = (44, 44, 42), (176, 72, 62), (64, 44, 36)
# One turn of the chain's pattern (two gear wheels), and of the iron chain's.
CHAIN_REPEAT = (6, 291)
IRON_REPEAT = (62, 474)
# In the straw crate's picture: the corners of its opening's front edge.
RIM = ((0, 46), (106, 98), (212, 46))
_sheets = {}


def piece(box, wide, high=None, flip=False, light=1.0):
    """The block in [box], [wide] px wide."""
    name, x, y, w, h = box
    if name not in _sheets:
        _sheets[name] = Image.open(SOURCE / (name + ".png")).convert("RGBA")
    one = np.asarray(_sheets[name].crop((x, y, x + w, y + h))).copy()
    one[..., :3] = (one[..., :3] * light).clip(0, 255).astype(np.uint8)
    high = high or round(h * wide / w)
    out = Image.fromarray(sprite_cleanup.shrink_soft(one, max(1.0, min(w / wide, h / high))))
    if out.size != (wide, high):
        out = out.convert("RGBa").resize((wide, high), Image.LANCZOS).convert("RGBA")
    return out.transpose(Image.FLIP_LEFT_RIGHT) if flip else out


class Picture:
    """A frame to lay blocks in, measured from the middle of its ground line."""

    def __init__(self, frame):
        w, h, self.feet = (n * DETAIL for n in frame)
        self.img = Image.new("RGBA", (w, h))

    def put(self, one, x, y=0):
        """[one] with the middle of its lower edge at [x], [y] px up."""
        at = (round(self.img.width / 2 + x - one.width / 2), round(self.feet - y - one.height))
        layer = Image.new("RGBA", self.img.size)
        layer.paste(one, at)
        self.img.alpha_composite(layer)
        return self


def post(high, wide=26):
    """A post of any height: the block's upper end on a plain length of it."""
    whole = piece(POST, wide)
    out = Image.new("RGBA", (wide, high))
    out.paste(whole.crop((0, whole.height - min(high, whole.height), wide, whole.height)), (0, max(0, high - whole.height)))
    if high > whole.height:
        out.paste(whole.crop((0, 0, wide, high - whole.height + 6)), (0, 0))
    return out


def signposts():
    """Its boards point where the way goes; "closed" is the Briar's blank one."""
    out = {}
    for state, boards in {"right": [(34, 92, False)], "left": [(-34, 92, True)],
                          "both": [(24, 98, False), (-24, 54, True)], "twin": [(34, 98, False), (34, 54, False)]}.items():
        sign = Picture(SIGN_FRAME).put(post(160), 0)
        for x, y, flip in boards:
            sign.put(piece(ARROW, 116, flip=flip), x, y)
        out[state] = sign.img
    closed = Picture(SIGN_FRAME)
    for side in (-1, 1):
        closed.put(post(160), side * 66)
    closed.put(piece(HANGING, 122), 0, 36).put(piece(BEAM, 168, 26), 0, 140)
    out["closed"] = closed.img
    return out


def map_post():
    out = Picture(MAP_FRAME)
    for side in (-1, 1):
        out.put(post(176), side * 70)
    return out.put(piece(MAP, 168), 0, 46).img


def notice_post():
    out = Picture(NOTICE_FRAME).put(post(140), 0)
    out.put(piece(ROOF, 118), 0, 86)
    return out.put(piece(PAPER, 76), 0, 34).img


def camp_gate():
    """Two posts beside the road (256 world px), a beam over it, and a board."""
    out = Picture(GATE_FRAME)
    high, reach = 236, 282
    for side in (-1, 1):
        out.put(post(high, 44), side * reach)
    for i in (-1, 0, 1):
        out.put(piece(BEAM, 206, 44), i * 200, high - 44)
    for side in (-1, 1):
        out.put(piece(BRACKET, 96, flip=side > 0), side * (reach - 26), high - 96)
        out.put(piece(LANTERN, 40), side * 150, high - 44 - 84)
    return out.put(piece(HANGING, 170), 0, high - 44 - 146).img


def leaf():
    return Picture(LEAF_FRAME).put(piece(LEAF, 152), 0).img


def gate_post():
    return Picture(POST_FRAME).put(piece(GATE_POST, 222), 0).img


def notice():
    """The foreclosure's board on two posts."""
    out = Picture(BOARD_FRAME)
    for side in (-1, 1):
        out.put(post(110, 20), side * 52)
    return out.put(piece(NOTICE, 160, 150), 0, 44).img


def hoist():
    return {state: Picture(HOIST_FRAME).put(piece(box, 264), 0).img for state, box in HOIST.items()}


def hoist_crate():
    """The open crate one rides in, and its front, which hides the rider's legs."""
    wide = 160
    whole = piece(STRAW, wide)
    by = wide / STRAW[3]
    a = np.array(whole)
    x = np.arange(a.shape[1])
    edge = np.interp(x, [p[0] * by for p in RIM], [p[1] * by for p in RIM])
    a[..., 3] = np.where(np.arange(a.shape[0])[:, None] < edge[None, :], 0, a[..., 3])
    return {"idle": Picture(CRATE_FRAME).put(whole, 0).img,
            "front": Picture(CRATE_FRAME).put(Image.fromarray(a), 0).img}


def _noise(n, blur, seed):
    line = np.random.default_rng(seed).random(n + 8 * blur)
    k = np.exp(-0.5 * (np.arange(-3 * blur, 3 * blur + 1) / blur) ** 2)
    line = np.convolve(line, k / k.sum(), "same")[4 * blur:4 * blur + n]
    return (line - line.min()) / (line.max() - line.min())


def _in_water(img, line, deep, seed):
    """Under [line] the picture goes down into the river: darker, bluer, gone
    [deep] px further down; a ragged pale rim where the water touches it."""
    a = np.array(img).astype(np.float32)
    edge = line + 5 * _noise(a.shape[1], 9, seed)
    under = np.arange(a.shape[0])[:, None] - edge[None, :]
    wet = np.clip(under / 5, 0, 1)[..., None]
    a[..., :3] = a[..., :3] * (1 - wet) + (a[..., :3] * 0.45 + np.array([18, 44, 46]) * 0.6) * wet
    a[..., 3] *= np.clip(1 - under / deep, 0, 1) * np.where(under > 0, 0.8, 1)
    solid = np.array(img)[..., 3] > 200
    rim = np.clip(1 - np.abs(under - 1) / 2.4, 0, 1) * solid * (0.35 + 0.45 * _noise(a.shape[1], 14, seed + 1))
    a = a * (1 - rim[..., None]) + np.array([150, 178, 168, 255]) * rim[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def _hull(wide, middles):
    """A dark hull with two bows and [middles] plain pieces, [wide] px each. The
    painted right end has half a tin patch on it, so the left one is turned."""
    by = wide / HULL[3]
    high, up = round(HULL[4] * by), round(BOW_UP * by)
    out = Image.new("RGBA", (wide * (middles + 2), high + up))
    out.paste(piece(BOW, wide, high + up), (0, 0))
    for i in range(middles):
        out.paste(piece(HULL, wide, high, flip=i % 2 == 1), (wide * (i + 1), up))
    out.paste(piece(BOW, wide, high + up, flip=True), (wide * (middles + 1), 0))
    return out, high, up


def _deck(hull, high, up, back, boards, room=0):
    """What one sees over the rail of [hull]: the deck and the far side, which
    leaves the near one at the two bows and is [back] px further up in the middle.
    [room] more px over it."""
    a = np.array(hull)
    solid = a[..., 3] > 127
    first, last = np.where(solid.any(0))[0][[0, -1]]
    w, h = hull.width, hull.height + back + room
    wood = np.array(boards.resize((boards.width // 2, boards.height // 2), Image.LANCZOS).convert("RGB"))
    out = np.zeros((h, w, 4), np.uint8)
    tops = np.convolve(np.pad(solid.argmax(0)[first + 22:last - 21], 9, "edge"), np.ones(19) / 19, "valid")
    for x in range(first + 22, last - 21):
        near = round(tops[x - first - 22]) + back + room
        u = 2 * (x - first) / (last - first) - 1
        far = near - round(back * (1 - abs(u) ** 2.6) ** 0.7)
        column = a[near - back - room + 2:near - back - room + 46, x, :3] * np.float32(0.62)
        side = min(14 + round(18 * (near - far) / back), near + 10 - far)
        rows = np.arange(far + side, near + 10)
        light = 0.72 + 0.35 * np.clip((rows - far) / back, 0, 1)
        out[rows, x, :3] = (wood[rows % wood.shape[0], x % wood.shape[1]] * light[:, None]).clip(0, 255)
        out[far:far + side, x, :3] = column[:side]
        out[far:near + 10, x, 3] = 255
    return Image.fromarray(out)


def barge(boards):
    """A freight barge, whole and loaded, moored: two bows, two pieces between."""
    hull, high, up = _hull(160, 2)
    back, room = 40, 60
    ship = _deck(hull, high, up, back, boards, room)
    line = room + back + up + 14        # the cargo's ground line on deck
    for box, x, y, wide in ((CRATE, 200, 6, 84), (CRATE, 282, 2, 84), (CRATE, 242, 50, 78), (BARREL, 350, 8, 54),
                            (BARREL, 400, 0, 54), (SACK, 448, 6, 56), (SACK, 486, 0, 50)):
        one = piece(box, wide, light=0.94)
        ship.alpha_composite(one, (x - wide // 2, line - y - one.height))
    ship.alpha_composite(hull, (0, back + room))
    return ship, ship.height


def boats(boards):
    ship, foot = barge(boards)
    w, h, feet = (n * DETAIL for n in BARGE_FRAME)
    out = Image.new("RGBA", (w, h))
    sunk = 34                    # how deep the hull lies in the water
    out.alpha_composite(ship, ((w - ship.width) // 2, feet + sunk - foot))
    out = _in_water(out, feet - 4, sunk, 11)

    hull, high, up = _hull(104, 0)
    skiff = _deck(hull, high, up, 26, boards)
    skiff.alpha_composite(hull, (0, 26))
    around = Image.new("RGBA", (skiff.width + 80, skiff.width + 80))
    around.paste(skiff, (40, (around.height - skiff.height) // 2))
    around = around.rotate(-19, resample=Image.BICUBIC)
    w, h, feet = (n * DETAIL for n in SKIFF_FRAME)
    small = Image.new("RGBA", (w, h))
    small.alpha_composite(around.crop(((around.width - w) // 2, around.height // 2 - feet + 8,
                                       (around.width + w) // 2, around.height // 2 - feet + 8 + h)))
    return {"moored_barge": out, "sunk_skiff": _in_water(small, feet - 4, 30, 12)}


def repeating(box, cut, wide, along):
    """The stretch of a chain between [cut] = (from, to), shrunk between two copies
    of itself so that its ends still meet, [wide] px across."""
    name, x, y, w, h = box
    sheet = Image.open(SOURCE / (name + ".png")).convert("RGBA")
    a, b = cut
    one = sheet.crop((x, y + a, x + w, y + b) if along == "y" else (x + a, y, x + b, y + h))
    if along == "x":
        one = one.transpose(Image.ROTATE_90)
    three = Image.new("RGBA", (one.width, one.height * 3))
    for i in range(3):
        three.paste(one, (0, i * one.height))
    high = round(one.height * wide / one.width)
    three = three.convert("RGBa").resize((wide, high * 3), Image.LANCZOS).convert("RGBA")
    return three.crop((0, high, wide, 2 * high))


def tiles(planks):
    """What repeats, for assets/tiles. [planks] is the quay's band of planks."""
    boards = planks.rotate(90, expand=True).crop((0, 0, planks.height, planks.width))
    return {"tally_chain": repeating(CHAIN, CHAIN_REPEAT, 40, "y"),
            "iron_chain": repeating(IRON, IRON_REPEAT, 20, "x"),
            "drawbridge_deck": boards, "drawbridge_beam": piece(BEAM, 176, 42)}


def build(planks):
    """(name -> picture, name -> state -> picture) for assets/props."""
    pictures = {"map_post": map_post(), "notice_post": notice_post(), "camp_gate_arch": camp_gate(),
                "drawbridge_leaf": leaf(), "drawbridge_post": gate_post(), "drawbridge_notice": notice()}
    pictures.update(boats(planks))
    return pictures, {"signpost": signposts(), "goods_hoist": hoist(), "hoist_crate": hoist_crate()}


def sources():
    return ["source/%s.png" % n for n in ("kit_posts", "kit_parts", "kit_details", "kit_goods", "kit_boats",
                                          "drawbridge", "wharf_travel")]
