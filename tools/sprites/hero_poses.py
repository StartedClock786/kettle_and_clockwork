#!/usr/bin/env python3
"""
hero_poses.py - puts the heroes' missing poses and fixed frames together from
the user's own sheets (Slice 5 chunk 2).

  python3 tools/sprites/hero_poses.py

It writes four sheets into source/, which sprites.json reads like any other:

  gunslinger_moves.png    standing (for size only), shoot down, shoot up /
                          dash down, up, right
  vampire_moves.png       standing (for size only), dash down, up / dash right,
                          left / claw down, up / claw right, left
  vampire_walk_fixed.png  the walks, with her hair bow except from the right
  brute_walk_fixed.png    the walks, without steam and leftover shadow, turned
                          the same way in all frames of a direction; standing

A painted sheet may replace any of them: same file name, same layout. Then take
its line out of SHEETS below, or this script would write over it. The numbers
are positions on the source sheets.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import sprite_cleanup

SOURCE = Path(__file__).resolve().parent / "source"
CLEAR = (0, 0, 0, 0)


# ---------------------------------------------------------------- pieces
def load(here, name, box):
    return Image.open(here / name).convert("RGBA").crop(box)


def polygon(size, points):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    return np.asarray(m) > 0


def keep(im, mask):
    a = np.asarray(im).copy()
    a[~mask] = 0
    return Image.fromarray(a)


def figure(im, shadow=True):
    """The figure alone: no ground shadow, no steam, no specks. Whatever does
    not hang together with the body goes."""
    a = np.asarray(im).copy()
    a[a[..., 3] < 128] = 0
    if shadow:
        a = sprite_cleanup.remove_shadow(a)
    return Image.fromarray(biggest(a))


def biggest(a):
    a = a.copy()
    lab, n = nd.label(a[..., 3] > 0)
    if n > 1:
        a[lab != 1 + int(np.argmax(nd.sum(lab > 0, lab, range(1, n + 1))))] = 0
    return a


def no_tails(im, rows=22, size=5):
    """Takes thin leftovers of the shadow off the boots (the lowest [rows])."""
    a = np.asarray(im).copy()
    solid = a[..., 3] > 0
    low = np.where(solid.any(1))[0][-1] - rows
    thick = nd.binary_dilation(nd.binary_opening(solid, np.ones((size, size))), iterations=1)
    kill = solid & ~thick
    kill[:low] = False
    a[kill] = 0
    return Image.fromarray(biggest(a))


def sheet(rows, width, height, foot):
    """Frames on one sheet, each with its lowest pixel [foot] px down its cell."""
    out = Image.new("RGBA", (max(map(len, rows)) * width, len(rows) * height), CLEAR)
    for r, row in enumerate(rows):
        for c, im in enumerate(row):
            im = im.crop(im.getbbox())
            assert im.width <= width - 44 and im.height <= foot, (r, c, im.size)
            out.alpha_composite(im, (c * width + (width - im.width) // 2,
                                     r * height + foot - im.height))
    return out


def threes(cells):
    return [cells[i:i + 3] for i in range(0, len(cells), 3)]


def streaks(size, lines, colours, seed):
    """Speed lines: (x, from y, to y, thick) each, sharp at both ends."""
    rng = np.random.default_rng(seed)
    im = Image.new("RGBA", size, CLEAR)
    d = ImageDraw.Draw(im)
    for x, near, far, thick in lines:
        c = colours[int(rng.integers(len(colours)))]
        mid = near + (far - near) * 0.3
        d.polygon([(x, near), (x + thick / 2, mid), (x, far), (x - thick / 2, mid)], fill=c + (255,))
    return im


# ---------------------------------------------------------------- gunslinger
def gunslinger(here):
    front = figure(load(here, "gunslinger_shoot.png", (120, 30, 520, 670)), False)
    side = figure(load(here, "gunslinger_shoot.png", (780, 30, 1380, 670)), False)
    # The outstretched arm with the revolver, rounded and outlined where it was
    # cut off, so that it can start on a shoulder.
    arm = keep(side, polygon(side.size, [(246, 176), (600, 120), (600, 250), (246, 243)]))
    end = Image.new("L", side.size, 0)
    ImageDraw.Draw(end).rounded_rectangle((246, 100, 700, 330), 0, fill=255)
    ImageDraw.Draw(end).rectangle((246, 100, 280, 330), fill=0)
    ImageDraw.Draw(end).ellipse((246, 174, 314, 242), fill=255)
    arm = keep(arm, np.asarray(end) > 0)
    arm = outlined(arm, 280, 4)
    arm = arm.crop(arm.getbbox())

    # Toward the viewer: his arm is cut off along the coat's seam, below the
    # shoulder, and the outstretched one hangs from there.
    down = keep(front, ~polygon(front.size, [(a - 120, b - 30) for a, b in [
        (120, 262), (244, 262), (277, 272), (282, 300), (281, 336), (270, 356), (264, 372),
        (263, 430), (240, 455), (222, 575), (120, 575)]]))
    low = arm.resize((round(arm.width * 0.80), round(arm.height * 1.05)), Image.LANCZOS)
    low = low.rotate(-86, expand=True, resample=Image.BICUBIC)
    down.alpha_composite(low, (104, 196))

    # Away from the viewer: the revolver points up past the hat, which is in
    # front of the arm.
    ratio = height(front) / height(figure(load(here, "gunslinger_walk.png", (50, 20, 260, 345)), False))
    back = figure(load(here, "gunslinger_walk.png", (90, 366, 300, 692)), False)
    hat = keep(back, polygon(back.size, [(0, 0), (210, 0), (210, 60), (112, 60), (112, 72), (0, 72)]))
    back = keep(back, ~polygon(back.size, [
        (121, 94), (131, 92), (215, 170), (215, 300), (140, 260), (128, 215), (125, 168),
        (115, 158), (116, 140), (120, 120)]))
    back, hat = grown(back, ratio), grown(hat, ratio)
    high = arm.resize((round(arm.width * 0.88), arm.height), Image.LANCZOS)
    high = high.rotate(76, expand=True, resample=Image.BICUBIC)
    up = Image.new("RGBA", (520, 840), CLEAR)
    up.alpha_composite(back, (0, 200))
    up.alpha_composite(high, (round(98 * ratio), 200 + round(128 * ratio) - high.height))
    up.alpha_composite(hat, (0, 200))

    # Dashes: a stride, leaning, with the coat's colours trailing.
    walks = "gunslinger_walk.png"
    stride_down = grown(figure(load(here, walks, (390, 20, 610, 345)), False), ratio)
    stride_up = grown(figure(load(here, walks, (430, 366, 640, 692)), False), ratio)
    stride_side = grown(figure(load(here, walks, (410, 715, 620, 1022)), False), ratio)
    reds = [(98, 26, 30), (130, 38, 38), (62, 20, 28), (74, 52, 40)]
    return [[front, no_specks(down), no_specks(up)],
            [dash_down(stride_down, reds, 3), dash_up(stride_up, reds, 4),
             dash_side(stride_side, reds, 5)]]


def outlined(im, until, width):
    """A dark line round the part of [im] left of x [until]."""
    solid = np.asarray(im)[..., 3] > 0
    ring = nd.binary_dilation(solid, iterations=width) & ~solid
    ring[:, until:] = False
    a = np.asarray(im).copy()
    a[ring] = (22, 12, 18, 255)
    return Image.fromarray(a)


def height(im):
    b = im.getbbox()
    return b[3] - b[1]


def grown(im, ratio):
    return im.resize((round(im.width * ratio), round(im.height * ratio)), Image.LANCZOS)


def no_specks(im):
    a = np.asarray(im).copy()
    a[a[..., 3] < 40] = 0
    return Image.fromarray(biggest(a))


# ---------------------------------------------------------------- dashes
def dash_down(im, colours, seed):
    """Running at the viewer: lower, with the trail above and behind."""
    im = im.crop(im.getbbox())
    w, h = im.size
    im = im.resize((round(w * 1.04), round(h * 0.90)), Image.LANCZOS)
    w, h = im.size
    top = round(h * 0.24)
    rng = np.random.default_rng(seed)
    lines = [(x, top + h * 0.55, top + h * rng.uniform(-0.2, 0.22), h * rng.uniform(0.016, 0.034))
             for x in np.linspace(w * 0.16, w * 0.84, 15)]
    out = streaks((w, h + top), lines, colours, seed)
    out.alpha_composite(im, (0, top))
    return out


def dash_up(im, colours, seed):
    """Running away: off the ground, with the trail below."""
    im = im.crop(im.getbbox())
    w, h = im.size
    im = im.resize((round(w * 1.04), round(h * 0.90)), Image.LANCZOS)
    w, h = im.size
    low = round(h * 0.10)
    rng = np.random.default_rng(seed)
    boots = np.where((np.asarray(im)[round(h * 0.95):, :, 3] > 127).any(0))[0]
    mid = (boots[0] + boots[-1]) / 2
    # The outer two reach the ground on both sides: they place the frame.
    lines = [(mid + h * 0.19 * t, h * 0.62, h + low * (1 if abs(t) == 1 else rng.uniform(-0.6, 0.6)),
              h * rng.uniform(0.02, 0.04)) for t in np.linspace(-1, 1, 11)]
    out = streaks((w, h + low), lines, colours, seed)
    out.alpha_composite(im)
    return out


def dash_side(im, colours, seed):
    """Running right: leaning into it, with the trail on the left."""
    im = im.crop(im.getbbox())
    w, h = im.size
    lean, back = round(h * 0.20), round(h * 0.26)
    wide = Image.new("RGBA", (w + lean + back, h), CLEAR)
    wide.paste(im, (back, 0))
    k = lean / h
    im = wide.transform(wide.size, Image.AFFINE, (1, k, -lean, 0, 1, 0), Image.BICUBIC)
    solid = np.asarray(im)[..., 3] > 127
    rng = np.random.default_rng(seed)
    out = Image.new("RGBA", im.size, CLEAR)
    d = ImageDraw.Draw(out)
    for y in np.linspace(h * 0.27, h * 0.86, 14):
        near = np.where(solid[round(y)])[0][0] + h * 0.05
        far, t = near - h * rng.uniform(0.10, 0.34), h * rng.uniform(0.012, 0.03)
        mid = near + (far - near) * 0.3
        d.polygon([(near, y), (mid, y - t / 2), (far, y), (mid, y + t / 2)],
                  fill=colours[int(rng.integers(len(colours)))] + (255,))
    out.alpha_composite(im)
    return out


# ---------------------------------------------------------------- vampire
def bow(here):
    """The hair bow, from her walk to the left (with the black hair in it)."""
    im = load(here, "vampire_walk.png", (166, 794, 194, 822))
    return keep(im, polygon(im.size, [(2, 5), (11, 7), (15, 1), (24, 2), (25, 13), (26, 23),
                                      (18, 21), (15, 26), (6, 24), (4, 14)]))


def no_bow(im):
    """Hair in place of the bow painted into her dash to the right: each row runs
    from the hair behind the bow to the hair in front of it."""
    a = np.asarray(im).astype(np.float32).copy()
    spot = polygon(im.size, [(169, 28), (173, 22), (180, 23), (183, 28), (195, 28), (194, 34),
                             (190, 42), (186, 46), (181, 45), (178, 42), (170, 42)])
    for y in np.where(spot.any(1))[0]:
        xs = np.where(spot[y])[0]
        l, r = xs[0] - 1, xs[-1] + 1
        behind, before = (a[y, x, :3] for x in (l - 1, r + 1))
        for x in xs:
            share = (x - l) / (r - l)
            a[y, x, :3] = behind * (1 - share) + before * share
    return Image.fromarray(a.astype(np.uint8))


def off_the_ground(im, loose=False):
    """Takes her ground shadow away and leaves the boots, which are nearly as
    dark: the shadow is what can be reached from its rim without crossing the
    boots' black outline. [loose] keeps drops of blood that touch nothing."""
    a = np.asarray(im).copy()
    a[a[..., 3] < 128] = 0
    solid = a[..., 3] > 0
    low = np.where(solid.any(1))[0][-1]
    rgb = a[..., :3].astype(int)
    tone = np.median(rgb[low - 1:low + 1][solid[low - 1:low + 1]], axis=0)
    like = solid & (np.abs(rgb - tone).max(2) <= 11)
    like[:low - 22] = False
    lab, _ = nd.label(like)
    kill = np.isin(lab, [n for n in np.unique(lab[low - 2:low + 1]) if n])
    left = solid & ~kill
    band = np.zeros_like(solid)
    band[low - 22:] = True
    core = nd.binary_opening(left, np.ones((4, 4)))
    left &= ~band | nd.binary_dilation(core, iterations=1)
    a[~left] = 0
    return Image.fromarray(a if loose else biggest(a))


