#!/usr/bin/env python3
"""
cliff_art.py - the cliff that is the edge of the upper city, and the open gates
in it, from kit_cliff.png, kit_cliff_2.png and kit_gates.png (Slice 5 chunk 5).

  python3 tools/sprites/cliff_art.py out/     looks at them all

Everything has 2 picture px to a world px.

- cliff_<kind> (assets/tiles): one stretch of cliff, 96 x 204 world px, its brink
  at the top and its boulders at the foot. CliffFace lays them side by side; the
  left edge is soft, so that each melts into the one before it.
- steps_great, steps_small (assets/tiles): the stairs of a gate, from the quay up
  to the brink. They lie on the ground.
- gate_great, gate_small (ArtCatalog props): the rock and the stonework over those
  stairs, with the arch open. No doors, no dark tunnel (user, 29 Dec 2026).
- cliff_peak_1 to 4 (ArtCatalog props): rocks that stand on the brink.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
CLIFF, MORE, GATES, STAIRS = "kit_cliff.png", "kit_cliff_2.png", "kit_gates.png", "wharf_stairs.png"
BLOCK, HIGH = 192, 408                  # a stretch of cliff in picture px
ROW, OVER = 212, 16                     # each of its two halves, and how far they melt
SOFT = 12                               # the soft left edge
CELL_X, CELL_Y, CELL = (41, 376, 710, 1046), (76, 424), 257
DIRT = (205, 240)                       # rows of a cell where the painted ground fades out

# The gates: the part of the sheet, the outline of the stonework, the row over
# which the painted rock beside it is left out, the arch's opening (x0, x1, top,
# where it turns straight, foot), world px per sheet px across and up, stretches of
# cliff behind it, and world px it may rise over the brink.
SPECS = {
    "great": dict(box=(42, 86, 630, 378), rock_from=140, arch=(251, 421, 188, 273, 378), scale=(0.75, 0.75),
                  blocks=5, rise=24, outline=[
                      (101, 378), (101, 340), (107, 325), (107, 132), (101, 122), (101, 95), (201, 95), (201, 122),
                      (194, 132), (205, 130), (248, 130), (250, 121), (272, 119), (284, 112), (296, 105), (311, 97),
                      (335, 90), (359, 97), (374, 105), (386, 112), (398, 119), (420, 121), (422, 130), (472, 130),
                      (471, 95), (572, 95), (572, 122), (564, 132), (564, 325), (570, 340),
                      (570, 378)]),
    "small": dict(box=(194, 462, 478, 714), rock_from=480, arch=(283, 389, 537, 590, 714), scale=(0.88, 0.76),
                  blocks=3, rise=0, outline=[
                      (240, 714), (240, 560), (262, 520), (300, 494), (335, 488), (372, 494), (410, 520), (430, 560),
                      (430, 714)]),
}
REVEAL = 11                             # the thickness of the wall in the arch, in sheet px
UNDER = 20                              # picture px under the ground line: rubble, shadow
PEAK_SCALE = 1.15                       # picture px per sheet px... of world px, twice
SHADE = (14, 13, 15)


def _open(name):
    return Image.open(SOURCE / name).convert("RGBA")


def _resize(img, size):
    a = np.array(img).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    out = np.dstack([np.array(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]).clip(0, 255)
    out[..., :3] = np.clip(out[..., :3] * 255 / np.maximum(out[..., 3:], 1), 0, 255)
    return Image.fromarray(out.round().astype(np.uint8))


def _cell(sheet, col, row):
    return sheet.crop((CELL_X[col], CELL_Y[row], CELL_X[col] + CELL, CELL_Y[row] + CELL))


def _ground_mask(a):
    """1 where the sheet shows trodden earth, 0 on stone."""
    warm = a[..., 0].astype(np.float32) - a[..., 2]
    return np.clip(nd.gaussian_filter((warm > 20).astype(np.float32), 1.5) * 2.2, 0, 1)


def _without_ground(cell, y0, y1):
    """The painted earth at a foot fades out; the stones on it stay."""
    a = np.array(cell).astype(np.float32)
    h = len(a)
    y = np.arange(h)[:, None]
    a[..., 3] *= np.clip(1 - np.clip((y - y0) / (y1 - y0), 0, 1) * _ground_mask(np.array(cell)), 0, 1)
    a[..., 3] *= np.clip((h - y) / 8, 0, 1)
    return Image.fromarray(a.astype(np.uint8))


def stretch(upper, lower):
    """An upper half on a lower half, as one stretch of cliff."""
    top, foot = _resize(upper, (BLOCK, ROW)), np.array(_resize(_without_ground(lower, *DIRT), (BLOCK, ROW)))
    foot = foot.astype(np.float32)
    foot[..., 3] *= np.clip(np.arange(ROW) / OVER, 0, 1)[:, None]
    out = Image.new("RGBA", (BLOCK, HIGH))
    out.paste(top, (0, 0))
    out.alpha_composite(Image.fromarray(foot.astype(np.uint8)), (0, ROW - OVER))
    return out


def stretches():
    a, b = _open(CLIFF), _open(MORE)
    up, low = [_cell(a, c, 0) for c in range(4)], [_cell(a, c, 1) for c in range(4)]
    return {
        "left": stretch(up[0], low[0]), "right": stretch(up[3], low[3]),
        "plain": stretch(up[1], low[1]), "ledge": stretch(up[2], low[2]),
        "tall": stretch(up[1], low[2]), "wet": stretch(up[1], _cell(b, 2, 1)),
        "timber": stretch(up[2], _cell(b, 3, 1)),
    }


def _soft_left(img):
    a = np.array(img).astype(np.float32)
    a[..., 3] *= np.clip((np.arange(a.shape[1]) + 0.5) / SOFT, 0, 1)[None, :]
    return Image.fromarray(a.astype(np.uint8))


def row_of(kinds, order):
    """Stretches side by side, melted into each other, as CliffFace lays them."""
    out = Image.new("RGBA", (BLOCK * len(order), HIGH))
    for i, kind in enumerate(order):
        one = kinds[kind]
        if i:
            one = _soft_left(_resize(one, (BLOCK + SOFT, HIGH)))
        out.alpha_composite(one, (i * BLOCK - (SOFT if i else 0), 0))
    return out


def _arch(size, top_round, inset=0, k=4):
    """A mask of the opening: round above, straight below."""
    w, h = size
    m = Image.new("L", (w * k, h * k))
    d = ImageDraw.Draw(m)
    i = inset * k
    d.ellipse((i, i, w * k - i, 2 * top_round * k - i), fill=255)
    d.rectangle((i, top_round * k, w * k - i, h * k), fill=255)
    return np.array(m.resize(size, Image.BOX)).astype(np.float32) / 255


def gate(sheet, spec, kinds):
    """The rock and the stonework in front of the stairs, the arch cut out."""
    x0, y0, x1, y1 = spec["box"]
    g = np.array(sheet.crop(spec["box"])).astype(np.float32)
    h, w = g.shape[:2]
    m = Image.new("L", (w * 4, h * 4))
    ImageDraw.Draw(m).polygon([((x - x0) * 4, (y - y0) * 4) for x, y in spec["outline"]], fill=255)
    stone = np.array(m.resize((w, h), Image.BOX)).astype(np.float32) / 255
    # The rock painted beside the stonework melts raggedly into the cliff.
    out = nd.distance_transform_edt(stone < 0.5)
    rag = nd.gaussian_filter(np.random.default_rng(3).normal(0, 1, (h, w)), 5)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    rock = np.clip((34 - out + 12 * rag / np.abs(rag).max()) / 9, 0, 1) * np.clip(np.minimum(x, w - 1 - x) / 6, 0, 1)
    rock *= np.clip((y + y0 - spec["rock_from"]) / 10, 0, 1)
    # Nothing dark between the towers, over the stonework.
    if spec["rise"]:
        rock[(x + x0 > 190) & (x + x0 < 480) & (y + y0 < 150)] = 0
    ax0, ax1, atop, aturn, afoot = spec["arch"]
    size = (ax1 - ax0, afoot - atop)
    outer, hole = _arch(size, aturn - atop), _arch(size, aturn - atop, REVEAL)
    part = g[atop - y0:afoot - y0, ax0 - x0:ax1 - x0]
    # The wall's thickness: its own stones, the left side in the shade.
    wall = np.array(sheet.crop((108, 150, 188, 150 + 176)).resize(size)).astype(np.float32)[..., :3]
    wall *= np.where(np.arange(size[0]) < size[0] / 2, 0.40, 0.58)[None, :, None]
    part[..., :3] = part[..., :3] * (1 - outer[..., None]) + wall * outer[..., None]
    g[..., 3] *= np.maximum(stone, rock)
    # Shade under the arch: soft, deepest right at the stone.
    deep = nd.distance_transform_edt(hole > 0.5)
    yy = np.arange(size[1])[:, None] / size[1]
    shade = np.clip(1 - deep / 20, 0, 1) ** 1.5 * (0.72 - 0.32 * yy)
    part[..., :3] = part[..., :3] * (1 - hole[..., None]) + np.array(SHADE) * hole[..., None]
    part[..., 3] = part[..., 3] * (1 - hole) + 255 * shade * hole
    hole_all = np.zeros((h, w), np.float32)
    hole_all[atop - y0:afoot - y0, ax0 - x0:ax1 - x0] = hole

    sx, sy = spec["scale"]
    wide, tall = round(w * sx * 2), round(h * sy * 2)
    front = np.array(_resize(Image.fromarray(g.astype(np.uint8)), (wide, tall)))
    cut = np.array(Image.fromarray(hole_all).resize((wide, tall), Image.BILINEAR))
    order = {5: ["ledge", "plain", "tall", "plain", "tall"], 3: ["tall", "plain", "ledge"]}[spec["blocks"]]
    rise = spec["rise"] * 2
    canvas = Image.new("RGBA", (BLOCK * spec["blocks"], rise + HIGH + UNDER))
    # It lies over the cliff's own stretches: both its edges are soft.
    behind = np.array(row_of(kinds, order)).astype(np.float32)
    ends = np.minimum(np.arange(canvas.width), canvas.width - 1 - np.arange(canvas.width))
    behind[..., 3] *= np.clip(ends / (SOFT * 2), 0, 1)[None, :]
    canvas.paste(Image.fromarray(behind.astype(np.uint8)), (0, rise))
    left, up = (canvas.width - wide) // 2, rise + HIGH - tall + 6
    # The middle of the arch, not of the painting, is the middle of the gate.
    left += round(((x0 + x1) / 2 - (ax0 + ax1) / 2) * sx * 2)
    a = np.array(canvas).astype(np.float32)
    region = a[up:up + tall, left:left + wide]
    region[..., 3] *= 1 - cut
    # Shadow on the quay under the stonework, none in the way.
    solid = np.zeros(a.shape[:2], np.float32)
    solid[up:up + tall, left:left + wide] = front[..., 3] / 255.0 * (1 - cut)
    cast = nd.gaussian_filter(solid, 7) * (np.arange(len(a))[:, None] > rise + HIGH - 8)
    base = Image.new("RGBA", canvas.size)
    dark = np.zeros((*solid.shape, 4), np.uint8)
    dark[..., :3] = SHADE
    dark[..., 3] = (np.clip(cast * 1.25, 0, 0.85) * 255).astype(np.uint8)
    base.alpha_composite(Image.fromarray(dark))
    base.alpha_composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)))
    base.alpha_composite(Image.fromarray(front), (left, up))
    return _foot_stones(base, spec, (left, wide), rise + HIGH)


def _foot_stones(img, spec, across, line):
    """A few loose stones where the stonework meets the quay."""
    import falls_art
    kinds = falls_art.stones(falls_art._clean(Image.open(falls_art.SOURCE / falls_art.ROCK), 4000))
    left, wide = across
    sx = spec["scale"][0] * 2
    x0 = spec["box"][0]
    first, last = min(p[0] for p in spec["outline"]), max(p[0] for p in spec["outline"])
    a0, a1 = spec["arch"][0], spec["arch"][1]
    at = lambda sheet_x: left + (sheet_x - x0) * sx
    places = [(1, at(first) - 4, line + 8, 44, 0), (3, at(first) + 22, line + 13, 26, 1), (2, at(last) + 2, line + 9, 46, 1),
              (0, at(last) - 26, line + 14, 24, 0), (0, at(a0) - 22, line + 12, 20, 0), (1, at(a1) + 20, line + 12, 24, 1)]
    if spec["rise"]:
        places += [(3, at(207), line + 12, 34, 0), (2, at(466), line + 12, 30, 0)]
    canvas = np.array(img).astype(np.float32)
    canvas[..., 3] /= 255
    falls_art._put_stones(canvas, kinds, places)
    canvas[..., 3] *= 255
    return Image.fromarray(canvas.clip(0, 255).round().astype(np.uint8))


def stairs(spec):
    """The way up through a gate, from the quay to the brink: the painted steps,
    lower and lower as they climb away, lighter toward the upper city."""
    sheet = _open(STAIRS)
    steps = np.array(sheet.crop((59, 59, 502, 345)).convert("RGB")).astype(np.float32) * (1.10, 1.0, 0.90)
    w = round((spec["arch"][1] - spec["arch"][0]) * spec["scale"][0] * 2)
    h = HIGH - 10
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    arch = (spec["arch"][4] - spec["arch"][2]) * spec["scale"][1] * 2
    t = (h - 1 - y) / arch                              # 0 at the quay, 1 at the top of the arch
    near = np.minimum(t, 1.0)
    depth = near + 0.42 * near ** 2 + np.maximum(t - 1, 0) * 1.84
    sy = (len(steps) - 1 - depth * arch * 0.80) % (len(steps) - 1)
    sx = (x - w / 2) * 0.80 * (1 + 0.36 * near) + steps.shape[1] / 2
    img = np.dstack([nd.map_coordinates(steps[..., c], [sy, sx], order=1, mode="nearest") for c in range(3)])
    side = np.minimum(x, w - 1 - x)
    img *= np.interp(t, (0, 0.3, 0.75, 1.1, 1.6), (1.0, 0.80, 0.92, 1.08, 1.12))[..., None]
    img *= np.clip(0.5 + side / 44, 0, 1)[..., None]
    img += np.array((34, 27, 14)) * (np.clip((t - 0.45) / 0.6, 0, 1) * np.clip(side / 40, 0, 1))[..., None]
    # Its upper end runs out on Baker's Row.
    alpha = np.clip((y + 1) / 10, 0, 1) * 255
    return Image.fromarray(np.dstack([img, alpha]).clip(0, 255).round().astype(np.uint8))


def peaks():
    """The four rocks for the brink, without the ledge they are painted on."""
    sheet, out = _open(MORE), {}
    for i in range(4):
        cell = _cell(sheet, i, 0).crop((0, 0, CELL, 205))
        a = np.array(cell).astype(np.float32)
        y = np.arange(205)[:, None]
        warm = a[..., 0] - a[..., 2] > 24
        earth = nd.binary_opening(nd.median_filter(warm, 5), iterations=2) & (y > 164)
        stone = nd.binary_opening((a[..., 3] > 128) & ~earth, iterations=2)
        parts, n = nd.label(stone)
        big = nd.sum(stone, parts, np.arange(n + 1)) > 60
        keep = nd.gaussian_filter(nd.binary_fill_holes(nd.binary_dilation(big[parts] & stone, iterations=2)).astype(np.float32), 0.8)
        a[..., 3] *= np.where(y > 150, keep, 1) * np.clip((196 - y) / 6, 0, 1)
        img = _resize(Image.fromarray(a.astype(np.uint8)), (round(CELL * PEAK_SCALE), round(205 * PEAK_SCALE)))
        # In whole art px, its foot on the frame's lower edge.
        box = img.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox()
        wide, high = -(-(box[2] - box[0]) // 8) * 8, -(-(box[3] - box[1]) // 8) * 8
        frame = Image.new("RGBA", (wide, high))
        frame.paste(img.crop(box), ((wide - box[2] + box[0]) // 2, high - box[3] + box[1]))
        out["cliff_peak_%d" % (i + 1)] = frame
    return out


def sources():
    return ["source/" + n for n in (CLIFF, MORE, GATES)]


def build():
    """(props, tiles)"""
    kinds = stretches()
    props, tiles = peaks(), {}
    sheet = _open(GATES)
    for name, spec in SPECS.items():
        props["gate_" + name] = gate(sheet, spec, kinds)
        tiles["steps_" + name] = stairs(spec)
    for name, img in kinds.items():
        tiles["cliff_" + name] = img if name == "left" else _soft_left(img)
    return props, tiles


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    for pictures in build():
        for name, picture in pictures.items():
            picture.save(to / (name + ".png"))
            print(name, picture.size)
