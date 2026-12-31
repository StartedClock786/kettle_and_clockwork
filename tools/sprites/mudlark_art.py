#!/usr/bin/env python3
"""The upturned boat the mud kid and his sister live in (Mud Kid Plan, part 1),
`mudlark_boat.png`; his sieve alone, leaning against it, the last picture of
`mudlark_sieve.png`; and the small things that tell how the two are doing (part 2),
`mudlark_things.png`. Used by build_art.py. He himself is a figure like any other
(sprites.json: citizen_mudlark, mudlark_bare, mudlark_dig, mudlark_sieve), and so
is Minnow (minnow_sick).
"""
import numpy as np
from PIL import Image, ImageChops
from scipy import ndimage

import funicular_art

# x, y, width, height on its sheet; how wide it is in the game, in picture px
# (2 to a world px); frame width, height and ground line, in art px.
BOAT = (40, 80, 1410, 475)
BOAT_WIDE = 480
BOAT_FRAME = (128, 48, 44)
# With its ropes; as big as the one in his hands.
SIEVE = (450, 610, 255, 220)
SIEVE_WIDE = 78
SIEVE_FRAME = (24, 24, 22)
# The small things: x, y, width, height on their sheet, and how wide each is in
# the game, in picture px. All of them share one frame.
THINGS = {
    "tonic": ((110, 38, 114, 304), 11),
    "tonic_empty": ((447, 56, 114, 286), 11),
    "medicine": ((777, 61, 126, 281), 13),
    "medicine_half": ((1113, 60, 126, 282), 13),
    "iou": ((85, 409, 166, 317), 32),
    "iou_rolled": ((371, 530, 265, 103), 50),
    "spoon": ((709, 537, 262, 63), 28),
    "soup": ((1075, 506, 202, 123), 26),
}
THINGS_FRAME = (16, 20, 18)
# The half-full bottle was painted without its label, which is taken from the
# full one: where that lies on the sheet, and how far to the right the other
# bottle stands.
LABEL = (790, 202, 104, 78)
LABEL_TO = (336, -1)


def props():
    """name -> picture for assets/props."""
    boat = funicular_art.framed(funicular_art.cut("mudlark_boat.png", BOAT), BOAT_WIDE, BOAT_FRAME)
    sieve = funicular_art.framed(funicular_art.cut("mudlark_sieve.png", SIEVE), SIEVE_WIDE, SIEVE_FRAME)
    # Its rim stands on the ground; the thin ends of the ropes lie before it.
    solid = sieve.getchannel("A").point(lambda v: 255 * (v > 127)).getbbox()[3]
    sieve = ImageChops.offset(sieve, 0, SIEVE_FRAME[2] * funicular_art.DETAIL - solid)
    return {"mudlark_boat": boat, "sieve": sieve}


def labelled(sheet):
    """[sheet] with the label of the full blue bottle on the half-full one too."""
    x, y, w, h = LABEL
    piece = sheet.crop((x, y, x + w, y + h))
    rgb = np.asarray(piece.convert("RGB")).astype(int)
    paper = ndimage.binary_opening((rgb[..., 0] > 120) & (rgb[..., 0] > rgb[..., 2]))
    parts, _ = ndimage.label(paper)
    paper = parts == np.argmax(np.bincount(parts.ravel())[1:]) + 1
    # With its dark outline.
    paper = ndimage.binary_dilation(ndimage.binary_fill_holes(paper), iterations=3)
    out = sheet.copy()
    out.paste(piece, (x + LABEL_TO[0], y + LABEL_TO[1]), Image.fromarray(np.uint8(paper) * 255))
    return out


def things():
    """name -> {state: picture} for assets/props."""
    sheet = labelled(Image.open(funicular_art.SOURCE / "mudlark_things.png").convert("RGBA"))
    out = {}
    for name, ((x, y, w, h), wide) in THINGS.items():
        picture = np.asarray(sheet.crop((x, y, x + w, y + h)))
        out[name] = funicular_art.framed(picture, wide, THINGS_FRAME)
    return {"mudlark_things": out}


def sources():
    return ["source/%s.png" % n for n in ("mudlark_boat", "mudlark_sieve", "mudlark_things")]