def vampire(here):
    knot = bow(here)
    boxes = [[(90, 10, 250, 256), (435, 10, 590, 256), (780, 10, 930, 256)],
             [(90, 266, 250, 510), (435, 266, 590, 510), (780, 266, 930, 510)],
             [(90, 522, 250, 768), (430, 522, 590, 768), (770, 522, 930, 768)],
             [(90, 778, 250, 1022), (440, 778, 600, 1022), (780, 778, 940, 1022)]]
    walks = []
    for row in boxes:
        for box in row:
            walks.append(off_the_ground(load(here, "vampire_walk.png", box)))

    turn = "vampire_directions.png"
    reds = [(150, 22, 30), (112, 16, 26), (70, 14, 24), (52, 30, 40)]
    stand, down, up = (off_the_ground(load(here, turn, box)) for box in (
        (100, 10, 240, 256), (244, 10, 377, 256), (244, 266, 377, 510)))
    dashes = [off_the_ground(load(here, turn, box), True) for box in (
        (507, 540, 741, 768), (517, 795, 730, 1024))]
    claws = [off_the_ground(load(here, turn, box), True) for box in (
        (745, 10, 980, 256), (745, 266, 980, 510), (742, 540, 980, 768), (734, 795, 980, 1024))]
    # Her bow is on the left of her head: not seen from the right (user, 29 Dec 2026).
    dashes[0] = no_bow(dashes[0])
    claws[3].alpha_composite(knot, (838 - 734, 805 - 795))
    return walks, [[stand, dash_down(down, reds, 11), dash_up(up, reds, 12)],
                   dashes, claws[:2], claws[2:]]


