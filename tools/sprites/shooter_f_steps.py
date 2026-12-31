#!/usr/bin/env python3
"""Makes the female Shooter's four walks from the painted sheets (30 Dec 2026).

Right: the painted pictures repeat one step and do not fit together, so she
walked oddly. Her leg is cut into thigh, shin and boot, which are posed anew in
8 pictures: a planted foot moves back exactly as fast as the ground, the heel
lands first and lifts first, and the body is lowest just after a heel lands. All
pictures have one body and one coat; the coat and the braid swing a little. The
far leg is darker. The sheet has 2 rows of 4 pictures, played 1 to 8, and one
round is ROUND world px long ("stride" in ArtCatalog).
Left: the right side, flipped.
Front and back: on the painted sheets the musket changes sides halfway, and lies
across her back. All six pictures get one body, over their own legs.

Reads `source/shooter_f_walk_<right|down|up>_painted.png`, writes
`source/shooter_f_walk_<right|left|down|up>.png`.

    python3 tools/sprites/shooter_f_steps.py
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways

# --- Right and left. All in px of the painted cell each part comes from. ---
PICTURES = 8
ROUND = 50            # world px she walks in one round
TRAVEL = ROUND * 3.84 # the same on the sheet: 1 world px = 2 picture px, shrunk 1.92 times
STANCE = 0.58         # the part of a round a foot is on the ground
HEEL_AT = 48          # how far in front of the hips the heel lands
GROUND = 390
HIPS = (208, 260)
FAR = 0.6             # how bright the far leg is
BELT = 234

THIGH = [(203, 262), (231, 262), (232, 297), (237, 309), (233, 330), (222, 334), (197, 327),
         (194, 316), (198, 304), (201, 285)]                                            # picture 5
THIGH_KNEE, THIGH_LENGTH = (214, 316), 54
SHIN = [(164, 330), (186, 330), (187, 336), (183, 352), (178, 361), (170, 361), (162, 350)]  # picture 2
SHIN_KNEE, SHIN_LENGTH = (175, 318), 38
BOOT = [(160, 346), (165, 352), (175, 358), (183, 349), (187, 352), (187, 366), (198, 378),
        (199, 394), (153, 394), (153, 352)]                                             # picture 2
ANKLE, SOLE, HEEL, BALL = (174, 356), 34, -14, 13   # the sole's height and ends, from the ankle
# Picture 5's coat is everything but its legs and the opening they show in.
LEGS = [(203, 272), (217, 274), (218, 264), (220, 264), (225, 272), (231, 270), (234, 280),
        (237, 292), (240, 313), (240, 400), (145, 400), (145, 325), (178, 312), (183, 309.5),
        (197, 311), (200, 298)]
LINING = [(190, 255), (232, 255), (235, 300), (228, 303), (222, 300), (212, 305), (203, 302), (192, 304)]
BRAID = [(172, 130), (156, 138), (140, 160), (126, 174), (118, 200), (134, 200), (143, 185),
         (150, 169), (157, 156), (172, 148)]                                            # picture 3
CLOTH, INSIDE, LINE = (40, 31, 27, 255), (62, 34, 29, 255), (14, 8, 8, 255)

# --- Front and back -> picture whose body the others get, {picture: how far its
# legs move right, how far the body moves down}. ---
BODY = {
    "down": (1, {2: (1, 0), 3: (0, 1), 4: (-7, 0), 5: (-9, 1), 6: (-5, 2)}),
    "up": (4, {1: (5, 0), 2: (11, 2), 3: (9, 1), 5: (-3, 2), 6: (-4, 1)}),
}
KNEES = 314           # front: under it only legs
FADE = 2              # px over which one pair of trousers becomes the other
# Back: under the coat's hem, left to right, with the slit in the middle.
HEM = [(150, 303), (166, 304), (172, 304), (184, 310), (206, 314), (208, 300), (209, 278),
       (210, 300), (213, 315), (228, 313), (242, 310), (252, 305), (262, 303)]


def cell(sheet, picture, columns=3):
    y, x = (picture - 1) // columns * CELL, (picture - 1) % columns * CELL
    return sheet[y:y + CELL, x:x + CELL]


def rows():
    return np.mgrid[0:CELL, 0:CELL][0]


def outline(shape, soft=0.6):
    mask = Image.new("L", (CELL, CELL))
    ImageDraw.Draw(mask).polygon(shape, fill=255)
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(soft)), np.float32) / 255


def cut(img, share):
    out = img.copy()
    out[..., 3] = (out[..., 3] * share).round()
    return out


def move(img, dx, dy):
    return np.roll(img, (dy, dx), (0, 1))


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
    bands = [b.transform((CELL, CELL), Image.AFFINE, matrix, Image.BICUBIC) for b in pre.split()]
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
    boot's angle (toes down is more)."""
    if at >= STANCE:                         # in the air
        part = (at - STANCE) / (1 - STANCE)
        x0, y0, a0 = ankle(STANCE - 1e-6)
        x1, y1, a1 = ankle(0)
        return (x0 + (x1 - x0) * (0.35 * part + 0.65 * smooth(part)),
                y0 + (y1 - y0) * part - 13 * math.sin(math.pi * part),
                a0 * (1 - smooth(part / 0.75)) + a1 * smooth((part - 0.45) / 0.55))
    if at < 0.08:                            # rolling off the heel, later off the ball
        angle, pivot = -20 * (1 - at / 0.08), HEEL
    else:
        angle, pivot = 42 * smooth((at - 0.36) / (STANCE - 0.36)), BALL
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    x = HEEL_AT - TRAVEL * at + pivot
    return x - (c * pivot - s * SOLE), GROUND - (s * pivot + c * SOLE), angle


