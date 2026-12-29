#!/usr/bin/env python3
"""
falls_art.py - the Great Falls (Slice 5 chunk 5, task E) from the two painted
sheets great_falls_rock.png and great_falls_water.png.

  python3 tools/sprites/falls_art.py out/     looks at them all

Rock (ArtCatalog, frame 256 x 114 art px, its top at world y 6232, its middle on
the gaol's door at x 3200):
- great_falls_rock: all of it, cut along its own painted cracks: as wide as it is
  where it grows out of the wall, narrow at the basin. What reaches past the water
  is solid ([FallsCurtain] FLANKS). Open at the bottom where the channel
  (river.gdshader) runs out of the basin.
- great_falls_bars, great_falls_bars_left: only what stands in front of someone
  in the alcove, with holes between the bars. The left bars stand further back,
  on the ledge, so they are a picture of their own.

Water (assets/tiles, 2 picture px to a world px, drawn by falls.gdshader):
- falls_sheet: falling water that repeats from top to bottom.
- falls_lip: where it comes over the edge.
- falls_foam: the foot of the falls.
- falls_trickles: the three thin trickles left when the falls are dry.
- falls_small: the little waterfall on a wall.
- falls_ground, falls_small_ground: what lies around them on the ground: shadow,
  wet planks, puddles, loose stones, and the bed of the stream above.
- falls_pond: the water of that stream.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
ROCK, WATER = "great_falls_rock.png", "great_falls_water.png"

# --- the rock: sheet px to picture px, and the part of the sheet in the frame ---
ROCK_SCALE = 0.85
FRAME = (256 * 4, 114 * 4)
MIDDLE, TOP = 672, 114                  # the door's middle, the frame's upper edge
# The rock's outline where it is cut, along the painted cracks, in sheet px; and
# the way out of the basin.
SILHOUETTE = [(60, 100), (1280, 100), (1280, 258), (1246, 263), (1222, 292), (1214, 330), (1206, 372),
              (1210, 418), (1192, 452), (1160, 487), (1150, 512), (1131, 543), (1112, 556), (1098, 578),
              (1113, 592), (1121, 610), (1119, 660), (326, 660), (325, 612), (341, 589), (318, 583),
              (300, 566), (258, 566), (240, 552), (222, 556), (212, 532), (198, 505), (190, 476),
              (176, 462), (182, 432), (172, 405), (184, 372), (176, 345), (160, 322), (150, 300),
              (122, 288), (98, 262), (60, 258)]
OUTLET = [(616, 670), (617, 628), (612, 604), (622, 591), (650, 586), (690, 587), (720, 590), (732, 603),
          (727, 626), (729, 670)]
# Single stones on the sheet, each by its outline.
STONES = [
    [(253, 424), (262, 409), (275, 407), (292, 414), (300, 427), (292, 432), (262, 432)],
    [(244, 557), (250, 540), (262, 534), (280, 537), (299, 554), (290, 561), (262, 562)],
    [(411, 538), (420, 526), (433, 520), (449, 528), (459, 541), (448, 545), (420, 544)],
    [(952, 531), (961, 517), (984, 507), (1004, 510), (1018, 531), (1002, 538), (968, 539)],
    [(916, 497), (924, 480), (944, 468), (953, 470), (951, 494), (944, 505), (922, 503)],
    [(204, 366), (206, 354), (222, 351), (240, 359), (262, 371), (268, 392), (277, 418), (246, 427), (190, 424), (190, 398)],
]
BARS_FOOT, LEFT_BARS_FOOT, LEFT_BARS_END = 498, 412, 504    # sheet px

# The bars, measured on the sheet: x middle, half width, y from, y to.
_POSTS = [(610.5, 7, 215, 499), (733.5, 7, 200, 499),
          (622, 5, 291, 497), (722, 5, 291, 497)]
_LEFT = [(418, 5, 230, 412), (442, 5, 230, 412), (466, 5, 230, 412), (490, 5, 220, 412)]
_LONG = [(x, 5, 200, 497) for x in (514, 537.5, 561.5, 585.5, 758.5, 782.5, 806.5, 830, 854, 878, 901, 925)]
_SHORT = [(x, 5, 200, 282) for x in (635.5, 660, 683.5, 708)] \
    + [(x, 5, 291, 497) for x in (641, 661.5, 682.5, 703.5)]
# Rails and the lock: x from, x to, y from, y to.
_RAILS = [(408, 930, 278, 291), (491, 942, 448, 461), (617, 727, 291, 300), (617, 727, 328, 339),
          (617, 727, 388, 399), (617, 727, 448, 461), (617, 727, 483, 497),
          (698, 742, 380, 408), (606, 627, 320, 346), (606, 627, 440, 468)]
# The opening of the alcove, inside which only the bars are in front.
_ARCH = [(408, 412), (408, 268), (440, 246), (490, 226), (540, 216), (605, 211), (710, 201),
         (765, 206), (820, 222), (870, 233), (905, 249), (934, 286), (936, 497), (504, 497), (504, 412)]


def _clean(img, least):
    """Hard specks from the generator go; soft edges and drops stay."""
    a = np.array(img.convert("RGBA"))
    blobs, n = nd.label(a[..., 3] >= 128, np.ones((3, 3)))
    size = nd.sum(np.ones_like(blobs), blobs, np.arange(n + 1))
    keep = nd.binary_dilation((size >= least)[blobs] & (blobs > 0))
    a[~keep] = 0
    return Image.fromarray(a)


def _shrink(img, size):
    """Resizes without a dark fringe."""
    a = np.array(img.convert("RGBA")).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255.0
    parts = [np.array(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]
    out = np.clip(np.stack(parts, -1), 0, 255)
    out[..., :3] = np.clip(out[..., :3] * 255.0 / np.maximum(out[..., 3:], 1.0), 0, 255)
    return Image.fromarray(out.round().astype(np.uint8))


def _frame(img):
    """The part of the rock sheet that is in the frame, in picture px."""
    w, h = FRAME[0] / ROCK_SCALE, FRAME[1] / ROCK_SCALE
    x = round(MIDDLE - w / 2)
    return _shrink(img.crop((x, TOP, x + round(w), TOP + round(h))), FRAME)


def _hole(size, points, scale=4):
    """A mask with [points] filled, its edge soft."""
    big = Image.new("L", (size[0] * scale, size[1] * scale))
    ImageDraw.Draw(big).polygon([(x * scale, y * scale) for x, y in points], fill=255)
    return np.array(big.resize(size, Image.BOX)).astype(np.float32) / 255


def _keep_mask(size):
    """What stays of the sheet: the rock along its own cracks, wide where it grows
    out of the wall and narrow at the basin, without the channel's way out."""
    return np.clip(_hole(size, SILHOUETTE) - _hole(size, OUTLET), 0, 1)


