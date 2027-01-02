#!/usr/bin/env python3
"""
build_art.py - makes all of the game's art from the pictures in source/ and puts
it where ArtCatalog looks for it.

  python3 tools/sprites/build_art.py [work folder]

Figures: sprites.json (sprite_cleanup.py). Ground: wharf_ground.json
(ground_tiles.py). Houses: houses.json (house_kit.py). Camps: camp_art.py. The eel lady's
fish and basket: eel_lady_art.py. The street cats and the caches: cat_art.py. The Great Falls: falls_art.py, with cave_art.py. The cliff and
its gates: cliff_art.py. The funicular: funicular_art.py. The signs, the
drawbridge, the hoist and the boats: quay_art.py. The mud kid's boat and
his small things: mudlark_art.py. The eel lady's market stall: stall_art.py. Previews and the report
stay in the work folder (default: tools/sprites/out). Import the project in
Godot afterwards (opening the editor does it).
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

import camp_art
import cat_art
import eel_lady_art
import cliff_art
import falls_art
import funicular_art
import ground_tiles
import house_kit
import quay_art
import stall_art
import mudlark_art
import sprite_cleanup

HERE = Path(__file__).resolve().parent


def bridge_rail(sheet):
    """The Stair Bridge's railing, seen from above and running down the screen:
    the railing's top bar on the stairs sheet, turned upright, with a dark side
    left and right and iron bands. 8 x 63 art px."""
    x, y, w, h = 650, 471, 320, 38
    bar = Image.open(sheet).convert("RGBA").crop((x, y, x + w, y + h)).convert("RGB")
    wide, high, side = 8 * 4, 63 * 4, 6
    bar = bar.transpose(Image.ROTATE_270).resize((wide - 2 * side, high), Image.LANCZOS)
    rail = Image.new("RGB", (wide, high), camp_art.OUTLINE[:3])
    dark = ImageEnhance.Brightness(bar).enhance(0.62)
    rail.paste(dark, (2 - side // 2, 0))
    rail.paste(dark, (wide - 2 - dark.width + side // 2, 0))
    d = ImageDraw.Draw(rail)
    d.rectangle((0, 0, 1, high), fill=camp_art.OUTLINE)
    d.rectangle((wide - 2, 0, wide, high), fill=camp_art.OUTLINE)
    rail.paste(ImageEnhance.Brightness(bar).enhance(1.35), (side, 0))
    for at in (70, 160):
        d.rectangle((0, at, wide, at + 17), fill=camp_art.OUTLINE)
        d.rectangle((2, at + 2, wide - 3, at + 15), fill=(66, 63, 62))
        d.rectangle((2, at + 2, wide - 3, at + 4), fill=(104, 99, 93))
        for bolt in (10, wide - 11):
            d.ellipse((bolt - 3, at + 6, bolt + 3, at + 12), fill=(139, 112, 62), outline=camp_art.OUTLINE)
    d.rectangle((0, 0, wide, 1), fill=camp_art.OUTLINE)
    return rail.convert("RGBA")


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
    characters = sprite_cleanup.drawn(json.loads((here / "sprites.json").read_text())["characters"], here)
    needed = [here / s["file"] for c in characters for s in c["sheets"]]
    ground = here / "wharf_ground.json"
    if ground.exists():
        needed += [here / f for f in ground_tiles.sources(json.loads(ground.read_text()))]
    houses = here / "houses.json"
    if houses.exists():
        needed += [here / f for f in house_kit.sources(houses)]
    needed += [here / "source" / n for n in ("wharf_stairs.png",)]
    needed += [here / f for f in eel_lady_art.sources() + cat_art.sources() + falls_art.sources() + cliff_art.sources() + funicular_art.sources()
               + mudlark_art.sources() + stall_art.sources() + quay_art.sources()]
    missing = [p.name for p in needed if not p.exists()]
    if missing:
        sys.exit("Missing in %s: %s" % (here / "source", ", ".join(missing)))
    sprite_cleanup.main(here / "sprites.json", out)
    ground_tiles.make(here / "wharf_ground.json", out / "wharf.png", out)
    rivers = ground_tiles.rivers(here / "wharf_ground.json")
    pictures = camp_art.build()
    pictures.update(house_kit.build(here / "houses.json"))
    pictures["bridge_post"] = bridge_post(here / "source" / "wharf_stairs.png")
    pictures["bridge_rail"] = bridge_rail(here / "source" / "wharf_stairs.png")

    rock, water = falls_art.build(rivers["river_deep"])
    pictures.update(rock)
    cliff, faces = cliff_art.build()
    pictures.update(cliff)
    rivers.update(faces)
    rivers.update(water)
    pictures.update(funicular_art.props())
    pictures.update(mudlark_art.props())
    rivers["funicular_track"] = funicular_art.track()

    atlas = Image.open(out / "wharf.png").convert("RGBA")
    planks = atlas.crop(quay_art.PLANKS)
    signs, moving = quay_art.build(planks)
    pictures.update(signs)
    rivers.update(quay_art.tiles())

    states = eel_lady_art.build(out / "people")
    states.update(moving)
    states.update(mudlark_art.things())
    states.update(house_kit.states(here / "houses.json"))
    states.update(stall_art.states())
    states.update(cat_art.props(out / "animals"))
    painted_over = cat_art.coats(out / "animals")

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
    for kind, made in (("props", states), ("animals", painted_over)):
        for name, strips in made.items():
            folder = assets / kind / name
            folder.mkdir(parents=True, exist_ok=True)
            for state, picture in strips.items():
                picture.save(folder / f"{name}_{state}.png")
    print("Copied to", assets)


if __name__ == "__main__":
    build(HERE, HERE.parents[1] / "assets",
          Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out")
