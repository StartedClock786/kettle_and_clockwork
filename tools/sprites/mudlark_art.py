#!/usr/bin/env python3
"""The upturned boat the mud kid and his sister live in (Mud Kid Plan, part 1),
`mudlark_boat.png`, and his sieve alone, leaning against it, the last picture of
`mudlark_sieve.png`. Used by build_art.py. He
himself is a figure like any other (sprites.json: citizen_mudlark, mudlark_bare,
mudlark_dig, mudlark_sieve).
"""
from PIL import ImageChops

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


def props():
    """name -> picture for assets/props."""
    boat = funicular_art.framed(funicular_art.cut("mudlark_boat.png", BOAT), BOAT_WIDE, BOAT_FRAME)
    sieve = funicular_art.framed(funicular_art.cut("mudlark_sieve.png", SIEVE), SIEVE_WIDE, SIEVE_FRAME)
    # Its rim stands on the ground; the thin ends of the ropes lie before it.
    solid = sieve.getchannel("A").point(lambda v: 255 * (v > 127)).getbbox()[3]
    sieve = ImageChops.offset(sieve, 0, SIEVE_FRAME[2] * funicular_art.DETAIL - solid)
    return {"mudlark_boat": boat, "sieve": sieve}


def sources():
    return ["source/mudlark_boat.png", "source/mudlark_sieve.png"]
