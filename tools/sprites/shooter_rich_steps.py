#!/usr/bin/env python3
"""Makes the rich Shooter's three walks from the painted sheets (31 Dec 2026).

Right: the painted row 2 takes the same step as row 1, so her legs never change places.
One painted boot (shaft and foot, from picture 2) is posed anew in 8 pictures
under one body, with new breeches: a planted foot moves back exactly as fast as
the ground. The far leg is darker. The sheet has 2 rows of 4 pictures, played
1 to 8; one round is ROUND world px long ("stride" in ArtCatalog). Left is right
flipped.
Front and back: every picture gets the body of picture 1 over its own legs, so
face, gun and buttons stay still. From the front the painted pictures are put in
the order 2, 1, 3, 5, 4, 6: the foot swings, lands and rolls back. From behind
picture 6 repeated picture 3, so it has the legs of 3, mirrored. Both are played
1 to 6.

Reads `source/shooter_rich_walk_<right|down|up>_painted.png`, writes
`source/shooter_rich_walk_<right|down|up>.png`.

    python3 tools/sprites/shooter_rich_steps.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
W, H = 448, 378       # one painted cell
BIG = 4               # new shapes are drawn this much larger, then shrunk

PICTURES = 8
ROUND = 50            # world px she walks in one round
TRAVEL = ROUND * 3.84 # the same on the sheet
STANCE = 0.58         # the part of a round a foot is on the ground
HEEL_AT = 50          # how far in front of the hips the heel lands
GROUND = 366
HIPS = (207, 236)
FAR = 0.68            # how bright the far leg is
FAR_UP = 5            # the far foot stands a little higher in the picture

# All from picture 2, in px of its cell.
SHIN = [(156, 284), (191, 284), (189, 300), (184, 322), (178.5, 332), (176, 339), (161, 339), (156, 332), (155, 310)]
KNEE, SHIN_LENGTH, THIGH_LENGTH = (174, 279), 59, 43
FOOT = [(157, 335), (163, 333), (178, 333), (182, 339), (200, 352), (200, 370), (150, 370), (150, 345)]
ANKLE, SOLE, HEEL, BALL = (170, 338), 28, -9, 14
# What is not her coat: the opening, and all below the hem.
OPENING = [(192.3, 230.5), (201.5, 234.5), (209, 217), (216, 233), (223, 229.5), (228.5, 243), (240, 275)]
BELOW = [(247, 271.5), (252, 264), (300, 264), (300, 378), (100, 378), (100, 268), (140, 268.5),
         (150, 275), (160, 280), (177, 282.6), (178.6, 281.5)]
OUTSIDE = [(228, 195), (234.5, 219), (247, 253), (300, 253), (300, 195)]   # nothing of a leg shows here
PELVIS = [*OPENING[:5], (227, 239), (190, 239)]
LINING = [(188, 236), (228, 236), (234, 272), (215, 277), (201, 279), (198, 262), (191, 279), (180, 280)]
CLOTH, SHADE, INSIDE, LINE = (216, 193, 158), (163, 138, 107), (72, 17, 27), (14, 8, 8)

# --- Front and back. ---
# (painted picture whose legs these are, mirrored?, how far the body sinks)
ORDER = {
    "down": [(p, False, None) for p in (2, 1, 3, 5, 4, 6)],    # sinks as painted
    "up": [(1, False, 1), (2, False, 0), (3, False, 2), (4, False, 1), (5, False, 0), (3, True, 2)],
}
MIDDLE = 223          # of the back of her coat in picture 1
# Front: the coat's hem in picture 1 with the opening, where the legs begin at JOIN.
JOIN = 256
FRONT_LEGS = [(200, 240), (248, 240), (254, 274), (264, 277), (290, 300), (290, H), (150, H), (150, 300),
              (182, 278), (193, 275)]
FRONT_HEM = [(168, 266), (175, 272.5), (185, 278.5), (194.5, 281), (197, 274), (201.5, JOIN), (246.5, JOIN),
             (250, 270), (252.5, 280.5), (262, 276.5), (269, 270), (273, 266)]
# Back: the coat's hem in picture 1, left to right. Above it all is body.
BACK_LEGS = [(191, 278.5), (254, 278.5), (262, 286), (290, 300), (290, H), (150, H), (150, 300), (186, 286)]
HEM = [(172, 269.5), (178, 273), (190, 278), (202, 283), (221, 285), (228, 285), (245, 283),
       (255, 279), (266, 274), (277, 269)]


def cell(sheet, picture, columns):
    y, x = (picture - 1) // columns * H, (picture - 1) % columns * W
    return sheet[y:y + H, x:x + W]


def outline(shape, soft=0.6):
    mask = Image.new("L", (W * BIG, H * BIG))
    ImageDraw.Draw(mask).polygon([(x * BIG, y * BIG) for x, y in shape], fill=255)
    mask = mask.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(soft))
    return np.asarray(mask, np.float32) / 255


def cut(img, share):
    out = img.copy()
    out[..., 3] = (out[..., 3] * share).round()
    return out


def stack(*layers):
    """Bottom first."""
    out = Image.fromarray(layers[0])
    for layer in layers[1:]:
        out = Image.alpha_composite(out, Image.fromarray(layer))
    return np.array(out)


def mapped(img, matrix):
    """An affine move in premultiplied colours, so no edge gets lighter."""
    pre = img.astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255
    pre = Image.fromarray(pre.round().astype(np.uint8), "RGBa")
    bands = [b.transform((W, H), Image.AFFINE, matrix, Image.BICUBIC) for b in pre.split()]
    return np.array(Image.merge("RGBa", bands).convert("RGBA"))


def pinned(img, angle, at, to, longer=1.0):
    """[img] turned clockwise by [angle] degrees about its spot [at], which goes to [to]."""
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    d, e = -s / longer, c / longer
    return mapped(img, (c, s, at[0] - c * to[0] - s * to[1], d, e, at[1] - d * to[0] - e * to[1]))


def smooth(t):
    t = min(max(t, 0), 1)
    return t * t * (3 - 2 * t)


def ankle(at):
    """Where the ankle is [at] this part of its round: x from the hips, y, and the
    foot's angle (toes down is more)."""
    if at >= STANCE:                         # in the air
        part = (at - STANCE) / (1 - STANCE)
        x0, y0, a0 = ankle(STANCE - 1e-6)
        x1, y1, a1 = ankle(0)
        return (x0 + (x1 - x0) * (0.35 * part + 0.65 * smooth(part)),
                y0 + (y1 - y0) * part - 12 * math.sin(math.pi * part),
                a0 * (1 - smooth(part / 0.75)) + a1 * smooth((part - 0.45) / 0.55))
    if at < 0.08:                            # rolling off the heel, later off the ball
        angle, pivot = -18 * (1 - at / 0.08), HEEL
    else:
        angle, pivot = 38 * smooth((at - 0.36) / (STANCE - 0.36)), BALL
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    x = HEEL_AT - TRAVEL * at + pivot
    return x - (c * pivot - s * SOLE), GROUND - (s * pivot + c * SOLE), angle


