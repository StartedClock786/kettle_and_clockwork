#!/usr/bin/env python3
"""Repairs the Brute's six-picture walks (29 Dec 2026).

The painted sheets have 2 rows of 3 pictures: one foot in front, the other lifted,
the other passing, then the same with the legs changed. In all four directions every
picture gets the same upper body in the same place, and only the near arm (from the
front and back: both) swings a little against the legs, evenly and without twitching
(user, 29 Dec 2026).

- Left and right: the upper body is that of the standing picture, so that nothing
  changes when he sets off. The legs are the left sheet's, to the right flipped: on
  the right sheet pictures 4 and 5 were 1 and 2 again. The far leg is darker.
- Front: pictures 3 and 6 were 2 and 5 again; their free leg is lifted higher.
- Back: picture 3 was 2 again; it has the legs of picture 6, flipped, and the
  swinging foot of both is lifted a little.

Reads `source/brute_walk_<direction>_6_painted.png` and `source/brute_stand_sides.png`,
writes `source/brute_walk_<direction>_6.png`. Positions are px in a picture's cell, or
on the standing sheet where it says so.

    python3 tools/sprites/brute_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import sprite_cleanup

SOURCE = Path(__file__).resolve().parent / "source"
CELL = 416
SWING = 1.6           # degrees the near arm swings each way, from the side
GROUND = {"right": 387, "left": 387, "down": 405, "up": 405}     # under the lowest px
FAR = 0.68            # how bright the far leg is

# --- from the side

SIZE = 341 / 776      # the standing sheet's figures to the walking ones
# The upper body on the standing sheet, down to the hem and the hand, where its
# picture 0, 0 goes in a cell, the stiff forearm, and the shoulder it swings round.
BODY = {
    "right": [(0, 0), (470, 0), (470, 430), (443, 448), (451, 496), (437, 508), (433, 497), (426, 452),
              (395, 452), (384, 513), (361, 510), (357, 510), (357, 532), (350, 537), (341, 536), (338, 528),
              (343, 555), (340, 568), (330, 570), (320, 567), (313, 573), (290, 570), (268, 564), (258, 558),
              (250, 545), (246, 535), (238, 505), (213, 494), (0, 494)],
    "left": [(780, 0), (1247, 0), (1247, 494), (1031, 494), (1012, 504), (998, 507), (993, 540), (985, 553),
             (965, 562), (950, 570), (935, 571), (922, 570), (914, 566), (914, 555), (920, 532), (910, 538),
             (903, 533), (905, 508), (890, 508), (865, 513), (851, 452), (818, 452), (815, 497), (811, 507),
             (798, 497), (798, 480), (806, 448), (780, 448)],
}
# On the standing sheet too: where the trousers show between the belt and the hem.
FLY = {
    "right": [(384, 440), (433, 440), (433, 520), (375, 520)],
    "left": [(816, 440), (858, 440), (870, 520), (816, 520)],
}
AT = {"right": (57, 29), "left": (-194, 29)}
ARM = {
    "right": ([(200, 380), (230, 365), (305, 370), (322, 460), (355, 500), (355, 535), (340, 570), (255, 562),
               (212, 470)], (270, 240)),
    "left": ([(935, 400), (1030, 400), (1025, 440), (1000, 480), (995, 545), (940, 572), (915, 568), (905, 535),
              (935, 460)], (975, 245)),
}
MIRROR = 412          # a left leg at x is a right one at MIRROR - x
WAIST = 264           # under the hem: from here down the legs are visible
HAND = (198, 246, 285)     # where the glove covers them: x from, x to, y down to
# The far leg on the left sheet, by picture.
FAR_LEG = [
    [(204, 291), (210, 262), (240, 255), (250, 285), (265, 315), (287, 355), (287, 390), (222, 390), (222, 370),
     (236, 328), (221, 322), (204, 308)],
    [(219, 298), (235, 270), (255, 282), (300, 320), (305, 378), (245, 378), (245, 335), (227, 326), (221, 322)],
    [(158, 250), (184, 250), (185, 312), (192, 322), (194, 344), (196, 364), (180, 365), (155, 368), (145, 305)],
    [(170, 250), (186, 256), (201, 280), (202, 298), (193, 318), (188, 330), (173, 375), (107, 375), (107, 335),
     (145, 330), (150, 295)],
    [(170, 250), (189, 252), (196, 275), (198, 297), (201, 311), (212, 321), (222, 324), (221, 388), (152, 388),
     (152, 372), (180, 370), (180, 330), (170, 305)],
    [(202, 285), (240, 275), (240, 388), (167, 388), (167, 364), (198, 362), (216, 354), (208, 330), (202, 312),
     (206, 300)],
]


def mask(points):
    m = Image.new("L", (CELL, CELL), 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    return np.asarray(m) > 0


def keep(img, m):
    out = img.copy()
    out[~m] = 0
    return out


def over(low, high):
    out = Image.fromarray(low)
    out.alpha_composite(Image.fromarray(high))
    return np.array(out)


def moved(img, dx, dy):
    out = np.zeros_like(img)
    out[max(0, dy):CELL + min(0, dy), max(0, dx):CELL + min(0, dx)] = \
        img[max(0, -dy):CELL - max(0, dy), max(0, -dx):CELL - max(0, dx)]
    return out


def warped(img, at):
    """[img] read at the places [at] (y, x), with premultiplied alpha."""
    a = img.astype(np.float32)
    alpha = nd.map_coordinates(a[..., 3], at, order=1)
    out = np.zeros_like(img)
    for i in range(3):
        c = nd.map_coordinates(a[..., i] * a[..., 3] / 255, at, order=1)
        out[..., i] = np.clip(c / np.maximum(alpha / 255, 1e-3), 0, 255) * (alpha > 0)
    out[..., 3] = np.clip(alpha, 0, 255)
    return out


def grounded(img, ground):
    """[img] moved so that its lowest px is just over the line [ground]."""
    return moved(img, 0, ground - 1 - np.where((img[..., 3] > 127).any(1))[0][-1])


def sheet_of(pics):
    return Image.fromarray(np.vstack([np.hstack(pics[:3]), np.hstack(pics[3:])]))


def swung(img, arm, degrees, soft=24):
    """The hand and forearm turned round the shoulder ([degrees] > 0: the hand
    goes left); what is round them follows, less and less over [soft] px."""
    points, (px, py) = arm
    pull = np.clip(1 - nd.distance_transform_edt(~mask(points)) / soft, 0, 1)
    pull = pull * pull * (3 - 2 * pull)
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    t = np.radians(degrees)
    back_x = px + (x - px) * np.cos(t) + (y - py) * np.sin(t)
    back_y = py - (x - px) * np.sin(t) + (y - py) * np.cos(t)
    return warped(img, [y + (back_y - y) * pull, x + (back_x - x) * pull])


def cells(direction):
    sheet = np.array(Image.open(SOURCE / f"brute_walk_{direction}_6_painted.png").convert("RGBA"))
    assert sheet.shape[:2] == (2 * CELL, 3 * CELL), direction
    sheet[sheet[..., 3] < 24] = 0
    return [sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL].copy() for r in (0, 1) for c in (0, 1, 2)]


def bright_trousers(img, by=1.14):
    """The olive of the trousers as bright as on the standing pictures."""
    hsv = np.asarray(Image.fromarray(img[..., :3]).convert("HSV")).astype(int)
    olive = (hsv[..., 0] > 27) & (hsv[..., 0] < 50) & (hsv[..., 1] > 55) & (hsv[..., 1] < 140)
    share = nd.gaussian_filter(olive.astype(np.float32), 0.7)[..., None]
    out = img.copy()
    out[..., :3] = np.clip(img[..., :3] * (1 + (by - 1) * share), 0, 255)
    return out


def side_legs():
    """The left sheet's legs, going on under the hem and where the hand was."""
    out = []
    for img, far in zip(cells("left"), FAR_LEG):
        img = bright_trousers(img)
        dark = nd.gaussian_filter(mask(far).astype(np.float32), 0.8)[..., None]
        img[..., :3] = (img[..., :3] * (1 + (FAR - 1) * dark)).astype(np.uint8)
        x0, x1, y1 = HAND
        img[WAIST:y1, x0:x1] = img[y1, x0:x1]
        img[215:WAIST] = img[WAIST]
        img[:215] = 0
        out.append(grounded(img, GROUND["left"]))
    return out


