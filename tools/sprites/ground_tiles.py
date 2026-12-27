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


def tinted(tile, tint):
    """[tile] mixed toward a colour: [red, green, blue, share]."""
    return tile * (1 - tint[3]) + np.array(tint[:3], np.float32) * tint[3]


def squares(rgba, row, spec, out):
    """A material's band: its variants side by side."""
    side = spec["span"] * CELL
    tiles = [even_light(cut(rgba, row[i], side), side / 5, spec["even"])
             for i in spec.get("use", range(len(row)))]
    mean = np.mean([t.mean((0, 1)) for t in tiles], 0)
    tiles = [t - t.mean((0, 1)) + mean for t in tiles]
    if spec["edges"] == "blend":
        base, m = repeating(tiles[0]), rim_mask(side, 0.22)
        tiles = [t * m + base * (1 - m) for t in tiles]
    if "tint" in spec:
        tiles = [tinted(t, spec["tint"]) for t in tiles]
    tiles = [np.clip(t * spec.get("light", 1.0), 0, 255).astype(np.uint8) for t in tiles]
    rng = np.random.default_rng(1)
    Image.fromarray(np.concatenate([np.concatenate([tiles[i] for i in rng.integers(0, len(tiles), 6)], 1)
                                    for _ in range(4)])).save(out / f"{spec['name']}_repeat.png")
    print(f"{spec['name']}: {len(tiles)} variants, {spec['span']} x {spec['span']} cells each")
    band = np.concatenate(tiles, 1)
    return np.dstack([band, np.full(band.shape[:2], 255, np.uint8)])


def strip(rgba, spec):
    """One repeat of a long strip: [box] is x, y, width, height on the sheet,
    [cells] its size in floor cells, "turn" quarter turns to the left."""
    x, y, w, h = spec["box"]
    piece = rgba[y:y + h, x:x + w].astype(np.float32)
    # The first columns fade in from what follows the last one: no seam.
    n = 24
    t = (np.arange(n) / n)[None, :, None]
    piece[:, :n] = rgba[y:y + h, x + w:x + w + n] * (1 - t) + piece[:, :n] * t
    piece[..., 3] = 255
    across, down = spec["cells"]
    img = Image.fromarray(np.clip(piece, 0, 255).astype(np.uint8)).resize((across * CELL, down * CELL), Image.LANCZOS)
    return np.rot90(np.asarray(img), spec.get("turn", 0)).copy()


def steps(rgba, spec):
    """The painted flight narrows toward the top. Each step is cut out by itself
    and brought to the full width, so the flight goes on for ever."""
    across, down = spec["cells"]
    x, y, w, h = spec["box"]
    piece = rgba[y:y + h, x:x + w]
    high = h / spec["steps"]
    rows = []
    for i in range(spec["steps"]):
        row = piece[round(i * high):round((i + 1) * high)]
        solid = np.where((row[..., 3] > 250).mean(0) > 0.6)[0]
        row = row[2:-1, solid[0] + 7:solid[-1] - 6, :3]
        edge = round((i + 1) * down * CELL / spec["steps"]) - round(i * down * CELL / spec["steps"])
        rows.append(np.asarray(Image.fromarray(row).resize((across * CELL, edge), Image.LANCZOS)))
    band = np.concatenate(rows)
    return np.dstack([band, np.full(band.shape[:2], 255, np.uint8)])


def fading(band, spec):
    """The first picture of a square material, fading out over one cell to the
    left (turned for the other sides), so it ends softly on another one."""
    side = spec["cells"][1] * CELL
    tile = np.rot90(band[:side, :side], -spec.get("turn", 0))[:, -CELL:].astype(np.float32)
    rng = np.random.default_rng(3)
    ragged = nd.gaussian_filter(rng.standard_normal((side, CELL)), 9, mode="wrap")
    ragged = ragged / np.abs(ragged).max() * 0.3
    across = np.linspace(1.15, -0.25, CELL)[None] + ragged * np.sin(np.linspace(0, np.pi, CELL))[None]
    tile = np.dstack([tile[..., :3], np.clip(across[:, ::1], 0, 1) * 255])
    return np.rot90(np.clip(tile, 0, 255).astype(np.uint8), spec.get("turn", 0)).copy()


def sources(cfg):
    river = [cfg["rivers"]["file"], cfg["rivers"]["things"]["file"]]
    return river + [s["file"] for s in cfg["sheets"]] + [s["file"] for s in cfg.get("strips", []) if "file" in s]