def _turned_away(rgba, keep, deep=13):
    """Where the rock is cut it gets darker toward the edge, as the painted stones
    do, instead of ending in a line."""
    far = nd.distance_transform_edt(keep > 0.5)
    t = np.clip(far / deep, 0, 1)
    # Uneven, so that it looks painted.
    grain = nd.gaussian_filter(np.random.default_rng(7).normal(0, 1, keep.shape), 5)
    t = np.clip(t + grain / np.abs(grain).max() * 0.35 * (t < 1), 0, 1)
    rgba[..., :3] = (rgba[..., :3] * (0.34 + 0.66 * t)[..., None]).astype(np.uint8)
    rgba[..., 3] = np.minimum(rgba[..., 3], (keep * 255).astype(np.uint8))
    return rgba


def rock_pictures(sheet):
    keep = _keep_mask(sheet.size)
    rock = np.array(_frame(Image.fromarray(_turned_away(np.array(sheet), keep))))

    # In front: the bars, and the rock beside and over the opening.
    front = Image.new("L", sheet.size, 255)
    d = ImageDraw.Draw(front)
    d.polygon(_ARCH, fill=0)
    bars = Image.new("L", sheet.size, 0)
    b = ImageDraw.Draw(bars)
    for x, half, y0, y1 in _POSTS + _LEFT + _LONG + _SHORT:
        b.rectangle((x - half, y0, x + half, y1), fill=255)
    for x0, x1, y0, y1 in _RAILS:
        b.rectangle((x0, y0, x1, y1), fill=255)
    mask = np.maximum(np.array(front), np.array(bars))
    out = {"great_falls_rock": Image.fromarray(rock)}
    for name, x0, x1, foot in (("great_falls_bars_left", 0, LEFT_BARS_END, LEFT_BARS_FOOT),
                               ("great_falls_bars", LEFT_BARS_END, sheet.width, BARS_FOOT)):
        part = np.zeros_like(mask)
        part[:foot, x0:x1] = mask[:foot, x0:x1]
        flat = Image.merge("RGBA", [Image.fromarray(part)] * 4)
        shown = np.array(_frame(flat))[..., 3]
        piece = rock.copy()
        piece[..., 3] = np.minimum(piece[..., 3], shown)
        out[name] = Image.fromarray(piece)
    return out


