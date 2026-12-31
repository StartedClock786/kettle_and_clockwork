#!/usr/bin/env python3
"""Repairs the rich Heavy's three walks (after heavy_steps.py).

- Right: the painted sheet takes the same step twice. The front leg of picture 3
  is cut into shin and boot, gets a thigh, and is posed anew in 8 pictures under
  the one body of picture 2. The planted foot moves back evenly, so with a
  "stride" in ArtCatalog it stays where it is on the ground. The far leg is the
  same leg, darker. Left is right flipped. Standing: heavy_rich_attack, picture 1.
- Down: picture 1 lifted the wrong foot; it gets the legs of picture 4, mirrored.
- Up: picture 1 stood on both feet; it gets the legs of picture 4, mirrored.
- Down and up: every picture has the body of picture 3, because the lock on the
  strongbox came and went. He sinks a little when a foot lands.

Reads `source/heavy_rich_walk_<right|down|up>_painted.png`, writes
`source/heavy_rich_walk_right.png` (2 rows of 4) and `..._down.png`, `..._up.png`
(2 rows of 3).

    python3 tools/sprites/heavy_rich_steps.py
"""
from math import acos, atan2, cos, hypot, pi, radians, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SOURCE = Path(__file__).parent / "source"
CELL = 416
CLOTH, CLOTH_LIT, INK = (44, 33, 25, 255), (58, 44, 32, 255), (12, 9, 8, 255)


def cell(sheet, picture):
    y, x = (picture - 1) // 3 * CELL, (picture - 1) % 3 * CELL
    return sheet[y:y + CELL, x:x + CELL].copy()


def share(outline, drop=0):
    mask = Image.new("L", (CELL * 4, CELL * 4))
    ImageDraw.Draw(mask).polygon([(x * 4, (y + drop) * 4) for x, y in outline], fill=255)
    return np.asarray(mask.resize((CELL, CELL), Image.BOX), np.float32) / 255


def cut(img, outline):
    out = img.copy()
    out[..., 3] = (out[..., 3] * share(outline)).round()
    return Image.fromarray(out)


def lowered(img, drop):
    out = Image.new("RGBA", (CELL, CELL))
    out.paste(img, (0, drop))
    return out


# ------------------------------------------------------------------ side
# Cell px; the leg is measured in picture 3, the body in picture 2.
BODY = [(0, 0), (416, 0), (416, 290), (279, 290), (277, 296), (254, 303.5), (250, 297), (248, 303),
        (240, 302), (233, 310), (226, 302), (220, 308), (215, 301), (213, 311), (190, 309),
        (163, 303), (149, 299), (0, 299)]
SHIN = [(242, 325), (257, 321), (260, 306), (275, 296), (284, 305), (289, 316), (285, 330), (286, 353),
        (291, 357), (296, 361), (287, 367), (281, 379), (272, 380), (261, 379), (256, 361), (244, 346)]
BOOT = [(262, 382), (270, 378), (280, 378), (286, 366), (294, 360), (326, 360), (328, 372), (292, 392),
        (267, 399), (260, 385)]
KNEE, ANKLE = (264, 319), (277, 374)
REST = radians(19)                        # the painted boot points up; this lays it flat
TOE, HEEL = (314, 383), (269, 395)        # where the painted boot touches the ground
SOLE = 403
NEAR_HIP, FAR_HIP = (198, 279), (212, 276)
FAR_UP, FAR = 5, 0.66
THIGH = 58
PICTURES = 8
STEP, STANCE, LIFT = 46, 0.6, 15
STRIDE = 2 * STEP / STANCE                # painted px walked in one round


def turned(part, joint, to, angle):
    c, s = cos(angle), sin(angle)
    return part.convert("RGBa").transform(part.size, Image.AFFINE, (
        c, s, joint[0] - c * to[0] - s * to[1],
        -s, c, joint[1] + s * to[0] - c * to[1]), Image.BICUBIC).convert("RGBA")


def foot(phase):
    """How far behind the hip, how high, and how far tipped (positive: on its toe)."""
    if phase < STANCE:
        t = phase / STANCE
        return (-STEP + 2 * STEP * t, 0.0,
                -0.28 * max(0, 1 - t / 0.2) + 0.45 * max(0, (t - 0.7) / 0.3))
    t = (phase - STANCE) / (1 - STANCE)
    ease = t * t * (3 - 2 * t)
    tip = 0.45 + (0.2 * sin(pi * min(1, t * 2)) if t < 0.5 else 0) - 0.73 * ease
    return STEP - 2 * STEP * ease, LIFT * sin(pi * t) ** 0.8, tip


def spun(point, a):
    x, y = point[0] - ANKLE[0], point[1] - ANKLE[1]
    return cos(a) * x - sin(a) * y, sin(a) * x + cos(a) * y


def ankle_of(hip_x, ground, phase):
    back, up, tip = foot(phase)
    spot = TOE if tip > 0 else HEEL
    flat, now = spun(spot, REST), spun(spot, REST + tip)
    return (hip_x - back + flat[0] - now[0] - 6, ground - up - now[1]), REST + tip


