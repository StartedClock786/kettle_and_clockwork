#!/usr/bin/env python3
"""
build_art.py - makes all of the game's art from the pictures in source/ and puts
it where ArtCatalog looks for it.

  python3 tools/sprites/build_art.py [work folder]

Figures: sprites.json (sprite_cleanup.py). Ground: wharf_ground.json
(ground_tiles.py). The Leaky Ledger: leaky_ledger.py. Previews and the report
stay in the work folder (default: tools/sprites/out). Import the project in
Godot afterwards (opening the editor does it).
"""
import json
import shutil
import sys
from pathlib import Path

import ground_tiles
import leaky_ledger
import sprite_cleanup

HERE = Path(__file__).resolve().parent


def build(here, assets, out):
    """Makes everything first and copies only when all of it worked."""
    characters = json.loads((here / "sprites.json").read_text())["characters"]
    needed = [here / s["file"] for c in characters for s in c["sheets"]]
    needed += [here / "source" / n for n in ("wharf_ground.png", "wharf_kit.png")]
    missing = [p.name for p in needed if not p.exists()]
    if missing:
        sys.exit("Missing in %s: %s" % (here / "source", ", ".join(missing)))
    sprite_cleanup.main(here / "sprites.json", out)
    ground_tiles.make(here / "wharf_ground.json", out / "wharf.png", out)
    front = leaky_ledger.build(here / "source" / "wharf_kit.png")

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
    props = assets / "props" / "leaky_ledger_front"
    props.mkdir(parents=True, exist_ok=True)
    front.save(props / "leaky_ledger_front_idle.png")
    print("Copied to", assets)


if __name__ == "__main__":
    build(HERE, HERE.parents[1] / "assets",
          Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out")