# --- the water ---
WATER_SCALE = 0.752                     # the curtain, 596 sheet px, to 224 world px


def _scaled(img, factor):
    return _shrink(img, (round(img.width * factor), round(img.height * factor)))


def repeating(img, over):
    """Lets the last [over] rows melt into the first, so the picture repeats
    from top to bottom."""
    a = np.array(img.convert("RGB")).astype(np.float32)
    n = len(a) - over
    t = (np.arange(over) / over)[:, None, None]
    t = t * t * (3 - 2 * t)
    a[:over] = a[:over] * t + a[n:] * (1 - t)
    return Image.fromarray(a[:n].round().astype(np.uint8))


def small_fall(sheet, high):
    """The little waterfall, [high] picture px tall: its upper and its lower part
    joined, so that it does not get thin."""
    whole = _scaled(_clean(sheet.crop((1118, 30, 1275, 506)), 14), 0.57)
    a = np.array(whole).astype(np.float32)
    top, over = high // 2, 24
    upper, lower = a[:top + over], a[len(a) - (high - top):]
    t = (np.arange(over) / over)[:, None, None]
    out = np.concatenate([upper[:top], lower])
    out[top:top + over] = upper[top:] * (1 - t) + lower[:over] * t
    return Image.fromarray(out.round().astype(np.uint8))


def water_pictures(sheet):
    sheet = sheet.convert("RGBA")
    trickles = Image.new("RGBA", (192, 408))
    for i, x0 in enumerate((768, 880, 988)):
        one = _shrink(_clean(sheet.crop((x0, 33, x0 + 110, 506)), 14), (round(110 * 0.6), 408))
        trickles.paste(one, (i * 64 - 1, 0), one)
    lip = _scaled(sheet.crop((97, 36, 691, 192)), WATER_SCALE)
    return {
        "falls_sheet": repeating(_scaled(sheet.crop((101, 188, 689, 500)), WATER_SCALE), 60),
        "falls_lip": lip,
        "falls_foam": _scaled(_clean(sheet.crop((70, 562, 718, 721)), 14), WATER_SCALE),
        "falls_trickles": trickles,
        "falls_small": small_fall(sheet, 192),
    }


# --- the ground around them, so that they stand in the place and not on it ---
# Frames in picture px, 2 to a world px; the first is 640 x 400 world px with its
# middle on x 3200 and its top at y 6100.
GROUND = (1280, 800)
GROUND_TOP = 6100
DARK, WET = (14, 13, 15), (17, 24, 26)


def _noise(size, blur, seed):
    n = nd.gaussian_filter(np.random.default_rng(seed).normal(0, 1, (size[1], size[0])), blur, mode="wrap")
    return n / np.abs(n).max()


def _lay(canvas, colour, alpha):
    """Paints a colour (or a picture) with [alpha] over the RGBA float canvas."""
    a = np.clip(alpha, 0, 1)[..., None]
    under = canvas[..., 3:]
    out = a + under * (1 - a)
    canvas[..., :3] = (np.asarray(colour, np.float32) * a + canvas[..., :3] * under * (1 - a)) / np.maximum(out, 1e-6)
    canvas[..., 3:] = out


def stones(sheet):
    out = []
    for outline in STONES:
        keep = _hole(sheet.size, outline)
        cut = Image.fromarray(_turned_away(np.array(sheet), keep, 4))
        out.append(cut.crop(cut.getbbox()))
    return out


def _put_stones(canvas, kinds, places):
    """(kind, middle x, foot y, width, flipped) in picture px, each with its shadow.
    From the back to the front."""
    h, w = canvas.shape[:2]
    for kind, x, y, wide, flip in sorted(places, key=lambda p: p[2]):
        one = kinds[kind]
        one = _shrink(one, (wide, max(4, round(one.height * wide / one.width))))
        if flip:
            one = one.transpose(Image.FLIP_LEFT_RIGHT)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        far = ((xx - x - wide * 0.08) / (wide * 0.62)) ** 2 + ((yy - y + wide * 0.05) / (wide * 0.24)) ** 2
        _lay(canvas, DARK, 0.6 * np.clip(1.25 - far, 0, 1))
        full = Image.new("RGBA", (w, h))
        full.paste(one, (round(x - wide / 2), round(y - one.height)))
        full = np.array(full).astype(np.float32)
        _lay(canvas, full[..., :3], full[..., 3] / 255)


