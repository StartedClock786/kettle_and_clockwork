#!/usr/bin/env python3
"""
falls_art.py - the Great Falls (Slice 5 chunk 5, task E) from the two painted
sheets great_falls_rock.png and great_falls_water.png.

  python3 tools/sprites/falls_art.py out/     looks at them all

Rock (ArtCatalog, frame 136 x 114 art px, its top at world y 6232, its middle on
the gaol's door at x 3200):
- great_falls_rock: all of it, cut to a little more than the water's width so
  that it does not lie over quay a hero can walk on, and open at the bottom
  where the channel (river.gdshader) runs out of the basin.
- great_falls_bars, great_falls_bars_left: only what stands in front of someone
  in the alcove, with holes between the bars. The left bars stand further back,
  on the ledge, so they are a picture of their own.

Water (assets/tiles, 2 picture px to a world px, drawn by falls.gdshader):
- falls_sheet: falling water that repeats from top to bottom.
- falls_lip: where it comes over the edge.
- falls_foam: the foot of the falls.
- falls_trickles: the three thin trickles left when the falls are dry.
- falls_small: the little waterfall on a wall.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
ROCK, WATER = "great_falls_rock.png", "great_falls_water.png"
OUTLINE = (20, 20, 22)

# --- the rock: sheet px to picture px, and the part of the sheet in the frame ---
ROCK_SCALE = 0.85
FRAME = (136 * 4, 114 * 4)
MIDDLE, TOP = 672, 114                  # the door's middle, the frame's upper edge
# The way out of the basin, in picture px of the frame (4 to 2 world px).
OUTLET = (222, 322, 404)                # left, right, top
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


def _wobble(n, seed, size=9.0, amount=5.0):
    """A ragged line of n values around 0."""
    line = np.random.default_rng(seed).normal(0, 1, n + 200)
    line = nd.gaussian_filter1d(line, size)[100:-100]
    return line / max(np.abs(line).max(), 1e-6) * amount


def _frame(img):
    """The part of the rock sheet that is in the frame, in picture px."""
    w, h = FRAME[0] / ROCK_SCALE, FRAME[1] / ROCK_SCALE
    x = round(MIDDLE - w / 2)
    return _shrink(img.crop((x, TOP, x + round(w), TOP + round(h))), FRAME)


def _cut_mask():
    """What stays of the frame: ragged sides that lean in at the foot, and the
    basin's outlet."""
    w, h = FRAME
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    foot = np.clip((np.arange(h) - (h - 70)) / 70.0, 0, 1) ** 2 * 26
    left, right = 7 + _wobble(h, 1) + foot, w - 8 + _wobble(h, 2) - foot
    keep = (x >= left[:, None]) & (x < right[:, None])
    l, r, top = OUTLET
    rough = _wobble(h, 3, 5, 4), _wobble(h, 4, 5, 4)
    edge = top + ((x - (l + r) / 2) / (r - l) * 2) ** 2 * 10
    return keep & ~((x > l + rough[0][:, None]) & (x < r + rough[1][:, None]) & (y > edge))


def rock_pictures(sheet):
    sheet = _clean(sheet, 4000)
    rock = np.array(_frame(sheet))
    keep = _cut_mask()
    inner = nd.binary_erosion(keep, iterations=3, border_value=1)
    rock[keep & ~inner, :3] = OUTLINE
    soft = np.array(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7)))
    rock[..., 3] = np.minimum(rock[..., 3], soft)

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


def sources():
    return ["source/" + ROCK, "source/" + WATER]


def build():
    """(rock pictures for assets/props, water pictures for assets/tiles)"""
    return rock_pictures(Image.open(SOURCE / ROCK)), water_pictures(Image.open(SOURCE / WATER))


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    for pictures in build():
        for name, picture in pictures.items():
            picture.save(to / (name + ".png"))
            print(name, picture.size)
