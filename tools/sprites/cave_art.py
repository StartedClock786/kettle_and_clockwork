#!/usr/bin/env python3
"""
cave_art.py - the forgotten cave behind the Great Falls and the mill wheel over it,
put together from building blocks (user, 29 Dec 2026: kits, never one whole picture).

  python3 tools/sprites/cave_art.py out/     looks at them all

From kit_cave.png (the cave mouth, 3 blocks wide and 2 high), kit_overgrown.png (bars
and what grew over them), kit_gaol.png (what its one inmate left in 200 years) and
kit_mill.png. All places are in picture px of the falls' frame: 1024 x 456, its middle
on the gaol's door at x 3200, its top at world y 6232, 2 px to a world px.

- great_falls_rock: the cave with its back wall, floor and what hangs there.
- great_falls_bars: what stands before someone in it: bars, door, moss and the arch.
- falls_chair, falls_candle, falls_cup (assets/tiles): his things, while he is there.
- mill_wheel (four quarters), mill_hub, mill_stand, mill_shoe and mill_lever (the
  brake, turned so that the Miller reaches it; both have their pivot in the middle),
  mill_post (assets/tiles).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance
from scipy import ndimage as nd

import cliff_art

SOURCE = Path(__file__).resolve().parent / "source"
CAVE, OVER, GAOL, MILL = "kit_cave.png", "kit_overgrown.png", "kit_gaol.png", "kit_mill.png"
FRAME = (1024, 456)
BLOCK = 192
LEFT, MIDDLE, RIGHT = 224, 416, 608     # the three columns
FOOT = 328                              # the bars' ground line, world y 6396
LAP = 14                                # the lower row melts into the upper one
SHORE = (326, 356)                      # here the floor runs out into the pool

# Every piece by its box on the sheet.
_COL, _ROW = (41, 376, 710, 1045), (75, 423)
BARS, BROKEN, DOOR = (42, 42, 299, 299), (376, 42, 634, 299), (756, 53, 931, 298)
MOSS, STRAND, ROOTS, LIME = (42, 378, 299, 556), (422, 378, 589, 569), (769, 378, 905, 581), (1045, 378, 1302, 527)
CUSHION, SIGN, HEAP, FERN = (42, 627, 299, 705), (407, 586, 603, 715), (713, 638, 961, 711), (1087, 589, 1259, 713)
TALLY, SEAL, CHAIN, SHELF = (44, 119, 294, 290), (396, 96, 613, 313), (820, 75, 860, 333), (1047, 175, 1304, 234)
CHAIR, CRAVAT, CANDLE, PAPER = (103, 438, 236, 674), (452, 435, 557, 677), (777, 435, 902, 676), (1093, 443, 1256, 679)
TABLE, CUP = (591, 472, 753, 666), (853, 504, 1027, 635)    # kit_details
QUARTER, HUB, STAND, BRAKE = (72, 20, 345, 288), (482, 61, 670, 248), (804, 315, 1116, 573), (50, 613, 336, 831)


PIVOT, BRAKE_TURN = (123, 99), 30       # the brake's bolt, and what turns its bar level
POST = (461, 417, 548, 717)             # kit_parts: the thick timber post


def _open(name):
    return Image.open(SOURCE / name).convert("RGBA")


def _piece(sheet, box, scale, flip=False, light=1.0):
    one = sheet.crop(box)
    one = cliff_art._resize(one, (max(1, round(one.width * scale)), max(1, round(one.height * scale))))
    if flip:
        one = one.transpose(Image.FLIP_LEFT_RIGHT)
    return ImageEnhance.Brightness(one).enhance(light) if light != 1.0 else one


def _block(sheet, col, row):
    x, y = _COL[col], _ROW[row]
    return cliff_art._resize(sheet.crop((x + 1, y + 1, x + 257, y + 257)), (BLOCK, BLOCK))


def _soft(img, left=0, right=0, top=0):
    """Its sides melt into what lies under it."""
    a = np.array(img).astype(np.float32)
    x = np.arange(a.shape[1]) + 0.5
    if left:
        a[..., 3] *= np.clip(x / left, 0, 1)[None, :]
    if right:
        a[..., 3] *= np.clip((a.shape[1] - x) / right, 0, 1)[None, :]
    if top:
        a[..., 3] *= np.clip((np.arange(len(a)) + 0.5) / top, 0, 1)[:, None]
    return Image.fromarray(a.astype(np.uint8))


def _noise(size, blur, seed):
    n = nd.gaussian_filter(np.random.default_rng(seed).normal(0, 1, (size[1], size[0])), blur, mode="wrap")
    return n / np.abs(n).max()


def _shadow(img, at, one, down=5, blur=4, dark=0.6):
    """[one] on [img], with its shadow on what is behind it."""
    a = np.zeros((img.height, img.width), np.float32)
    layer = Image.new("RGBA", img.size)
    layer.paste(one, at)
    a = nd.gaussian_filter(nd.shift(np.array(layer)[..., 3] / 255.0, (down, down), order=0), blur) * dark
    under = np.zeros((img.height, img.width, 4), np.uint8)
    under[..., 3] = np.minimum(a * 255, np.array(img)[..., 3]).astype(np.uint8)
    img.alpha_composite(Image.fromarray(under))
    img.alpha_composite(layer)


def arch(cave):
    """The mouth of the cave, open in the middle."""
    out = Image.new("RGBA", FRAME)
    for one, at in ((_soft(_block(cave, 0, 0), left=26), (LEFT, 0)), (_block(cave, 1, 0), (MIDDLE, 0)),
                    (_soft(_block(cave, 3, 0), right=26), (RIGHT, 0)), (_soft(_block(cave, 0, 1), left=26, top=LAP), (LEFT, BLOCK - LAP)),
                    (_soft(_block(cave, 1, 1), right=26, top=LAP), (RIGHT, BLOCK - LAP))):
        out.alpha_composite(one, at)
    return out


def inside(cave, gaol):
    """Back wall and floor, and what he left there."""
    out = Image.new("RGBA", FRAME)
    wall, foot = _block(cave, 2, 1), _block(cave, 3, 1)
    for x in (LEFT + 40, LEFT + 40 + BLOCK, LEFT + 40 + 2 * BLOCK):
        out.alpha_composite(wall.crop((0, 0, min(BLOCK, FRAME[0] - x), BLOCK)), (x, 10))
    plain = foot.crop((0, 0, 118, BLOCK))
    down = BLOCK - LAP
    for x in (400, 512):
        out.alpha_composite(plain, (x, down))
    out.alpha_composite(_soft(foot.transpose(Image.FLIP_LEFT_RIGHT), right=20, top=30), (268, down))
    out.alpha_composite(_soft(foot, left=20, top=30), (564, down))
    # Deep inside it is nearly black; the daylight reaches the floor.
    a = np.array(out).astype(np.float32)
    y = np.arange(FRAME[1])[:, None]
    x = np.arange(FRAME[0])[None, :]
    a[..., 3] *= (x > 262) & (x < 768)         # only behind the mouth
    a[..., :3] *= np.interp(y, (60, 190, 300, 384), (0.30, 0.55, 0.80, 1.0))[..., None]
    out = Image.fromarray(a.astype(np.uint8))
    for box, scale, at, light in ((TALLY, 0.52, (318, 168), 0.62), (SHELF, 0.46, (594, 186), 0.72), (PAPER, 0.27, (662, 222), 0.66),
                                  (CRAVAT, 0.26, (612, 222), 0.74), (CHAIN, 0.5, (446, 74), 0.6)):
        _shadow(out, at, _piece(gaol, box, scale, light=light))
    return out


def _shore(img):
    """The floor runs out raggedly under the pool."""
    a = np.array(img)
    row = np.arange(FRAME[1])[:, None] + 16 * _noise(FRAME, 9, 71)
    a[..., 3] = (a[..., 3] * np.clip((SHORE[1] - row) / (SHORE[1] - SHORE[0]), 0, 1)).astype(np.uint8)
    # The brink over the cave is broken stone, not a line.
    ragged = 15 + 17 * _noise(FRAME, 11, 72) + 6 * _noise(FRAME, 3, 73)
    a[..., 3] = (a[..., 3] * np.clip((np.arange(FRAME[1])[:, None] - ragged) / 7, 0, 1)).astype(np.uint8)
    return Image.fromarray(a)


def cave_pictures():
    cave, over, gaol = _open(CAVE), _open(OVER), _open(GAOL)
    mouth = arch(cave)
    # Cliff on both sides, as it is beside the falls (CliffFace), melting into that.
    rock = Image.new("RGBA", FRAME)
    kinds = cliff_art.stretches()
    skip = (6232 - 6200) * 2
    rock.alpha_composite(_soft(kinds["tall"], left=40).crop((0, skip, cliff_art.BLOCK, cliff_art.HIGH)), (72, 0))
    rock.alpha_composite(_soft(kinds["plain"], right=40).crop((0, skip, cliff_art.BLOCK, cliff_art.HIGH)), (760, 0))
    rock.alpha_composite(inside(cave, gaol))

    front = Image.new("RGBA", FRAME)
    for box, at in (((159, 42, 299, 299), 300), ((420, 42, 570, 299), 590)):
        one = _piece(over, box, 1.0, light=0.82)
        front.alpha_composite(one, (at, FOOT - one.height))
    door = _piece(over, DOOR, 1.0, light=0.92)
    front.alpha_composite(door, (428, FOOT - door.height))
    # What hangs from the arch hides where it grows behind the stones.
    for box, scale, at, flip, light in ((LIME, 0.62, (560, 66), False, 0.62), (ROOTS, 0.72, (648, 70), False, 0.8),
                                        (MOSS, 0.86, (286, 62), False, 0.85), (STRAND, 0.74, (566, 60), True, 0.8),
                                        (STRAND, 0.6, (650, 92), False, 0.72)):
        _shadow(front, at, _piece(over, box, scale, flip, light), 4, 3, 0.7)
    _shadow(front, (0, 0), _shore(mouth), 8, 7, 0.8)
    # Nothing of the front stands before its own line.
    a = np.array(front)
    a[FOOT:, :, 3] = 0
    front = Image.fromarray(a)
    for box, scale, at, flip in ((HEAP, 0.62, (590, FOOT - 38), False), (SIGN, 0.56, (612, FOOT - 74), False),
                                 (FERN, 0.6, (296, FOOT - 70), False), (HEAP, 0.5, (330, FOOT - 28), True)):
        _shadow(front, at, _piece(over, box, scale, flip, 0.88), 3, 3, 0.7)
    seal = _piece(gaol, SEAL, 0.40, light=0.86)
    _shadow(front, (512 - seal.width // 2, 6), seal, 4, 3, 0.8)
    for at, flip in ((306, False), (482, True)):
        front.alpha_composite(_piece(over, CUSHION, 0.82, flip, 0.8), (at, 0))

    rock.alpha_composite(mouth)
    return {"great_falls_rock": _shore(rock), "great_falls_bars": front}


def wheel(mill):
    """Four quarters make the wheel."""
    one = mill.crop(QUARTER)
    r = max(one.size)
    q = Image.new("RGBA", (r, r))
    q.paste(one, (0, r - one.height))
    out = Image.new("RGBA", (2 * r, 2 * r))
    for turn, at in ((0, (r, 0)), (1, (0, 0)), (2, (0, r)), (3, (r, r))):
        out.alpha_composite(Image.fromarray(np.rot90(np.array(q), turn).copy()), at)
    return cliff_art._resize(out, (328, 328))


def brake(mill):
    """The shoe that grips the wheel's right side, and the lever that pulls it."""
    one = mill.crop(BRAKE)
    side = 2 * max(one.size)
    around = Image.new("RGBA", (side, side))
    around.paste(one, (side // 2 - PIVOT[0], side // 2 - PIVOT[1]))
    around = around.rotate(-BRAKE_TURN, resample=Image.BICUBIC)
    a = np.array(around)
    x = np.arange(side)[None, :] - side / 2
    y = np.arange(side)[:, None] - side / 2
    # The bar runs level to the right from the bolt; the bolt belongs to the shoe.
    bar = (x > 14) & (np.abs(y) < 24)
    out = {}
    for name, mask in (("mill_shoe", ~bar), ("mill_lever", bar | ((x > 0) & (np.abs(y) < 9)))):
        part = a.copy()
        part[..., 3] = part[..., 3] * mask
        out[name] = cliff_art._resize(Image.fromarray(part), (round(side * 0.52), round(side * 0.52)))
    return out


def small_pictures():
    gaol, mill = _open(GAOL), _open(MILL)
    return {
        "falls_chair": _piece(gaol, CHAIR, 0.50, light=0.85), "falls_candle": _piece(gaol, CANDLE, 0.20),
        "falls_table": _piece(_open("kit_details.png"), TABLE, 0.44, light=0.85),
        "falls_cup": _piece(_open("kit_details.png"), CUP, 0.14),
        "mill_wheel": wheel(mill), "mill_hub": _piece(mill, HUB, 0.36),
        "mill_stand": _piece(mill, STAND, 0.72), **brake(mill),
        "mill_post": _piece(_open("kit_parts.png"), POST, 0.56),
    }


def sources():
    return ["source/" + n for n in (CAVE, OVER, GAOL, MILL, "kit_parts.png", "kit_details.png")]


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    for pictures in (cave_pictures(), small_pictures()):
        for name, picture in pictures.items():
            picture.save(to / (name + ".png"))
            print(name, picture.size)