def thigh(hip, knee):
    big = 4
    img = Image.new("RGBA", (CELL * big, CELL * big))
    d = ImageDraw.Draw(img)
    along = atan2(knee[1] - hip[1], knee[0] - hip[0])
    nx, ny = -sin(along), cos(along)
    for grow, colour in (0, INK), (-2.5, CLOTH), (-8, CLOTH_LIT):
        r0, r1 = 25 + grow, 20 + grow
        d.polygon([(x * big, y * big) for x, y in (
            (hip[0] + nx * r0, hip[1] + ny * r0), (knee[0] + nx * r1, knee[1] + ny * r1),
            (knee[0] - nx * r1, knee[1] - ny * r1), (hip[0] - nx * r0, hip[1] - ny * r0))], fill=colour)
        for (x, y), r in ((hip, r0), (knee, r1)):
            d.ellipse([(x - r) * big, (y - r) * big, (x + r) * big, (y + r) * big], fill=colour)
    return img.resize((CELL, CELL), Image.LANCZOS)


def leg(parts, hip, ground, phase):
    shin, boot = parts
    ankle, tip = ankle_of(hip[0], ground, phase)
    lower = hypot(ANKLE[0] - KNEE[0], ANKLE[1] - KNEE[1])
    dx, dy = ankle[0] - hip[0], ankle[1] - hip[1]
    far = min(hypot(dx, dy), THIGH + lower - 0.2)
    bend = acos((THIGH ** 2 + far ** 2 - lower ** 2) / (2 * THIGH * far))
    along = atan2(dy, dx) - bend           # the knee is on the right, ahead
    knee = hip[0] + THIGH * cos(along), hip[1] + THIGH * sin(along)
    turn = atan2(ankle[1] - knee[1], ankle[0] - knee[0]) - atan2(ANKLE[1] - KNEE[1], ANKLE[0] - KNEE[0])
    out = thigh(hip, knee)
    ImageDraw.Draw(out).ellipse([ankle[0] - 12, ankle[1] - 8, ankle[0] + 11, ankle[1] + 12], fill=INK)
    out.alpha_composite(turned(boot, ANKLE, ankle, tip))
    out.alpha_composite(turned(shin, KNEE, knee, turn))
    return out


def darker(img):
    out = np.array(img).astype(np.float32)
    out[..., :3] *= FAR
    return Image.fromarray(out.round().astype(np.uint8))


def side(painted):
    leg_of = cell(painted, 3)
    parts = cut(leg_of, SHIN), cut(leg_of, BOOT)
    body = cut(cell(painted, 2), BODY)
    made = []
    for number in range(PICTURES):
        phase = number / PICTURES
        drop = round(2.5 + 2.5 * cos(4 * pi * (phase - 0.05)))
        out = Image.new("RGBA", (CELL, CELL))
        out.alpha_composite(darker(leg(parts, (FAR_HIP[0], FAR_HIP[1] + drop), SOLE - FAR_UP, (phase + 0.5) % 1)))
        out.alpha_composite(leg(parts, (NEAR_HIP[0], NEAR_HIP[1] + drop), SOLE, phase))
        out.alpha_composite(lowered(body, drop))
        made.append(np.array(out))
    return np.concatenate([np.concatenate(made[i:i + 4], axis=1) for i in (0, 4)])


# ------------------------------------------------------------- front and back
HEM = {
    "down": [(0, 0), (416, 0), (416, 290), (276, 290), (274, 297), (262, 303), (233, 309), (229, 304),
             (222, 306.5), (217, 303), (210, 311), (204, 303), (199, 306.5), (194, 304), (190, 309),
             (165, 305), (142, 298), (142, 299), (0, 299)],
    "up": [(0, 0), (416, 0), (416, 301), (276, 301), (274, 301), (255, 306), (230, 310), (224, 312), (218, 305),
           (209, 315), (202, 306), (194, 312), (188, 310), (165, 306), (145, 301), (0, 300)],
}
MIDDLE = {"down": 419, "up": 417}         # twice the x between his legs
LEGS = 118, 300                           # wide enough for boots turned outward
TROUSERS = {"down": ((154, 200), (220, 263)), "up": ((158, 201), (217, 262))}
SINKS = 2, 0, 3, 2, 0, 3


def front_or_back(name):
    def repair(painted):
        body = cut(cell(painted, 3), HEM[name])
        rows = []
        for picture in range(1, 7):
            source = cell(painted, 4 if picture == 1 else picture)
            legs = source.copy()
            legs[:300] = 0
            legs[:312, :146] = 0               # no hands
            legs[:312, 273:] = 0
            legs[:, :LEGS[0]] = 0
            legs[:, LEGS[1]:] = 0
            legs[..., 3] = (legs[..., 3] * (1 - share(HEM[name]))).round()
            if picture == 1:
                flipped = np.zeros_like(legs)
                a, b = LEGS
                flipped[:, a:b] = legs[:, [MIDDLE[name] - x for x in range(a, b)]]
                legs = flipped
            out = Image.new("RGBA", (CELL, CELL))
            d = ImageDraw.Draw(out)
            for a, b in TROUSERS[name]:    # behind the edge of the skirt
                d.rectangle([a + 2, 285, b - 2, 312], fill=CLOTH)
            out.alpha_composite(Image.fromarray(legs))
            out.alpha_composite(lowered(body, SINKS[picture - 1]))
            rows.append(np.array(out))
        return np.concatenate([np.concatenate(rows[i:i + 3], axis=1) for i in (0, 3)])
    return repair


REPAIRS = {"heavy_rich_walk_right": side, "heavy_rich_walk_down": front_or_back("down"),
           "heavy_rich_walk_up": front_or_back("up")}


def made(name):
    painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
    assert painted.shape[:2] == (2 * CELL, 3 * CELL), name
    return REPAIRS[name](painted)


def main():
    for name in REPAIRS:
        Image.fromarray(made(name)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