def leg(parts, at, hip):
    thigh, shin, boot = parts
    x, y, angle = ankle(at)
    x += HIPS[0]
    dx, dy = x - hip[0], y - hip[1]
    far = math.hypot(dx, dy)
    longer = max(1.0, far / (THIGH_LENGTH + SHIN_LENGTH) / 0.995)
    a, b = THIGH_LENGTH * longer, SHIN_LENGTH * longer
    turn = math.atan2(dx, dy) + math.acos(max(-1, min(1, (a * a + far * far - b * b) / (2 * a * far))))
    knee = (hip[0] + a * math.sin(turn), hip[1] + a * math.cos(turn))
    below = math.atan2(x - knee[0], y - knee[1])
    joint = Image.new("RGBA", (CELL, CELL))
    ImageDraw.Draw(joint).ellipse((knee[0] - 12, knee[1] - 12, knee[0] + 12, knee[1] + 12), fill=CLOTH)
    out = stack(np.array(joint), pinned(shin, -math.degrees(below), SHIN_KNEE, knee, longer),
                pinned(boot, angle, ANKLE, (x, y)),
                pinned(thigh, -math.degrees(turn), THIGH_KNEE, knee, longer))
    # A dark line around it, where a cut went through the paint.
    alpha = Image.fromarray(out[..., 3])
    rim = np.asarray(ImageChops.subtract(alpha, alpha.filter(ImageFilter.MinFilter(3))), np.float32) / 255
    out[..., :3] = (out[..., :3] * (1 - rim[..., None]) + np.array(LINE[:3]) * rim[..., None]).round()
    return out


def right(painted):
    stride, step, close = (cell(painted, p).copy() for p in (3, 2, 5))
    y = rows()
    thigh = cut(close, outline(THIGH))
    thigh[(y < 276) & (thigh[..., 3] > 0), :3] = CLOTH[:3]    # was under the coat
    parts = thigh, cut(step, outline(SHIN)), cut(step, outline(BOOT))
    coat = move(cut(close, (1 - outline(LEGS)) * np.clip(y - BELT + 3, 0, 1)), -6, 0)
    braid = cut(stride, outline(BRAID))
    body = cut(stride, (1 - outline(BRAID)) * np.clip(BELT - y, 0, 1))
    lining = Image.new("RGBA", (CELL, CELL))
    ImageDraw.Draw(lining).polygon(LINING, fill=INSIDE, outline=LINE, width=2)
    out = np.zeros((2 * CELL, PICTURES // 2 * CELL, 4), np.uint8)
    for i in range(PICTURES):
        at = i / PICTURES
        lower = 2.5 * math.cos(4 * math.pi * (at - 0.06)) - 4
        hips = 9 * math.cos(2 * math.pi * at)                 # they turn with the legs
        near = leg(parts, at, (HIPS[0] + hips, HIPS[1] + 4 + lower))
        far = leg(parts, (at + 0.5) % 1, (HIPS[0] - hips, HIPS[1] + 4 + lower))
        far[..., :3] = (far[..., :3] * FAR).round()
        swing = 3 * math.sin(2 * math.pi * (at * 2 - 0.15)) / 70
        swung = mapped(coat, (1, -swing, swing * 235, 0, 1, 0))
        tail = pinned(braid, 2 * math.sin(4 * math.pi * (at - 0.2)) - 2, (170, 138), (170, 138))
        down = round(lower)
        cell(out, i + 1, PICTURES // 2)[:] = stack(
            move(np.array(lining), 0, down), far, near, move(swung, 0, down),
            move(tail, 0, down), move(body, 0, down))
    return out


def flipped(sheet):
    out = sheet.copy()
    for picture in range(1, PICTURES + 1):
        cell(out, picture, PICTURES // 2)[:] = cell(sheet, picture, PICTURES // 2)[:, ::-1]
    return out


def new_body(painted, side):
    out = painted.copy()
    source, targets = BODY[side]
    y = rows()
    if side == "down":
        share = np.clip((KNEES + FADE - y) / FADE, 0, 1)
        gap = np.zeros((CELL, CELL))
    else:
        share = outline([(0, 0), (0, 303), *HEM, (CELL, 303), (CELL, 0)], 0.5)
        gap = outline(HEM[4:9], 0.5) * (y < HEM[4][1])
    for picture, (dx, dy) in targets.items():
        # All at the body's own height first, then both move down together.
        legs = move(cell(painted, picture), dx, -dy).astype(np.float32)
        body = cell(painted, source).astype(np.float32)
        a = body[..., 3:] * share[..., None]
        b = legs[..., 3:] * ((1 - share) * (1 - gap) * (y > 290))[..., None]
        alpha = a + b
        rgb = (body[..., :3] * a + legs[..., :3] * b) / np.maximum(alpha, 1)
        cell(out, picture)[:] = move(np.dstack([rgb, alpha]).round().clip(0, 255).astype(np.uint8), 0, dy)
    return out


def walks():
    """Every walk's name and its finished sheet."""
    painted = {}
    for side in ("right", "down", "up"):
        with Image.open(SOURCE / f"shooter_f_walk_{side}_painted.png") as sheet:
            painted[side] = np.array(sheet.convert("RGBA"))
        assert painted[side].shape[:2] == (2 * CELL, 3 * CELL), side
    made = {"right": right(painted["right"])}
    made["left"] = flipped(made["right"])
    for side in BODY:
        made[side] = new_body(painted[side], side)
    return {f"shooter_f_walk_{side}": sheet for side, sheet in made.items()}


def main():
    for name, sheet in walks().items():
        Image.fromarray(sheet).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
