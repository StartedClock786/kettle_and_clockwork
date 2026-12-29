#!/usr/bin/env python3
"""Repairs the Vampire's six-picture walks (29 Dec 2026).

Each painted sheet has 2 rows of 3 pictures: near foot in front, far foot
lifted, far foot passing, then the same with the legs changed. The generator
got the poses right but not all of the rest:

- side views: pictures 4 to 6 are the same strides as 1 to 3. From the side both
  strides have the same outline; what tells them apart is which leg is the far
  one, so that one is made darker and, where they cross, goes behind.
- right: pictures 3 and 6 had her arm swung forward and the others did not; all
  have picture 2's upper body now. Only 3 and 6 had her hair
  bow, which is on the left of her head: none has it now (user, 29 Dec 2026).
- left: the far leg was in front in picture 3, and 6 had no bow.
- front: picture 5's hem was lifted over the standing leg; it is picture 2's,
  mirrored.
- back: picture 1 hardly stepped; its legs are picture 4's, mirrored. Picture 6
  had a second ear next to the bow.

Her hands were in another place in almost every picture and twitched when she
walked, and from the side her body went down and up with every step. So all pictures
of a direction have the upper body of picture 2 (left: of picture 1), in the same
place, its edges led over into their own skirt: only skirt, legs and hair move. Over
that still body both arms swing a little from the shoulder, once per round and against
the legs, about as much as the Gunslinger's (user, 29 Dec 2026; [ARMS]).

To the left her hair is painted blowing out further in pictures 3 and 6; the user
likes that, so to the right it does the same there ([blown]).

Reads `source/vampire_walk_<direction>_6_painted.png` and writes the same name
without `_painted`. Positions are px in a picture's cell.

    python3 tools/sprites/vampire_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
CELL = 416
DIRECTIONS = ("right", "left", "down", "up")
FAR = 0.62      # how bright the far leg is
NEAR = 1.3      # and one that was painted as the far leg and is now the near one

# The legs, by picture (1 to 3; 4 to 6 stand the same): the one in front or
# standing, then the one behind or lifted.
LEGS = {
    "right": [
        ([(231, 318), (240, 316), (253, 317), (259, 324), (304, 338), (304, 382), (240, 382)],
         [(134, 344), (163, 320), (177, 317), (184, 321), (190, 330), (188, 382), (134, 382)]),
        ([(201, 314), (211, 308), (233, 297), (237, 326), (256, 366), (256, 388), (198, 388), (198, 320)],
         [(122, 326), (148, 311), (160, 312), (177, 322), (162, 340), (162, 372), (122, 372)]),
        ([(190, 311), (208, 313), (219, 304), (212, 328), (210, 340), (209, 354), (240, 368), (240, 388), (184, 388)],
         [(226, 302), (234, 294), (252, 277), (264, 276), (268, 290), (252, 366), (222, 366), (211, 354),
          (210, 335), (222, 312)]),
    ],
    "left": [
        ([(164, 293), (188, 313), (184, 334), (168, 380), (112, 366), (112, 340), (146, 334), (160, 310)],
         [(238, 334), (253, 323), (266, 326), (282, 356), (280, 366), (256, 386), (228, 386), (228, 370),
          (244, 356)]),
        ([(188, 308), (217, 318), (218, 388), (157, 388), (157, 370), (184, 360), (188, 336)],
         [(248, 321), (258, 317), (292, 322), (296, 336), (274, 376), (256, 376), (256, 356)]),
        ([(199, 306), (223, 317), (227, 321), (229, 388), (173, 388), (173, 368), (200, 356), (208, 340), (199, 322)],
         [(147, 270), (164, 272), (180, 289), (188, 296), (200, 326), (208, 338), (207, 354), (196, 354),
          (178, 368), (161, 368), (161, 350), (176, 334), (157, 300)]),
    ],
}
BOW = (199, 46, 234, 81)   # to the left


def mask(points, soft=0.8):
    m = Image.new("L", (CELL, CELL), 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    m = np.asarray(m) / 255.0
    return nd.gaussian_filter(m, soft) if soft else m


def shade(img, points, by):
    out = img.astype(np.float32)
    out[..., :3] *= (1 + (by - 1) * mask(points))[..., None]
    return np.clip(out, 0, 255).astype(np.uint8)


def moved(img, dx, dy):
    out = np.zeros_like(img)
    h, w = img.shape[:2]
    out[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = \
        img[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
    return out


def mixed(a, b, share):
    """[b] over [a] where [share] is 1, with premultiplied alpha."""
    share = np.broadcast_to(share, a.shape[:2])[..., None].astype(np.float32)
    alpha = a[..., 3:].astype(np.float32) * (1 - share) + b[..., 3:] * share
    colour = (a[..., :3] * (a[..., 3:] / 255.0) * (1 - share) + b[..., :3] * (b[..., 3:] / 255.0) * share)
    out = np.zeros_like(a)
    out[..., :3] = np.clip(colour / np.maximum(alpha / 255.0, 1e-3), 0, 255) * (alpha > 0)
    out[..., 3] = np.clip(alpha[..., 0], 0, 255)
    return out


def below(y, soft=8):
    """1 under the line [y] (or one y per column), 0 over it, fading in over [soft] px."""
    return np.clip((np.arange(CELL)[:, None] - y) / soft, 0, 1)


def mirrored(img, ends):
    """[img] flipped, with column x going to [ends] - x."""
    flipped = img[:, ::-1]
    return moved(flipped, ends - (CELL - 1), 0)


def with_bow(img, donor, box):
    x0, y0, x1, y1 = box
    m = np.zeros((CELL, CELL))
    m[y0 + 2:y1 - 2, x0 + 2:x1 - 2] = 1
    return mixed(img, donor, nd.uniform_filter(m, 3))


def edges(img, y, x):
    """First and last column of what is solid round column [x] in the row [y]."""
    lab, _ = nd.label(img[y, :, 3] > 127)
    xs = np.where(lab == lab[x])[0]
    return xs[0], xs[-1]


def aligned(img, other):
    """[img] moved so that her head lies on the one in [other]."""
    def head(a):
        return (a[30:130, :, :3].astype(int).sum(2) + 60) * (a[30:130, :, 3] > 127)
    _, dx, dy = min((np.abs(head(moved(img, dx, dy)) - head(other)).sum(), dx, dy)
                    for dx in range(-5, 6) for dy in range(-5, 6))
    return moved(img, dx, dy)


def with_body(img, body, cut, ease=45, soft=4):
    """[img] with the upper body of [body] over the line [cut]. The heads lie on
    each other, and the skirt under the line meets the one over it: its edges are
    moved there, less and less over [ease] px."""
    body = aligned(body, img)
    middle = 208
    l0, r0 = edges(img, cut, middle)
    l1, r1 = edges(body, cut, middle)
    skirt = img.copy()
    columns = np.arange(CELL)
    for y in range(cut - 4, min(CELL, cut + ease)):
        share = 0.5 + 0.5 * np.cos(np.pi * np.clip((y - cut) / ease, 0, 1))
        l, r = l0 + (l1 - l0) * share, r0 + (r1 - r0) * share
        source = np.interp(columns, [0, l, r, CELL - 1], [l0 - l, l0, r0, CELL - 1 + r0 - r])
        skirt[y] = img[y, np.clip(np.round(source).astype(int), 0, CELL - 1)]
    out = mixed(body, skirt, below(cut - 2, soft))
    # The colours fade into each other, the outline does not.
    out[..., 3] = np.where(np.arange(CELL)[:, None] < cut, body[..., 3], skirt[..., 3])
    out[out[..., 3] == 0] = 0
    return out


# Head, bodice, arms and hands of picture 1 to the left, without the hair behind
# her; its edge runs outside both this picture's arms and the other's.
LEFT_BODY = [(0, 0), (228, 0), (228, 122), (250, 136), (250, 160), (256, 176), (262, 187), (263, 205),
             (268, 215), (274, 226), (274, 245), (272, 253), (243, 253), (236, 224), (200, 214),
             (183, 218), (169, 216), (160, 226), (150, 240), (0, 240)]
# The same from the front, where a raised knee lifts the skirt up to the hands.
FRONT_BODY = [(0, 0), (416, 0), (416, 259), (274, 259), (264, 230), (152, 230), (142, 259), (0, 259)]


def standing(img, cut, ground):
    """[img] with what is under the line [cut] made a little longer, so that the
    lowest foot is on the line [ground] while the body stays where it is."""
    low = np.where((img[..., 3] > 127).any(1))[0][-1] + 1
    if low == ground:
        return img
    out = img.copy()
    rows = np.arange(cut, CELL)
    source = cut + (rows - cut) * (low - cut) / (ground - cut)
    out[cut:] = img[np.clip(np.round(source).astype(int), 0, CELL - 1)]
    return out


def blown(img, out=22, up=9):
    """[img], facing right, with the hair behind her blowing further out: the tips
    move [out] px back and [up] px up, less and less toward the head. Her head,
    sleeve and arm stay."""
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    # x and y are where a pixel ends up, so the tips' new place counts.
    back = np.clip((168 - x) / (168 - 111 + out), 0, 1)
    pull = back * back * (3 - 2 * back) * np.clip((y - 62) / 30, 0, 1) * np.clip((222 - y) / 25, 0, 1)
    at = [y + up * pull, x + out * pull]
    a = img.astype(np.float32)
    alpha = nd.map_coordinates(a[..., 3], at, order=1)
    res = np.zeros_like(img)
    for i in range(3):
        c = nd.map_coordinates(a[..., i] * a[..., 3] / 255, at, order=1)
        res[..., i] = np.clip(c / np.maximum(alpha / 255, 1e-3), 0, 255) * (alpha > 0)
    res[..., 3] = np.clip(alpha, 0, 255)
    return res


# Her two arms as lines from shoulder to hand, and how far the hand goes (dx, dy) when
# picture 1's lead foot is down: the arm on the side of the leading leg is back then.
# From the front and back an arm swinging forward or back only looks longer or shorter.
ARMS = {
    "right": [([(189, 142), (180, 185), (167, 238)], -3.5, -0.5), ([(245, 178), (268, 222)], 3.5, -0.5)],
    "left": [([(232, 145), (243, 185), (258, 240)], 3.5, -0.5), ([(172, 176), (134, 228)], -3.5, -0.5)],
    "down": [([(167, 145), (155, 195), (136, 246)], 0.5, -2.5), ([(250, 145), (267, 195), (282, 246)], 0.5, 2.5)],
    "up": [([(165, 172), (142, 242)], 0.5, 2.5), ([(252, 165), (262, 195), (276, 242)], 0.5, -2.5)],
}


def swung(img, arms, turn):
    """[img] with both arms turned by [turn] (-1 to 1): the hand goes all the way, the
    shoulder stays, and what is close beside the arm goes along a little."""
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    go_x, go_y = np.zeros_like(x), np.zeros_like(y)
    for line, dx, dy in arms:
        near, along = np.full_like(x, np.inf), np.zeros_like(x)
        lengths = [np.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(line, line[1:])]
        done = 0.0
        for (ax, ay), (bx, by), length in zip(line, line[1:], lengths):
            t = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / length ** 2, 0, 1)
            d = np.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay))
            along = np.where(d < near, (done + t * length) / sum(lengths), along)
            near = np.minimum(near, d)
            done += length
        pull = along * np.exp(-(np.maximum(near - 13, 0) / 11) ** 2) * turn
        go_x += dx * pull
        go_y += dy * pull
    at = [y - go_y, x - go_x]
    a = img.astype(np.float32)
    alpha = nd.map_coordinates(a[..., 3], at, order=1)
    out = np.zeros_like(img)
    for i in range(3):
        c = nd.map_coordinates(a[..., i] * a[..., 3] / 255, at, order=1)
        out[..., i] = np.clip(c / np.maximum(alpha / 255, 1e-3), 0, 255) * (alpha > 0)
    out[..., 3] = np.clip(alpha, 0, 255)
    return out


def change_legs(pics, legs):
    """Pictures 1 to 3: the lead leg is near. 4 to 6: it is far."""
    out = []
    for i, img in enumerate(pics):
        lead, other = legs[i % 3]
        if i % 3 == 2:
            # The lifted leg of 3 is far and dark, of 6 near and bright.
            out.append(img if i == 2 else shade(img, lead, FAR))
        elif i < 3:
            out.append(shade(img, other, 0.8))
        else:
            out.append(shade(shade(img, lead, FAR), other, NEAR))
    return out


def right(pics):
    pics = list(pics)
    # The cut runs under her near hand and rises to where the skirts' fronts meet.
    cut = np.interp(np.arange(CELL), [215, 240], [251, 236])
    for i in (2, 5):   # picture 2's upper body, 2 px lower
        pics[i] = mixed(moved(pics[1], 0, 2), pics[i], below(cut, 4))
    pics = change_legs(pics, LEGS["right"])
    out = []
    for i, p in enumerate(pics):
        if i % 3 == 2:
            p = moved(blown(p), 0, -2)   # back up to where her body is in picture 2
        elif i != 1:
            p = with_body(p, pics[1], 249, soft=16)
        out.append(standing(p, 268, 384))
    return out


def left(pics):
    pics = list(pics)
    pics[5] = with_bow(pics[5], pics[2], BOW)
    _, other = LEGS["left"][2]
    # Picture 2's standing boot, whole, in front of the lifted one.
    boot = moved(pics[1], *BOOT)
    third = shade(pics[2], other, FAR)
    whole = mask([(199, 321), (226, 321), (230, 388), (172, 388), (172, 368), (199, 354)], 0)
    pics[2] = mixed(third, boot, whole * (boot[..., 3] > 127))
    pics = change_legs(pics, LEGS["left"])
    out = []
    for i, p in enumerate(pics):
        p = aligned(p, pics[0])
        if i % 3 == 2:   # its own hair and skirt, the rest from picture 1
            p = mixed(p, pics[0], mask(LEFT_BODY, 1.2))
        elif i:
            p = with_body(p, pics[0], 256, soft=10)
        out.append(standing(p, 275, 383))
    return out


BOOT = (14, 0)   # from the standing foot of picture 2 to that of picture 3


def down(pics):
    pics = list(pics)
    pics[4] = mixed(pics[4], mirrored(pics[1], 414), below(262, 12))
    pics = [aligned(p, pics[1]) for p in pics]
    return [mixed(p, pics[1], mask(FRONT_BODY, 2)) if i % 3 == 2 else p if i == 1 else
            with_body(p, pics[1], 262, soft=8) for i, p in enumerate(pics)]


def up(pics):
    pics = list(pics)
    pics[0] = mixed(pics[0], mirrored(pics[3], 415), below(296, 10))
    pics[5] = mixed(pics[2], pics[5], below(180))
    return [p if i == 1 else with_body(p, pics[1], 260, soft=8) for i, p in enumerate(pics)]


REPAIRS = {"right": right, "left": left, "down": down, "up": up}


def repaired(direction):
    sheet = np.array(Image.open(SOURCE / f"vampire_walk_{direction}_6_painted.png").convert("RGBA"))
    assert sheet.shape[:2] == (2 * CELL, 3 * CELL), direction
    pics = [sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL].copy() for r in (0, 1) for c in (0, 1, 2)]
    pics = REPAIRS[direction](pics)
    pics = [swung(p, ARMS[direction], np.cos(2 * np.pi * i / 6)) for i, p in enumerate(pics)]
    return Image.fromarray(np.vstack([np.hstack(pics[:3]), np.hstack(pics[3:])]))


def main():
    for direction in DIRECTIONS:
        repaired(direction).save(SOURCE / f"vampire_walk_{direction}_6.png")
        print("Wrote", f"vampire_walk_{direction}_6.png")


if __name__ == "__main__":
    main()
