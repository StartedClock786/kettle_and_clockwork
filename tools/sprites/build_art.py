#!/usr/bin/env python3
"""
build_art.py - makes all of the game's art from the pictures in source/ and puts
it where ArtCatalog looks for it.

  python3 tools/sprites/build_art.py [work folder]

Figures: sprites.json (sprite_cleanup.py). Ground: wharf_ground.json
(ground_tiles.py). The Leaky Ledger: leaky_ledger.py. Camps: camp_art.py. Previews and the report
stay in the work folder (default: tools/sprites/out). Import the project in
Godot afterwards (opening the editor does it).
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

import camp_art
import ground_tiles
import house_kit
import leaky_ledger
import sprite_cleanup

HERE = Path(__file__).resolve().parent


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
    needed += [here / "source" / n for n in ("wharf_kit.png", "wharf_stairs.png")]
    missing = [p.name for p in needed if not p.exists()]
    if missing:
        sys.exit("Missing in %s: %s" % (here / "source", ", ".join(missing)))
    sprite_cleanup.main(here / "sprites.json", out)
    ground_tiles.make(here / "wharf_ground.json", out / "wharf.png", out)
    rivers = ground_tiles.rivers(here / "wharf_ground.json")
    pictures = {"leaky_ledger_front": leaky_ledger.build(here / "source" / "wharf_kit.png")}
    pictures.update(camp_art.build())
    pictures.update(house_kit.build(here / "houses.json"))
    pictures["bridge_post"] = bridge_post(here / "source" / "wharf_stairs.png")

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
