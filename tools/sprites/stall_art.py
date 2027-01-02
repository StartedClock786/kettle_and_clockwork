"""The eel lady's market stall on Baker's Row (Eel Lady Plan, part 4), put together from
blocks that are in the repo: planks for the counter, posts, a beam and the awning of
kit_parts, trays and small things of kit_details, and her river fish. Nothing is painted
for it. Three states (src/world/eel_stall.gd): "open"; "rich", once the mud kid runs it;
"shut", at night, when the awning lies over the counter.

kit_stall.png has a counter, a blue awning and a cloth of its own. It is not in the repo;
when it comes, only stall() below changes.

Everything is in picture px, 2 to a world px, like the houses.
"""
import numpy as np
from pathlib import Path
from PIL import Image, ImageEnhance

import house_kit
from sprite_cleanup import slice_sheet

HERE = Path(__file__).resolve().parent
FRAME = (336, 320)
FOOT = 304                 # the ground line, from the top
COUNTER = (288, 76)        # its front, without the board on top
BOARD = 12
AWNING = (316, 66)
AWNING_FOOT = 226          # above the ground line: over the mud kid's head
FISH = ("fish_eel.png", "fish_roach.png", "fish_trout.png")


def sources():
    return ["source/" + n for n in FISH]


def fishes():
    """One of each kind, straight, its head to the right (the first of its sheet)."""
    out = []
    for name in FISH:
        rgba = np.asarray(Image.open(HERE / "source" / name).convert("RGBA"))
        x0, y0, x1, y1 = slice_sheet(rgba)[0][0]
        out.append(rgba[y0:y1, x0:x1])
    return out


def stall(kit, fish, state):
    out = Image.new("RGBA", FRAME)
    mid = FRAME[0] // 2

    def lay(art, x, y, width, high=None, dark=1.0):
        """[art], the middle of its lower edge at x from the middle, y above the ground."""
        img = house_kit.scaled(art, width, high or round(art.shape[0] * width / art.shape[1]))
        if dark != 1.0:
            img = ImageEnhance.Brightness(img).enhance(dark)
        out.alpha_composite(img, (mid + x - img.width // 2, FOOT - y - img.height))

    pieces, shut = kit.pieces, state == "shut"
    for x in (-136, 136):
        lay(pieces["post"], x, 0, 18, 284)
    lay(pieces["beam"], 0, 272, 300, 16)
    third = COUNTER[0] // 3
    for i, block in enumerate(("tar_left", "tar", "tar_right")):
        lay(kit.blocks[block], (i - 1) * third, 0, third + (2 if i < 2 else 0), COUNTER[1])
    lay(pieces["beam"], 0, COUNTER[1] - 2, COUNTER[0] + 14, BOARD)
    top = COUNTER[1] + 4
    if shut:
        # Taken down and laid over the counter, and what lies under it shows a little.
        lay(pieces["awning"], 0, 22, AWNING[0], 76, 0.82)
        return out
    lay(pieces["awning"], 0, AWNING_FOOT, *AWNING)
    eel, roach, trout = fish
    trays = [(-100, (eel, eel, eel)), (-30, (roach, trout, roach))]
    if state == "rich":
        trays = [(-112, (eel, eel, eel)), (-48, (trout, trout)), (16, (roach, roach, roach))]
        lay(pieces["scale"], 68, top, 44)
        lay(np.asarray(house_kit.straight(Image.fromarray(pieces["flower_box"]))), 118, top, 46)
        lay(pieces["lantern"], -112, AWNING_FOOT - 40, 20)
    for x, lot in trays:
        lay(pieces["tray"], x, top - 2, 66)
        for i, one in enumerate(lot):
            wide = {id(eel): 56, id(trout): 46, id(roach): 34}[id(one)]
            lay(one, x + (i - 1) * 7, top + 13 + i * 5, wide)
    return out


def states():
    kit = house_kit.Kit()
    fish = fishes()
    return {"eel_stall": {s: stall(kit, fish, s) for s in ("open", "rich", "shut")}}


if __name__ == "__main__":
    made = states()["eel_stall"]
    sheet = Image.new("RGBA", (FRAME[0] * 3, FRAME[1]), (90, 78, 80, 255))
    for i, picture in enumerate(made.values()):
        sheet.alpha_composite(picture, (i * FRAME[0], 0))
    sheet.save("/tmp/stall.png")