# ---------------------------------------------------------------- brute
def brute(here):
    walk, turn = "brute_walk.png", "brute_directions.png"
    rows = [(0, 258), (262, 512), (524, 768), (780, 1023)]
    cols = [(20, 330), (365, 670), (700, 1010)]
    cell = [[figure(load(here, walk, (x0, y0, x1, y1))) for x0, x1 in cols] for y0, y1 in rows]
    # Down: the third frame had another gauntlet. The first one's body goes on
    # its legs.
    old = cell[0][2]
    old = keep(old, polygon(old.size, [(798 - 700, 172), (922 - 700, 172), (910 - 700, 258), (803 - 700, 258),
                                       (803 - 700, 205)]))
    body = keep(cell[0][0], polygon(old.size, [
        (0, 0), (300, 0), (300, 205), (205, 205), (203, 184), (106, 184), (100, 190), (92, 230), (0, 230)]))
    step = Image.new("RGBA", old.size, CLEAR)
    step.alpha_composite(old, (0, 0))
    step.alpha_composite(body, (696 - 690, 0))
    cell[0][2] = step
    # Left, standing: the gauntlet is on his far arm, so no frame shows it. The
    # walking body on the standing legs.
    x, y = cols[1][0], rows[3][0]
    low = figure(load(here, turn, (60, 785, 290, 1023)))
    low = keep(low, polygon(low.size, [(a - 60, b - 785) for a, b in [
        (112, 925), (216, 925), (212, 950), (222, 962), (240, 975), (240, 1023), (95, 1023), (95, 960)]]))
    glove = [(430, 780), (600, 780), (600, 958), (562, 958), (530, 950), (519, 954), (512, 962),
             (500, 967), (484, 958), (470, 950), (430, 950)]
    top = keep(cell[3][1], polygon(cell[3][1].size, [(a - x, b - y) for a, b in glove]))
    stand = Image.new("RGBA", (330, 280), CLEAR)
    stand.alpha_composite(low, (490 - x - 90, 932 - y - 150))
    stand.alpha_composite(top)
    cell[3][0] = stand

    # Right, third frame: the brass shoulder that goes with the gauntlet.
    x, y = cols[1][0], rows[2][0]
    plate = [(481, 584), (497, 586), (514, 599), (519, 616), (517, 625), (502, 636), (497, 642),
             (478, 637), (463, 638), (458, 626), (463, 603), (470, 590)]
    piece = keep(cell[2][1], polygon(cell[2][1].size, [(a - x, b - y) for a, b in plate]))
    cell[2][2].alpha_composite(piece, (x + 340 - cols[2][0] + 2, 0))

    # Right, standing: the walking body on the standing legs of the left view.
    body = [(430, 530), (580, 530), (580, 650), (562, 694), (545, 692), (541, 706), (536, 716),
            (514, 722), (499, 712), (490, 702), (460, 686), (430, 680)]
    top = keep(cell[2][1], polygon(cell[2][1].size, [(a - x, b - y) for a, b in body]))
    legs = low.transpose(Image.FLIP_LEFT_RIGHT)
    stand = Image.new("RGBA", (330, 280), CLEAR)
    stand.alpha_composite(legs, (507 - x - 118, 675 - y - 150))
    stand.alpha_composite(top)
    cell[2][0] = stand
    cells = [no_tails(im, 22, 7) for row in cell for im in row]
    return cells + cells[:1]           # and standing, on a row of its own


def make(here):
    """Every sheet: file name -> picture."""
    walks, moves = vampire(here)
    return {
        "gunslinger_moves.png": sheet(gunslinger(here), 660, 860, 840),
        "vampire_moves.png": sheet(moves, 300, 310, 300),
        "vampire_walk_fixed.png": sheet(threes(walks), 230, 260, 250),
        "brute_walk_fixed.png": sheet(threes(brute(here)), 330, 260, 250),
    }


# Sheets this script may write; take one out once it is painted by hand.
SHEETS = ("gunslinger_moves.png", "vampire_moves.png", "vampire_walk_fixed.png",
          "brute_walk_fixed.png")

if __name__ == "__main__":
    made = make(SOURCE)
    for name in SHEETS:
        made[name].save(SOURCE / name)
        print("Wrote", SOURCE / name)
