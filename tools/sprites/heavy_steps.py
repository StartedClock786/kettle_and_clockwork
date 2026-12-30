#!/usr/bin/env python3
"""Repairs the Heavy's walks (Slice 5 chunk 3).

- Left: the painted sheet takes the same step twice and its feet slide (user).
  The leg he stands on in picture 2 is cut into shin and boot, gets a thigh, and
  is posed anew in 8 pictures under the one body of picture 2. The planted foot
  moves back evenly, so with the `"stride"` in ArtCatalog it stays where it is on
  the ground. The far leg is the same leg, darker. Picture 1 is how he stands.
- Right: the left side, flipped.
- Up: picture 6 repeats picture 3, the left foot ahead. It gets the legs of
  picture 3, mirrored.

Down needs no repair. Reads `source/heavy_walk_left_painted.png` and
`..._up_painted.png`, writes `source/heavy_walk_sides.png` (rows: left, right,
standing left and right) and `heavy_walk_up.png`.

    python3 tools/sprites/heavy_steps.py
"""
from math import acos, atan2, cos, degrees, hypot, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways

# ------------------------------------------------------------------ sides
# Everything in the cell px of picture 2.
BODY = [(0, 0), (416, 0), (416, 300), (262, 288), (232, 288), (229, 276), (227, 262), (224, 262),
        (218, 275), (214, 285), (210, 300), (204, 309), (197, 318), (189, 313), (184, 307),
        (180, 302), (171, 300), (170, 272), (166, 270), (162, 286), (150, 282), (150, 270), (0, 270)]
SHIN = [(203, 323), (202, 306), (209, 298), (219, 296), (230, 298), (237, 305), (239, 312), (253, 313),
        (255, 330), (255, 360), (250, 369), (242, 374), (230, 367), (213, 365), (212, 352), (209, 335)]
BOOT = [(213, 362), (222, 363), (236, 369), (242, 372), (243, 356), (253, 356), (253, 393), (238, 393),
        (225, 399), (205, 399), (192, 394), (193, 383), (203, 374)]
KNEE, ANKLE = (226, 316), (231, 366)   # the joints of the cut-out leg
TOE, HEEL, SOLE = 200, 248, 396        # where the boot touches the ground
NEAR_HIP, FAR_HIP = (230, 262), (214, 259)
FAR_UP = 4                             # the far foot is this much further up the screen
THIGH = 56
SEAT_OF = [(164, 240), (250, 240), (250, 280), (168, 280)]   # trousers behind the apron
LEATHER, CLOTH = (42, 24, 17, 255), (47, 38, 28, 255)
FAR = 0.62                             # how bright the far leg is
PICTURES = 8
STEP = 48             # the foot lands this far ahead of its hip and leaves as far behind
STANCE = 0.6          # share of the round a foot is on the ground
LIFT = 15             # how high the ankle comes
STRIDE = 2 * STEP / STANCE   # px walked in one round


def cell(sheet, picture):
    y, x = (picture - 1) // 3 * CELL, (picture - 1) % 3 * CELL
    return sheet[y:y + CELL, x:x + CELL]


def cut(img, outline):
    mask = Image.new("L", (CELL * 4, CELL * 4))
    ImageDraw.Draw(mask).polygon([(x * 4, y * 4) for x, y in outline], fill=255)
    out = img.copy()
    share = np.asarray(mask.resize((CELL, CELL), Image.BOX), np.float32) / 255
    out[..., 3] = (out[..., 3] * share).round()
    return Image.fromarray(out)


def turned(part, joint, to, angle):
    """[part] turned by [angle] (radians, clockwise on the screen) round [joint],
    which comes to lie on [to]."""
    c, s = cos(angle), sin(angle)
    return part.convert("RGBa").transform(part.size, Image.AFFINE, (
        c, s, joint[0] - c * to[0] - s * to[1],
        -s, c, joint[1] + s * to[0] - c * to[1]), Image.BICUBIC).convert("RGBA")


def foot(phase):
    """The foot at [phase] of its round: how far behind the hip, how high, and how
    far the boot is tipped (positive: on its toe)."""
    if phase < STANCE:
        t = phase / STANCE
        tip = -0.30 * max(0, 1 - t / 0.2) + 0.45 * max(0, (t - 0.7) / 0.3)
        return -STEP + 2 * STEP * t, 0.0, tip
    t = (phase - STANCE) / (1 - STANCE)
    ease = t * t * (3 - 2 * t)
    tip = 0.45 + (0.25 * sin(pi * min(1, t * 2)) if t < 0.5 else 0) - 0.75 * ease
    return STEP - 2 * STEP * ease, LIFT * sin(pi * t) ** 0.8, tip


def ankle_of(hip_x, ground, phase):
    """The ankle for the foot: the boot tips over its toe or its heel, and that
    spot is what stays on the ground."""
    back, up, tip = foot(phase)
    x = hip_x + back + ANKLE[0] - NEAR_HIP[0]
    pivot = (TOE + 8 if tip > 0 else HEEL - 4) - ANKLE[0]
    px, py = pivot, SOLE - ANKLE[1]
    # Tipping onto the toe turns the boot anticlockwise: he faces left.
    a = -tip
    at = x + pivot - (cos(a) * px - sin(a) * py), ground - up - (sin(a) * px + cos(a) * py)
    return at, a


