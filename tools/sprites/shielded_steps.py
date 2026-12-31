#!/usr/bin/env python3
"""Repairs the Shielded's walks (Slice 5 chunk 3).

- Right: row 2 repeats row 1, and the mace swings up in every long stride. So
  the painted leg is cut into trousers, shin and boot and posed anew in 8
  pictures, under one body with the mace held low. The foot on the ground moves
  back by the same distance from picture to picture, so with the "stride" in
  ArtCatalog it stands still on the floor. The far leg is darker. In the game,
  left is right flipped.
- Back: picture 3 has the same foot behind as picture 6. It gets the legs of 6,
  mirrored, in front of its own mace.

The front needs no repair. Reads `source/shielded_walk_<right|up>_painted.png`
and writes `source/shielded_walk_<right|up>.png`.

    python3 tools/sprites/shielded_steps.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways

# --- right: the parts, outlined in cell px of the picture they come from ---
BODY = (4, [(100, 0), (330, 0), (330, 262), (285, 262), (279, 296), (268, 301), (252, 305),
            (246, 303), (236, 291), (229, 286), (209, 281), (200, 280), (182, 277), (180, 270),
            (175, 272), (170, 276), (160, 275), (148, 268), (100, 262)])
TROUSERS = (6, [(146, 284), (172, 284), (191, 288), (192, 296), (188, 310), (176, 323), (169, 331),
                (156, 330), (146, 325), (137, 315), (132, 307), (141, 297), (147, 291)])
SHIN = (4, [(212, 324), (242, 324), (243, 336), (248, 342), (246, 350), (238, 350), (232, 344),
            (231, 352), (209, 351)])
BOOT = (4, [(209, 349), (231, 350), (233, 341), (238, 342), (242, 349), (272, 362), (272, 376), (209, 376)])
# Where they hang together, in the same px.
HIP, KNEE_UP = (178, 274), (157, 311)       # on the trousers
KNEE, ANKLE = (228, 307), (226, 350)        # on the shin
SOLE = 372                                  # the ground, and the boot's sole
HEEL, BALL = (214, SOLE), (262, SOLE)       # on the boot
THIGH = math.dist(HIP, KNEE_UP)
CALF = math.dist(KNEE, ANKLE)
CLOTH, WRAPS, LEATHER, LINE = (45, 38, 34), (139, 114, 80), (62, 40, 27), (14, 11, 10)
FAR = 0.62            # how bright the far leg is

# --- right: the walk ---
PACE = 21             # px the foot on the ground moves back per picture
HIP_Y = 264
HIP_X = {"near": 204, "far": 213}
FAR_UP = 3            # the far foot stands a little further up the picture
# One leg's round: (what the boot turns on, its x from the middle in PACEs,
# how high over the ground, how far the toe points down in degrees).
STEPS = [(HEEL, 2, 0, -16), (HEEL, 1, 0, 0), (HEEL, 0, 0, 0), (HEEL, -1, 0, 0),
         (BALL, -2, 0, 30), (BALL, -1.35, 13, 40), (HEEL, 0.1, 13, 8), (HEEL, 1.6, 9, -14)]
BOB = [4, 2, 0, 1]    # how far the body sinks

# --- back ---
MIDDLE = 206          # between the legs
HEM = 278             # just below the tunic
MACE = [(203, 270), (213, 274), (214, 292), (210, 306), (198, 306), (198, 292)]


def cell(sheet, picture, across=3):
    y, x = (picture - 1) // across * CELL, (picture - 1) % across * CELL
    return sheet[y:y + CELL, x:x + CELL]


def outline(shape, soft=0.7):
    mask = Image.new("L", (CELL, CELL))
    ImageDraw.Draw(mask).polygon(shape, fill=255)
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(soft)), np.float32) / 255


def part(painted, source):
    picture, shape = source
    img = cell(painted, picture).copy()
    img[..., 3] = (img[..., 3] * outline(shape)).round()
    return Image.fromarray(img)


def under(img, draw):
    """[img] with something drawn behind it, for the ends that other parts hide."""
    back = Image.new("RGBA", (img.width * 4, img.height * 4))
    draw(ImageDraw.Draw(back))
    back = back.convert("RGBa").resize(img.size, Image.BOX).convert("RGBA")
    return Image.alpha_composite(back, img)


def big(*points):
    """Points for [under], which draws 4 times as large, for smooth edges."""
    return [(4 * x, 4 * y) for x, y in points]


def parts(painted):
    trousers = under(part(painted, TROUSERS), lambda d: (
        d.polygon(big((150, 290), (160, 258), (200, 281), (192, 294)), fill=CLOTH, outline=LINE, width=8),
        d.ellipse(big((HIP[0] - 20, HIP[1] - 20), (HIP[0] + 20, HIP[1] + 20)), fill=CLOTH)))
    shin = under(part(painted, SHIN), lambda d: d.rectangle(
        big((217, 302), (240, 326)), fill=WRAPS, outline=LINE, width=8))
    boot = under(part(painted, BOOT), lambda d: d.ellipse(big((214, 341), (238, 360)), fill=LEATHER))
    return trousers, shin, boot


def turned(point, degrees):
    a = math.radians(degrees)
    return (point[0] * math.cos(a) - point[1] * math.sin(a), point[0] * math.sin(a) + point[1] * math.cos(a))


def put(img, pivot, to, degrees):
    """[img] turned clockwise by [degrees] round [pivot], which lands on [to]."""
    a = math.radians(degrees)
    c, s = math.cos(a), math.sin(a)
    # From a px of the result back to the painted one.
    back = (c, s, pivot[0] - c * to[0] - s * to[1], -s, c, pivot[1] + s * to[0] - c * to[1])
    return img.convert("RGBa").transform(img.size, Image.AFFINE, back, Image.BILINEAR).convert("RGBA")


def angle(a, b):
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def leg(pieces, hip, foot, step):
    """One leg from [hip], its boot on the ground at [foot] (x, y)."""
    pivot, along, lift, pitch = step
    trousers, shin, boot = pieces
    # BALL is measured from the heel's place, so the foot rolls without sliding.
    at = (foot[0] + along * PACE + pivot[0] - HEEL[0] - 14, foot[1] - lift)
    d = turned((ANKLE[0] - pivot[0], ANKLE[1] - pivot[1]), pitch)
    ankle = (at[0] + d[0], at[1] + d[1])
    reach = math.dist(hip, ankle)
    stretch = max(1.0, reach / (THIGH + CALF - 0.5))   # never more than a few %
    assert stretch < 1.06, (step, stretch)
    a, b = THIGH * stretch, CALF * stretch
    bend = math.acos(max(-1.0, min(1.0, (a * a + reach * reach - b * b) / (2 * a * reach))))
    line = math.atan2(ankle[1] - hip[1], ankle[0] - hip[0]) - bend     # the knee goes forward
    knee = (hip[0] + a * math.cos(line), hip[1] + a * math.sin(line))
    out = put(boot, ANKLE, ankle, pitch)
    out = Image.alpha_composite(out, put(shin, KNEE, knee, angle(knee, ankle) - angle(KNEE, ANKLE)))
    return Image.alpha_composite(out, put(trousers, HIP, hip, angle(hip, knee) - angle(HIP, KNEE_UP)))


def right(painted):
    body, pieces = part(painted, BODY), parts(painted)
    out = np.zeros((2 * CELL, 4 * CELL, 4), np.uint8)
    for i in range(8):
        sink = BOB[i % 4]
        img = Image.new("RGBA", (CELL, CELL))
        for side, step, up in (("far", STEPS[(i + 4) % 8], FAR_UP), ("near", STEPS[i], 0)):
            x = HIP_X[side]
            limb = np.array(leg(pieces, (x, HIP_Y + sink - up), (x, SOLE - up), step))
            if side == "far":
                limb[..., :3] = (limb[..., :3] * FAR).round()
            img = Image.alpha_composite(img, Image.fromarray(limb))
        img = Image.alpha_composite(img, ImageChops.offset(body, 0, sink))
        cell(out, i + 1, 4)[:] = np.asarray(img)
    return out


def up(painted):
    out = painted.copy()
    legs = cell(painted, 6).astype(np.float32)
    legs[..., 3] *= 1 - outline(MACE)
    legs = np.roll(legs[:, ::-1], 2 * MIDDLE - (CELL - 1), 1)
    legs[:HEM] = 0
    legs[:, :150] = legs[:, 262:] = 0
    own = cell(out, 3)
    mace = own[HEM:].astype(np.float32)
    mace[..., 3] *= outline(MACE)[HEM:]
    clean = own.copy()
    clean[HEM:, 150:262] = mace.round().astype(np.uint8)[:, 150:262]
    own[:] = np.asarray(Image.alpha_composite(
        Image.fromarray(clean), Image.fromarray(legs.round().astype(np.uint8))))
    return out


REPAIRS = {"shielded_walk_right": right, "shielded_walk_up": up}


def made(name):
    painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
    assert painted.shape[:2] == (2 * CELL, 3 * CELL), name
    return REPAIRS[name](painted)


def main():
    for name in REPAIRS:
        Image.fromarray(made(name)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
