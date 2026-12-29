#!/usr/bin/env python3
"""Repairs the female Walker's walks (Slice 5 chunk 3).

- Front: in pictures 3, 4 and 6 the number tag, the scarf's end and the wrapped
  forearm are on the other side, and in 2 and 5 her forearm is not wrapped. All
  get picture 1's upper body and arms, at their own height, over their own legs.
- Back: pictures 1, 2 and 6 have to step with the other foot. They get the legs
  of 4, 5 and 3, mirrored, under their own body.
- Right: pictures 2, 4 and 6 repeat the first step, with the near leg where the
  far one belongs. The far leg is made darker and the near one lighter, so one
  can see that the legs change places. Played 2, 3, 1, 5, 6, 4 (sprites.json).

Reads `source/walker_f_walk_*_painted.png` and writes `source/walker_f_walk_*.png`.

    python3 tools/sprites/walker_f_steps.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SOURCE = Path(__file__).parent / "source"
CELL = 416            # px from one picture to the next, both ways
FAR = 0.62            # how bright the near leg becomes where it is now the far one
NEAR = 1.3            # and the far leg where it is now the near one

# Front: picture -> (line under which its own tunic and legs stay, how far
# picture 1's body moves right and down, the right edge of its tunic and legs
# beside the hand), in cell px.
FRONT = {2: (246, 0, 0, 257), 3: (272, 1, 2, 258), 4: (272, 4, 2, 260), 5: (246, 0, 0, 264),
         6: (272, 3, 3, 257)}
HANDS = 300           # under it only legs, and the club left of LEGS
LEGS = 150
FADE = 10             # px over which one tunic becomes the other
# Back: picture -> the one whose legs it gets.
BACK = {1: 4, 2: 5, 6: 3}
HEM = 303             # just below the tunic, from the back


def cell(sheet, picture):
    y, x = (picture - 1) // 3 * CELL, (picture - 1) % 3 * CELL
    return sheet[y:y + CELL, x:x + CELL]


# Right: picture -> the outlines of its new far leg, of its new near leg (one or
# more), and of the club in front of them, which stays as it is. In cell px.
RIGHT = {
    2: ([(171, 285), (205, 300), (208, 345), (198, 362), (192, 372), (196, 380), (211, 393),
         (211, 408), (162, 408), (162, 360), (169, 345)],
        [],
        [(160, 270), (255, 309), (264, 318), (260, 331), (249, 333), (160, 284)]),
    4: ([(180, 288), (219, 306), (220, 340), (212, 352), (214, 365), (218, 380), (240, 390),
         (240, 406), (187, 406), (187, 350), (180, 325)],
        [[(152, 335), (180, 330), (186, 350), (186, 392), (178, 393), (152, 362)],
         [(220, 312), (242, 326), (222, 344)]],
        [(165, 270), (255, 309), (267, 318), (260, 337), (249, 335), (165, 283)]),
    6: ([(221, 284), (243, 292), (264, 330), (264, 360), (302, 365), (302, 403), (243, 403),
         (220, 340), (217, 308)],
        [[(160, 301), (174, 294), (200, 308), (186, 345), (150, 366), (158, 400), (108, 400),
          (108, 345), (140, 318)]],
        [(152, 270), (168, 272), (252, 312), (260, 322), (255, 337), (246, 338), (165, 292), (152, 280)]),
}


def outline(*shapes):
    mask = Image.new("L", (CELL, CELL))
    for shape in shapes:
        ImageDraw.Draw(mask).polygon(shape, fill=255)
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255


def right(painted):
    out = painted.copy()
    for picture, (far, near, club) in RIGHT.items():
        img = cell(painted, picture).astype(np.float32)
        free = 1 - outline(club)
        shade = (1 + (FAR - 1) * outline(far) * free) * (1 + (NEAR - 1) * outline(*near) * free)
        img[..., :3] *= shade[..., None]
        cell(out, picture)[:] = np.clip(img, 0, 255).astype(np.uint8)
    return out


def over(under, top):
    """[top] laid over [under], soft edges included."""
    return np.asarray(Image.alpha_composite(Image.fromarray(under), Image.fromarray(top)))


def down(painted):
    out = painted.copy()
    y, x = np.mgrid[0:CELL, 0:CELL]
    first = cell(painted, 1)
    # Picture 1's arms and club: left and right of the tunic, which gets wider.
    arms = (x < 166.5 - 0.2 * (y - 240)) | (x > 253)
    arms = np.where(((y < HANDS) & arms) | (x < LEGS))
    upper = first.copy()
    upper[HANDS:] = 0
    upper[arms] = 0
    limbs = np.zeros_like(first)
    limbs[arms] = first[arms]
    for picture, (line, dx, dy, right_edge) in FRONT.items():
        own = cell(painted, picture).copy()
        own[(y < HANDS) & (x > right_edge)] = 0
        own[(x < np.where(y < 275, 159, LEGS))] = 0
        body = np.roll(upper, (dy, dx), (0, 1)).astype(np.float32)
        # Fade in premultiplied colours, so no edge gets lighter or darker.
        share = np.clip((y - line) / FADE, 0, 1)[..., None]
        own = own.astype(np.float32)
        alpha = body[..., 3:] * (1 - share) + own[..., 3:] * share
        rgb = body[..., :3] * body[..., 3:] * (1 - share) + own[..., :3] * own[..., 3:] * share
        img = np.dstack([rgb / np.maximum(alpha, 1), alpha]).round().astype(np.uint8)
        cell(out, picture)[:] = over(img, np.roll(limbs, (dy, dx), (0, 1)))
    return out


def legs_middle(img):
    """The middle of the two legs just under the tunic, without the club."""
    xs = np.where(img[HEM + 7, 150:262, 3] >= 128)[0] + 150
    return (xs[0] + xs[-1]) / 2


def up(painted):
    out = painted.copy()
    for picture, source in BACK.items():
        img, legs = cell(out, picture), cell(painted, source)[:, ::-1]
        shift = round(legs_middle(img) - (CELL - 1 - legs_middle(cell(painted, source))))
        legs = np.roll(legs, shift, 1)
        img[HEM:, 150:270] = legs[HEM:, 150:270]
    return out


REPAIRS = {"walker_f_walk_right": right, "walker_f_walk_down": down, "walker_f_walk_up": up}


def main():
    for name, repair in REPAIRS.items():
        painted = np.array(Image.open(SOURCE / f"{name}_painted.png").convert("RGBA"))
        assert painted.shape[:2] == (2 * CELL, 3 * CELL), name
        Image.fromarray(repair(painted)).save(SOURCE / f"{name}.png")


if __name__ == "__main__":
    main()
