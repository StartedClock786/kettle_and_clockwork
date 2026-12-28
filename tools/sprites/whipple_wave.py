#!/usr/bin/env python3
"""Makes Coachman Whipple's wave move (Slice 5 chunk 6).

His painted sheet has one waving picture. Two more are made from it: the
forearm swings to either side about the elbow, bending softly there, and the
rest stays as painted. They go into a third row of the sheet.

Reads `source/whipple_painted.png` and writes `source/whipple.png`.

    python3 tools/sprites/whipple_wave.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

SOURCE = Path(__file__).parent / "source"
WAVE = (520, 400, 800, 800)   # the waving picture's cell: x0, y0, x1, y1
ELBOW = (714, 534)
HAND = (737, 468)
ARM = (692, 545)              # the arm is right of this x and above this y
BEND = (4.0, 34.0)            # px from the elbow: from no swing to all of it
SWINGS = (-11.0, 11.0)        # degrees; minus is towards his head


def swing(sheet, degrees):
    """The waving picture with the forearm turned by [degrees]."""
    x0, y0, x1, y1 = WAVE
    img = sheet[y0:y1, x0:x1].astype(np.float32)
    img[..., :3] *= img[..., 3:] / 255.0
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    dx, dy = xx - ELBOW[0], yy - ELBOW[1]
    axis = np.array(HAND, np.float32) - ELBOW
    axis /= np.hypot(*axis)
    along = np.clip((dx * axis[0] + dy * axis[1] - BEND[0]) / (BEND[1] - BEND[0]), 0, 1)
    turn = -np.radians(degrees) * along * along * (3 - 2 * along)
    from_x = ELBOW[0] + dx * np.cos(turn) - dy * np.sin(turn) - x0
    from_y = ELBOW[1] + dx * np.sin(turn) + dy * np.cos(turn) - y0
    arm = (xx > ARM[0]) & (yy < ARM[1])
    out = img.copy()
    for i in range(4):
        moved = nd.map_coordinates(img[..., i], [from_y, from_x], order=1)
        out[..., i][arm] = moved[arm]
    alpha = out[..., 3:]
    out[..., :3] = np.where(alpha > 0, out[..., :3] * 255.0 / np.maximum(alpha, 1.0), 0)
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def make(painted):
    """The painted sheet with a third row: the arm in, the arm out."""
    x0, y0, x1, y1 = WAVE
    row = np.zeros((y1 - y0, painted.shape[1], 4), np.uint8)
    for i, degrees in enumerate(SWINGS):
        at = 40 + i * 400
        row[:, at:at + x1 - x0] = swing(painted, degrees)
    return np.concatenate([painted, row])


def main():
    painted = np.array(Image.open(SOURCE / "whipple_painted.png").convert("RGBA"))
    Image.fromarray(make(painted)).save(SOURCE / "whipple.png")


if __name__ == "__main__":
    main()