def bank(sheet, spec):
    """The painted bank (rim, earth edge, foam, shallows, dark water) as one long
    strip that repeats: the picture and its mirror image. Above the rim it is
    see-through. In the mirrored half the driftwood ("calm" boxes) is painted
    over, or every stick would show twice as often."""
    x, y, w, h = spec["box"]
    piece = np.asarray(sheet.crop((x, y, x + w, y + h)))[..., :3].astype(np.float32)
    # The rim: the strongest step from light ground to dark earth.
    light = nd.gaussian_filter(piece.mean(2), (0.8, 2.0))
    step_ = light[4:24] - light[7:27]
    rim = nd.gaussian_filter1d((np.argmax(step_, 0) + 4).astype(np.float32), 2.0)
    alpha = np.clip(np.arange(h)[:, None] - rim[None] + 1.5, 0, 1)
    calm = piece.copy()
    for x0, y0, x1, y1 in spec["calm"]:
        m = np.zeros((h, w), np.float32)
        m[y0:y1, x0:x1] = 1
        m = nd.gaussian_filter(m, 2.0)[..., None]
        # The same height elsewhere along the bank, where nothing floats.
        row = np.median(piece[:, 78:138], 1, keepdims=True)
        drift = nd.gaussian_filter(np.roll(piece, x0 - 78, 1) - row, (1, 2, 0))
        calm = calm * (1 - m) + (row + drift * 0.7) * m
    both = np.concatenate([piece, calm[:, ::-1]], 1)
    both = np.dstack([both, np.concatenate([alpha, alpha[:, ::-1]], 1) * 255])
    return Image.fromarray(np.clip(both, 0, 255).astype(np.uint8))


def rivers(cfg_path):
    """What the river shader is made of: the bed and the deep water, each one
    picture that repeats, and the sheet of floating things."""
    cfg_path = Path(cfg_path)
    cfg = json.loads(cfg_path.read_text())["rivers"]
    rgba = np.asarray(Image.open(cfg_path.parent / cfg["file"]).convert("RGBA"))
    rows = slice_sheet(rgba)
    out = {}
    for name in ("bed", "deep"):
        spec, side = cfg[name], 4 * CELL
        tiles = [even_light(cut(rgba, rows[spec["row"]][i], side), side / 5, spec["even"]) for i in spec["use"]]
        # Two pictures corner to corner repeat less often than one.
        tiles = [repeating(x) for x in tiles]
        if len(tiles) > 1:
            m = rim_mask(side, 0.3)
            a, b = tiles
            b = np.roll(b, side // 2, 1)
            tiles = [np.concatenate([a, b * m + a * (1 - m)], 1)]
        out["river_" + name] = Image.fromarray(np.clip(tiles[0], 0, 255).astype(np.uint8))
    things = cfg["things"]
    sheet = Image.open(cfg_path.parent / things["file"]).convert("RGBA")
    out["river_bank"] = bank(sheet, cfg["bank"])
    strip_ = Image.new("RGBA", (192 * len(things["boxes"]), 112))
    for i, (x, y, w, h) in enumerate(things["boxes"]):
        strip_.paste(sheet.crop((x, y, x + w, y + h)), (192 * i + (192 - w) // 2, (112 - h) // 2))
    out["river_things"] = strip_
    return out


def make(cfg_path, atlas_path, preview_dir):
    """The atlas: one band per material, in the config's order, squares first.
    Prints each band's first row, which ArtCatalog.TILES repeats."""
    cfg_path, out = Path(cfg_path), Path(preview_dir)
    out.mkdir(parents=True, exist_ok=True)
    cfg = json.loads(cfg_path.read_text())
    sheet = lambda f: np.asarray(Image.open(cfg_path.parent / f).convert("RGBA"))
    names, bands = [], []
    for page in cfg["sheets"]:
        rgba = sheet(page["file"])
        rows = slice_sheet(rgba)
        if len(rows) != len(page["rows"]):
            sys.exit(f"{page['file']}: found {len(rows)} rows, config lists {len(page['rows'])}")
        for spec, row in zip(page["rows"], rows):
            names.append(spec["name"])
            bands.append(squares(rgba, row, spec, out))
    for spec in cfg.get("strips", []):
        done = dict(zip(names, bands))
        names.append(spec["name"])
        if "fade_of" in spec:
            bands.append(fading(done[spec["fade_of"]], spec))
        else:
            bands.append((steps if "steps" in spec else strip)(sheet(spec["file"]), spec))
    width = max(b.shape[1] for b in bands)
    atlas = np.zeros((sum(b.shape[0] for b in bands), width, 4), np.uint8)
    y = 0
    for name, b in zip(names, bands):
        atlas[y:y + b.shape[0], :b.shape[1]] = b
        print(f"  {name}: row {y // CELL}, {b.shape[1] // CELL} x {b.shape[0] // CELL} cells")
        y += b.shape[0]
    Path(atlas_path).parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(atlas).save(atlas_path)