def breeches(hip, knee):
    """The thigh, wide at the hip, with a round knee: (black shape, cloth)."""
    length = math.dist(hip, knee)
    along = ((knee[0] - hip[0]) / length, (knee[1] - hip[1]) / length)
    side = (along[1], -along[0])             # to her front
    made = []
    for grow in (0, 2.4):
        img = Image.new("RGBA", (W * BIG, H * BIG), (*LINE, 0) if not grow else (*CLOTH, 0))
        draw = ImageDraw.Draw(img)

        def spot(down, out):
            return ((hip[0] + along[0] * down + side[0] * out) * BIG,
                    (hip[1] + along[1] * down + side[1] * out) * BIG)

        def ball(at, r, fill):
            draw.ellipse([(at[0] - r) * BIG, (at[1] - r) * BIG, (at[0] + r) * BIG, (at[1] + r) * BIG], fill=fill)

        top, low = 19 - grow, 14.5 - grow
        colour = (*(CLOTH if grow else LINE), 255)
        draw.polygon([spot(-8, top), spot(length, low), spot(length, -low), spot(-8, -top)], fill=colour)
        ball(knee, low, colour)
        if grow:
            shade = (*SHADE, 255)
            draw.polygon([spot(-8, -top), spot(length + 3, -low), spot(length + 3, -low + 6),
                          spot(length * 0.5, -top + 9), spot(-8, -top + 6)], fill=shade)
            draw.polygon([spot(length * 0.55, -3), spot(length * 0.95, 4), spot(length * 0.7, -2)], fill=shade)
        made.append(np.array(img.filter(ImageFilter.GaussianBlur(BIG * 0.5)).resize((W, H), Image.LANCZOS)))
    # The shade must not leave the cloth.
    made[1][..., 3] = np.minimum(made[1][..., 3], made[0][..., 3])
    return made


def leg(shin, foot, at, hip, up):
    x, y, angle = ankle(at)
    x, y = x + HIPS[0], y - up
    dx, dy = x - hip[0], y - hip[1]
    far = math.hypot(dx, dy)
    longer = max(1.0, far / (THIGH_LENGTH + SHIN_LENGTH) / 0.995)
    a, b = THIGH_LENGTH * longer, SHIN_LENGTH * longer
    turn = math.atan2(dx, dy) + math.acos(max(-1, min(1, (a * a + far * far - b * b) / (2 * a * far))))
    knee = (hip[0] + a * math.sin(turn), hip[1] + a * math.cos(turn))
    # The painted boot leans back by this much from knee to ankle.
    lean = math.atan2(ANKLE[0] - KNEE[0], ANKLE[1] - KNEE[1])
    below = math.atan2(x - knee[0], y - knee[1])
    black, cloth = breeches(hip, knee)
    joint = Image.new("RGBA", (W, H))
    ImageDraw.Draw(joint).ellipse((x - 6, y - 6, x + 6, y + 6), fill=(30, 25, 25, 255))
    return stack(black, np.array(joint), pinned(foot, angle, ANKLE, (x, y)),
                 pinned(shin, -math.degrees(below - lean), KNEE, knee, longer), cloth)


