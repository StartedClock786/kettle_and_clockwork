#!/usr/bin/env python3
"""
house_kit.py - puts houses together from building blocks (Slice 5, plan
section 2 rows 23 and 25). BLOCK is one block's size in picture px: 192 = 3 x 3
floor tiles. Recipes count in hundredths of a block, so changing BLOCK
changes every house.

houses.json holds:
  "sheets"  the block sheets and the names of their pieces, row by row. "blocks"
            fill a whole block, "roofs" too, but their ends and eaves hang over
            a little; "pieces" are laid on top.
            "cuts": single pieces of an older sheet, each by its box
            [left, top, right, bottom].
  "houses"  the recipes:
      "walls"  the storeys, the top one first, each a list of blocks
      "roof"   a list of roof blocks, one per block of width ([] = none);
               "~" after a name mirrors it
      "on"     what is laid on top, in this order: [piece, x, y, width], x and y
               are the middle of its bottom edge, from the house's bottom left
               corner (y upward). More words: "flip" mirrors it, "level" keeps it
               upright on a house that leans, "above" lays it over the roof, "soft"
               fades its two sides out, so pieces of ground run into each other,
               "straight" levels one that was painted slanting (the flower box).
      "sunk"   true: the foot fades into the ground, except in front of the door
      "block"  this house's own block size, in place of BLOCK
      "stack"  instead of all this: other houses, the top one first, standing
               on each other, each in the middle of the one below
      "tilt"   degrees the house leans to the left
      "game"   false: a picture only, not in the game yet
      "of"     [house, state]: how that house looks in another state (ArtProp.state);
               it must be the same size, with its door in the same place
  "things"  small things that stand on the ground before a house, each a picture
            of its own, so a hero can pass before them: "width" of the piece,
            "frame" [width, height], "foot" its lower edge from the frame's top.
            Instead of "piece" and "width", "on" puts it together from several, laid
            on each other in this order: [piece, x, y, width], x and y the middle of
            its bottom edge, from the frame's left side and the foot, in picture px;
            "flip" mirrors it. "high" squeezes a single piece: a wheel lying flat.

    python3 tools/sprites/house_kit.py out/      # every house as a picture
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from sprite_cleanup import shrink_soft, slice_sheet

HERE = Path(__file__).resolve().parent
BLOCK = 192


def scaled(piece, width, height):
    """[piece] at exactly this size, shrunk softly."""
    by = max(1.0, min(piece.shape[1] / width, piece.shape[0] / height))
    return Image.fromarray(shrink_soft(piece, by) if by > 1 else piece).resize((width, height), Image.LANCZOS)


def ridge(columns):
    """The first solid row at the edge of a roof block."""
    return int(np.median((columns[:, :, 3] > 128).argmax(axis=0)))


def straight(img):
    """[img] slid column by column until its lower edge is level: what was painted
    turned a little to the side is seen from the front."""
    solid = np.asarray(img)[:, :, 3] > 128
    columns = np.flatnonzero(solid.any(axis=0))
    foot = img.height - solid[::-1].argmax(axis=0)
    slope, start = np.polyfit(columns, foot[columns], 1)
    line = slope * np.arange(img.width) + start
    down = line.max() - line
    out = np.zeros((img.height + int(np.ceil(down.max())), img.width, 4), np.uint8)
    for x, d in enumerate(down.round().astype(int)):
        out[d:d + img.height, x] = np.asarray(img)[:, x]
    picture = Image.fromarray(out)
    return picture.crop((0, picture.getbbox()[1], picture.width, picture.getbbox()[3]))


class Kit:
    def __init__(self, config=HERE / "houses.json"):
        config = Path(config)
        self.cfg = json.loads(config.read_text())
        self._measure(BLOCK)
        self.blocks, self.roofs, self.pieces = {}, {}, {}
        open_ = lambda f: np.asarray(Image.open(config.parent / f).convert("RGBA"))
        for sheet in self.cfg["sheets"]:
            rgba = open_(sheet["file"])
            if sheet["kind"] == "cuts":
                for name, (x0, y0, x1, y1) in sheet["boxes"].items():
                    self.pieces[name] = rgba[y0:y1, x0:x1]
                continue
            rows = slice_sheet(rgba)
            if [len(r) for r in rows] != [len(r) for r in sheet["rows"]]:
                sys.exit(f"{sheet['file']}: found {[len(r) for r in rows]} pieces, config lists "
                         f"{[len(r) for r in sheet['rows']]}")
            into = {"roofs": self.roofs, "blocks": self.blocks, "pieces": self.pieces}[sheet["kind"]]
            for names, boxes in zip(sheet["rows"], rows):
                for name, (x0, y0, x1, y1) in zip(names, boxes):
                    into[name] = rgba[y0:y1, x0:x1]

    def _measure(self, block):
        self.block = block
        self.inset = block * 7 // 128    # the walls stand in from the roof's sides
        self.eaves = block * 10 // 128   # the roof hangs over the wall
        self.shade = block * 20 // 128   # the shadow under the eaves
        self.fade = block * 14 // 128    # how far a soft edge fades

    def size(self, name):
        """Its picture's size; [block] is this house's from here on."""
        house = self.cfg["houses"][name]
        if "stack" in house:
            sizes = [self.size(part) for part in house["stack"]]
            return (max(w for w, _ in sizes), sum(h for _, h in sizes))
        self._measure(house.get("block", BLOCK))
        return (len(house["walls"][0]) * self.block, (len(house["walls"]) + (1 if house["roof"] else 0)) * self.block)

    def build(self, name, roof=True):
        """The whole house; without [roof], its walls below the empty place."""
        house = self.cfg["houses"][name]
        wide, high = self.size(name)
        if "stack" in house:
            out, y = Image.new("RGBA", (wide, high)), 0
            for part in house["stack"]:
                piece = self.build(part)
                self._lay(out, piece, (wide - piece.width) // 2, y)
                y += piece.height
            return out
        out = Image.new("RGBA", (wide, high))
        inset = self.inset if house["roof"] else 0
        top = self.block if house["roof"] else 0
        edges = np.linspace(inset, wide - inset, len(house["walls"][0]) + 1).round().astype(int)
        for storey, blocks in enumerate(house["walls"]):
            if len(blocks) != len(house["walls"][0]):
                sys.exit(f"{name}: storeys of different widths")
            for x0, x1, block in zip(edges, edges[1:], blocks):
                # A hair wider than its place, so no light shows between two.
                early = 2 if x0 > inset else 0
                piece = scaled(self.blocks[block], int(x1 - x0) + 1 + early, self.block)
                self._lay(out, piece, x0 - early, top + storey * self.block)
        if house["roof"] and roof:
            shade = np.zeros((high, wide, 4), np.uint8)
            shade[top:top + self.eaves + self.shade, inset:wide - inset, 3] = \
                (np.linspace(1, 0, self.eaves + self.shade)[:, None] * 150).astype(np.uint8)
            out.alpha_composite(Image.fromarray(shade))
        tilt = house.get("tilt", 0)
        level = [p for p in house["on"] if "level" in p]
        for piece in [p for p in house["on"] if p not in level and "above" not in p]:
            self._hang(out, piece, high)
        if house["roof"] and roof:
            out.alpha_composite(self._roof_picture(name, wide, high))
        if tilt:
            # It leans about the middle of its foot; what sinks in is cut off.
            small = 1 - abs(tilt) * 0.018
            out = out.resize((round(wide * small), round(high * small)), Image.LANCZOS)
            page = Image.new("RGBA", (wide, high))
            page.paste(out, ((wide - out.width) // 2, high - out.height + round(abs(tilt) * wide * 0.007)))
            out = page.rotate(tilt, Image.BICUBIC, center=(wide / 2, high))
        for piece in level:
            self._hang(out, piece, high)
        if house.get("sunk"):
            out = self._sink(out, [p for p in house["on"] if p[0].startswith("door")])
        return out

    def _roof_picture(self, name, wide, high):
        house = self.cfg["houses"][name]
        out = self._whole_roof(house["roof"], wide, high)
        for piece in [p for p in house["on"] if "above" in p]:
            self._hang(out, piece, high)
        return out

    def storeys(self, name):
        """A stack in the pieces it falls into: the walls of each storey, the
        ground one first, and the roof. Each is a picture standing on its foot."""
        walls, roof = [], None
        for part in reversed(self.cfg["houses"][name]["stack"]):
            wide, high = self.size(part)
            count = len(self.cfg["houses"][part]["walls"])
            picture = self.build(part, roof=False)
            for i in range(count):
                foot = high - i * self.block
                walls.append(picture.crop((0, foot - self.block, wide, foot)))
            if self.cfg["houses"][part]["roof"]:
                art = self._roof_picture(part, wide, high)
                # Down to the eaves; its height a whole number of art px.
                foot = art.getbbox()[3]
                up = -(-foot // 4) * 4
                roof = Image.new("RGBA", (wide, up))
                roof.paste(art.crop((0, 0, wide, foot)), (0, up - foot))
        return walls, roof

    def thing(self, name):
        """A single piece in the middle of its frame, standing on its foot."""
        cfg = self.cfg["things"][name]
        out = Image.new("RGBA", tuple(cfg["frame"]))
        for piece, x, y, width, *how in cfg.get("on") or [[cfg["piece"], out.width / 2, 0, cfg["width"]]]:
            art = self.pieces[piece]
            img = scaled(art, width, cfg.get("high") or round(art.shape[0] * width / art.shape[1]))
            if "flip" in how:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            self._lay(out, img, int(x - img.width / 2), cfg["foot"] - y - img.height)
        return out

    def _roof(self, name):
        return self.roofs[name[:-1]][:, ::-1] if name.endswith("~") else self.roofs[name]

    def _whole_roof(self, names, wide, high):
        """The roof blocks side by side. All are shrunk by the same factor (the
        end blocks are taller, for their posts), and each is slid up or down,
        column by column, until the ridge meets its neighbour's."""
        out = Image.new("RGBA", (wide, high))
        arts = [self._roof(n) for n in names]
        by = (self.block + self.eaves) / max(a.shape[0] for a in arts)
        last = len(arts) - 1
        placed = []
        for i, art in enumerate(arts):
            early, late = 2 if i else 0, 0 if i == last else 1
            img = np.asarray(scaled(art, self.block + early + late, round(art.shape[0] * by)))
            placed.append((img, i * self.block - early, ridge(img[:, :8]) if i else None,
                           ridge(img[:, -8:]) if i < last else None))
        line = max([r for p in placed for r in p[2:] if r is not None], default=0)
        for img, x, left, right in placed:
            left, right = (right if left is None else left), (left if right is None else right)
            if left is None:
                left = right = line
            slid = np.zeros((img.shape[0] + line, *img.shape[1:]), np.uint8)
            for c, down in enumerate(np.linspace(line - left, line - right, img.shape[1]).round().astype(int)):
                slid[down:down + img.shape[0], c] = img[:, c]
            self._lay(out, Image.fromarray(slid), x, 0)
        return out

    def _sink(self, out, doors):
        img = np.array(out)
        keep = np.ones(img.shape[:2], np.float32)
        keep[-self.fade:] = np.linspace(1, 0, self.fade)[:, None]
        for _, x, _, width, *_ in doors:
            half = width * 0.36
            keep[:, round((x - half) * self.block / 100):round((x + half) * self.block / 100)] = 1
        img[:, :, 3] = (img[:, :, 3] * keep).astype(np.uint8)
        return Image.fromarray(img)

    def _hang(self, out, item, high):
        name, x, y, width = item[0], *(v * self.block / 100 for v in item[1:4])
        art = self.pieces[name] if name in self.pieces else self.roofs[name]
        img = scaled(art, round(width), round(art.shape[0] * width / art.shape[1]))
        if "straight" in item:
            img = straight(img)
        if "flip" in item:
            img = img.transpose(Image.FLIP_LEFT_RIGHT)
        if "soft" in item:
            soft = np.array(img)
            side = np.clip(np.minimum(np.arange(img.width), np.arange(img.width)[::-1]) / self.fade, 0, 1)
            soft[:, :, 3] = (soft[:, :, 3] * side).astype(np.uint8)
            img = Image.fromarray(soft)
        if name.startswith("door"):
            # Dark behind the door: some hang askew in their frame.
            back = Image.new("RGBA", (round(img.width * 0.84), round(img.height * 0.9)), (22, 18, 17, 255))
            self._lay(out, back, round(x - back.width / 2), high - round(y) - back.height - self.block // 24)
        self._lay(out, img, round(x - img.width / 2), high - round(y) - img.height)

    @staticmethod
    def _lay(out, img, x, y):
        layer = Image.new("RGBA", out.size)
        layer.paste(img, (int(x), int(y)))
        out.alpha_composite(layer)


def sources(config=HERE / "houses.json"):
    cfg = json.loads(Path(config).read_text())
    return [s["file"] for s in cfg["sheets"]]


def build(config=HERE / "houses.json"):
    """The pictures of the houses that are in the game, by their art id."""
    kit = Kit(config)
    out = {}
    for name, house in kit.cfg["houses"].items():
        if not house.get("game", True) or "of" in house:
            continue
        out[name + "_front"] = kit.build(name)
        if "stack" in house:
            walls, out[name + "_roof"] = kit.storeys(name)
            out.update({f"{name}_wall_{i + 1}": wall for i, wall in enumerate(walls)})
    for name in kit.cfg.get("things", {}):
        out[name] = kit.thing(name)
    return out


def states(config=HERE / "houses.json"):
    """The houses' other states: art id -> state -> picture."""
    kit = Kit(config)
    out = {}
    for name, house in kit.cfg["houses"].items():
        if "of" in house:
            plain, state = house["of"]
            out.setdefault(plain + "_front", {})[state] = kit.build(name)
    return out


if __name__ == "__main__":
    to = Path(sys.argv[1] if len(sys.argv) > 1 else "out")
    to.mkdir(parents=True, exist_ok=True)
    kit = Kit()
    for name in kit.cfg["houses"]:
        picture = kit.build(name)
        picture.save(to / f"{name}_front.png")
        print(name, picture.size)
