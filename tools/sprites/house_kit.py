#!/usr/bin/env python3
"""
house_kit.py - puts houses together from building blocks (Slice 5, plan
section 2 row 23). One block is 128 x 128 picture px = 2 x 2 floor tiles.

houses.json holds:
  "sheets"  the block sheets: their pieces row by row. "blocks" fill a whole
            block, "roofs" too, but their ends and eaves hang over a little.
  "pieces"  single things cut out of a sheet: [left, top, right, bottom]
  "houses"  the recipes:
      "walls"  the storeys, the top one first, each a list of blocks
      "roof"   a list of roof blocks, one per block of width ([] = none)
      "on"     what is laid on top, in this order: [piece, x, y, width], x and y
               are the middle of its bottom edge in px from the house's bottom
               left corner (y upward). A 5th value: "dark" puts a light out,
               "flip" mirrors it.

    python3 tools/sprites/house_kit.py out/      # every house as a picture
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from sprite_cleanup import shrink_soft, slice_sheet

HERE = Path(__file__).resolve().parent
BLOCK = 128
INSET = 7        # the walls stand in from the roof's sides by this much
EAVES = 10       # the roof hangs over the wall by this much
SHADE = 20       # the shadow under the eaves


def scaled(piece, width, height):
    """[piece] at exactly this size, shrunk softly."""
    by = max(1.0, min(piece.shape[1] / width, piece.shape[0] / height))
    return Image.fromarray(shrink_soft(piece, by) if by > 1 else piece).resize((width, height), Image.LANCZOS)


class Kit:
    def __init__(self, config=HERE / "houses.json"):
        config = Path(config)
        self.cfg = json.loads(config.read_text())
        self.blocks, self.roofs, self.pieces = {}, {}, {}
        open_ = lambda f: np.asarray(Image.open(config.parent / f).convert("RGBA"))
        for sheet in self.cfg["sheets"]:
            rgba = open_(sheet["file"])
            rows = slice_sheet(rgba)
            if [len(r) for r in rows] != [len(r) for r in sheet["rows"]]:
                sys.exit(f"{sheet['file']}: found {[len(r) for r in rows]} pieces, config lists "
                         f"{[len(r) for r in sheet['rows']]}")
            into = self.roofs if sheet["kind"] == "roofs" else self.blocks
            for names, boxes in zip(sheet["rows"], rows):
                for name, (x0, y0, x1, y1) in zip(names, boxes):
                    into[name] = rgba[y0:y1, x0:x1]
        for name, spec in self.cfg["pieces"].items():
            x0, y0, x1, y1 = spec["box"]
            self.pieces[name] = open_(spec["file"])[y0:y1, x0:x1]

    def size(self, name):
        house = self.cfg["houses"][name]
        return (len(house["walls"][0]) * BLOCK, (len(house["walls"]) + (1 if house["roof"] else 0)) * BLOCK)

    def build(self, name):
        house = self.cfg["houses"][name]
        wide, high = self.size(name)
        out = Image.new("RGBA", (wide, high))
        inset = INSET if house["roof"] else 0
        top = BLOCK if house["roof"] else 0
        edges = np.linspace(inset, wide - inset, len(house["walls"][0]) + 1).round().astype(int)
        for storey, blocks in enumerate(house["walls"]):
            if len(blocks) != len(house["walls"][0]):
                sys.exit(f"{name}: storeys of different widths")
            for x0, x1, block in zip(edges, edges[1:], blocks):
                # A hair wider than its place, so no light shows between two.
                early = 2 if x0 > inset else 0
                piece = scaled(self.blocks[block], int(x1 - x0) + 1 + early, BLOCK)
                self._lay(out, piece, x0 - early, top + storey * BLOCK)
        if house["roof"]:
            shade = np.zeros((high, wide, 4), np.uint8)
            shade[top:top + EAVES + SHADE, inset:wide - inset, 3] = \
                (np.linspace(1, 0, EAVES + SHADE)[:, None] * 150).astype(np.uint8)
            out.alpha_composite(Image.fromarray(shade))
        hung = [p for p in house["on"] if p[0] in self.pieces]
        for piece in [p for p in hung if p[2] < high - top - EAVES]:
            self._hang(out, piece, high)
        for i, block in enumerate(house["roof"]):
            last = i == len(house["roof"]) - 1
            self._lay(out, scaled(self.roofs[block], BLOCK + (0 if last else 1), BLOCK + EAVES), i * BLOCK, 0)
        for piece in [p for p in hung if p[2] >= high - top - EAVES]:
            self._hang(out, piece, high)
        return out

    def _hang(self, out, item, high):
        name, x, y, width = item[:4]
        art = self.pieces[name]
        how = item[4:]
        img = scaled(art, width, round(art.shape[0] * width / art.shape[1]))
        if "flip" in how:
            img = img.transpose(Image.FLIP_LEFT_RIGHT)
        if "dark" in how:
            a = np.asarray(img).astype(np.float32)
            grey = a[..., :3].mean(2, keepdims=True)
            a[..., :3] = np.where((a[..., :1] > 165) & (a[..., :1] > a[..., 2:3] * 1.6), grey * [0.26, 0.31, 0.37], a[..., :3])
            img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        self._lay(out, img, round(x - img.width / 2), high - y - img.height)

    @staticmethod
    def _lay(out, img, x, y):
        layer = Image.new("RGBA", out.size)
        layer.paste(img, (int(x), int(y)))
        out.alpha_composite(layer)


def sources(config=HERE / "houses.json"):
    cfg = json.loads(Path(config).read_text())
    return sorted({s["file"] for s in cfg["sheets"]} | {p["file"] for p in cfg["pieces"].values()})


def build(config=HERE / "houses.json"):
    """Every house's picture, by its art id."""
    kit = Kit(config)
    return {name + "_front": kit.build(name) for name in kit.cfg["houses"]}


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    for art_id, picture in build().items():
        picture.save(to / f"{art_id}.png")
        print(art_id, picture.size)