def right(painted):
    step = cell(painted, 2, 3).copy()
    shin, foot = cut(step, outline(SHIN)), cut(step, outline(FOOT))
    pelvis = cut(step, outline(PELVIS, 1.0))
    body = cut(step, 1 - outline(OPENING + BELOW, 0.4))
    big = Image.new("RGBA", (W * BIG, H * BIG), (*LINE, 0))
    ImageDraw.Draw(big).polygon([(x * BIG, y * BIG) for x, y in LINING], fill=(*INSIDE, 255),
                                outline=(*LINE, 255), width=2 * BIG)
    lining = np.array(big.resize((W, H), Image.LANCZOS))
    inside = 1 - outline(OUTSIDE)
    out = np.zeros((2 * H, PICTURES // 2 * W, 4), np.uint8)
    for i in range(PICTURES):
        at = i / PICTURES
        lower = 2.5 * math.cos(4 * math.pi * (at - 0.06)) - 1.5
        turn = 5 * math.cos(2 * math.pi * at)                 # the hips turn with the legs
        near = leg(shin, foot, at, (HIPS[0] - 5 + turn, HIPS[1] + lower), 0)
        far = leg(shin, foot, (at + 0.5) % 1, (HIPS[0] + 1 - turn, HIPS[1] + lower), FAR_UP)
        far[..., :3] = (far[..., :3] * FAR).round()
        down = round(lower)
        hidden = np.roll(inside, down, 0)
        near, far = cut(near, hidden), cut(far, hidden)
        cell(out, i + 1, PICTURES // 2)[:] = stack(
            np.roll(lining, down, 0), far, near, np.roll(pelvis, down, 0), np.roll(body, down, 0))
    return out


def shift(img, body):
    """How far to move [img] so its coat lies on [body]'s."""
    def coat(of):
        return (of[..., :3].astype(np.float32) * (of[..., 3:] / 255))[80:262]
    want, best = coat(body), None
    for dy in range(-5, 6):
        for dx in range(-20, 21):
            miss = np.abs(coat(np.roll(img, (dy, dx), (0, 1))) - want).mean()
            if best is None or miss < best[0]:
                best = miss, dx, dy
    return best


def new_body(painted, side):
    out = np.zeros_like(painted)
    body = cell(painted, 1, 3)
    y = np.mgrid[0:H, 0:W][0]
    hem = FRONT_HEM if side == "down" else HEM
    share = outline([(0, 0), (0, hem[0][1]), *hem, (W, hem[-1][1]), (W, 0)], 0.4)
    if side == "down":                       # the breeches change softly into the legs' own
        inside = outline([(203, 240), (245, 240), (248, 262), (199, 262)])
        share = share * (1 - inside * np.clip((y - JOIN + 10) / 10, 0, 1))
    top = cut(body, share)
    for i, (picture, mirrored, down) in enumerate(ORDER[side]):
        legs = cell(painted, picture, 3)
        _, dx, dy = shift(legs, body)
        # The feet keep their painted height; only the body sinks.
        legs = np.roll(legs, dx, 1)
        if mirrored:
            legs = np.roll(legs[:, ::-1], 2 * MIDDLE - (W - 1), 1)
        if side == "down":
            down = -dy                       # as painted, so both hems meet
            low = cut(legs, np.clip((y - JOIN - down + 14) / 12, 0, 1) * np.roll(outline(FRONT_LEGS), down, 0))
        else:
            low = cut(legs, outline(BACK_LEGS) * (1 - outline([(219, 260), (229, 260), (229, 286), (219, 286)])))
        cell(out, i + 1, 3)[:] = stack(low, np.roll(top, down, 0))
    return out


def walks():
    """Every walk's name and its finished sheet."""
    out = {}
    for side in ("right", "down", "up"):
        with Image.open(SOURCE / f"shooter_rich_walk_{side}_painted.png") as sheet:
            painted = np.array(sheet.convert("RGBA"))
        assert painted.shape[:2] == (2 * H, 3 * W), side
        out[f"shooter_rich_walk_{side}"] = right(painted) if side == "right" else new_body(painted, side)
    return out


def main():
    for name, sheet in walks().items():
        Image.fromarray(sheet).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
