#!/usr/bin/env python3
"""
tile_cleanup.py - turn sheets of ground textures into 16 x 16 tiles for Kettle
& Clockwork (Slice 5 plan section 4.10).

A sheet is a grid of equal squares with clear gaps; each row is one material,
each square one variant. What it does:
  1. Cuts the sheet along its gaps and shrinks every square to 16 x 16.
  2. Snaps every pixel to the shared palette. If the palette file does not
     exist yet it is built from these tiles and written, once; delete it to
     build it again.
  3. Checks the seams: a tile whose left and right (or top and bottom) edges
     do not meet FAILS the run, and no atlas is written. Edges meet when the
     step across the seam is at most `tolerance` bigger than the usual step
     between neighbouring pixels inside the tile. Two variants that do not meet
     each other are only a warning: they do lie side by side in the game.
  4. Writes <name>.png (the atlas: one row per material, in the config's order)
     and <name>_<material>_repeat.png (6 x 6 tiles, 4x, to look at).

Usage:
  python3 tile_cleanup.py tiles.json out/

Config:
  {"name": "wharf", "palette": "wharf_palette.png", "colours": 48,
   "tolerance": 24,
   "sheets": [{"file": "source/wharf_ground.png", "rows": ["mud", "planks"]}]}

Paths in the config are relative to it. Requires: Pillow, numpy, scipy.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from sprite_cleanup import apply_palette, build_palette, slice_sheet

TILE = 16
INSET = 0.02            # share of a square cut off each side: soft sheet edges


def cut_tile(rgba, box):
    """One square of the sheet as a solid 16 x 16 tile."""
    x0, y0, x1, y1 = box
    dx, dy = round((x1 - x0) * INSET), round((y1 - y0) * INSET)
    crop = Image.fromarray(rgba[y0 + dy:y1 - dy, x0 + dx:x1 - dx, :3])
    out = np.full((TILE, TILE, 4), 255, np.uint8)
    out[..., :3] = np.asarray(crop.resize((TILE, TILE), Image.BOX))
    return out


def excess(first, second, axis):
    """How much bigger the step from [first] to [second], laid side by side
    along [axis] (1 = left to right, 0 = top to bottom), is than the usual step
    between neighbouring pixels inside them. 0 or less = seamless."""
    a, b = first[..., :3].astype(float), second[..., :3].astype(float)
    if axis == 0:
        a, b = a.transpose(1, 0, 2), b.transpose(1, 0, 2)
    seam = np.abs(a[:, -1] - b[:, 0]).mean()
    inside = max(np.abs(np.diff(a, axis=1)).mean(), np.abs(np.diff(b, axis=1)).mean())
    return seam - inside


def check_seams(material, tiles, tolerance):
    """(errors, warnings) for one material's variants."""
    errors, warnings = [], []
    for axis, edge in ((1, "left and right"), (0, "top and bottom")):
        for i, a in enumerate(tiles):
            for j, b in enumerate(tiles):
                over = excess(a, b, axis)
                if over <= tolerance:
                    continue
                if i == j:
                    errors.append(f"{material} {i}: {edge} edges do not meet ({over:.0f} over, "
                                  f"{tolerance} allowed)")
                else:
                    warnings.append(f"{material} {i} then {j}: {edge} edges do not meet "
                                    f"({over:.0f} over)")
    return errors, warnings


def load_palette(path, tiles, colours):
    """The shared palette as an image to quantize with; built when missing."""
    if not path.exists():
        pal = build_palette(tiles, colours)
        used = np.array(pal.getpalette(), np.uint8).reshape(-1, 3)[:colours]
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(used[None]).save(path)
    row = np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3)
    if len(row) > 256:
        sys.exit(f"{path}: {len(row)} colours, at most 256")
    pal = Image.new("P", (1, 1))
    # Fill up with the last colour, so no colour outside the palette exists.
    pal.putpalette(np.concatenate([row, np.repeat(row[-1:], 256 - len(row), 0)]).tobytes())
    return pal


def repeat_preview(tiles, scale=4, size=6):
    """The variants scattered over 6 x 6 tiles."""
    rows = [np.concatenate([tiles[(x * 7 + y * 5 + x * y) % len(tiles)] for x in range(size)], 1)
            for y in range(size)]
    side = TILE * size * scale
    return Image.fromarray(np.concatenate(rows)).resize((side, side), Image.NEAREST)


def main(cfg_path, out_dir):
    cfg_path, out_dir = Path(cfg_path), Path(out_dir)
    cfg = json.loads(cfg_path.read_text())
    materials = {}
    for sheet in cfg["sheets"]:
        rgba = np.asarray(Image.open(cfg_path.parent / sheet["file"]).convert("RGBA"))
        rows = slice_sheet(rgba, sheet.get("cuts"))
        if len(rows) != len(sheet["rows"]):
            sys.exit(f"{sheet['file']}: found {len(rows)} rows, config lists {len(sheet['rows'])}")
        for material, row in zip(sheet["rows"], rows):
            materials.setdefault(material, []).extend(cut_tile(rgba, box) for box in row)
    every = [t for tiles in materials.values() for t in tiles]
    pal = load_palette(cfg_path.parent / cfg["palette"], every, cfg.get("colours", 48))
    errors = []
    for material in materials:
        materials[material] = [apply_palette(t, pal) for t in materials[material]]
        bad, soft = check_seams(material, materials[material], cfg.get("tolerance", 24))
        errors += bad
        for line in soft:
            print("WARNING", line)
    out_dir.mkdir(parents=True, exist_ok=True)
    for material, tiles in materials.items():
        repeat_preview(tiles).save(out_dir / f"{cfg['name']}_{material}_repeat.png")
    if errors:
        sys.exit("\n".join(["FAILED, no atlas written:"] + errors))
    widest = max(len(t) for t in materials.values())
    atlas = np.zeros((TILE * len(materials), TILE * widest, 4), np.uint8)
    for r, (material, tiles) in enumerate(materials.items()):
        for c, t in enumerate(tiles):
            atlas[r * TILE:(r + 1) * TILE, c * TILE:(c + 1) * TILE] = t
        print(f"{material}: row {r}, {len(tiles)} variants")
    Image.fromarray(atlas).save(out_dir / f"{cfg['name']}.png")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