def ground_picture(rock, sheet):
    """Shadow, wet planks, puddles and loose stones around the foot of the rock, and
    the stream's bed and banks above it. It lies on the ground, under everyone."""
    w, h = GROUND
    canvas = np.zeros((h, w, 4), np.float32)
    # Where the rock is, in this frame.
    there = np.zeros((h, w), np.float32)
    y0 = (6232 - GROUND_TOP) * 2        # the rock's frame has 2 px to a world px too
    there[y0:y0 + FRAME[1], (w - FRAME[0]) // 2:(w + FRAME[0]) // 2] = np.array(rock)[..., 3] / 255.0
    foot = (6304 - GROUND_TOP) * 2
    y = np.arange(h)[:, None]
    quay = np.clip((y - foot + 6) / 12.0, 0, 1)
    solid = nd.binary_closing(np.pad(there > 0.5, 60), iterations=50)[60:-60, 60:-60].astype(np.float32)
    # Wet planks, uneven, darkest at the stone.
    out = nd.distance_transform_edt(solid < 0.5)
    ragged = out + 26 * _noise(GROUND, 14, 11) + 12 * _noise(GROUND, 5, 12)
    _lay(canvas, WET, quay * 0.52 * np.clip(1 - ragged / 74, 0, 1) ** 0.7)
    # Puddles: dark and flat, with a little sky on them.
    for px, py, pw, seed in ((236, 632, 52, 1), (430, 744, 84, 2), (838, 746, 92, 3), (1072, 652, 46, 4)):
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        r = np.hypot((xx - px) / pw, (yy - py) / (pw * 0.2)) + 0.5 * _noise(GROUND, 11, 20 + seed) + 0.2 * _noise(GROUND, 4, 25 + seed)
        inside = np.clip((1 - r) * 6, 0, 1)
        _lay(canvas, (27, 32, 32), inside * 0.75)
        rim = np.clip(1 - np.abs(r - 0.93) * 14, 0, 1) * np.clip((py - yy) / 14 + 0.45, 0, 1)
        _lay(canvas, (104, 112, 106), rim * 0.3)
        glint = np.clip(1 - np.abs(np.hypot((xx - px + pw * 0.1) / (pw * 0.6), (yy - py) / (pw * 0.13)) - 1) * 6, 0, 1)
        _lay(canvas, (92, 104, 100), glint * inside * 0.3 * (_noise(GROUND, 6, 30 + seed) > 0.05))
    # The rock's shadow: it stands down to the right of it, and close all round.
    cast = nd.gaussian_filter(nd.shift(solid, (12, 20), order=0), 11)
    close = nd.gaussian_filter(solid, 6)
    _lay(canvas, DARK, np.clip(np.maximum(0.62 * cast, 0.95 * close), 0, 1) * np.maximum(quay, 0.45))

    # Above: the stream's bed and trodden earth on both sides, from under the mill
    # wheel to the brink.
    brink = (6246 - GROUND_TOP) * 2
    half = np.interp(np.arange(h), (56, 150, brink), (128, 158, 200))[:, None]
    xx = np.abs(np.arange(w)[None, :] - w / 2) + 0.0
    side = half - xx + 13 * _noise(GROUND, 16, 41) + 5 * _noise(GROUND, 5, 42)
    upper = np.clip((y - 40 - 16 * _noise(GROUND, 12, 43)) / 34.0, 0, 1) * (y < foot - 30)
    earth = np.clip((side + 56) / 42, 0, 1) * upper
    grain = (1 + 0.28 * _noise(GROUND, 2, 44) + 0.3 * _noise(GROUND, 11, 45))[..., None]
    _lay(canvas, np.array((58, 47, 37), np.float32) * grain, earth * 0.92)
    _lay(canvas, np.array((31, 27, 24), np.float32) * grain, np.clip((side + 12) / 12, 0, 1) * upper * 0.9)
    # Along the rest of the rock's upper edge.
    ring = np.clip(1 - (out + 14 * _noise(GROUND, 9, 46)) / 26, 0, 1) * (y < foot - 60)
    _lay(canvas, np.array((44, 37, 31), np.float32) * grain, ring * 0.75)

    kinds = stones(sheet)
    _put_stones(canvas, kinds, [
        # the banks of the stream
        (3, 496, 112, 34, 0), (1, 482, 140, 62, 1), (0, 452, 150, 30, 0), (3, 470, 186, 48, 0), (2, 436, 214, 72, 0),
        (0, 402, 226, 34, 1), (1, 452, 246, 44, 0), (3, 398, 262, 60, 1),
        (2, 780, 104, 50, 1), (0, 806, 128, 28, 1), (3, 806, 168, 76, 1), (1, 846, 182, 36, 0), (0, 826, 212, 44, 0),
        (2, 862, 238, 66, 1), (1, 832, 254, 40, 0), (0, 902, 250, 28, 0),
        # the foot of the rock
        (1, 236, 440, 56, 0), (3, 206, 462, 40, 1), (2, 254, 556, 60, 0), (0, 226, 584, 34, 0), (3, 300, 668, 66, 0),
        (0, 268, 690, 36, 1), (1, 356, 728, 46, 1), (2, 392, 742, 28, 0),
        (2, 1096, 446, 58, 1), (0, 1130, 470, 36, 0), (3, 1072, 586, 64, 1), (1, 1106, 606, 40, 0), (0, 1024, 690, 60, 0),
        (2, 1058, 706, 34, 1), (3, 950, 732, 44, 0), (1, 914, 744, 26, 0),
    ])
    a = canvas.copy()
    a[..., 3] *= 255
    # Nothing of it on the river or the wall's stones.
    out_way = _hole(GROUND, [(574, 716), (706, 716), (706, 800), (574, 800)])
    a[..., 3] *= 1 - out_way * 0.75
    return Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8))


