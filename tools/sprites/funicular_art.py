#!/usr/bin/env python3
"""The Grand Funicular: its red car, its trestle, its station, its track and the
stop block at both ends of it.

The car and the trestle are from `wharf_travel_2.png` (seen straight from the
front), the station and the track from `wharf_travel.png`, the barrier of the closed
lower station from `kit_parts.png` and `kit_posts.png`, the stop block from
`kit_track_end.png`. Sizes are chosen so
that the car's wheels stand on the track's rails ([CAR_WIDE], [TRACK_WIDE]).

The painted trestle has two storeys and would lift the track half a screen up,
so the game's has one: the storey between its middle and its bottom plates is
taken out ([STOREY]), and each foot is moved under its leaning post.

`src/world/funicular_art.gd` puts them together; its sizes must say the same.
Used by build_art.py.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import sprite_cleanup

SOURCE = Path(__file__).parent / "source"
DETAIL = 4
# x, y, width, height on their sheets.
CAR = (91, 143, 441, 635)
TRESTLE = (627, 73, 570, 709)
STATION = (32, 28, 354, 362)
POST = (463, 418, 83, 299)        # kit_parts.png
BAR = (357, 540, 294, 61)         # kit_posts.png
BOARD = (44, 448, 249, 234)       # kit_posts.png
TRACK = (954, 30, 172, 361)
# kit_track_end.png: seen from behind, and from the car (with its buffers).
STOPS = {"idle": (67, 348, 539, 190), "front": (738, 348, 538, 190)}
# Widths in the game, in picture px (2 to a world px).
CAR_WIDE, TRESTLE_WIDE, STATION_WIDE, TRACK_WIDE, STOP_WIDE = 240, 400, 440, 214, 228
# Frame width, height and ground line, in art px.
CAR_FRAME, TRESTLE_FRAME, STATION_FRAME = (64, 92, 90), (104, 82, 80), (116, 118, 115)
STOP_FRAME = (64, 24, 22)
# The barrier: its frame, and the height of a post, the width of the bar and of
# the board, and how far the bar's top and the board's are under the posts'.
BARRIER_FRAME = (84, 48, 46)
POST_HIGH, BAR_WIDE, BOARD_WIDE, BAR_AT, BOARD_AT = 168, 300, 124, 12, 40
# Rows of the trestle: the top of its middle plates and of its bottom plates;
# how far the left and the right foot move inward.
STOREY = (314, 581)
FEET_IN = (14, -13)
# From post to post, and how far under the bottom plates' top the beam begins.
BRACES, BEAM = (130, 440), 14
# From one gap between two sleepers to a later one: the piece that repeats.
TRACK_REPEAT = (52, 285)


def cut(sheet, box):
    """The one picture in [box], without the loose specks round it."""
    x, y, w, h = box
    out = np.asarray(Image.open(SOURCE / sheet).convert("RGBA").crop((x, y, x + w, y + h))).copy()
    parts, _ = ndimage.label(out[..., 3] > 40)
    main = parts == np.argmax(np.bincount(parts.ravel())[1:]) + 1
    out[~ndimage.binary_dilation(main)] = 0
    return out


def one_storey(trestle):
    """[trestle] without its lower storey."""
    top, bottom = STOREY
    upper, foot = trestle[:top], trestle[bottom:]
    half = trestle.shape[1] // 2
    low = np.zeros_like(foot)
    left, right = FEET_IN
    low[:, left:half] = foot[:, :half - left]
    low[:, half:right] = foot[:, half - right:]
    # Over the bottom beam, between the posts, the upper storey's braces end.
    a, b = BRACES
    low[:BEAM, a:b] = trestle[top:top + BEAM, a:b]
    return np.concatenate([upper, low])


def framed(picture, wide, frame):
    """[picture] at [wide] px, its foot on the frame's ground line."""
    small = Image.fromarray(sprite_cleanup.shrink_soft(picture, picture.shape[1] / wide))
    w, h, feet = (n * DETAIL for n in frame)
    out = Image.new("RGBA", (w, h))
    out.paste(small, ((w - small.width) // 2, feet - small.height))
    return out


def barrier():
    """The closed lower station: a bar between two posts, a blank board on it."""
    w, h, feet = (n * DETAIL for n in BARRIER_FRAME)
    out = Image.new("RGBA", (w, h))
    top = feet - POST_HIGH

    def put(sheet, box, wide, middle, y):
        picture = cut(sheet, box)
        small = Image.fromarray(sprite_cleanup.shrink_soft(picture, picture.shape[1] / wide))
        out.alpha_composite(small, (round(middle - small.width / 2), y))
    post_wide = POST[2] * POST_HIGH / POST[3]
    for side in (-1, 1):
        put("kit_parts.png", POST, post_wide, w / 2 + side * (BAR_WIDE - post_wide) / 2, top)
    put("kit_posts.png", BOARD, BOARD_WIDE, w / 2, top + BOARD_AT)
    put("kit_posts.png", BAR, BAR_WIDE, w / 2, top + BAR_AT)
    return out


def track():
    """The piece of track that repeats from top to bottom."""
    painted = cut("wharf_travel.png", TRACK)
    top, bottom = TRACK_REPEAT
    piece = painted[top:bottom]
    # Shrunk or enlarged between two copies of itself, so its ends still meet.
    three = Image.fromarray(np.concatenate([piece] * 3))
    high = round(piece.shape[0] * TRACK_WIDE / piece.shape[1])
    three = three.convert("RGBa").resize((TRACK_WIDE, high * 3), Image.LANCZOS).convert("RGBA")
    return three.crop((0, high, TRACK_WIDE, 2 * high))


def props():
    """name -> picture for assets/props."""
    return {"funicular_car": framed(cut("wharf_travel_2.png", CAR), CAR_WIDE, CAR_FRAME),
            "funicular_trestle": framed(one_storey(cut("wharf_travel_2.png", TRESTLE)), TRESTLE_WIDE, TRESTLE_FRAME),
            "funicular_station": framed(cut("wharf_travel.png", STATION), STATION_WIDE, STATION_FRAME),
            "funicular_barrier": barrier()}


def states():
    """name -> state -> picture for assets/props."""
    return {"funicular_stop": {state: framed(cut("kit_track_end.png", box), STOP_WIDE, STOP_FRAME)
                               for state, box in STOPS.items()}}


def sources():
    return ["source/%s.png" % n for n in ("wharf_travel", "wharf_travel_2", "kit_posts", "kit_parts", "kit_track_end")]