def standing_part(points, dx, dy):
    """What is inside [points] on the standing sheet, as big as the walking figures and
    with the sheet's corner at [dx], [dy] of a cell."""
    sheet = np.array(Image.open(SOURCE / "brute_stand_sides.png").convert("RGBA"))
    m = Image.new("L", sheet.shape[1::-1], 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    sheet[np.asarray(m) == 0] = 0
    small = sprite_cleanup.shrink_soft(sheet, 1 / SIZE)
    out = np.zeros((CELL, CELL, 4), np.uint8)
    x0, x1 = max(0, -dx), min(small.shape[1], CELL - dx)
    out[dy:dy + small.shape[0], x0 + dx:x1 + dx] = small[:CELL - dy, x0:x1]
    return out


def side(way, legs):
    dx, dy = AT[way]
    body = standing_part(BODY[way], dx, dy)
    y = np.arange(CELL)[:, None]
    shown = mask([(x * SIZE + dx, y * SIZE + dy) for x, y in FLY[way]]) | (y >= 250)
    points, pivot = ARM[way]
    arm = ([(x * SIZE + dx, y * SIZE + dy) for x, y in points], (pivot[0] * SIZE + dx, pivot[1] * SIZE + dy))
    # The near leg leads in picture 1, so the near arm is back there.
    back = SWING if way == "right" else -SWING
    turn = (lambda p: moved(p[:, ::-1], MIRROR - (CELL - 1), 0)) if way == "right" else (lambda p: p)
    return sheet_of([over(keep(turn(leg), shown), swung(body, arm, back * np.cos(np.pi * i / 3)))
                     for i, leg in enumerate(legs)])


# --- from the front and back

# Under this line are the legs, and the hands beside them.
HEM = {"down": 263, "up": 258}
# The forearms and hands, and how far they go (px down) when picture 1's foot is down:
# an arm swinging forward or back only looks longer or shorter from here.
HANG = {
    "down": [([(74, 175), (130, 175), (146, 292), (70, 292)], -2.5), ([(282, 190), (330, 190), (330, 292), (282, 292)], 2.5)],
    "up": [([(88, 188), (142, 188), (150, 286), (88, 286)], 2.5), ([(286, 170), (338, 170), (338, 288), (284, 288)], -2.5)],
}
FLIP = 415       # to the back: a leg at x is the other one at FLIP - x


def headed(img, other):
    """[img] moved so that its head lies on the one in [other]."""
    def head(a):
        return (a[15:110, 140:290, :3].astype(int).sum(2) + 60) * (a[15:110, 140:290, 3] > 127)
    _, dx, dy = min((np.abs(head(moved(img, dx, dy)) - head(other)).sum(), dx, dy)
                    for dx in range(-10, 11) for dy in range(-4, 5))
    return moved(img, dx, dy)


def lifted(img, left, top, knee, foot, middle):
    """The leg [left] or right of x [middle] drawn up under the line [top]: its knee
    (at y [knee]) and boot go up [foot] px, the thigh gets shorter."""
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    up = np.interp(y[:, 0], [top, knee - foot], [0, foot])[:, None] * np.ones_like(x)
    side = x < middle if left else x >= middle
    return warped(img, [y + up * side, x])


def nudged(img, points, dy, soft=16):
    """What is inside [points] moved [dy] px down, and what is round it a little."""
    pull = np.clip(1 - nd.distance_transform_edt(~mask(points)) / soft, 0, 1)
    pull = pull * pull * (3 - 2 * pull)
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    return warped(img, [y - dy * pull, x])


def legs_under(img, line):
    """Where the legs are under [line]: what hangs together with the feet. The hands
    end higher up."""
    low = img[..., 3] > 127
    low[:line] = False
    lab, _ = nd.label(low)
    feet = np.isin(lab, [n for n in np.unique(lab[340:]) if n])
    soft = nd.binary_dilation(feet, iterations=2)      # with their soft edge
    soft[:line] = False
    return soft


def front_or_back(way):
    pics = cells(way)
    pics = [headed(p, pics[1]) for p in pics]
    body = keep(pics[1], ~legs_under(pics[1], HEM[way]))
    legs = []
    for p in pics:
        legs.append(keep(p, legs_under(p, HEM[way])))
        legs[-1][HEM[way] - 12:HEM[way] + 1] = legs[-1][HEM[way] + 1]    # going on under the hem
    if way == "down":
        legs[2] = lifted(legs[2], False, 268, 312, 13, 207)
        legs[5] = lifted(legs[5], True, 268, 312, 13, 207)
    else:
        legs[5] = lifted(legs[5], True, 268, 312, 9, FLIP / 2)
        legs[2] = moved(legs[5][:, ::-1], FLIP - (CELL - 1), 0)
    out = []
    for i, leg in enumerate(legs):
        top = body
        for points, dy in HANG[way]:
            top = nudged(top, points, dy * np.cos(np.pi * i / 3))
        out.append(over(grounded(leg, GROUND[way]), top))
    return sheet_of(out)


def made():
    legs = side_legs()
    pictures = {way: side(way, legs) for way in ("right", "left")}
    pictures.update({way: front_or_back(way) for way in ("down", "up")})
    return {f"brute_walk_{way}_6.png": picture for way, picture in pictures.items()}


if __name__ == "__main__":
    for name, picture in made().items():
        picture.save(SOURCE / name)
        print("Wrote", name)