def pond_picture(deep):
    """The water of that stream, 200 x 100 world px; it runs by trickle.gdshader."""
    w, h = 440, 220
    tile = np.array(deep.convert("RGB")).astype(np.float32)
    rgb = np.tile(tile, (1, 2, 1))[:h, :w] * (0.8, 0.62, 0.56) * 0.72 + (14, 17, 15)
    lines = nd.gaussian_filter(np.random.default_rng(51).normal(0, 1, (h, w)), (30, 6))
    lines /= np.abs(lines).max()
    rgb = rgb * (1 + 0.3 * lines)[..., None]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    half = np.interp(np.arange(h), (0, 90, h), (112, 140, 188))[:, None]
    side = half - np.abs(x - w / 2) + 9 * _noise((w, h), 12, 52) + 3 * _noise((w, h), 4, 53)
    foam = np.clip(1 - np.abs(side - 5) / 3.5, 0, 1) * np.clip(_noise((w, h), 7, 54) * 3 + 0.4, 0, 1)
    rgb = rgb * (1 - 0.6 * foam[..., None]) + np.array((158, 186, 178)) * 0.6 * foam[..., None]
    rgb *= np.clip(0.62 + side / 60, 0, 1)[..., None]
    alpha = np.clip(side / 3, 0, 1) * np.clip(y / 26, 0, 1)
    return Image.fromarray(np.dstack([rgb, alpha * 255]).clip(0, 255).astype(np.uint8))


def small_ground(sheet):
    """What the little fall leaves on the quay: wet planks and a few stones."""
    size = (240, 110)
    canvas = np.zeros((size[1], size[0], 4), np.float32)
    y, x = np.mgrid[0:size[1], 0:size[0]].astype(np.float32)
    r = np.hypot((x - 120) / 104, (y - 50) / 44) + 0.4 * _noise(size, 10, 61) + 0.15 * _noise(size, 4, 62)
    _lay(canvas, WET, 0.62 * np.clip((1 - r) * 3, 0, 1))
    r = np.hypot((x - 122) / 66, (y - 50) / 20) + 0.3 * _noise(size, 8, 63)
    inside = np.clip((1 - r) * 8, 0, 1)
    _lay(canvas, (27, 33, 33), inside * 0.8)
    _lay(canvas, (110, 122, 116), np.clip(1 - np.abs(r - 0.9) * 10, 0, 1) * 0.35)
    _put_stones(canvas, stones(sheet), [(1, 56, 48, 38, 0), (0, 78, 70, 26, 1), (3, 186, 52, 42, 1), (2, 166, 74, 24, 0)])
    canvas[..., 3] *= 255
    return Image.fromarray(np.clip(canvas, 0, 255).round().astype(np.uint8))


def sources():
    return ["source/" + ROCK, "source/" + WATER]


def build(deep):
    """(rock pictures for assets/props, water and ground pictures for
    assets/tiles). [deep] is the rivers' deep water (ground_tiles.rivers)."""
    sheet = _clean(Image.open(SOURCE / ROCK), 4000)
    rock = rock_pictures(sheet)
    water = water_pictures(Image.open(SOURCE / WATER))
    water["falls_ground"] = ground_picture(rock["great_falls_rock"], sheet)
    water["falls_pond"] = pond_picture(deep)
    water["falls_small_ground"] = small_ground(sheet)
    return rock, water


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    import ground_tiles
    deep = ground_tiles.rivers(SOURCE.parent / "wharf_ground.json")["river_deep"]
    for pictures in build(deep):
        for name, picture in pictures.items():
            picture.save(to / (name + ".png"))
            print(name, picture.size)
