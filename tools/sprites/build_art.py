#!/usr/bin/env python3
"""
build_art.py - makes all of the game's art from the pictures in source/ and puts
it where ArtCatalog looks for it.

  python3 tools/sprites/build_art.py [work folder]

Figures: sprites.json (sprite_cleanup.py). Ground: wharf_ground.json
(ground_tiles.py). Houses: houses.json (house_kit.py). Camps: camp_art.py. Previews and the report
stay in the work folder (default: tools/sprites/out). Import the project in
Godot afterwards (opening the editor does it).
"""
import json
import math
import shutil
import sys
from pathlib import Path

from PIL import Image

import camp_art
import ground_tiles
import house_kit
import sprite_cleanup

HERE = Path(__file__).resolve().parent


def bridge_beam(sheet):
    """The beam along the Stair Bridge's deck: the railing's top bar on the stairs
    sheet, turned upright. 8 x 68 art px."""
    x, y, w, h = 590, 470, 442, 40
    bar = Image.open(sheet).convert("RGBA").crop((x, y, x + w, y + h)).convert("RGB")
    return bar.transpose(Image.ROTATE_270).resize((8 * 4, 68 * 4), Image.LANCZOS).convert("RGBA")


def bridge_chain():
    """Two links of the Stair Bridge's chain, 5 x 7 art px each: seen flat, and
    seen on its edge."""
    strip = Image.new("RGBA", (40, 28))
    iron, shine = (74, 70, 70, 255), (134, 126, 116, 255)
    ring = [(10 + 5.2 * math.cos(math.tau * i / 40),
             14 + 9.2 * math.copysign(abs(math.sin(math.tau * i / 40)) ** 0.8, math.sin(math.tau * i / 40)))
            for i in range(41)]
    flat = camp_art.Canvas(20, 28)
    flat.line(ring, 8.6)
    flat.line(ring, 4.8, iron)
    flat.line([(x - 0.8, y - 0.8) for x, y in ring[19:31]], 1.6, shine)
    edge = camp_art.Canvas(20, 28)
    bar = [(10, 4.6), (10, 23.4)]
    edge.line(bar, 9)
    edge.line(bar, 5, iron)
    edge.line([(9, 6), (9, 20)], 1.6, shine)
    strip.paste(flat.done(), (0, 0))
    strip.paste(edge.done(), (20, 0))
    return strip


def bridge_post(sheet):
    """The Stair Bridge's end post: the last picture on the stairs sheet, 28 art
    px high on the bottom of a 16 x 32 frame."""
    x, y, w, h = 1146, 431, 84, 266
    post = Image.open(sheet).convert("RGBA").crop((x, y, x + w, y + h))
    high = 28 * 4
    post = post.resize((round(w * high / h), high), Image.LANCZOS)
    frame = Image.new("RGBA", (16 * 4, 32 * 4))
    frame.paste(post, ((frame.width - post.width) // 2, 30 * 4 - high))
    return frame


def build(here, assets, out):
    """Makes everything first and copies only when all of it worked."""
    characters = json.loads((here / "sprites.json").read_text())["characters"]
    needed = [here / s["file"] for c in characters for s in c["sheets"]]
    ground = here / "wharf_ground.json"
    if ground.exists():
        needed += [here / f for f in ground_tiles.sources(json.loads(ground.read_text()))]
    houses = here / "houses.json"
    if houses.exists():
        needed += [here / f for f in house_kit.sources(houses)]
    needed += [here / "source" / n for n in ("wharf_stairs.png",)]
    missing = [p.name for p in needed if not p.exists()]
    if missing:
        sys.exit("Missing in %s: %s" % (here / "source", ", ".join(missing)))
    sprite_cleanup.main(here / "sprites.json", out)
    ground_tiles.make(here / "wharf_ground.json", out / "wharf.png", out)
    rivers = ground_tiles.rivers(here / "wharf_ground.json")
    pictures = camp_art.build()
    pictures.update(house_kit.build(here / "houses.json"))
    pictures["bridge_post"] = bridge_post(here / "source" / "wharf_stairs.png")
    pictures["bridge_beam"] = bridge_beam(here / "source" / "wharf_stairs.png")
    pictures["bridge_chain"] = bridge_chain()

    for char in characters:
        name, folder = char["name"], char.get("folder", "")
        to = assets / (folder or "heroes") / name
        to.mkdir(parents=True, exist_ok=True)
        for strip in sorted((out / folder / name).glob(name + "_*.png")):
            # x_... are slices the game does not use.
            if "_x_" not in strip.name and strip.stem not in char.get("unused", []):
                shutil.copy(strip, to / strip.name)
    (assets / "tiles").mkdir(parents=True, exist_ok=True)
    shutil.copy(out / "wharf.png", assets / "tiles" / "wharf.png")
    for name, picture in rivers.items():
        picture.save(assets / "tiles" / (name + ".png"))
    for name, picture in pictures.items():
        folder = assets / "props" / name
        folder.mkdir(parents=True, exist_ok=True)
        picture.save(folder / (name + "_idle.png"))
    print("Copied to", assets)


if __name__ == "__main__":
    build(HERE, HERE.parents[1] / "assets",
          Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out")
