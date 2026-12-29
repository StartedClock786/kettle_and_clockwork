#!/usr/bin/env python3
"""Repairs the Brute's six-picture side walks and makes him stand sideways
(29 Dec 2026).

The painted sheets have 2 rows of 3 pictures: near foot in front, far foot
lifted, far foot passing, then the same with the legs changed. What was wrong:

- right: the near shoulder was brass in pictures 1 and 4 and grey in the others,
  and picture 5 had the legs of picture 2;
- left: picture 1 had a plain glove on the far arm, which wears the gauntlet;
- both: the arms were in another place from picture to picture and would twitch.

So all pictures of a direction have the upper body of picture 2 (right: with the
brass shoulder of picture 1), in the same place. Over that still body the near arm
swings a little, evenly and against the legs, about as much as the Vampire's (user,
29 Dec 2026; [SWING]). The legs are the left sheet's, to the right flipped. Standing is picture 2
with the far leg of picture 5 on the ground.

Reads `source/brute_walk_<direction>_6_painted.png`, writes
`source/brute_sides.png`, right (2 rows) and left (2 rows), and
`source/brute_stand.png`, right and left. `sprites.json` gives the standing ones an
"anchor", so his body stays where it is when he stops.
Positions are px in a picture's cell.

    python3 tools/sprites/brute_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent / "source"
CELL = 416
MIRROR = 414          # a left leg at x is a right one at MIRROR - x
SWING = 1.6           # degrees the arm swings each way, against the legs
SOLE = 386            # every picture's lowest px, so the body stays at one height
WAIST = 274           # under the hem: from here down the legs are visible

# The brass shoulder in picture 1 to the right, and its way to picture 2.
BRASS = [(156, 119), (162, 113), (172, 111), (176, 114), (185, 111), (196, 114), (206, 121),
         (213, 130), (217, 141), (218, 155), (214, 164), (205, 169), (197, 175), (194, 186),
         (190, 191), (180, 190), (168, 184), (157, 181), (147, 182), (145, 178), (149, 165),
         (142, 163), (141, 158), (145, 150), (147, 140), (152, 131), (157, 127)]
BRASS_TO = (-3, 4)

# The upper body in picture 2, down to the hem and the hand.
BODY = {
    "right": [(60, 0), (300, 0), (300, 249), (266, 249), (270, 262), (258, 273), (253, 249), (236, 249),
              (235, 268), (233, 286), (218, 293), (206, 296), (196, 298), (184, 292), (184, 282),
              (180, 270), (168, 271), (160, 268), (148, 263), (134, 256), (60, 256)],
    "left": [(100, 0), (330, 0), (330, 248), (276, 248), (264, 253), (252, 258), (246, 262), (232, 264),
             (229, 270), (226, 276), (216, 281), (204, 281), (192, 278), (185, 271), (184, 267),
             (170, 267), (164, 258), (161, 265), (148, 260), (100, 260)],
}
# The hand and forearm, which stay stiff, and the shoulder they swing round.
ARM = {
    "right": ([(149, 222), (164, 205), (184, 198), (203, 202), (216, 238), (229, 248), (234, 265),
               (232, 285), (196, 297), (184, 292), (182, 268), (174, 264)], (174, 150)),
    "left": ([(200, 205), (224, 204), (248, 215), (250, 235), (234, 250), (230, 268), (216, 280),
              (192, 277), (185, 262), (187, 245), (197, 235)], (234, 150)),
}
# Where a hand covers the legs, by picture (x from, x to, y down to): filled with
# what is under it.
HANDS = [(224, 285, 283), (184, 236, 282), (176, 233, 282), (130, 184, 268), (186, 241, 282), (168, 229, 278)]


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


def legs_of(img, hand):
    """The legs alone, going on under the hem and where the hand was."""
    out = img.copy()
    x0, x1, y1 = hand
    out[WAIST:y1, x0:x1] = out[y1, x0:x1]
    out[250:WAIST] = out[WAIST]
    out[:250] = 0
    return moved(out, 0, SOLE - 1 - np.where((out[..., 3] > 127).any(1))[0][-1])


def standing(pics):
    """Picture 2's near leg, and the far one of picture 5 a little ahead."""
    near = keep(legs_of(pics[1], HANDS[1]),
                ~mask([(245, 250), (240, 266), (231, 283), (223, 293), (220, 308), (220, 328), (224, 334), (225, 345),
                       (225, 392), (330, 392), (330, 250)]))
    far = keep(legs_of(pics[4], HANDS[4]),
               mask([(140, 250), (187, 250), (188, 265), (192, 279), (197, 296), (202, 310), (214, 327),
                     (225, 330), (225, 392), (140, 392)]))
    # Leaning ahead: the foot goes 20 px, the hip stays.
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32)
    far = warped(far, [y + 3, x + np.clip((y - 262) / 118, 0, 1) * 20])
    far[..., :3] = (far[..., :3] * 0.8).astype(np.uint8)
    return outlined(over(far, near))


def outlined(img, wide=2):
    """A dark line where the lifted legs were cut off."""
    solid = img[..., 3] > 127
    rim = solid & ~nd.binary_erosion(solid, iterations=wide)
    rim[:252] = False
    out = img.copy()
    out[rim, :3] = np.minimum(out[rim, :3], (14, 10, 20))
    return out


def flipped(img):
    return moved(img[:, ::-1], MIRROR - (CELL - 1), 0)


def made():
    right, left = cells("right"), cells("left")
    chest = over(right[1], moved(keep(right[0], mask(BRASS)), *BRASS_TO))
    bodies = {"right": keep(chest, mask(BODY["right"])), "left": keep(left[1], mask(BODY["left"]))}
    legs = [legs_of(p, h) for p, h in zip(left, HANDS)]
    stand = standing(left)
    rows, last = [], []
    for way in ("right", "left"):
        turn = flipped if way == "right" else (lambda p: p)
        # The near leg leads in picture 1, so the near arm is back there.
        back = SWING if way == "right" else -SWING
        pics = [over(turn(leg), swung(bodies[way], ARM[way], back * np.cos(np.pi * i / 3)))
                for i, leg in enumerate(legs)]
        rows += [np.hstack(pics[:3]), np.hstack(pics[3:])]
        last.append(over(turn(stand), bodies[way]))
    return {"brute_sides.png": Image.fromarray(np.vstack(rows)),
            "brute_stand.png": Image.fromarray(np.hstack(last))}


if __name__ == "__main__":
    for name, picture in made().items():
        picture.save(SOURCE / name)
        print("Wrote", name)
