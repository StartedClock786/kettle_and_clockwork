#!/usr/bin/env python3
"""
ground_tiles.py - turns a sheet of painted ground squares into the game's
high-res ground atlas.

The game's floor grid is 32 world px. One painted square covers [span] x [span]
of its cells, or its stones and boot prints would come out tiny. For each square:
  1. The uneven light is taken out (painted squares are darker at the rim, which
     would show as a grid).
  2. "blend" materials: the rim fades into one shared texture that repeats, so
     any variant fits beside any other. "boards" need none: planks end there.

Paths in the config are relative to it. Requires: Pillow, numpy, scipy.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

from sprite_cleanup import slice_sheet

CELL = 64               # picture px of one 32 px floor cell
INSET = 0.012           # share of a square cut off each side: soft sheet edges


def cut(rgba, box, side):
    x0, y0, x1, y1 = box
    d = round((x1 - x0) * INSET)
    return np.asarray(Image.fromarray(rgba[y0 + d:y1 - d, x0 + d:x1 - d, :3])
                      .resize((side, side), Image.LANCZOS)).astype(np.float32)


def even_light(tile, sigma, strength):
    low = nd.gaussian_filter(tile, (sigma, sigma, 0), mode="reflect")
    return tile - strength * (low - low.mean((0, 1)))


def rim_mask(side, width):
    """1 inside, fading to 0 exactly at the rim."""
    d = np.minimum(np.arange(side), np.arange(side)[::-1]) / (side * width)
    t = np.clip(np.minimum.outer(d, d), 0, 1)
    return (t * t * (3 - 2 * t))[..., None]


def repeating(tile):
    """[tile] made to repeat: its own middle covers the seams of its rolled copy."""
    half = tile.shape[0] // 2
    rolled = np.roll(tile, (half, half), (0, 1))
    m = rim_mask(tile.shape[0], 0.3)
    return tile * m + rolled * (1 - m)


def make(cfg_path, atlas_path, preview_dir):
    cfg_path = Path(cfg_path)
    cfg = json.loads(cfg_path.read_text())
    rgba = np.asarray(Image.open(cfg_path.parent / cfg["file"]).convert("RGBA"))
    rows = slice_sheet(rgba)
    if len(rows) != len(cfg["rows"]):
        sys.exit(f"{cfg['file']}: found {len(rows)} rows, config lists {len(cfg['rows'])}")
    bands, mean = [], None
    for spec, row in zip(cfg["rows"], rows):
        side = spec["span"] * CELL
        tiles = [even_light(cut(rgba, box, side), side / 5, spec["even"]) for box in row]
        mean = np.mean([t.mean((0, 1)) for t in tiles], 0)
        tiles = [t - t.mean((0, 1)) + mean for t in tiles]
        if spec["edges"] == "blend":
            base, m = repeating(tiles[0]), rim_mask(side, 0.22)
            tiles = [t * m + base * (1 - m) for t in tiles]
        tiles = [np.clip(t * spec.get("light", 1.0), 0, 255).astype(np.uint8) for t in tiles]
        bands.append(np.concatenate(tiles, 1))
        rng = np.random.default_rng(1)
        Path(preview_dir).mkdir(parents=True, exist_ok=True)
        Image.fromarray(np.concatenate([np.concatenate([tiles[i] for i in rng.integers(0, len(tiles), 6)], 1)
                                        for _ in range(4)])).save(Path(preview_dir) / f"{spec['name']}_repeat.png")
        print(f"{spec['name']}: {len(tiles)} variants, {spec['span']} x {spec['span']} cells each")
    width = max(b.shape[1] for b in bands)
    atlas = np.zeros((sum(b.shape[0] for b in bands), width, 4), np.uint8)
    y = 0
    for b in bands:
        atlas[y:y + b.shape[0], :b.shape[1], :3] = b
        atlas[y:y + b.shape[0], :b.shape[1], 3] = 255
        y += b.shape[0]
    Path(atlas_path).parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(atlas).save(atlas_path)