def thigh(hip, knee):
    big = 4
    img = Image.new("RGBA", (CELL * big, CELL * big))
    d = ImageDraw.Draw(img)
    along = atan2(knee[1] - hip[1], knee[0] - hip[0])
    nx, ny = -sin(along), cos(along)
    for grow, colour in ((0, (12, 10, 9, 255)), (-3, CLOTH), (-7, (62, 50, 36, 255))):
        r0, r1 = 25 + grow, 19 + grow
        ends = [(hip[0] + nx * r0, hip[1] + ny * r0), (knee[0] + nx * r1, knee[1] + ny * r1),
                (knee[0] - nx * r1, knee[1] - ny * r1), (hip[0] - nx * r0, hip[1] - ny * r0)]
        d.polygon([(x * big, y * big) for x, y in ends], fill=colour)
        for (x, y), r in ((hip, r0), (knee, r1)):
            d.ellipse([(x - r) * big, (y - r) * big, (x + r) * big, (y + r) * big], fill=colour)
    return img.resize((CELL, CELL), Image.LANCZOS)


def leg(parts, hip, ground, phase):
    """(thigh, boot and shin) pictures of one leg."""
    shin, boot = parts
    ankle, tip = ankle_of(hip[0], ground, phase)
    lower = hypot(ANKLE[0] - KNEE[0], ANKLE[1] - KNEE[1])
    dx, dy = ankle[0] - hip[0], ankle[1] - hip[1]
    far = min(hypot(dx, dy), THIGH + lower - 0.2)
    bend = acos((THIGH ** 2 + far ** 2 - lower ** 2) / (2 * THIGH * far))
    along = atan2(dy, dx) + bend          # the knee is on the left, ahead
    knee = hip[0] + THIGH * cos(along), hip[1] + THIGH * sin(along)
    turn = atan2(ankle[1] - knee[1], ankle[0] - knee[0]) - atan2(ANKLE[1] - KNEE[1], ANKLE[0] - KNEE[0])
    low = Image.new("RGBA", (CELL, CELL))
    # Dark leather behind the joint, so no gap opens when the boot tips.
    ImageDraw.Draw(low).ellipse([ankle[0] - 13, ankle[1] - 9, ankle[0] + 17, ankle[1] + 15], fill=LEATHER)
    low.alpha_composite(turned(boot, ANKLE, ankle, tip))
    low.alpha_composite(turned(shin, KNEE, knee, turn))
    return thigh(hip, knee), low


def darker(img):
    out = np.array(img).astype(np.float32)
    out[..., :3] *= FAR
    return Image.fromarray(out.round().astype(np.uint8))


def step(painted, number):
    """Picture [number] (from 0) of the walk to the left."""
    img = cell(painted, 2)
    parts = cut(img, SHIN), cut(img, BOOT)
    body = cut(img, BODY)
    phase = number / PICTURES
    # He is lowest when a foot has just landed, highest when the legs pass.
    drop = round(3 + 3 * cos(4 * pi * (phase - 0.05)))
    out = Image.new("RGBA", (CELL, CELL))
    for part in leg(parts, (FAR_HIP[0], FAR_HIP[1] + drop), SOLE - FAR_UP, (phase + 0.5) % 1):
        out.alpha_composite(darker(part))
    ImageDraw.Draw(out).polygon([(x, y + drop) for x, y in SEAT_OF], fill=CLOTH)
    upper, lower = leg(parts, (NEAR_HIP[0], NEAR_HIP[1] + drop), SOLE, phase)
    out.alpha_composite(upper)
    moved = Image.new("RGBA", (CELL, CELL))
    moved.paste(body, (0, drop))
    out.alpha_composite(moved)
    out.alpha_composite(lower)
    return np.array(out)


def sides(painted):
    left = [step(painted, i) for i in range(PICTURES)]
    stand = cell(painted, 1)
    empty = np.zeros_like(stand)
    rows = [left, [p[:, ::-1] for p in left],
            [stand, stand[:, ::-1]] + [empty] * (PICTURES - 2)]
    return np.concatenate([np.concatenate(r, axis=1) for r in rows])


# --------------------------------------------------------------------- up
# From the seat of his trousers down, between the plates at his hips.
SEAT, PLATES = 260, 286        # the plates end above PLATES
MIDDLE = 417                   # twice the x between his legs
SEAT_X, LEGS_X = 142, 138      # the box's left side, above and below PLATES


def up(painted):
    out = painted.copy()
    legs, to = cell(painted, 3), cell(out, 6)
    for top, bottom, x in (SEAT, PLATES, SEAT_X), (PLATES, CELL, LEGS_X):
        box = slice(top, bottom), slice(x, MIDDLE - x + 1)
        to[box] = legs[box][:, ::-1]
    return out


# sheet to write -> the painted one, what to do with it
REPAIRS = {
    "heavy_walk_sides": ("heavy_walk_left_painted", sides),
    "heavy_walk_up": ("heavy_walk_up_painted", up),
}


def made(name):
    source, repair = REPAIRS[name]
    painted = np.array(Image.open(SOURCE / f"{source}.png").convert("RGBA"))
    assert painted.shape[:2] == (2 * CELL, 3 * CELL), source
    return repair(painted)


def main():
    for name in REPAIRS:
        Image.fromarray(made(name)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
