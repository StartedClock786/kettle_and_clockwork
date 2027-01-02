#!/usr/bin/env python3
"""Generates the Gilded Citadel greybox (Slice 3 plan chunk 16).

Reads nothing: the layout below is the Citadel Area Design doc (approved
12 Dec 2026), sections 1 to 4 and 6 to 10, in the outdoor Region scene's
pixels (x east, y south, north is uphill). Writes:

- scenes/regions/citadel/citadel.tscn          the outdoor area
- scenes/regions/citadel/interiors/<id>.tscn   41 interior shells (the 42nd
                                               interior, the Great Tally
                                               Works, is chunk 13's arena)
- the generated blocks of src/world/world_map.gd (scenes, Campfires, carriage
  stops, districts)

Chunk 18 adds the Vampire rescue quest (Vampire Rescue Quest doc, area doc
section 6): the falls in front of the water gaol (a FallsCurtain that blocks
the gaol door while the water runs), the voice behind them, the Miller at his
wheel and his walk down the Mill-race Steps, the Customs House door on the
quay, the quest's director node at the quay spot, the Garlic Keepers withheld
until they arrive, and the people inside the Water Gaol and the Customs House.

Chunk 19 puts a keeper in every gag shop (doc section 7.2): a ShopKeeper
with the shop's gag lines (dialogue/citadel_interiors.dialogue).

Chunk 17 adds the combat (doc section 5): 12 clusters (the gatehouse siege
in 3 linked sub-groups), 10 patrols, the 4 Audit Notice posts and the Loot
Runner's 3 spawn points, and checks the doc's rules before writing (spacing,
patrols clear of the stair, garlic share, kill total, Runner spawns).

Slice 4 chunk 17 (the placement pass) adds the catalogued caches still
unplaced (two outdoors, one in each of six gag shops), the hero spots, the
hedge maze's Night Gate braziers, the two shortcuts the spots open (the
postern and the hedge maze path), six night citizens who swap with six day
citizens, and the Baker's Row market stalls; and checks every Slice 4 cache
and spot keeps 400 px from every cluster member.

Slice 4 chunk 18 (interiors) adds the interactable gag in nine gag shops
and the Head Cook in the Castle Kitchens.

Slice 5 (user, 28 Dec 2026): every citizen walks a daily round of places that
mean something to them (CITIZEN_ROUNDS) instead of the layout's waypoints, and
can be talked to (CITIZEN_PEOPLE, dialogue/citadel/citizens.dialogue).

Run from the project root:  python3 tools/citadel/make_citadel.py
then re-import (godot --headless --path . --import). The output is
deterministic: running it twice gives the same files.

Everything the area doc places is placed where it says (doc section 0 allows
moving anything by up to about 200 px). The doc gives no spots for the 25
shell doors, the 39 citizens' waypoints or most cache spots; the generator
puts them where they fill a screen that has no point of interest yet (the
one-reason-per-screen rule, doc section 10), then anywhere left in their
district. It prints a report of what filled what.
"""

import json
import math
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TILE = 32
COLS = 381          # 12192 px: the Wharf (11520) plus the 20-tile stub
ROWS = 254          # 8128 px: the Wharf ends at 8100
CELL_W, CELL_H = 1280, 720
STAIR_X = 5760

# --- districts (doc section 2): id, name, rect px, tint (tier colour) ---
DISTRICTS = [
    ("wharf", "Floodgate Wharf", (0, 6300, 11520, 1800), (0.45, 0.33, 0.2, 0.22)),
    ("bakers_row", "Baker's Row", (640, 5400, 10240, 900), (0.78, 0.42, 0.3, 0.2)),
    ("garrison_steps", "Garrison Steps", (1280, 3960, 8960, 1440), (0.45, 0.47, 0.52, 0.22)),
    ("bureau_terrace", "Bureau Terrace", (1920, 3240, 7680, 720), (0.95, 0.95, 0.88, 0.2)),
    ("gilded_heights", "Gilded Heights", (2560, 1800, 6400, 1440), (0.96, 0.86, 0.55, 0.22)),
    ("outer_ward", "The Outer Ward", (3200, 720, 5120, 1080), (0.3, 0.3, 0.36, 0.25)),
    ("keep", "The Keep", (4480, 0, 2560, 720), (0.82, 0.62, 0.25, 0.25)),
]
DISTRICT_IDS = [d[0] for d in DISTRICTS]


def walk_tiles(rect):
    """The district's floor in tiles: whole tiles inside its rect, minus the
    retaining wall row on its top edge (doc section 2)."""
    x, y, w, h = rect
    x0 = max(1, math.ceil(x / TILE))
    x1 = min(COLS - 1, (x + w) // TILE)
    y0 = max(1, math.ceil(y / TILE))
    y1 = min(ROWS - 1, (y + h) // TILE)
    return (x0, y0, x1 - x0, y1 - y0)


# Retaining walls: the tile row between two tiers (doc section 2), the lower
# district above it, and the gaps through it (Grand Stair 8 tiles; side
# routes 4 tiles; the Keep's only gap is the Tax Office gate).
WALL_ROWS = {  # lower district -> wall row
    "bakers_row": 196, "garrison_steps": 168, "bureau_terrace": 123,
    "gilded_heights": 101, "outer_ward": 56, "keep": 22,
}
SIDE_ROUTES = [  # name, x, wall row, district below, district above (doc 2.1)
    ("Mill-race Steps", 2600, 196, "wharf", "bakers_row"),
    ("Cargo Ramp", 9400, 196, "wharf", "bakers_row"),
    ("Bakers' Back Stair", 2400, 168, "bakers_row", "garrison_steps"),
    ("Towpath Ramp", 8800, 168, "bakers_row", "garrison_steps"),
    ("Recruits' Stair", 3000, 123, "garrison_steps", "bureau_terrace"),
    ("Servants' Ramp", 8600, 101, "bureau_terrace", "gilded_heights"),
    ("Tradesmen's Stair", 3800, 56, "gilded_heights", "outer_ward"),
]
STAIR_TILES = (176, 8)  # x 5632 to 5888

WALKABLE = [walk_tiles(d[2]) for d in DISTRICTS]
# The Wharf's floor stops at its sea wall (y 7904): the 196 px strip below
# it would be a row of empty sliver screens (doc section 10: a screen with no
# reason to exist is filled or cut). Only the camp road, the Grand Stair's
# foot, goes on down to the camp gate.
WHARF_SEA_WALL_ROW = 247
WALKABLE[0] = (WALKABLE[0][0], WALKABLE[0][1], WALKABLE[0][2], WHARF_SEA_WALL_ROW - WALKABLE[0][1])
WALKABLE.append((STAIR_TILES[0], WHARF_SEA_WALL_ROW, STAIR_TILES[1], 253 - WHARF_SEA_WALL_ROW))
for row in WALL_ROWS.values():
    WALKABLE.append((STAIR_TILES[0], row, STAIR_TILES[1], 1))
for _, x, row, _, _ in SIDE_ROUTES:
    WALKABLE.append((x // TILE - 2, row, 4, 1))
# The east river: water (walls) along the Wharf's east edge but for the
# drawbridge gap; past it the 20-tile stub to the Briar sign (doc 2.2).
RIVER_X0 = 338                 # 10816 px
BRIDGE_ROWS = (229, 4)         # 7328 to 7456 px
WALKABLE.append((360, BRIDGE_ROWS[0], 20, BRIDGE_ROWS[1]))
WALL_RECTS = [
    (RIVER_X0, 197, 360 - RIVER_X0, BRIDGE_ROWS[0] - 197),
    (RIVER_X0, BRIDGE_ROWS[0] + BRIDGE_ROWS[1], 360 - RIVER_X0, 253 - BRIDGE_ROWS[0] - BRIDGE_ROWS[1]),
]


def build_floor():
    grid = bytearray(COLS * ROWS)
    def fill(r, v):
        x, y, w, h = r
        for yy in range(max(y, 1), min(y + h, ROWS - 1)):
            for xx in range(max(x, 1), min(x + w, COLS - 1)):
                grid[yy * COLS + xx] = v
    for r in WALKABLE:
        fill(r, 1)
    for r in WALL_RECTS:
        fill(r, 0)
    return grid


FLOOR = build_floor()


def tiles_px(x, y, w, h):
    """The tiles a px rect touches."""
    x0, y0 = x // TILE, y // TILE
    return (x0, y0, -(-(x + w) // TILE) - x0, -(-(y + h) // TILE) - y0)


# Slice 5 (plan section 4.4): what the Wharf's ground is painted with, by
# material, in tiles; a later area covers an earlier one. Looks only: floor and
# walls stay decided by WALKABLE. A material without tiles in ArtCatalog.TILES
# is not drawn yet. Edges and walls lie in WHARF_EDGES.
WHARF_LANDING = tiles_px(5760 - 560, 7600 - 160, 1120, 320)
# On whole mud pictures (3 x 3 tiles), so the mud can fade into it.
WET_MUD = (45, 228, 33, WHARF_SEA_WALL_ROW - 228)
# The quay ends on both sides of the great falls (user, 29 Dec 2026): first tile
# and tiles of the natural ground between. falls_art.py QUAY_ENDS paints its ends.
FALLS_GROUND = (91, 18)
WHARF_GROUND = [
    ("mud", (WALKABLE[0][0], WALKABLE[0][1], RIVER_X0 - WALKABLE[0][0], WALKABLE[0][3])),
    ("mud", (360, BRIDGE_ROWS[0], 20, BRIDGE_ROWS[1])),
    ("wet_mud", WET_MUD),
    ("planks", (WALKABLE[0][0], 197, RIVER_X0 - WALKABLE[0][0], 8)),
    ("mud", (FALLS_GROUND[0], 197, FALLS_GROUND[1], 9)),
    ("steps", (STAIR_TILES[0], 200, STAIR_TILES[1], 253 - 200)),
    ("stone", WHARF_LANDING),
    # The rivers lie over the mud (RIVER_AREAS).
    ("mud", (RIVER_X0, 197, 360 - RIVER_X0, 253 - 197)),
    ("bridge", (175, 209, 10, 4)),
]


def between(x0, x1, y, gaps):
    """The runs of a one-tile row from x0 to x1 without the gaps (x, width)."""
    runs = []
    for gx, gw in sorted(gaps) + [(x1, 0)]:
        if gx > x0:
            runs.append((x0, y, gx - x0, 1))
        x0 = max(x0, gx + gw)
    return runs


# Laid over WHARF_GROUND, in the same way: walls on the wall tiles around the
# Wharf, and the edge where one ground meets another, on the lower one's side.
_WEST, _LAND_END = WALKABLE[0][0], WHARF_LANDING[1] + WHARF_LANDING[3]
# The cliff that is the edge of the upper city (user, 29 Dec 2026), in place of a
# retaining wall: solid from the brink on Baker's Row (y 6208) to its foot on the
# quay (y 6400). The three ways up are open gates in it: name, first tile, tiles,
# kind (tools/sprites/cliff_art.py), half the width of the stairs in world px.
CLIFF_ROWS = (194, 6)
CLIFF_TOP, CLIFF_LINE = 6200, 6404      # its picture, and the ground line of the gates
CLIFF_GATES = [("GrandStairGate", 178, 4, "great", 63), ("MillRaceGate", 80, 3, "small", 46),
               ("CargoGate", 292, 3, "small", 46)]
# Behind the falls only the cliff's last row is floor (from y 6368): any deeper and a
# hero goes through the gaol's bars into the rock over the cave.
CLIFF_ALCOVE = (96, 8)
# On the brink: rock (art cliff_peak_N) and x. Clear of gates, houses and caches.
CLIFF_PEAKS = [(3, 420), (1, 980), (2, 1420), (4, 2250), (1, 2930), (4, 3480), (3, 3640), (2, 4300), (3, 4980),
               (1, 6420), (3, 6600), (4, 7480), (2, 7960), (1, 8800), (3, 9080), (2, 9900), (4, 10260)]


def gate_x(g):
    return g[1] * TILE + g[2] * TILE // 2


def raise_cliff(lay):
    """Makes the cliff solid: everything in its rows but the gates, the ground of
    the houses that stand before it, and the alcove behind the falls."""
    gates = [(g[1], g[2]) for g in CLIFF_GATES]
    houses = []
    for iid, _, _, p in lay.doors:
        if iid in FRONTS and iid not in FREE_FRONTS:
            x, _, w, _ = front_rect(iid, p)
            # Whole tiles only: half a tile of rock goes in behind the house.
            first = -(-x // TILE)
            houses.append((first, (x + w) // TILE - first))
    row, rows = CLIFF_ROWS
    for y in range(row, row + rows):
        quay = y >= WALKABLE[0][1]
        gaps = gates + (houses if quay else []) + ([CLIFF_ALCOVE] if y == row + rows - 1 else [])
        for x, _, w, _ in between(_WEST, RIVER_X0 if quay else 341, y, gaps):
            WALL_RECTS.append((x, y, w, 1))
            for xx in range(x, x + w):
                FLOOR[y * COLS + xx] = 0
WHARF_EDGES = (
    [("sea_wall", r) for r in between(_WEST, RIVER_X0, WHARF_SEA_WALL_ROW, [STAIR_TILES])]
    + [("cliff_west", (_WEST - 1, 196, 1, WHARF_SEA_WALL_ROW + 1 - 196))]
    + [("quay_edge", r) for r in between(_WEST, RIVER_X0, 205, [FALLS_GROUND, STAIR_TILES])]
    + [("kerb", r) for r in between(WHARF_LANDING[0], WHARF_LANDING[0] + WHARF_LANDING[2], _LAND_END, [STAIR_TILES])]
    + [("mud_from_north", (WET_MUD[0], WET_MUD[1], WET_MUD[2], 1)),
       ("mud_from_west", (WET_MUD[0], WET_MUD[1] + 1, 1, WET_MUD[3] - 1)),
       ("mud_from_east", (WET_MUD[0] + WET_MUD[2] - 1, WET_MUD[1] + 1, 1, WET_MUD[3] - 1))]
)
# The Stair Bridge's posts, at its four corners (px). BridgeSide draws the
# railing between the two of a side and makes that side solid.
BRIDGE_SIDES = {"West": (5608, -1), "East": (5912, 1)}
BRIDGE_POST_LINES = (6692, 6818)
BRIDGE_POSTS = [(x, y) for y in BRIDGE_POST_LINES for x, _ in BRIDGE_SIDES.values()]
# What the river shader draws on (px): the falls' pool and the channel from it, the shallow
# river, the east river. The shader holds their course; it does not overlap.
RIVER_AREAS = [(2960, 6304, 480, 336), (3080, 6640, 7720, 240), (10800, 6304, 720, 1792)]
# Driftwood 0, lilies 1, flotsam 2, weed 3. Never by the bridge or the falls.
# Driftwood and flotsam only start here: they drift downriver (RiverDrift).
RIVER_THINGS = [(3420, 6790, 3), (3600, 6738, 0), (4330, 6775, 1), (4390, 6742, 3), (4980, 6764, 2),
                (5400, 6786, 3), (6180, 6736, 1), (6620, 6780, 0), (7120, 6748, 3), (7580, 6776, 1),
                (7655, 6756, 1), (8230, 6744, 2), (8760, 6782, 3), (9240, 6750, 0), (9850, 6772, 1),
                (10330, 6748, 3), (11340, 6440, 1), (11410, 6500, 1), (11390, 6700, 0), (10900, 7080, 3),
                (11200, 6960, 2), (11420, 7180, 1), (10920, 7640, 1), (11330, 7720, 3), (11090, 7930, 0)]


def is_floor_px(x, y):
    tx, ty = int(x // TILE), int(y // TILE)
    if not (0 <= tx < COLS and 0 <= ty < ROWS):
        return False
    return FLOOR[ty * COLS + tx] == 1


def solid_floor_px(x, y, margin=1):
    """The tile under (x, y) and every tile within [margin] of it is floor."""
    tx, ty = int(x // TILE), int(y // TILE)
    for dy in range(-margin, margin + 1):
        for dx in range(-margin, margin + 1):
            xx, yy = tx + dx, ty + dy
            if not (0 <= xx < COLS and 0 <= yy < ROWS) or FLOOR[yy * COLS + xx] != 1:
                return False
    return True


def district_at(x, y):
    for did, _, (rx, ry, rw, rh), _ in DISTRICTS:
        if rx <= x < rx + rw and ry <= y < ry + rh:
            return did
    return None


# --- landings, stops and Campfires (doc section 3) ---
LANDINGS = {
    "wharf": (5760, 7600), "bakers_row": (5760, 5850), "garrison_steps": (5760, 4700),
    "bureau_terrace": (5760, 3600), "gilded_heights": (5760, 2500),
    "outer_ward": (5760, 1550), "keep": (6400, 450),
}
STOPS = [  # stop id, district, position, coachman, display name
    ("citadel_wharf", "wharf", (5270, 7600), "Primus", "Floodgate Wharf"),
    ("citadel_bakers_row", "bakers_row", (5270, 5850), "Secundus", "Baker's Row"),
    ("citadel_garrison", "garrison_steps", (5270, 4700), "Tertius", "Garrison Steps"),
    ("citadel_bureau", "bureau_terrace", (5270, 3600), "Quartus", "Bureau Terrace"),
    ("citadel_gilded", "gilded_heights", (5270, 2500), "Quintus", "Gilded Heights"),
    ("citadel_outer_ward", "outer_ward", (5270, 1550), "Sextus", "The Outer Ward"),
    ("citadel_keep", "keep", (6400, 600), "Septimus", "The Keep"),
]
CAMP_DOORS = [  # id, position, display name
    ("citadel_wharf", (6250, 7600), "Wharf Kettle"),
    ("citadel_garrison", (6250, 4700), "Garrison Kettle"),
    ("citadel_bureau", (6250, 3600), "Bureau Kettle"),
    ("citadel_gilded", (6250, 2500), "Gilded Kettle"),
    ("citadel_outer_ward", (6250, 1550), "Outer Ward Kettle"),
]
# The kettle pads that lead to the Camp Hub, where the only bonfire is (user,
# 26 Dec 2026). They stand where the Campfires were, and in these places more:
# the two districts that had none, and both far
# ends of the Wharf, which is 9 screens wide. They are checked after everything
# else is placed and are no input to it, so no door, citizen or cache moves.
MORE_CAMP_DOORS = [
    ("citadel_bakers_row", (6250, 5850), "Baker's Row Kettle"),
    ("citadel_keep", (6730, 270), "Keep Kettle"),
    ("citadel_west_docks", (3300, 7520), "West Docks Kettle"),
    ("citadel_drawbridge", (9850, 7700), "Drawbridge Kettle"),
]
ALL_CAMP_DOORS = CAMP_DOORS + MORE_CAMP_DOORS
CAMP_BOX = (-110, -130, 110, 110)  # the clear ground around a kettle pad
DOOR_STEP = 56                     # its spawn, just below the pad

# The funicular's trestles (ground lines), clear of the walls, the canals, the
# bakery's door and Edmund; and its two stations, beside the track's ends, with
# their solid ground around that point.
FUNICULAR_TRESTLES = [2080, 2420, 2760, 3100, 3440, 3780, 4120, 4440, 4780, 5120, 5340, 5600, 6060]
FUNICULAR_STATIONS = [("FunicularStationTop", (4620, 1640)), ("FunicularStationWharf", (4420, 6490))]
STATION_SOLID = (-96, -78, 188, 70)
# The Goods Hoist's towers (HoistArt): their solid ground, around the shortcut's ends.
HOISTS = {"LiftA"}
HOIST_SOLID = (-56, -60, 112, 40)
# The Tally's chains (TallyChain): painted, a little further east than the greybox's
# lines, clear of the great gate, down to the foot of the cliff.
TALLY_CHAINS, TALLY_CHAIN_Y = (6040, 6112), (420, 6404)
TALLY_LINES, TALLY_LINE_END = (5960, 6040), 8000
# --- shortcuts (doc 2.1): node, flag, kind (0 funicular, 1 lift), label, path top -> bottom ---
SHORTCUTS = [
    ("GrandFunicular", "shortcut_funicular", 0, "Grand Funicular",
     [(4800, 1650), (4600, 6500)]),
    ("LiftA", "shortcut_lift_a", 1, "Goods Hoist", [(1500, 5300), (300, 6450)]),
    ("LiftB", "shortcut_lift_b", 1, "Staff Only", [(8700, 3100), (9100, 3350)]),
]

# --- landmarks (doc section 4): node, label, look, position ---
LANDMARKS = [
    ("GreatFalls", "The Great Falls", "FALLS", (3200, 6340)),
    ("MillWheel", "The Mill's Great Wheel", "WATERWHEEL", (3200, 6150)),
    ("Scaffold", "The Scaffold", "SCAFFOLD", (3400, 4400)),
    ("FoundersFountain", "Founders' Fountain", "FOUNTAIN", (5760, 3480)),
    ("TaxArenaDome", "The Tax Arena", "DOME", (7600, 2300)),
    ("Gatehouse", "The Castle Gatehouse", "GATEHOUSE", (5000, 1450)),
]
LOOKS = {"FALLS": 0, "WATERWHEEL": 1, "SCAFFOLD": 2, "FOUNTAIN": 3, "DOME": 4, "GATEHOUSE": 5}

# --- signposts (doc section 4): 7 landings + 10 entry points ---
# Which way a sign's painted boards point (Signpost.points): "both" is left and
# right, "twin" two boards to the right. The others stand right of their way: left.
SIGN_POINTS = {"SignWharfLanding": "both", "SignBakersLanding": "twin", "SignGarrisonLanding": "both",
               "SignBureauLanding": "both", "SignGildedLanding": "both", "SignOuterLanding": "both",
               "SignDrawbridge": "right"}
SIGNPOSTS = [
    ("SignWharfLanding", (5480, 7490), "Up: Baker's Row. Down: the camp gate. Mill-race Steps: west."),
    ("SignBakersLanding", (5480, 5740), "Up: Garrison Steps. Down: Floodgate Wharf. Towpath Ramp: east."),
    ("SignGarrisonLanding", (5480, 4590), "Up: Bureau Terrace. Down: Baker's Row. Recruits' Stair: west."),
    ("SignBureauLanding", (5480, 3700), "Up: Gilded Heights. Down: Garrison Steps. Recruits' Stair: west."),
    ("SignGildedLanding", (5480, 2390), "Up: The Outer Ward. Down: Bureau Terrace. Tradesmen's Stair: west."),
    ("SignOuterLanding", (5480, 1440), "Up: The Keep (Tax Office). Down: Gilded Heights. Tradesmen's Stair: west."),
    ("SignKeepLanding", (6600, 450), "Down: The Outer Ward."),
    ("SignMillRace", (2744, 6440), "Mill-race Steps: up to Baker's Row."),
    ("SignCargoRamp", (9528, 6440), "Cargo Ramp: up to Baker's Row."),
    ("SignBackStair", (2500, 5480), "Bakers' Back Stair: up to Garrison Steps."),
    ("SignTowpath", (8900, 5480), "Towpath Ramp: up to Garrison Steps."),
    ("SignRecruits", (3100, 4040), "Recruits' Stair: up to Bureau Terrace."),
    ("SignServants", (8700, 3320), "Servants' Ramp: up to Gilded Heights."),
    ("SignTradesmen", (3900, 1880), "Tradesmen's Stair: up to The Outer Ward."),
    ("SignFunicular", (4720, 6560), "Grand Funicular, Wharf station: up to The Outer Ward."),
    ("SignCampGate", (5980, 7880), "Gilded Citadel. Camp: south, through the gate."),
    ("SignDrawbridge", (10600, 7300), "Whispering Briar: east, over the drawbridge."),
]

# --- notaries (doc section 9) ---
# Slice 4 chunk 8: the three stand-in notaries are gone; the three stamp
# quests stamp the slip. Their spots stay in the layout plan (no node):
# they covered their screens before the shell doors and citizens were
# placed, so dropping them would move those.
FORMER_NOTARY_SPOTS = [
    ("bakers_row", (4670, 5850)),
    ("bureau_terrace", (4200, 3700)),
    ("gilded_heights", (3200, 2500)),
]

# --- Slice 4 chunk 6: Collateral (plan section 4.8 quest 1) ---
# Edmund outside his bakery on Baker's Row, by day (plan section 4.1).
EDMUND = (4550, 5850)

# --- Slice 4 chunk 8: Off With His Head (plan section 4.8 quest 3) ---
# Dimble beside the scaffold on Garrison Steps, by day; the show sits on the
# Scaffold landmark (its spots, Crackwell's balcony, the crowd); the cabbage
# and the jam lie at their guards' cluster spots; the Clockwork Sentry with
# the trapdoor key stands on the Outer Ward's west battlements.
DIMBLE = (3250, 4440)
SCAFFOLD_SHOW = (3400, 4400)
CABBAGE_PROP = (7700, 1550)
JAM_PROP = (4200, 5100)
SENTRY_STATION = (3300, 1050)

# --- Slice 4 chunk 9: Kill #34 (plan section 4.8 quest 4) ---
# Nell at the barracks gate on Garrison Steps, by night: 140 px west of the
# Barracks door (8200, 4500), clear of its spawn. She is not added to the
# layout's points (her screen is the door's), so nothing placed after her
# moves. The MilitiaWatch tags the militia and tracks Tobin.
NELL = (8060, 4520)

# --- Slice 4 chunk 10: Death and Taxes (plan section 4.8 quest 5) ---
# The Reaper on the Grand Stair at the Gilded Heights landing, by day (not a
# layout point, like Nell, so nothing placed after him moves). The pending
# zone over the Impound Vault Yard and the top of the Tradesmen's Stair
# (rect 3200, 1200, 1400, 600; the ledge is its bottom edge, the Outer
# Ward's retaining wall at y 1800), its four coffin carts, and the stage's
# Pending Militia squad east of the C3 cluster.
REAPER = (5600, 2650)
PENDING_ZONE = (3200, 1200, 1400, 600)
COFFIN_CARTS = [(3450, 1300), (4450, 1300), (3450, 1720), (4400, 1720)]
PENDING_SQUAD = (4250, 1450)

# --- Slice 4 chunk 11: The Glorious Heritage Tour (plan section 4.8 quest 6) ---
# Dossie at her post on the Bureau Terrace landing (by day; not a layout
# point, like the Reaper). Her walk, one leg per stop, as in
# src/quests/citadel/heritage_tour.gd (checked here: every segment on the
# floor). The outdoor stops' props: Founders' Fountain's coin slot and
# plaque, the Tax Lord's First Coin in its glass case on the Outer Ward
# landing; each plaque's ambush comes from the street to the north-east.
# The two interior stops (the Hall of Smiles, the Guest Wing) hold their
# exhibit, plaque and Dossie's twin (INTERIOR_EXTRAS).
DOSSIE = (5900, 3700)
DOSSIE_GATE_WALK = (5560, 7860)
DOSSIE_LEGS = [
    [(5900, 3700), (6030, 3540)],
    [(6030, 3540), (5800, 3400), (5800, 2560), (6620, 2560), (6620, 1940)],
    [(6620, 1940), (5800, 1940), (5800, 1500), (6720, 1500), (6720, 880)],
    [(6720, 880), (6720, 1500), (5900, 1520)],
]
TOUR_PROPS = [  # node, position, kind (0 exhibit, 1 plaque), stop, ambush offset
    ("FountainExhibit", (5840, 3450), 0, 0, None),
    ("FountainPlaque", (5920, 3420), 1, 0, (340, -120)),
    ("FirstCoinExhibit", (6000, 1440), 0, 3, None),
    ("FirstCoinPlaque", (6080, 1460), 1, 3, (320, -140)),
]

# --- Slice 4 chunk 12: Light Tax (plan section 4.8 quest 7) ---
# As in src/quests/citadel/light_tax.gd (checked here: on Baker's Row's
# floor). The lamp row's node sits at the scene origin and builds its 8
# lamps, its Wardens' and Monk's spawners and the notice from those points.
# Old Hettie on her doorstep and Gus's travelling bench, both by night (not
# layout points, like Nell, so nothing placed after them moves). Baker's
# Row is a dark street at night until bakers_row_lit (plan section 4.1).
# The flare alley east of the market canal (plan section 4.7; chunk 17
# lists it, placed now so the quest's last step can be played): a DarkZone
# day and night until its brazier is lit, the brazier, the hero spot.
BAKERS_ROW_RECT = (640, 5400, 10240, 900)
LAMP_SPOTS = [(1200 + 400 * _i, 5800) for _i in range(8)]
WARDEN_SPOTS = [(1600, 5880), (2400, 5880), (3200, 5880), (4000, 5880)]
MONK_SPOT = (2800, 5640)
HETTIE = (1640, 5520)
GUS_BENCH = (2600, 5960)
NOTICE_SPOT = (4024, 5810)
ALLEY_ZONE = (7920, 5600, 160, 160)
ALLEY_BRAZIER = (7960, 5740)
ALLEY_SPOT = (8000, 5700)

# --- Slice 4 chunk 14: The Skeleton in the Closet (plan section 4.8 quest 9) ---
# As in src/quests/citadel/skeleton_closet.gd (checked here: on Gilded
# Heights' floor). By night (the Gala): Mortimer's wardrobe at the manor's
# back gate (the former notary spot), the music stand beside it (the Dance
# stand-in, tagged hero_standin), the Gala set at the scene origin (the two
# footmen either side of the front door, the cloakroom window, the dowager
# on her bench), and the makeover's three pieces. Mortimer's walk to the
# door (every segment on the floor). Not layout points, like Nell, so
# nothing placed after them moves.
MORTIMER_WARDROBE = (3200, 2500)
MORTIMER_LEG = [(3200, 2500), (3340, 2600), (3520, 2690)]
GALA_WALTZ = (3264, 2464)
GALA_PROPS = [  # node, position, kind (0 wig, 1 mask, 2 cravat)
    ("GalaWig", (3552, 2650), 0),
    ("GalaMask", (3720, 2600), 1),
    ("GalaCravat", (3360, 2430), 2),
]
GALA_FOOTMEN = [(3552, 2650), (3648, 2650)]

# --- Slice 4 chunk 16: Just One Small Favour, Part 1, and Over Quota ---
# (plan section 4.8 quests 11 and 12). As in
# src/quests/citadel/small_favour.gd and over_quota.gd (checked here: on the
# floor, in their districts, clear of doors). Ambrose in the Baker's Row
# market by day; the four pebbles (QuestProps of the pebbles stage), two in
# Baker's Row and two on the Wharf. Horace's three audition pens: Woolsworth
# in the Wharf's west warehouses, the Clockwork Mule's Sentry on Garrison
# Steps' west yard, the Croquet Club's mole on Gilded Heights' lawn (inside
# the Rich Digger's patrol loop). Horace himself waits by whichever Campfire
# he arrived at (a child the Campfire makes), so he is not placed here. Not
# layout points, like Nell, so nothing placed after them moves.
AMBROSE = (7000, 5900)
PEBBLES = [(5200, 5560), (9900, 5500), (4600, 6900), (7600, 7500)]
PEBBLE_DISTRICTS = ["bakers_row", "bakers_row", "wharf", "wharf"]
AUDITION_PENS = [  # node, position, kind, district
    ("SheepPen", (2000, 6750), 0, "wharf"),
    ("MuleYard", (1600, 4700), 1, "garrison_steps"),
    ("MoleLawn", (3600, 2925), 2, "gilded_heights"),
]

# --- Slice 4 chunk 17: the placement pass (plan sections 4.1, 4.2, 4.7) ---
# The hero spots, as in src/data/hero_spot_catalog.tres (checked here: on
# the floor, in their districts, 400 px from every cluster member, off the
# Grand Stair and its landings). flare_bakers_alley was placed with Light
# Tax (chunk 12). Two moved inside their screens to stand on solid floor:
# engineer_battlement_switch 40 px south (the plan's y 760 is the wall's
# edge) and necro_mudflat_bridge 40 px north (the plan's y 7900 is on the
# sea wall). The six later-hero spots are stand-ins (tagged hero_standin).
# Not layout points, like Nell, so nothing placed after them moves.
HERO_SPOTS = [  # spot id, district, position, stand-in
    ("duelist_bunkhouse", "garrison_steps", (1900, 4300), True),
    ("duelist_arena_gate", "gilded_heights", (8050, 2500), True),
    ("engineer_sluice", "bureau_terrace", (3000, 3500), True),
    ("engineer_battlement_switch", "outer_ward", (3400, 800), True),
    ("necro_mudflat_bridge", "wharf", (1600, 7860), True),
    ("necro_guest_wing_lever", "outer_ward", (5000, 1300), True),
    ("flare_bakers_alley", "bakers_row", ALLEY_SPOT, False),
    ("flare_hedge_gate", "gilded_heights", (6900, 3100), False),
]
# The hedge maze's Night Gate: two braziers that take a flare only at night,
# each saved lit (the gate then stays open).
HEDGE_BRAZIERS = [("HedgeBrazierWest", (6840, 3070), "hedge_gate_west_lit"),
                  ("HedgeBrazierEast", (6960, 3070), "hedge_gate_east_lit")]
# The two shortcuts the hero spots open (their flags are the spots'
# rewards); unlike the funicular and the lifts they do not open from the
# top: both ends read the sign until the flag is set. Paths top -> bottom.
SPOT_SHORTCUTS = [  # node, flag, label, sign, path
    ("PosternGate", "shortcut_postern", "Postern Gate", "Barred from the battlements.",
     [(3240, 900), (3240, 1880)]),
    ("HedgeMazePath", "shortcut_hedge_gate", "Hedge Maze Path",
     "The hedge is far too thick. A gate stands dark beyond it.",
     [(7760, 2560), (8100, 3000), (8480, 3190)]),
]
# Night citizens (section 4.1): six of the 39 swap at night for lamp-less
# wanderers and a watchman, who walk the same waypoints. The day citizen
# keeps the day only; the night one the night only.
NIGHT_SWAPS = [  # day citizen id, night id, lines, after-boss line
    ("citadel_citizen_02", "citadel_night_01",
     ["Is this the quay or the mud? Can't tell in the dark.", "Lamp oil's taxed. So I walk blind."],
     "Collector's gone and still no lamps. Some things take time."),
    ("citadel_citizen_07", "citadel_night_02",
     ["Market's shut. I came for the bread smell.", "Mind the canal. I didn't."],
     "Night market, they're saying. Once someone finds the lamps."),
    ("citadel_citizen_12", "citadel_night_03",
     ["Can't see a thing. Is this the Row?", "Candles cost one brass. Dark's free."],
     "Darker than ever, and nobody to charge for it."),
    ("citadel_citizen_18", "citadel_night_04",
     ["Ten o'clock and all's audited.", "Halt! Who goes there? Oh, carry on."],
     "Ten o'clock and nobody's audited. Feels wrong to say it."),
    ("citadel_citizen_23", "citadel_night_05",
     ["Night shift at the Bureau. Same queue, fewer lamps.", "Is the office open? I can't see the sign."],
     "No night shift tonight. No shift at all, I think."),
    ("citadel_citizen_33", "citadel_night_06",
     ["One doesn't carry a lamp. One has people for that.", "Has anyone seen my people?"],
     "My people have left with the Collector. I'm walking myself home."),
]
# Slice 5 chunk 6: the painted citizens of the Wharf (ArtCatalog ids), each
# with the lines that fit: the mud, the audited tide, the eels, the bridge.
CITIZEN_ART = {
    "citadel_citizen_01": "citizen_mudlark",
    "citadel_citizen_02": "citizen_dock_clerk",
    "citadel_citizen_03": "citizen_eel_seller",
    "citadel_citizen_04": "citizen_bargee",
    "citadel_citizen_05": "citizen_net_mender",
    "citadel_night_01": "citizen_night_wanderer",
    # Not painted yet (ArtCatalog.WAITING): placeholders until the sheets come.
    "citadel_citizen_10": "citizen_queuer",
    "citadel_citizen_11": "citizen_market_shopper",
    "citadel_minnow": "minnow",
}
# The day market's stalls on Baker's Row, round Ambrose (shut at night).
MARKET_STALLS = [(6600, 5880), (6800, 5880), (7200, 5880), (7400, 5880)]

# --- interiors (doc section 7): id, name, district, door position or None ---
STORY = [
    ("water_gaol", "The Water Gaol", "wharf", (3200, 6420)),
    ("toll_house", "Bridge-Keeper's Toll House", "wharf", (10450, 7250)),
    ("edmunds_bakery", "Edmund's Bakery", "bakers_row", (4550, 5720)),
    ("collateral_ward", "The Collateral Ward", "bakers_row", (4150, 5720)),
    ("the_mill", "The Mill", "bakers_row", (3460, 6060)),
    ("barracks", "The Barracks", "garrison_steps", (8200, 4500)),
    ("infirmary", "The Infirmary", "garrison_steps", (7000, 4350)),
    ("lost_and_found", "Lost & Found", "garrison_steps", (6900, 5200)),
    ("quartermasters", "The Quartermaster's", "garrison_steps", (4200, 4700)),
    ("hall_of_windows", "The Hall of Windows", "bureau_terrace", (4200, 3560)),
    ("pompington_manor", "Pompington Manor", "gilded_heights", (3600, 2620)),
    ("tax_arena", "The Tax Arena", "gilded_heights", (7600, 2420)),
    ("hall_of_smiles", "The Hall of Smiles", "gilded_heights", (6700, 1880)),
    ("castle_kitchens", "The Castle Kitchens", "outer_ward", (7300, 1000)),
    ("impound_vault", "The Impound Vault", "outer_ward", (3700, 1150)),
    ("guest_wing", "The Guest Wing", "outer_ward", (6800, 800)),
]
SHELLS = [
    ("leaky_ledger", "The Leaky Ledger", "wharf", None),
    ("eel_mongers_shack", "Eel-Monger's Shack", "wharf", None),
    ("bargees_flophouse", "The Bargee's Flophouse", "wharf", None),
    ("knot_exactly", "Knot Exactly", "wharf", None),
    ("customs_house", "The Half-Sunk Customs House", "wharf", (3900, 6950)),
    ("confiscated_hats", "Previously Confiscated Hats", "bakers_row", None),
    ("wick_and_wax", "Wick & Wax", "bakers_row", None),
    ("one_shoe_cobbler", "One Shoe Cobbler", "bakers_row", None),
    ("madame_fortuna", "Madame Fortuna's Futures", "bakers_row", None),
    ("teeth_pulled", "Teeth Pulled, Debts Pulled Forward", "bakers_row", None),
    ("mess_hall", "The Mess Hall", "garrison_steps", None),
    ("dents_in_and_out", "Dents In & Out", "garrison_steps", None),
    ("recruiting_office", "The Recruiting Office", "garrison_steps", None),
    ("laundry_of_grievances", "The Laundry of Grievances", "garrison_steps", None),
    ("bunkhouse_7", "Bunkhouse 7", "garrison_steps", None),
    ("office_of_forms", "The Office of Forms About Forms", "bureau_terrace", None),
    ("notary_of_notaries", "The Notary of Notaries", "bureau_terrace", None),
    ("archive_of_lost_applications", "The Archive of Lost Applications", "bureau_terrace", (8950, 3300)),
    ("ministry_of_queues", "The Ministry of Queues", "bureau_terrace", None),
    ("the_rubber_stamp", "The Rubber Stamp", "bureau_terrace", None),
    ("parfumerie_exquise", "Parfumerie Exquise", "gilded_heights", None),
    ("smile_studio", "Smile Studio", "gilded_heights", None),
    ("the_wig_bracket", "The Wig Bracket", "gilded_heights", None),
    ("featherstone_salon", "Lady Featherstone's Salon", "gilded_heights", None),
    ("croquet_club", "The Croquet Club", "gilded_heights", None),
]

# --- citizens (doc section 8) ---
CITIZEN_COUNTS = {"wharf": 5, "bakers_row": 11, "garrison_steps": 4, "bureau_terrace": 11,
                  "gilded_heights": 5, "outer_ward": 3, "keep": 0}
CITIZEN_LINES = {
    "wharf": ["Mind the mud. It's taxed.", "Tide's late. Probably audited.",
              "Eels again for supper.", "That bridge has been up since spring."],
    "bakers_row": ["Fresh bread! Well, Tuesday's.", "Flour's up one brass again.",
                   "The wheel never stops. Neither do the fees.", "Mind the barges.",
                   "Lovely day for a queue."],
    "garrison_steps": ["Halt! No, carry on.", "Drill at six. Again at seven.",
                       "Who took the jam?"],
    "bureau_terrace": ["Form B-7, in triplicate.", "The queue starts behind the queue.",
                       "Have you been stamped?", "Pending. Always pending.",
                       "Mind the sluice; it has a form number."],
    "gilded_heights": ["Garlic? In public? Ghastly.", "Do you have an appointment?",
                       "My wig is a higher bracket than yours."],
    "outer_ward": ["The gate closes for lunch.", "The Tally is watching.",
                   "Cabbages are under guard, I hear."],
}
# Slice 4 chunk 4 (plan section 4.4): one after-boss ambient line per
# citizen, in order of the district's citizens.
CITIZEN_AFTER_BOSS = {
    "wharf": ["Collector's gone? Mud's still taxed, mind. Just less.",
              "Heard the Tally stopped. The tide came in on time.",
              "Nobody's audited the eels all week.",
              "They say the bridge'll come down now.",
              "Gone, is he? I'll believe it when the mud's free."],
    "bakers_row": ["Flour's down one brass! First time ever.",
                   "The wheel still turns. Nobody's charging for it, though.",
                   "No collector. The bread tastes the same, somehow better.",
                   "I paid my fees this morning. Out of habit.",
                   "Who do I pay now? Anyone?",
                   "The Row's quiet without the knocking.",
                   "Bread's still Tuesday's. Some things don't change.",
                   "I baked a cake. Didn't declare it.",
                   "Heard a hero did it. Bought them a bun.",
                   "Free bread? Don't be daft. Cheaper bread.",
                   "The barges sailed without a toll. Nobody knew where to stop."],
    "garrison_steps": ["Drill's cancelled. Nobody to salute.",
                       "Halt! Oh. No one to halt for now.",
                       "Somebody owes the jam back. Collector's not asking.",
                       "The Collector's gone. Who signs our pay?"],
    "bureau_terrace": ["Form B-7 is void. I don't know what to do with my hands.",
                       "The queue moved! Nobody knows why.",
                       "Pending? Not anymore. Nothing's pending.",
                       "Who stamps the stamps now?",
                       "The sluice has lost its form number. It seems happier.",
                       "Triplicate? Single copy, now. Madness.",
                       "I filed a complaint about the Collector. It came back APPROVED.",
                       "There's no queue. I'm queuing anyway.",
                       "Stamped, unstamped, it hardly matters now.",
                       "The Bureau's closing early. First time on record.",
                       "Is a form still a form without a collector?"],
    "gilded_heights": ["The Collector beaten? How frightfully common of him.",
                       "Appointments are optional now. I feel naked.",
                       "My wig bracket's been lowered. I'm devastated.",
                       "Garlic, I hear, was involved. Ghastly business.",
                       "One must still dress for the fall of a tyrant."],
    "outer_ward": ["The Tally's stopped. It's so quiet up here.",
                   "Gate's open past lunch. Unheard of.",
                   "They're letting the cabbages out of guard."],
}
# Slice 4 chunk 4 (plan section 4.4): Crier Pettibone walks the Grand Stair
# between the Garrison and Gilded landings; his bench is on the Bureau
# Terrace landing. The Whipples line up west of the Bridge-Keeper.
PETTIBONE_WALK = ((5700, 4700), (5700, 2500))
PETTIBONE_BENCH = (5560, 3700)
WHIPPLE_ROW = (10270, 7480)

# The citizens as people (user, 28 Dec 2026): citizen id -> the name in the
# dialogue box and a line of their own, said in passing before their district's
# two. What they say in a talk, another line to each hero, is in
# dialogue/citadel/citizens.dialogue.
CITIZEN_PEOPLE = {
    "citadel_citizen_01": ("Mudlark",
        "Found a boot today. Found its fine, too."),
    "citadel_citizen_02": ("Dock Clerk",
        "Nine crates in, ten crates out. Somebody is being generous."),
    "citadel_citizen_03": ("Eel-Monger",
        "Just in and out for fresh eels. The shop's behind me, love."),
    "citadel_citizen_04": ("Bargee",
        "My barge is moored upstream. The mooring fee is moored on top of it."),
    "citadel_citizen_05": ("Net-Mender",
        "One hole mended, two found. That's the job."),
    "citadel_night_01": ("Lost Old Man",
        "I only went out to see who was knocking. That was in spring."),
    "citadel_citizen_06": ("Hatless Man",
        "They took my hat as evidence. I go in every day to visit it."),
    "citadel_citizen_07": ("Flour Carter",
        "Six sacks up, five sacks down. The Row eats one on the way."),
    "citadel_night_02": ("Hungry Sleepwalker",
        "I followed a bun here. I think I was dreaming it."),
    "citadel_citizen_08": ("Candle Buyer",
        "One candle, please. No, the short one. No, half."),
    "citadel_citizen_09": ("Bread Buyer",
        "If I walk past the bakery slowly, I can have breakfast for free."),
    "citadel_citizen_10": ("Queuer",
        "This isn't a queue yet. I'm just early."),
    "citadel_citizen_11": ("Market Shopper",
        "I came for turnips. I have a receipt for turnips. I have no turnips."),
    "citadel_citizen_12": ("Street Sweeper",
        "I sweep it that way. The wind sweeps it back. We're both paid by the hour."),
    "citadel_night_03": ("Lampless Man",
        "I count my steps home. Four hundred and six. I've had four hundred and six, twice."),
    "citadel_citizen_13": ("One-Shoed Man",
        "Left shoe, right shoe. The left one's a luxury. I'm saving up."),
    "citadel_citizen_14": ("Fortune Seeker",
        "Madame Fortuna saw a fine in my future. I paid it. She saw another."),
    "citadel_citizen_15": ("Retired Baker",
        "Forty years I got up at three. Now I get up at three and stand here."),
    "citadel_citizen_16": ("Barge Watcher",
        "I watch the barges. Somebody has to, and there's a licence for it."),
    "citadel_citizen_17": ("Off-Duty Guard",
        "I'm off duty. I still guard things. I'm guarding this bit of street."),
    "citadel_citizen_18": ("Drill Sergeant",
        "Left, right, left! Nobody's here. They march better that way."),
    "citadel_night_04": ("Night Watchman",
        "Nothing to report. I've written \"nothing\" eleven times. It's a long form."),
    "citadel_citizen_19": ("Kitchen Corporal",
        "There were nine jars of jam. There are eight. I have questions."),
    "citadel_citizen_20": ("New Guard",
        "First week. They gave me the helmet. The sword's next month, if I behave."),
    "citadel_citizen_21": ("Form Filler",
        "This form asks why I'm filling in this form. There's only one line."),
    "citadel_citizen_22": ("Tea Clerk",
        "Tea's at four. Permission for tea is at half past four."),
    "citadel_citizen_23": ("Ticket Holder",
        "I'm number nine thousand and something. The something changes."),
    "citadel_night_05": ("Night Clerk",
        "I do the day clerk's mistakes again, but in the dark."),
    "citadel_citizen_24": ("Pending Man",
        "I'm not standing here. I'm pending here. There's a difference of two brass."),
    "citadel_citizen_25": ("Sluice Inspector",
        "Water goes in at the top and invoices come out at the bottom."),
    "citadel_citizen_26": ("Queue Captain",
        "Single file! Even if there's only one of you. Especially then."),
    "citadel_citizen_27": ("Queue Follower",
        "I don't know what it's for. But look how long it is! It must be good."),
    "citadel_citizen_28": ("Stamp Collector",
        "I've got APPROVED, DENIED and a very rare SORRY."),
    "citadel_citizen_29": ("Patient Lady",
        "My husband went in to pay a fee. That was his lunch break. It's been two."),
    "citadel_citizen_30": ("Junior Clerk",
        "I'm carrying this to a man who carries it back. We've never met."),
    "citadel_citizen_31": ("Courier",
        "Can't stop! I'm paid by the step, so I go round twice."),
    "citadel_citizen_32": ("Perfumed Lady",
        "This scent is called Exemption. One dab and nobody asks what you earn."),
    "citadel_citizen_33": ("Nobleman",
        "I'm taking the air. It's included, up here."),
    "citadel_night_06": ("Lost Nobleman",
        "My house has a door. That narrows it down."),
    "citadel_citizen_34": ("Baroness",
        "This wig has its own bedroom. It's taxed as a lodger."),
    "citadel_citizen_35": ("Anxious Suitor",
        "I practise my smile in there and lose it out here. How's this one?"),
    "citadel_citizen_36": ("Smiling Lady",
        "They painted my smile on this morning. I'm furious, actually."),
    "citadel_citizen_37": ("Gate Guard",
        "I guard the gate. The other one guards me. Nobody guards him, and it shows."),
    "citadel_citizen_38": ("Tally Watcher",
        "I watch the Tally and the Tally watches me. It has never blinked."),
    "citadel_citizen_39": ("Kitchen Maid",
        "Forty cabbages for one dinner. Thirty-nine are for show."),
    "citadel_minnow": ("Minnow",
        "That bell! I know that one. It's round!"),
}


def at_door(iid, secs):
    """A stop of a round: in through a door, for so many seconds."""
    return (iid, None, secs, "", True)


# Where the eel-monger stands in the shallow river to catch fish (Eel Lady
# Plan, part 1): her feet in the water where the bank comes close behind
# her, so that the basket stands dry (CitizenCatch.BASKET_AT).
CATCH_SPOT = (6920, 6732)
# The upturned boat of the mud kid and his sister (Mud Kid Plan, part 1): its
# ground line, on the mud just below the quay; the width and depth of its solid
# ground; and where he crawls in. And where he digs: in the mud between the boat
# and the Mudlark Dig, out of earshot of the patrol and both clusters (dig_ok()).
BOAT = (2350, 6680)
BOAT_SOLID = (236, 34)
BOAT_HOME = (BOAT[0], BOAT[1] + 11)
# Beside his sieve, which leans against the hull (MudlarkBoat.SIEVE_AT).
SIEVE_SPOT = (BOAT[0] + 34, BOAT[1] + 18)
# His way to the Ledger and back passes in front of his sister, who sits left of
# the opening from his stage 2 on (Minnow).
PAST_MINNOW = BOAT[1] + 48
DIG_SPOTS = [(2560, 6980), (2320, 7140), (1960, 7060)]
# Where a bit of brass shines in the mud after a rest, in turn (MudGlint; the plan's
# section 5): near his places, as safe as they are, but never on them.
GLINT_SPOTS = [(2160, 6920), (2700, 7100), (1840, 6920), (2440, 7260), (2740, 6860), (2160, 7240)]
# Where she stands at her rack (Eel Lady Plan, section 13), and the ways there:
# stops of her round only while she has a net, put in behind her step and behind
# her breather on the quay. RACK_INSTEAD are the corners they replace.
RACK_SPOT = (6825, 6436)
RACK_CITIZEN = "citadel_citizen_03"
RACK_WAYS = {
    (7024, 6470): [(6825, 6470, 0, ""), RACK_SPOT + (0.3, "right"), (6825, 6470, 0, ""), (7024, 6470, 0, "")],
    (6920, 6530): [(6825, 6530, 0, ""), RACK_SPOT + (0.3, "right"), (6825, 6470, 0, ""), (7024, 6470, 0, "")],
}
RACK_INSTEAD = [(7024, 6530)]
# Their daily rounds (user, 28 Dec 2026: "less random"): citizen id -> stops
# (x, y, seconds, where they look), walked in order and from the last back to
# the first. Between two stops they walk along the street and then across it,
# never diagonally; citizen_round() adds the corners and checks every step. The
# night citizens walk their day twin's round, but knock at no doors.
# They are laid over the layout's own waypoints, which stay its input
# (plan()), so no door or cache moves.
CITIZEN_ROUNDS = {
    # The Wharf. The mud kid: the boat he lives in, his doorstep, three places
    # where he digs (Mud Kid Plan, part 1), the Ledger, where he sells, home.
    # He fetches his sieve before he digs, and leaves it there before he sells.
    "citadel_citizen_01": [BOAT_HOME + (12, "", True), SIEVE_SPOT + (0.3, "right"), (BOAT[0], BOAT[1] + 40, 4, "down")]
                          + [spot + (0.5, "right") for spot in DIG_SPOTS]
                          + [SIEVE_SPOT + (0.3, "right"), (SIEVE_SPOT[0], PAST_MINNOW, 0, ""), at_door("leaky_ledger", 8),
                             (BOAT[0], PAST_MINNOW, 0, "")],
    # The dock clerk counts crates west and south of the Customs House.
    "citadel_citizen_02": [at_door("customs_house", 8), (3900, 7060, 3, "down"), (3640, 7060, 5, "left"), (3640, 7240, 4, "down"), (4200, 7240, 5, "right")],
    # The eel-monger: her shop, her step, the river, where she catches fish by
    # hand (CITIZEN_CATCH), a breather on the quay, home to sell.
    "citadel_citizen_03": [at_door("eel_mongers_shack", 14), (7024, 6470, 3, "down"), CATCH_SPOT + (1, "right"), (6920, 6530, 3, "down")],
    # The bargee sleeps at the Flophouse and looks at the river.
    "citadel_citizen_04": [at_door("bargees_flophouse", 8), (8304, 6470, 4, "down"), (8620, 6680, 8, "down"), (8000, 6680, 5, "right"), (8000, 6470, 4, "down")],
    # The net-mender fetches twine at Knot Exactly and mends on the quay.
    "citadel_citizen_05": [at_door("knot_exactly", 8), (10640, 6470, 3, "down"), (10200, 6470, 10, "down"), (10200, 6680, 6, "down"), (10640, 6680, 4, "right")],
    # Baker's Row.
    "citadel_citizen_06": [at_door("confiscated_hats", 10), (900, 5472, 4, "down"), (900, 5664, 4, "down"), at_door("teeth_pulled", 8)],
    "citadel_citizen_07": [(1904, 5500, 5, "down"), (2300, 5500, 4, "up"), (2300, 5680, 5, "left"), (1904, 5680, 4, "down")],
    "citadel_citizen_08": [at_door("wick_and_wax", 8), (3184, 5600, 4, "down"), (2940, 5600, 6, "right"), (2940, 5472, 4, "down")],
    "citadel_citizen_09": [at_door("edmunds_bakery", 8), (4350, 5720, 5, "right"), (4350, 5500, 4, "down"), (4700, 5500, 4, "down")],
    "citadel_citizen_10": [(6000, 5480, 5, "right"), (6400, 5480, 4, "down"), (6400, 5620, 6, "left"), (6000, 5620, 4, "up")],
    "citadel_citizen_11": [(7024, 5500, 4, "up"), (7300, 5500, 4, "down"), (7300, 5800, 6, "down"), (6700, 5800, 6, "down"), (6700, 5500, 3, "right")],
    "citadel_citizen_12": [(8304, 5500, 5, "down"), (8600, 5500, 4, "left"), (8600, 5720, 5, "down"), (8304, 5720, 5, "right")],
    "citadel_citizen_13": [at_door("one_shoe_cobbler", 9), (9584, 5600, 5, "down"), (9300, 5600, 6, "down"), (9300, 5472, 4, "right")],
    "citadel_citizen_14": [at_door("madame_fortuna", 9), (10800, 5620, 4, "down"), (10500, 5620, 6, "left"), (10500, 5472, 4, "right")],
    "citadel_citizen_15": [(688, 6100, 5, "down"), (1000, 6100, 4, "down"), (1000, 5960, 5, "up"), (688, 5960, 4, "right")],
    "citadel_citizen_16": [(1904, 6128, 6, "down"), (1500, 6128, 5, "down"), (1500, 5960, 5, "right"), (1904, 5960, 4, "down")],
    # Garrison Steps.
    "citadel_citizen_17": [(9400, 4688, 5, "down"), (9840, 4688, 4, "right"), (9840, 4860, 5, "left"), (9400, 4860, 4, "up")],
    "citadel_citizen_18": [(3220, 4040, 5, "down"), (3520, 4040, 4, "left"), (3520, 4150, 6, "down"), (3220, 4150, 4, "right")],
    "citadel_citizen_19": [(4464, 4040, 5, "down"), (4800, 4040, 4, "left"), (4800, 4240, 6, "down"), (4464, 4240, 4, "right")],
    "citadel_citizen_20": [(6020, 4040, 5, "right"), (6500, 4040, 4, "down"), (6500, 4240, 6, "left"), (6020, 4240, 4, "down")],
    # Bureau Terrace.
    "citadel_citizen_21": [at_door("office_of_forms", 10), (2140, 3312, 4, "down"), (2140, 3504, 5, "left"), at_door("ministry_of_queues", 10)],
    "citadel_citizen_22": [at_door("notary_of_notaries", 8), (3184, 3420, 4, "right"), (3440, 3420, 4, "up"), at_door("the_rubber_stamp", 10)],
    "citadel_citizen_23": [at_door("hall_of_windows", 10), (4464, 3560, 5, "left"), (4464, 3330, 5, "down"), (4200, 3330, 4, "down")],
    "citadel_citizen_24": [(5100, 3290, 5, "right"), (5500, 3290, 6, "down"), (5500, 3350, 3, "left"), (5100, 3350, 5, "up")],
    "citadel_citizen_25": [(7024, 3300, 5, "right"), (7400, 3300, 5, "down"), (7400, 3480, 6, "up"), (7024, 3480, 4, "right")],
    "citadel_citizen_26": [(8304, 3300, 5, "left"), (8000, 3300, 4, "down"), (8000, 3480, 6, "right"), (8304, 3480, 4, "up")],
    "citadel_citizen_27": [(9520, 3300, 5, "left"), (9280, 3300, 4, "down"), (9280, 3480, 5, "right"), (9520, 3480, 5, "up")],
    "citadel_citizen_28": [(1968, 3840, 5, "right"), (2300, 3840, 4, "up"), (2300, 3680, 5, "left"), (1968, 3680, 5, "down")],
    "citadel_citizen_29": [(3184, 3840, 5, "up"), (3500, 3840, 4, "left"), (3500, 3680, 5, "right"), (3184, 3680, 6, "right")],
    "citadel_citizen_30": [(4464, 3840, 4, "left"), (4150, 3840, 3, "up"), (4150, 3700, 4, "up"), (4464, 3700, 3, "down")],
    "citadel_citizen_31": [(5110, 3830, 2, "right"), (5500, 3830, 2, "down"), (5500, 3900, 2, "left"), (5110, 3900, 2, "up")],
    # Gilded Heights.
    "citadel_citizen_32": [at_door("parfumerie_exquise", 9), (3184, 2000, 5, "down"), (3440, 2000, 4, "up"), at_door("croquet_club", 10)],
    "citadel_citizen_33": [(4464, 1860, 5, "down"), (4900, 1860, 5, "left"), (4900, 2060, 6, "down"), (4464, 2060, 4, "right")],
    "citadel_citizen_34": [(5200, 1870, 5, "right"), (5540, 1870, 4, "down"), (5540, 2050, 6, "left"), (5200, 2050, 5, "down")],
    "citadel_citizen_35": [at_door("hall_of_smiles", 9), (6700, 1980, 4, "down"), (7100, 1980, 6, "down"), (7100, 1880, 4, "left")],
    "citadel_citizen_36": [at_door("smile_studio", 9), (8880, 1872, 5, "down"), (8880, 2100, 6, "left"), (8720, 2100, 4, "right")],
    # The Outer Ward.
    "citadel_citizen_37": [(4144, 900, 5, "right"), (4144, 1080, 5, "down"), (3900, 1080, 5, "right"), (3900, 900, 4, "down")],
    "citadel_citizen_38": [(4250, 820, 6, "up"), (3700, 820, 4, "down"), (3700, 1000, 5, "right"), (4250, 1000, 5, "up")],
    "citadel_citizen_39": [(6050, 1290, 5, "right"), (6500, 1290, 4, "up"), (6500, 1160, 6, "right"), (6050, 1160, 4, "down")],
}

# Visits to the eel lady (Eel Lady Plan, part 3): citizen id -> what they say
# there, and more stops, walked after the first of their round. They belong to it
# only by day and once she is known (RoundStop.visit): down the Grand Stair, not
# the Cargo Ramp, where the Market Watch would keep frightening them; a wait
# beside her door; and home again. Down on the stair's one side, up on the other.
# Both rounds take equally long (237 s), so the two always meet at her door: the
# Queuer comes first and stays longest.
# The one exception to "citizens stay in their district and off the stair", for
# these stops alone; visit_legs() checks them.
VISIT_DISTRICT = "wharf"
VISIT_SHOP = "eel_mongers_shack"
VISIT_DOWN, VISIT_UP = STAIR_X - 40, STAIR_X + 40
CITIZEN_VISITS = {
    "citadel_citizen_10": ("It's a real queue. I'm in it. I could cry.",
        [(VISIT_DOWN, 5480, 0, ""), (VISIT_DOWN, 6500, 0, ""), (7096, 6500, 0, ""), (7096, 6440, 90, "left"),
         (7096, 6500, 0, ""), (VISIT_UP, 6500, 0, ""), (VISIT_UP, 5480, 0, "")]),
    "citadel_citizen_11": ("I came for eels. I have eels. I don't know what to do with my face.",
        [(VISIT_DOWN, 5500, 0, ""), (VISIT_DOWN, 6520, 0, ""), (7144, 6520, 0, ""), (7144, 6440, 28, "left"),
         (7144, 6520, 0, ""), (VISIT_UP, 6520, 0, ""), (VISIT_UP, 5500, 0, "")]),
}

# The eel lady's stall in the market on Baker's Row, by day, from her stage 4 on
# (Eel Lady Plan, part 4; EelStall): its ground line, and the width and depth of its
# solid ground. West of the day market's first stall, out of the Market Watch's way.
EEL_STALL = (6470, 5880)
EEL_STALL_SOLID = (144, 16)
# Where the mud kid spends his days once he works for her (Mud Kid Plan, part 3;
# MudKid.place()): the mark of the round (RoundStop.only) -> its stops (x, y, seconds,
# look, indoors). He begins the day at the stop he stays longest at. CITIZEN_ROUNDS has
# the round of the days he digs.
# At the stall he stands behind the counter. His way there is a visit like those of
# the eel lady's customers: the same exception, checked the same way.
MUD_KID = "citadel_citizen_01"
MUD_LINE = "Eels! Fresh today. I checked."
STALL_BEHIND = (EEL_STALL[0], EEL_STALL[1] - 28)
# From the boat to the Grand Stair and back: south round the enemies by the falls, then
# over the Stair Bridge; out on one side, home on the other.
MUD_OUT = [BOAT_HOME + (15, "", True), (BOAT[0], PAST_MINNOW, 0, ""), (2780, PAST_MINNOW, 0, ""), (2780, 7190, 0, ""), (VISIT_UP, 7190, 0, "")]
MUD_BACK = [(VISIT_DOWN, 7170, 0, ""), (2760, 7170, 0, ""), (2760, PAST_MINNOW + 20, 0, ""), (BOAT[0], PAST_MINNOW + 20, 0, "")]
MUD_ROUND_WAYS = {
    # With a corner at the foot of the stair: a fright on it sends him back only that far.
    "stall": MUD_OUT + [(VISIT_UP, 6500, 0, ""), (VISIT_UP, 5680, 0, ""), (EEL_STALL[0], 5680, 0, ""), STALL_BEHIND + (600, "down"),
                        (EEL_STALL[0], 5660, 0, ""), (VISIT_DOWN, 5660, 0, ""), (VISIT_DOWN, 6520, 0, "")] + MUD_BACK,
    # While she has no stall yet: beside her door, on the side her customers leave free.
    "shack": MUD_OUT + [(VISIT_UP, 6500, 0, ""), (7208, 6500, 0, ""), (7208, 6440, 600, "down"), (7208, 6520, 0, ""),
                        (VISIT_DOWN, 6520, 0, "")] + MUD_BACK,
    # At night, once they have a house: a look at the river before bed.
    "home": [BOAT_HOME + (60, "", True), (BOAT[0], PAST_MINNOW, 12, "down")],
}
# Her two customers stop at the stall too, by day, once he runs it (user, 31 Dec
# 2026): citizen id -> the stop of their own round after which they go there, and the
# way (x, y, seconds, look), in front of the counter.
QUEUE_TIME = 45.0
CITIZEN_SPEED = 50.0  # CitizenTuning.wander_speed
QUEUE_WAYS = {
    "citadel_citizen_10": ((6400, 5620), [(6400, 5700, 0, ""), (6380, 5700, 0, ""), (6380, 5920, 0, ""), (6446, 5920, 30.4, "up"),
                                          (6380, 5920, 0, ""), (6380, 5620, 0, "")]),
    "citadel_citizen_11": ((6700, 5800), [(6560, 5800, 0, ""), (6560, 5920, 0, ""), (6494, 5920, 32.0, "up"), (6560, 5920, 0, ""),
                                          (6560, 5800, 0, ""), (6700, 5800, 0, "")]),
}
# Minnow, well again (Mud Kid Plan, section 4b): in at their door, along the quay and
# to the river, all by day. She is no citizen of the layout: nothing else moves for her.
MINNOW = "citadel_minnow"
MINNOW_LINES = ["Water's this way. I can hear it.", "Good morning, boat! Good morning, other boat!"]
MINNOW_AFTER = "The big clock's stopped. I miss it a bit."
MINNOW_ROUND = [BOAT_HOME + (10, "", True), (BOAT[0], PAST_MINNOW, 3, "down"), (BOAT[0] + 130, PAST_MINNOW, 0, ""),
                (BOAT[0] + 130, 6560, 5, "right"), (2780, 6560, 8, "right"), (2780, 6700, 7, "right"), (2780, 6590, 0, ""),
                (2000, 6590, 6, "up"), (2000, PAST_MINNOW, 6, "down"), (BOAT[0], PAST_MINNOW, 0, "")]

# The street cats of the Wharf (user, 29 Dec 2026): node name -> art, only by
# night, and the round: (x, y, what it does there (CatStop.does), 1 looks right
# or -1 left, and for a hunt the hole of the mouse). They walk straight from stop
# to stop, on dry ground, and are for looks only.
CATS = {
    # The ginger one sits by the river until the eel lady looks away.
    "Bob": ("cat_ginger", False, [
        (7440, 6470, "rest", -1), (7300, 6640, "", -1), (6850, 6640, "fish", 1), (6640, 6480, "eat", 1),
        (6200, 6470, "rest", 1), (6300, 6620, "sleep", 1), (6850, 6640, "fish", 1), (6640, 6480, "eat", 1),
        (7700, 6560, "", 1), (8620, 6480, "rest", -1), (8620, 6600, "", 1), (7900, 6610, "sleep", -1)]),
    # The net-mender's, with a cork float from one of her nets.
    "Inky": ("cat_black", False, [
        (10020, 6510, "play", 1), (10430, 6500, "rest", -1), (10400, 6630, "", -1), (9990, 6640, "rest", 1),
        (9780, 6480, "sleep", 1)]),
    "Cream": ("cat_cream", False, [
        (5180, 6480, "rest", 1), (5000, 6620, "", -1), (4240, 6620, "", -1), (4240, 6480, "hunt", -1, (4060, 6408)),
        (4020, 6470, "sleep", 1), (3960, 6620, "rest", 1), (5400, 6620, "", 1), (6050, 6560, "rest", -1), (6050, 6470, "", -1)]),
    "Tabby": ("cat_brown", False, [
        (5560, 7760, "rest", 1), (4860, 7780, "", -1), (4700, 7400, "rest", -1),
        (4420, 7030, "hunt", -1, (4100, 6962)), (4540, 7180, "sleep", 1), (5560, 7240, "rest", -1)]),
    # By day it sleeps on the night cache (CacheSpot draws it there).
    "BoxCat": ("cat_grey", True, [
        (680, 7600, "rest", 1), (900, 7760, "", 1), (1300, 7700, "rest", -1), (1500, 7480, "rest", -1),
        (1000, 7440, "", -1), (760, 7520, "sleep", 1)]),
}
MOUSE_AT = 122                          # CatBrain.MOUSE_AT
# The gulls, only by day: node name -> perches (x, y, how high it sits, 1 looks
# right or -1 left, and the boat it sits on). A height of 0 is the ground. The
# others stand on top of a mooring post, a pile or a boat: x and the height are
# measured on its picture, and y is 1 below its ground line, so that the gull is
# in front of it. No two gulls share a perch.
GULLS = {
    "Gull1": [(486, 6407, 72, 1), (1500, 6549, 26, 1), (900, 6640, 0, 1), (565, 6407, 41, -1)],
    "Gull2": [(2380, 6549, 26, -1), (2127, 6407, 43, 1), (1900, 6650, 0, 1)],
    "Gull3": [(3885, 6407, 37, 1), (4900, 6549, 26, -1), (4450, 6650, 0, -1)],
    # These two hang about where the eel lady catches her fish.
    "Gull4": [(6480, 6549, 26, 1), (6412, 6407, 42, 1), (6700, 6650, 0, 1)],
    "Gull5": [(7150, 6640, 0, -1), (6990, 6655, 0, -1), (7560, 6630, 0, -1)],
    "Gull6": [(8760, 6549, 26, 1), (9280, 6549, 26, -1), (9000, 6640, 0, 1)],
    "Gull7": [(9724, 6407, 77, -1), (10080, 6549, 26, 1), (9700, 6640, 0, 1), (9772, 6407, 70, 1)],
    "Gull8": [(10983, 6507, 92, -1, "MooredBarge"), (10770, 6501, 26, 1), (10411, 6407, 90, 1),
              (11177, 6507, 58, -1, "MooredBarge")],
    "Gull9": [(10780, 7731, 26, 1), (10870, 7773, 37, 1, "SunkSkiff"), (10500, 7600, 0, 1)],
}

CITIZEN_COLORS = [(0.85, 0.72, 0.55), (0.6, 0.75, 0.85), (0.8, 0.6, 0.75),
                  (0.7, 0.8, 0.55), (0.9, 0.85, 0.7), (0.75, 0.65, 0.5)]

# Doc section 5 cluster centres (chunk 17 places their members); citizen
# waypoints keep 300 px from every member (doc section 8), so here 450 px
# from each centre (members stand within about 150 px of it).
CLUSTER_CENTRES = [
    (2000, 7600), (3200, 6750), (8600, 7700),
    (8200, 4900), (2200, 5100), (4200, 5100),
    (7400, 2900), (8300, 2050), (6400, 1950),
    (5760, 880), (4600, 1000), (7000, 1200), (7700, 1600), (3900, 1500),
]
CLUSTER_CLEARANCE = 450

# --- hidden caches (doc section 10): reserved spots, two or more per district ---
CACHES = [
    ("behind_the_falls", "wharf", (3262, 6376), "behind the great falls (once dry)"),
    ("under_the_stair_bridge", "wharf", (5960, 6780), "under the Stair Bridge"),
    ("funicular_trestle", "bakers_row", (4660, 5600), "on the funicular's trestles"),
    ("mill_race", "bakers_row", (2760, 6200), "in the mill-race, by the falls"),
    ("lift_a_top", "garrison_steps", (1560, 5300), "at the top of the Goods Hoist"),
    ("scaffold_trapdoor", "garrison_steps", (3460, 4460), "under the scaffold's trapdoor"),
    ("under_the_fountain", "bureau_terrace", (5760, 3520), "under Founders' Fountain"),
    ("archive_attic", "bureau_terrace", (9150, 3420), "behind the Archive, by Lift B"),
    ("lift_b_top", "gilded_heights", (8760, 3100), "at the top of the Staff Only lift"),
    ("hedge_maze_heart", "gilded_heights", (7060, 3190), "in the hedge maze's heart"),
    ("west_battlements", "outer_ward", (3360, 1000), "on the west battlements"),
    ("moat_ring", "outer_ward", (7700, 800), "in the moat ring"),
    ("tally_gears", "keep", (5980, 300), "inside the Tally's gears"),
    ("keep_cistern", "keep", (4700, 200), "in the Tally's cistern"),
]

# Slice 4 chunk 17 (plan sections 4.2 and 5): every catalogued cache keeps
# 400 px from every cluster member. Two reserved spots moved inside their
# screens for it: behind_the_falls (in front of the gaol's bars, beside its door),
# hedge_maze_heart from (7300, 3150) to the maze's west end, just inside the
# Night Gate (the Tax Arena's signature cluster stands at (7400, 2900)).
# The catalog's two new outdoor spots (not layout points, like Nell, so
# nothing placed after them moves) and the six gag-shop caches (one per
# shop, by the west wall, away from the keeper and the door).
NEW_CACHES = [
    ("drainage_ditch", "garrison_steps", (2600, 4500), "in the drainage ditch"),
    ("kitchen_sluice", "outer_ward", (7440, 940), "in the kitchen sluice"),
]
SHOP_CACHE_SPOT = (96, 150)
SHOP_CACHES = [  # interior id, cache id, note
    ("leaky_ledger", "leaky_ledger", "under a loose floorboard"),
    ("confiscated_hats", "confiscated_hats", "inside a confiscated top hat"),
    ("madame_fortuna", "madame_fortuna", "under the crystal ball's cloth"),
    ("dents_in_and_out", "dents_in_and_out", "inside a dented breastplate"),
    ("ministry_of_queues", "ministry_of_queues", "at the very front of the queue"),
    ("croquet_club", "croquet_club", "down the mole's hole"),
]
# The reserved spots the cache catalog fills (the other six stay empty).
CATALOGUED_OUTDOOR = {"behind_the_falls", "under_the_stair_bridge", "funicular_trestle",
                      "mill_race", "lift_a_top", "scaffold_trapdoor", "under_the_fountain",
                      "archive_attic", "lift_b_top", "hedge_maze_heart", "west_battlements",
                      "moat_ring", "tally_gears", "keep_cistern"}

# Where the extra reserved caches go, by district (Slice 4 fills them).
CACHE_NOTES = {
    "wharf": ["under the pilings", "in a lobster pot", "inside a half-sunk skiff",
              "behind the net sheds", "in the eel traps", "on the warehouse roof",
              "under the sea wall's drain", "in a stack of impounded crates"],
    "bakers_row": ["in a flour sack", "under a market stall", "on a barge's cabin roof"],
    "garrison_steps": ["in a sandbag wall", "under the bunkhouse steps"],
    "bureau_terrace": ["in a filing cabinet left outside", "under a sluice gate"],
    "gilded_heights": ["in a topiary swan", "under a humped bridge"],
    "outer_ward": ["in the kitchen sluice", "behind a banner"],
    "keep": ["behind a gear"],
}

# --- combat (doc section 5; Slice 3 chunk 17) ---
# Enemy codes (doc section 0): W Walker, S Shielded, F Flyer, D Digger,
# Sh Shooter, H Heavy, M Garlic-Censer Monk; a "g" prefix carries garlic
# (a ring for W and H, yellow bullets for Sh). A Monk always carries its censer.
ENEMY_SCENES = {
    "W": "res://scenes/walker.tscn", "S": "res://scenes/shielded.tscn",
    "F": "res://scenes/flyer.tscn", "D": "res://scenes/digger.tscn",
    "Sh": "res://scenes/shooter.tscn", "H": "res://scenes/heavy.tscn",
    "M": "res://scenes/garlic_censer_monk.tscn",
}
# Here a Shooter and a Heavy are the wealthy ones (Shooter.rich, Heavy.rich).
RICH_DISTRICTS = ("gilded_heights", "outer_ward")
GARLIC_KIND = {"W": 1, "H": 1, "Sh": 2}   # GarlicRules.Kind: RING 1, BULLETS 2
SPACING = 400          # member to member between groups, and to patrol paths
STAIR_CLEAR = 400      # patrol paths from the Grand Stair and every landing
DOOR_CLEAR = 250       # doors and their spawns from every cluster member
REST_CLEAR = 250       # kettles and carriage stops from every cluster member
MEMBER_GRID = 48       # members stand on a 48 px grid round their centre

# Aggro ignores walls, so no member and no patrol path stands within the
# aggro radius (200 px) of another district's floor (CROSS_TIER_CLEAR): a
# player on the tier above or below never wakes a group it cannot reach. The
# Keep is the exception (it is gated, and the siege's group A guards its gate).
CROSS_TIER_CLEAR = 200

# Clusters: id, district, name, centre (doc, moved where noted), members, Audit
# Notice (challenge id) or None. Moves (doc section 0 allows about 200 px):
# - gilded_c3 100 px west and 100 px south, so its members keep 400 px from
#   the Courtyard Monks' path (the doc's spots were 343 px apart);
# - wharf_c2 70 px south, so the water gaol's door does not open into it and the
#   cache behind the falls keeps its 400 px.
# - outer_ward_c2 50 px north and the siege's group C 50 px north, clear of
#   the tier below (CROSS_TIER_CLEAR) and of the Courtyard Monks' new path.
# Chunk 17 also moved six of chunk 16's story doors (the Barracks, the
# Quartermaster's, the Hall of Smiles, the Castle Kitchens, the Impound
# Vault) up to 300 px, so that no door opens within 250 px of a cluster
# member (DOOR_CLEAR).
CLUSTERS = [
    ("wharf_c1", "wharf", "Mudlark Dig", (2000, 7600), ["D"] * 5 + ["W", "gSh"], "citadel_wharf_c1"),
    ("wharf_c2", "wharf", "Garlic Keepers", (3200, 6820), ["gW"] * 3 + ["gH", "W"], None),
    ("wharf_c3", "wharf", "Toll-Bridge Toughs", (8600, 7700), ["W", "W", "S", "D", "D"], None),
    ("garrison_c1", "garrison_steps", "The Drill Yard", (8200, 4900),
     ["H", "W", "W", "W", "S", "S", "Sh"], "citadel_garrison_c1"),
    ("garrison_c2", "garrison_steps", "Trench Practice", (2200, 5100), ["D", "D", "D", "gSh", "W"], None),
    ("garrison_c3", "garrison_steps", "The Evidence Yard", (4200, 5100), ["W", "W", "S", "gW", "F"], None),
    ("gilded_c1", "gilded_heights", "The Garden Party", (7400, 2900),
     ["S", "S", "S", "F", "F", "gSh", "gW"], "citadel_gilded_c1"),
    ("gilded_c2", "gilded_heights", "Arena Forecourt", (8300, 2050), ["S", "S", "gH", "M", "Sh"], None),
    ("gilded_c3", "gilded_heights", "Sculpture Garden", (6300, 2050), ["F", "F", "gW", "gW", "gSh"], None),
    ("outer_ward_c1", "outer_ward", "The Gatehouse Siege", (5760, 880), None, "citadel_outer_ward_c1"),
    ("outer_ward_c2", "outer_ward", "Kitchen Garden", (7700, 1550), ["M", "M", "gW", "gW", "W"], None),
    ("outer_ward_c3", "outer_ward", "Impound Vault Yard", (3900, 1500), ["H", "S", "S", "Sh", "gSh"], None),
]
# The siege's linked sub-groups (doc 5.4): id, centre, members, linked to.
SIEGE = [
    ("A", (5760, 880), ["S", "gW", "gW"], ""),
    ("B", (4600, 1000), ["Sh", "gSh", "gSh"], "A"),
    ("C", (7000, 1150), ["M", "M", "gH"], "B"),
]
# Patrols: id, district, name, path (world px, first point first), closed,
# members. Moves, each to keep CROSS_TIER_CLEAR or the 400 px spacing: the
# Courtyard Monks walk at y 1600 (doc 1780); the Barracks Wall runs from
# (9200, 4150) (doc 9000, 4100); the Rich Digger's lawn ends at y 3050 (doc
# 3100); the Promenade Guard walks y 2000 to 2200 (doc 1900 to 2100); the
# Beadles walk y 3700 (doc 3800).
PATROLS = [
    ("wharf_p1", "wharf", "Quay Watch", [(7200, 7000), (10400, 7000)], False, ["W", "Sh"]),
    ("wharf_p2", "wharf", "Warehouse Round",
     [(600, 6600), (1400, 6600), (1400, 7200), (600, 7200)], True, ["gW", "W"]),
    ("garrison_p1", "garrison_steps", "Scaffold Square",
     [(3000, 4200), (3800, 4200), (3800, 4600), (3000, 4600)], True, ["W", "W", "S"]),
    ("garrison_p2", "garrison_steps", "Barracks Wall",
     [(9200, 4150), (10000, 4150), (10000, 4500)], False, ["W", "Sh"]),
    ("gilded_p1", "gilded_heights", "The Rich Digger",
     [(3000, 2800), (4200, 2800), (4200, 3050), (3000, 3050)], True, ["D"]),
    ("gilded_p2", "gilded_heights", "Promenade Guard",
     [(4300, 2000), (4800, 2000), (4800, 2200), (4300, 2200)], True, ["S", "gW", "F"]),
    ("outer_ward_p1", "outer_ward", "West Battlements", [(3300, 800), (3300, 1300)], False, ["gSh", "Sh"]),
    ("outer_ward_p2", "outer_ward", "Courtyard Monks", [(6750, 1600), (7200, 1600)], False, ["M", "gW"]),
    ("bakers_p1", "bakers_row", "Market Watch", [(6800, 6000), (9600, 6000)], False, ["W", "W"]),
    ("bureau_p1", "bureau_terrace", "Beadles", [(7000, 3700), (8800, 3700)], False, ["S", "W"]),
]
# The patrol whose Digger wears a top hat and a monocle.
RICH_DIGGER = "gilded_p1"
# The Loot Runner's spawn points (doc 5.1 to 5.3). The Wharf's moved 120 px
# north (the doc's y 7900 is on the sea wall).
RUNNER_SPAWNS = [("SpawnWharf", (6900, 7780)), ("SpawnGarrison", (6400, 4100)),
                 ("SpawnGilded", (4800, 3050))]
# Audit Notice posts, one per signature cluster, at its edge.
AUDIT_POSTS = [("AuditPostWharf", "citadel_wharf_c1", (2000, 7440)),
               ("AuditPostGarrison", "citadel_garrison_c1", (8200, 5060)),
               ("AuditPostGilded", "citadel_gilded_c1", (7400, 2740)),
               ("AuditPostOuterWard", "citadel_outer_ward_c1", (5900, 1000))]
# The doc's totals (section 5.6).
KILL_TOTAL = 91
GARLIC_TOTAL = 31


def member_offsets(n, centre):
    """[n] grid points round [centre] on solid floor, nearest first."""
    pts = []
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            pts.append((dx * MEMBER_GRID, dy * MEMBER_GRID))
    pts.sort(key=lambda d: (d[0] ** 2 + d[1] ** 2, math.atan2(d[1], d[0])))
    out = []
    for d in pts:
        q = (centre[0] + d[0], centre[1] + d[1])
        if solid_floor_px(*q):
            out.append(d)
        if len(out) == n:
            return out
    sys.exit("no room for %d members at %s" % (n, centre))


def seg_dist(p, a, b):
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / l2))
    return math.dist(p, (ax + t * dx, ay + t * dy))


def path_segments(path, closed):
    segs = list(zip(path, path[1:]))
    if closed:
        segs.append((path[-1], path[0]))
    return segs


def path_dist(p, path, closed):
    return min(seg_dist(p, a, b) for a, b in path_segments(path, closed))


def rect_dist(p, r):
    x, y, w, h = r
    dx = max(x - p[0], 0, p[0] - (x + w))
    dy = max(y - p[1], 0, p[1] - (y + h))
    return math.hypot(dx, dy)


def path_rect_dist(path, closed, r):
    """Smallest distance from a path to a rect, sampled every 8 px."""
    best = 1e9
    for a, b in path_segments(path, closed):
        n = max(1, int(math.dist(a, b) // 8))
        for i in range(n + 1):
            t = i / n
            best = min(best, rect_dist((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])), r))
    return best


def cross_tier_dist(points, did):
    """Smallest distance from [points] to a floor tile (its nearest point) of
    another district than [did], the Keep left out; 1e9 if none within 240."""
    best = 1e9
    for p in points:
        tx, ty = int(p[0] // TILE), int(p[1] // TILE)
        for yy in range(ty - 8, ty + 9):
            for xx in range(tx - 8, tx + 9):
                if not (0 <= xx < COLS and 0 <= yy < ROWS) or not FLOOR[yy * COLS + xx]:
                    continue
                other = district_at(xx * TILE + 16, yy * TILE + 16)
                if other in (did, None, "keep"):
                    continue
                q = (min(max(p[0], xx * TILE), xx * TILE + TILE), min(max(p[1], yy * TILE), yy * TILE + TILE))
                best = min(best, math.dist(p, q))
    return best


def facing_for(centre, on_stair=False):
    if on_stair:
        return (0, 1)
    return (-1, 0) if centre[0] > STAIR_X else (1, 0)


class Group:
    """One placed cluster, siege sub-group or patrol: members in world px."""
    def __init__(self, gid, did, name, kind):
        self.gid, self.did, self.name, self.kind = gid, did, name, kind
        self.members = []      # (code, world pos)
        self.subs = []         # siege: (sub id, centre, [(code, pos)], link)
        self.path = None
        self.closed = False
        self.challenge = None
        self.centre = None


def plan_combat():
    groups = []
    for cid, did, name, centre, codes, challenge in CLUSTERS:
        g = Group(cid, did, name, "cluster")
        g.centre = centre
        g.challenge = challenge
        if codes is None:
            for sid, sc, scodes, link in SIEGE:
                ms = [(c, (sc[0] + d[0], sc[1] + d[1]))
                      for c, d in zip(scodes, member_offsets(len(scodes), sc))]
                g.subs.append((sid, sc, ms, link))
                g.members += ms
        else:
            g.members = [(c, (centre[0] + d[0], centre[1] + d[1]))
                         for c, d in zip(codes, member_offsets(len(codes), centre))]
        groups.append(g)
    for pid, did, name, path, closed, codes in PATROLS:
        g = Group(pid, did, name, "patrol")
        g.path, g.closed = path, closed
        g.centre = path[0]
        a, b = path[0], path[1]
        L = math.dist(a, b)
        for k, c in enumerate(codes):
            t = min(1.0, k * 48 / L)
            g.members.append((c, (round(a[0] + t * (b[0] - a[0])), round(a[1] + t * (b[1] - a[1])))))
        groups.append(g)
    return groups


def combat_problems(groups):
    """The doc's section 5 and 11 rules; returns a list of problems."""
    out = []
    kills = sum(len(g.members) for g in groups)
    garlic = sum(1 for g in groups for c, _ in g.members if c.startswith("g") or c == "M")
    if kills != KILL_TOTAL:
        out.append("kills %d, doc says %d" % (kills, KILL_TOTAL))
    if garlic != GARLIC_TOTAL:
        out.append("garlic %d, doc says %d" % (garlic, GARLIC_TOTAL))
    for g in groups:
        for c, p in g.members:
            if not solid_floor_px(*p):
                out.append("%s %s at %s not on solid floor" % (g.gid, c, p))
            if district_at(*p) != g.did:
                out.append("%s %s at %s outside %s" % (g.gid, c, p, g.did))
        if g.path:
            for q in g.path:
                if not solid_floor_px(*q):
                    out.append("%s path point %s not on solid floor" % (g.gid, q))
            stair = (STAIR_X - 128, 0, 256, 8128)
            d = min([path_rect_dist(g.path, g.closed, stair)] +
                    [path_rect_dist(g.path, g.closed, landing_rect(l)) for l in LANDINGS])
            if d < STAIR_CLEAR:
                out.append("%s path %d px from the stair or a landing" % (g.gid, d))
    for i, g in enumerate(groups):
        for h in groups[i + 1:]:
            for _, p in g.members:
                for _, q in h.members:
                    if math.dist(p, q) < SPACING:
                        out.append("%s and %s members %d px apart" % (g.gid, h.gid, math.dist(p, q)))
                if h.path and path_dist(p, h.path, h.closed) < SPACING:
                    out.append("%s member %s %d px from %s's path" % (g.gid, p, path_dist(p, h.path, h.closed), h.gid))
            if g.path:
                for _, q in h.members:
                    if path_dist(q, g.path, g.closed) < SPACING:
                        out.append("%s member %s %d px from %s's path" % (h.gid, q, path_dist(q, g.path, g.closed), g.gid))
    for g in groups:
        pts = [p for _, p in g.members]
        if g.path:
            for a, b in path_segments(g.path, g.closed):
                n = max(1, int(math.dist(a, b) // 16))
                pts += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n + 1)]
        d = cross_tier_dist(pts, g.did)
        if d <= CROSS_TIER_CLEAR:
            out.append("%s %d px from another tier's floor" % (g.gid, d))
    for name, p in RUNNER_SPAWNS:
        if not solid_floor_px(*p):
            out.append("%s not on solid floor" % name)
        for g in groups:
            for _, q in g.members:
                if math.dist(p, q) < SPACING:
                    out.append("%s %d px from a %s member" % (name, math.dist(p, q), g.gid))
            if g.path and path_dist(p, g.path, g.closed) < SPACING:
                out.append("%s %d px from %s's path" % (name, path_dist(p, g.path, g.closed), g.gid))
    by_id = {g.gid: g for g in groups}
    for name, ch, p in AUDIT_POSTS:
        own = [g for g in groups if g.challenge == ch][0]
        if not solid_floor_px(*p):
            out.append("%s not on solid floor" % name)
        if min(math.dist(p, q) for _, q in own.members) > 200:
            out.append("%s more than 200 px from its cluster" % name)
        for g in groups:
            if g is own:
                continue
            for _, q in g.members:
                if math.dist(p, q) <= 320:
                    out.append("%s within 320 px of %s" % (name, g.gid))
    clusters = [g for g in groups if g.kind == "cluster"]
    rest = [(sid, p) for sid, _, p, _, _ in STOPS] + [(fid, p) for fid, p, _ in ALL_CAMP_DOORS]
    for rid, p in rest:
        for g in clusters:
            for _, q in g.members:
                if math.dist(p, q) < REST_CLEAR:
                    out.append("%s %d px from a %s member" % (rid, math.dist(p, q), g.gid))
    return out


COMBAT = plan_combat()
CLUSTER_MEMBERS = [p for g in COMBAT if g.kind == "cluster" for _, p in g.members]


# Fixed points of interest (for the coverage pass; the scene's own nodes are
# what the test counts).
CAMP_GATE = (5760, 8072)
CAMP_GATE_SPAWN = (5760, 7960)
TAX_GATE = (5760, 720)
TAX_CLERK = (5760, 790)
TAX_LANDMARK = (5520, 820)
GREAT_TALLY = (5760, 250)
TALLY_DOOR = (5760, 430)
TALLY_SPAWN = (5760, 500)
DRAWBRIDGE = (11168, 7392)
BRIDGE_KEEPER = (10650, 7400)
BRIAR_SIGN = (12100, 7392)
DOOR_SPAWN_OFFSET = 64
DOOR_SIZE = (48, 32)
# Slice 5: buildings with a front (plan sections 2 row 9 and 4.5): interior id
# -> width in world px. The front stands on the top line of the door's trigger;
# its picture goes on down to the trigger's bottom line, and it is solid from the
# retaining wall down to there, but for the doorway.
FRONTS = {"leaky_ledger": 288, "bargees_flophouse": 384, "eel_mongers_shack": 288, "knot_exactly": 288,
          "customs_house": 384}
# As wide as the painted doors, as deep as the trigger.
DOORWAY = (64, DOOR_SIZE[1])
# Things on the ground before a front: art id -> (x, ground line y, width and
# depth of its solid ground), which reaches back to the front's foot.
FRONT_THINGS = {"eel_barrel": (6960, 6414, 32, 14),
                # Against the cliff, west of the shack: her customers wait east. The barrel is where the
                # basket in her hands comes to stand (CitizenCatch.BASKET_AT, from RACK_SPOT).
                "net_rack": (6799, 6418, 88, 14), "goods_barrel": (6862, 6444, 24, 40)}
# In place of ArtProp's own script: a front by its interior id, a thing by its art id.
# Quay clutter (user, 30 Dec 2026): art, x, ground line y, for looks only. The piles
# stand right before the cliff, which is solid down to y 6400, so every hero is in
# front of them; the flat things lie under everyone's feet; the mooring posts are
# below knee height. check_clutter() keeps all of it out of everybody's way.
PILE_LINE = 6406
CLUTTER = [("pile_hoist", 500, PILE_LINE), ("pile_barrels", 2130, PILE_LINE), ("pile_nets", 3810, PILE_LINE),
           ("pile_sacks", 6380, PILE_LINE), ("pile_rope", 8610, PILE_LINE), ("pile_freight", 9750, PILE_LINE),
           ("pile_knot", 10370, PILE_LINE)]
FLAT_CLUTTER = [("flat_planks", 1290, 7380), ("flat_net", 2900, 7260), ("flat_wheel", 4180, 7720),
                ("flat_timber", 5060, 7060), ("flat_net", 6900, 7360), ("flat_planks", 7760, 7720),
                ("flat_wheel", 9180, 7330), ("flat_timber", 2480, 6900), ("flat_planks", 6420, 7060)]
# The last two hold the boats.
MOORING_POSTS = [(1500, 6548), (2380, 6548), (4900, 6548), (6480, 6548), (8760, 6548), (9280, 6548), (10080, 6548),
                 (10770, 6500), (10780, 7730)]
# The crates the dock clerk counts, beside his stops: solid (user, 30 Dec 2026).
CLERK_CRATES = [(3560, 7076), (4284, 7252)]
CLERK_SOLID = (-48, -32, 104, 32)
# The boats in the deep east river, where it is solid: art, their waterline, the
# rope from the boat and its post. The bargee's own sunk barge comes with his story;
# west of the Stair Bridge (BARGEE_PLACE) stays free for it (user, 30 Dec 2026).
BOATS = [("MooredBarge", "moored_barge", (11022, 6506), (-150, -56), 7), ("SunkSkiff", "sunk_skiff", (10912, 7772), (-46, -26), 8)]
BARGEE_PLACE = (4990, 6640, 560, 240)
FRONT_SCRIPTS = {"eel_mongers_shack": "res://src/world/eel_shack.gd", "net_rack": "res://src/world/net_rack.gd",
                 "goods_barrel": "res://src/world/net_rack.gd"}
# These stand free, with people walking all round them: solid for so many world
# px above the door's trigger.
FREE_FRONTS = {"customs_house": 64}
# A quest's own node stands there and draws the house (TollHouseSite).
SITE_FRONTS = {"toll_house"}
# The falls draw the gaol's front (FallsArt).
DOOR_ART = {"water_gaol": "great_falls_bars"}
# Doors moved from the spot the layout finds for them, in world px. Knot
# Exactly's front would stand 64 px in the east river (x 10816 on).
DOOR_MOVES = {"knot_exactly": (-96, 0)}

# --- the Vampire rescue quest (chunk 18; quest doc sections 2, 4 and 6) ---
# The falls cover the alcove behind them, from the wall row above the Wharf
# (y 6304) to just short of the gaol door's spawn (y 6484), so the door at
# (3200, 6420) cannot be reached while the water runs.
FALLS_CURTAIN = (3200, 6382)
FALLS_SIZE = (224, 156)
# The solid rock beside them (FallsCurtain.FLANKS), in the world.
FALLS_FLANKS = [(2998, 6304, 90, 136), (3312, 6304, 102, 136)]
FALLS_VOICE = (3200, 6450)
# The foot of the little waterfall over the cliff.
WALL_FALL = (1200, 6408)
# The Miller stands at the end of his brake's lever (MillWheel; the doc's (3200,
# 6100) is the wheel's hub, 160 px west), and walks down the Mill-race Steps to the
# foot of the falls and back.
MILLER = (3360, 6110)
MILLER_WALK = [MILLER, (2592, 6110), (2592, 6420), (3060, 6520)]
# The quay spot the Vampire walks out to after the Keepers (doc 4.9): on the
# river bank east of the falls, looking up the Grand Stair.
QUAY_SPOT = (3500, 6840)
# The Garlic Keepers stay out of the scene until they arrive (doc section 6).
KEEPERS_GATE_FLAG = "garlic_keepers_arrived"
# Chunk 19: the keeper of every gag shop (doc section 7.2), speaking the
# shop's own title of dialogue/citadel_interiors.dialogue. The Half-Sunk
# Customs House has its clerk from chunk 18 instead.
KEEPER_SPOT = (352, 136)
# A keeper's title is its interior id, except where the id holds a word the
# dialogue reward search bans (section 3 rule 2 checks titles whole).
KEEPER_TITLES = {"recruiting_office": "enlistment_office"}
# Painted keepers. The Eel-Monger is the eel-seller who walks the quay.
KEEPER_ART = {"eel_mongers_shack": "citizen_eel_seller"}
# Which citizen a keeper is: while the player knows her out there, the counter
# has a bell instead (CounterBell).
KEEPER_CITIZEN = {"eel_mongers_shack": "citadel_citizen_03"}
SHOP_KEEPERS = [
    ("leaky_ledger", "Landlord"),
    ("eel_mongers_shack", "Eel-Monger"),
    ("bargees_flophouse", "Flophouse Keeper"),
    ("knot_exactly", "Ropemaker"),
    ("confiscated_hats", "Milliner"),
    ("wick_and_wax", "Chandler"),
    ("one_shoe_cobbler", "Cobbler"),
    ("madame_fortuna", "Madame Fortuna"),
    ("teeth_pulled", "Barber-Dentist"),
    ("mess_hall", "Mess Cook"),
    ("dents_in_and_out", "Armourer"),
    ("recruiting_office", "Recruiting Sergeant"),
    ("laundry_of_grievances", "Laundress"),
    ("bunkhouse_7", "Retired Sergeant"),
    ("office_of_forms", "Clerk of Forms"),
    ("notary_of_notaries", "Head Notary"),
    ("archive_of_lost_applications", "Archivist"),
    ("ministry_of_queues", "Queue Warden"),
    ("the_rubber_stamp", "Tea Lady"),
    ("parfumerie_exquise", "Parfumier"),
    ("smile_studio", "Portraitist"),
    ("the_wig_bracket", "Wigmaker"),
    ("featherstone_salon", "Lady Featherstone"),
    ("croquet_club", "Club Secretary"),
]


def keeper_color(i):
    # A different placeholder colour per keeper, evenly round the hue wheel.
    import colorsys
    r, g, b = colorsys.hsv_to_rgb((i * 0.381966) % 1.0, 0.45, 0.75)
    return "Color(%.3f, %.3f, %.3f, 1)" % (r, g, b)


# The interiors with people in them.
INTERIOR_EXTRAS = {
    "water_gaol": [
        ("GaolCellDecor", "res://src/world/gaol_cell_decor.gd", (256, 60), []),
        ("CellVampire", "res://src/npcs/cell_vampire.gd", (300, 140), []),
        ("GaolExit", "res://src/world/gaol_exit.gd", (256, 272), []),
    ],
    "customs_house": [
        ("CustomsClerk", "res://src/npcs/customs_clerk.gd", (256, 140), []),
        # Slice 4 chunk 12 (Light Tax): the confiscated formula, by night.
        ("LightTaxHandover", "res://src/quests/citadel/light_tax_handover.gd", (256, 140),
         [("npc_id", '&"customs_clerk"')]),
    ],
    # Slice 4 chunk 6 (Collateral): Ivy at the intake window, the Matron,
    # the ledger on its lectern.
    "collateral_ward": [
        ("WardIvy", "res://src/quests/citadel/ward_ivy.gd", (128, 150), []),
        ("WardMatron", "res://src/quests/citadel/ward_matron.gd", (360, 150), []),
        ("WardLedger", "res://src/quests/citadel/ward_ledger.gd", (420, 210), []),
    ],
    # Slice 4 chunk 9 (Kill #34): the roster in the Barracks, the orderly in
    # the Infirmary, the helmet shelf at the Lost & Found, the Quartermaster.
    "barracks": [
        ("Roster", "res://src/quests/citadel/kill_34_clue.gd", (128, 120), [("kind", "0")]),
    ],
    "infirmary": [
        ("Orderly", "res://src/quests/citadel/kill_34_clue.gd", (380, 140), [("kind", "1")]),
    ],
    "lost_and_found": [
        ("HelmetShelf", "res://src/quests/citadel/kill_34_clue.gd", (130, 120), [("kind", "2")]),
    ],
    "quartermasters": [
        ("Quartermaster", "res://src/quests/citadel/kill_34_clue.gd", (360, 130), [("kind", "3")]),
    ],
    # Slice 4 chunk 7 (Pending Deceased): the hall (display, benches, ghosts,
    # the Stamp Card HUD, the montage), the six windows, the clues and
    # Pendleworth on his bench.
    "hall_of_windows": [
        ("PendingHall", "res://src/quests/citadel/pending_hall.gd", (0, 0), []),
    ] + [
        ("Window%d" % _w, "res://src/quests/citadel/hall_window.gd", (40 + 64 * _w, 56),
         [("window", str(_w))]) for _w in range(1, 7)
    ] + [
        ("Poster", "res://src/quests/citadel/hall_clue.gd", (464, 200), [
            ("npc_id", '&"hall_poster"'), ("speaker_name", '"Poster"'),
            ("start_title", '"hall_poster"'), ("kind", "0")]),
        ("Leaflet", "res://src/quests/citadel/hall_clue.gd", (268, 128), [
            ("npc_id", '&"hall_leaflet"'), ("speaker_name", '"Leaflet"'),
            ("start_title", '"hall_leaflet"'), ("kind", "1")]),
        ("Plaque", "res://src/quests/citadel/hall_clue.gd", (396, 128), [
            ("npc_id", '&"hall_plaque"'), ("speaker_name", '"Plaque"'),
            ("start_title", '"hall_plaque"'), ("kind", "2")]),
        ("Note", "res://src/quests/citadel/hall_clue.gd", (332, 128), [
            ("npc_id", '&"hall_note"'), ("speaker_name", '"Note"'),
            ("start_title", '"hall_note"'), ("kind", "3")]),
        ("MrsHiggle", "res://src/quests/citadel/hall_clue.gd", (400, 184), [
            ("npc_id", '&"mrs_higgle"'), ("speaker_name", '"Mrs. Higgle"'),
            ("start_title", '"higgle"'), ("kind", "4")]),
        ("Pendleworth", "res://src/quests/citadel/pendleworth.gd", (104, 184), []),
    ],
}
# Slice 4 chunk 11 (The Glorious Heritage Tour): stops 2 and 3, each with
# its exhibit, its plaque (the ambush comes in at the door) and Dossie's
# twin, who walks out of the door once the plaque is chalked.
for _iid, _stop in [("hall_of_smiles", 1), ("guest_wing", 2)]:
    INTERIOR_EXTRAS[_iid] = [
        ("TourExhibit", "res://src/quests/citadel/tour_prop.gd", (160, 120),
         [("kind", "0"), ("stop", str(_stop))]),
        ("TourPlaque", "res://src/quests/citadel/tour_prop.gd", (240, 130),
         [("kind", "1"), ("stop", str(_stop)), ("ambush_offset", "Vector2(16, 110)")]),
        ("Dossie", "res://src/quests/citadel/dossie.gd", (400, 150),
         [("stop", str(_stop)), ("exit_at", "Vector2(256, 272)")]),
    ]
# Slice 4 chunk 13 (En Garde, En Gaol): the Tax Arena's bouts (the arena
# node), Florian in the pit, Herald Trumpington at the rail of the box and
# the Arena Statutes on their lectern (the Duel route's stand-in, tagged
# hero_standin). An entry's fifth item is its node's groups.
INTERIOR_EXTRAS["tax_arena"] = [
    ("EnGardeArena", "res://src/quests/citadel/en_garde_arena.gd", (0, 0),
     [("pit_centre", "Vector2(384, 220)"), ("throw_rect", "Rect2(64, 112, 640, 256)")]),
    ("Florian", "res://src/quests/citadel/florian.gd", (384, 240),
     [("pit_at", "Vector2(384, 240)"), ("side_at", "Vector2(110, 220)"),
      ("exit_at", "Vector2(384, 464)")]),
    ("Herald", "res://src/quests/citadel/herald_trumpington.gd", (640, 120), []),
    ("ChallengeRulebook", "res://src/quests/citadel/challenge_rulebook.gd", (200, 120), [],
     ["hero_standin"]),
]
# Slice 4 chunk 14 (The Skeleton in the Closet): the Gala in the ballroom
# (scenery), Mortimer on the dance floor from the reunion on, Lord
# Pompington the Fourth and the Duchess Velveteen.
INTERIOR_EXTRAS["pompington_manor"] = [
    ("GalaBallroom", "res://src/quests/citadel/gala_ballroom.gd", (0, 0), []),
    ("GalaMortimer", "res://src/quests/citadel/gala_mortimer.gd", (256, 110), []),
    ("LordPompington", "res://src/quests/citadel/gala_guest.gd", (120, 130), [("kind", "0")]),
    ("DuchessVelveteen", "res://src/quests/citadel/gala_guest.gd", (392, 130), [("kind", "1")]),
]
# Slice 4.5 chunk 6 (Structurally Unsound): the four posts in the Toll House.
INTERIOR_EXTRAS["toll_house"] = [
    ("TollHouseWorks", "res://src/quests/citadel/toll_house_works.gd", (0, 0), []),
]
# Extras under src/quests/ that are plain Node2Ds, not Area2Ds.
NODE2D_EXTRAS = {"res://src/quests/citadel/pending_hall.gd",
                 "res://src/quests/citadel/gala_ballroom.gd",
                 "res://src/quests/citadel/light_tax_handover.gd",
                 "res://src/quests/citadel/en_garde_arena.gd",
                 "res://src/quests/citadel/toll_house_works.gd"}
for _i, (_iid, _speaker) in enumerate(SHOP_KEEPERS):
    INTERIOR_EXTRAS[_iid] = [
        ("ShopKeeper", "res://src/npcs/shop_keeper.gd", KEEPER_SPOT, [
            ("npc_id", '&"%s_keeper"' % _iid),
            ("speaker_name", '"%s"' % _speaker),
            ("start_title", '"%s"' % KEEPER_TITLES.get(_iid, _iid)),
            ("body_color", keeper_color(_i)),
        ] + ([("art_id", '&"%s"' % KEEPER_ART[_iid])] if _iid in KEEPER_ART else [])
          + ([("citizen_id", '&"%s"' % KEEPER_CITIZEN[_iid])] if _iid in KEEPER_CITIZEN else [])),
    ]
# Slice 4 chunk 17: one cache in each of six gag shops (plan section 4.10).
for _iid, _cid, _note in SHOP_CACHES:
    INTERIOR_EXTRAS[_iid].append(
        ("Cache", "res://src/world/cache_spot.gd", SHOP_CACHE_SPOT,
         [("cache_id", '&"%s"' % _cid), ("note", '"%s"' % _note)]))
# Slice 4 chunk 18 (plan section 4.10): the interactable gag in nine gag
# shops (the table is src/core/shop_secrets.gd), north-west of the door,
# away from the keeper, the door and the shop caches' wall.
SHOP_GAG_SPOT = (160, 120)
SHOP_GAGS = ["eel_mongers_shack", "wick_and_wax", "teeth_pulled", "recruiting_office",
             "laundry_of_grievances", "office_of_forms", "archive_of_lost_applications",
             "parfumerie_exquise", "smile_studio"]
for _iid in SHOP_GAGS:
    INTERIOR_EXTRAS[_iid].append(
        ("ShopGag", "res://src/npcs/shop_gag.gd", SHOP_GAG_SPOT,
         [("npc_id", '&"%s_gag"' % _iid), ("shop", '&"%s"' % _iid)]))
# Slice 4 chunk 18 (plan section 4.10, the story buildings' quest sets): the
# Head Cook in the Castle Kitchens (Off With His Head's cabbage).
INTERIOR_EXTRAS["castle_kitchens"] = [
    ("KitchenCook", "res://src/quests/citadel/kitchen_cook.gd", (360, 140), []),
]
# Slice 4 chunk 12 (Light Tax): the Chandler's brass casings, by night.
INTERIOR_EXTRAS["wick_and_wax"].append(
    ("LightTaxHandover", "res://src/quests/citadel/light_tax_handover.gd", KEEPER_SPOT,
     [("npc_id", '&"wick_and_wax_keeper"')]))


# Slice 4.5 chunk 5 (plan section 4.6): the soup pot hangs beside the Mess
# Hall's door, clear of the way in. Not a layout point, like Nell.
SOUP_POT_OFFSET = (120, 8)
# Slice 4.5 chunk 6 (Structurally Unsound): Agnes beside the Toll House's
# door, the three soldiers' posts and her timber (the same points as
# src/quests/citadel/structurally_unsound.gd). Not layout points.
AGNES = (10370, 7300)
CROWN_SOLDIERS = [(9560, 7400), (9900, 7700), (10200, 7640)]
TIMBER = [(10010, 7590), (10110, 7480), (10240, 7420), (9960, 7440)]


def landing_rect(did):
    cx, cy = LANDINGS[did]
    return (cx - 560, cy - 160, 1120, 320)


def in_rect(p, r, grow=0):
    return r[0] - grow <= p[0] < r[0] + r[2] + grow and r[1] - grow <= p[1] < r[1] + r[3] + grow


def near_stair(p, grow=120):
    if STAIR_X - 128 - grow <= p[0] <= STAIR_X + 128 + grow:
        return True
    return any(in_rect(p, landing_rect(d), grow) for d in LANDINGS)


def cell_of(p):
    return (int(p[0] // CELL_W), int(p[1] // CELL_H))


def walkable_cells():
    cells = set()
    for ty in range(ROWS):
        for tx in range(COLS):
            if FLOOR[ty * COLS + tx]:
                cells.add(((tx * TILE) // CELL_W, (ty * TILE) // CELL_H))
    return cells


class Layout:
    def __init__(self):
        self.pois = []            # points
        self.doors = []           # (id, name, district, pos)
        self.citizens = []        # (id, district, [waypoints], lines, seed, colour)
        self.caches = list(CACHES)
        self.report = []

    def add(self, p):
        self.pois.append(p)

    def covered(self):
        return {cell_of(p) for p in self.pois}


def check(p, what):
    if not is_floor_px(*p):
        sys.exit("%s at %s is not on floor" % (what, p))


def front_rect(iid, p):
    """The ground of the front of the door at p behind its trigger, in world px."""
    foot = p[1] - DOOR_SIZE[1] // 2
    top = foot - FREE_FRONTS[iid] if iid in FREE_FRONTS else WALKABLE[0][1] * TILE
    return (p[0] - FRONTS[iid] // 2, top, FRONTS[iid], foot - top)


def check_camps(lay):
    """Every camp stands whole on solid floor of one district, clear of the
    stair, and the later ones clear of all that was placed and every patrol."""
    x0, y0, x1, y1 = CAMP_BOX
    for fid, (x, y), _ in ALL_CAMP_DOORS:
        for px in range(x + x0, x + x1 + 1, 16):
            for py in range(y + y0, y + y1 + 1, 16):
                assert solid_floor_px(px, py), "%s: no floor at %r" % (fid, (px, py))
                assert district_at(px, py) == district_at(x, y), fid
        assert x + x0 >= STAIR_X + 128 + 120 or x + x1 <= STAIR_X - 128 - 120, fid
    for fid, (x, y), _ in MORE_CAMP_DOORS:
        for q in lay.pois:
            assert not (x + x0 - 60 <= q[0] <= x + x1 + 60 and y + y0 - 60 <= q[1] <= y + y1 + 60), \
                "%s: too close to %r" % (fid, q)
        for g in COMBAT:
            assert not g.path or path_dist((x, y), g.path, g.closed) >= SPACING, "%s %s" % (fid, g.gid)


def door_ok(p, layout):
    """A door and the spawn below it both stand on solid floor, clear of the
    stair, the landings and every other door."""
    spawn = (p[0], p[1] + DOOR_SPAWN_OFFSET)
    if not (solid_floor_px(*p) and solid_floor_px(*spawn)):
        return False
    if near_stair(p) or near_stair(spawn):
        return False
    for _, _, _, q in layout.doors:
        if abs(q[0] - p[0]) < 200 and abs(q[1] - p[1]) < 160:
            return False
    for q in [CAMP_GATE, TALLY_DOOR, TAX_GATE]:
        if math.dist(p, q) < 200:
            return False
    # Chunk 17: no door opens into a cluster's aggro range.
    for q in CLUSTER_MEMBERS:
        if math.dist(p, q) < DOOR_CLEAR or math.dist(spawn, q) < DOOR_CLEAR:
            return False
    return True


def candidates_in_cell(cell, did, step=64):
    """Floor points of [did] inside [cell], nearest the cell centre first."""
    cx0, cy0 = cell[0] * CELL_W, cell[1] * CELL_H
    centre = (cx0 + CELL_W / 2, cy0 + CELL_H / 2)
    out = []
    for y in range(cy0 + 48, cy0 + CELL_H - 47, step):
        for x in range(cx0 + 48, cx0 + CELL_W - 47, step):
            if district_at(x, y) == did and solid_floor_px(x, y):
                out.append((x, y))
    out.sort(key=lambda q: (math.dist(q, centre), q))
    return out


def district_cells(did):
    _, _, (rx, ry, rw, rh), _ = DISTRICTS[DISTRICT_IDS.index(did)]
    cells = []
    for cy in range(ry // CELL_H, (ry + rh - 1) // CELL_H + 1):
        for cx in range(rx // CELL_W, (rx + rw - 1) // CELL_W + 1):
            cells.append((cx, cy))
    return cells


def plan():
    lay = Layout()
    for did, (x, y) in LANDINGS.items():
        pass
    for sid, did, p, first, name in STOPS:
        check(p, sid)
        lay.add(p); lay.add((p[0], p[1] + 36)); lay.add((p[0] + 104, p[1] + 24))
    for fid, p, _ in CAMP_DOORS:
        check(p, fid)
        lay.add(p)
    for _, _, _, _, path in SHORTCUTS:
        check(path[0], "shortcut top"); check(path[-1], "shortcut bottom")
        lay.add(path[0]); lay.add(path[-1])
    for _, _, _, p in LANDMARKS:
        lay.add(p)
    for name, p, _ in SIGNPOSTS:
        check(p, name)
        lay.add(p)
    for did, p in FORMER_NOTARY_SPOTS:
        check(p, "former notary spot")
        assert district_at(*p) == did
        lay.add(p)
    check(EDMUND, "edmund")
    assert district_at(*EDMUND) == "bakers_row"
    lay.add(EDMUND)
    check(DIMBLE, "dimble")
    assert district_at(*DIMBLE) == "garrison_steps"
    lay.add(DIMBLE)
    check(NELL, "nell")
    assert district_at(*NELL) == "garrison_steps"
    check(REAPER, "reaper")
    assert district_at(*REAPER) == "gilded_heights"
    zx, zy, zw, zh = PENDING_ZONE
    for p in COFFIN_CARTS + [PENDING_SQUAD]:
        check(p, "death and taxes yard")
        assert district_at(*p) == "outer_ward"
        assert zx <= p[0] < zx + zw and zy <= p[1] < zy + zh
    check(AMBROSE, "ambrose")
    assert district_at(*AMBROSE) == "bakers_row"
    for p, did in zip(PEBBLES, PEBBLE_DISTRICTS):
        check(p, "pebble")
        assert solid_floor_px(*p), p
        assert district_at(*p) == did, p
    for node, p, _, did in AUDITION_PENS:
        assert solid_floor_px(*p, margin=2), node
        assert district_at(*p) == did, node
    for p in [MORTIMER_WARDROBE, GALA_WALTZ] + GALA_FOOTMEN + [q for _, q, _ in GALA_PROPS]:
        check(p, "the gala")
        assert district_at(*p) == "gilded_heights"
    assert MORTIMER_LEG[0] == MORTIMER_WARDROBE
    for a, b in zip(MORTIMER_LEG, MORTIMER_LEG[1:]):
        for k in range(0, 21):
            x = a[0] + (b[0] - a[0]) * k / 20.0
            y = a[1] + (b[1] - a[1]) * k / 20.0
            assert solid_floor_px(x, y), "mortimer's walk leaves the floor at %r" % ((x, y),)
    check(DOSSIE, "dossie")
    assert district_at(*DOSSIE) == "bureau_terrace"
    check(DOSSIE_GATE_WALK, "dossie's walk")
    assert district_at(*DOSSIE_GATE_WALK) == "wharf"
    assert DOSSIE_LEGS[0][0] == DOSSIE
    for i, leg in enumerate(DOSSIE_LEGS):
        if i > 0:
            assert leg[0] == DOSSIE_LEGS[i - 1][-1], "leg %d starts where %d ended" % (i, i - 1)
        for a, b in zip(leg, leg[1:]):
            n = int(math.dist(a, b) // 8) + 1
            for k in range(n + 1):
                t = k / n
                check((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), "dossie's leg %d" % i)
    for node, p, kind, stop, ambush in TOUR_PROPS:
        check(p, node)
        assert district_at(*p) == ("bureau_terrace" if stop == 0 else "outer_ward"), node
        if ambush is not None:
            check((p[0] + ambush[0], p[1] + ambush[1]), node + " ambush")
    for p in LAMP_SPOTS + WARDEN_SPOTS + [MONK_SPOT, HETTIE, GUS_BENCH, NOTICE_SPOT,
                                          ALLEY_BRAZIER, ALLEY_SPOT]:
        check(p, "light tax")
        assert district_at(*p) == "bakers_row", p
    # Slice 4 chunk 17: caches, hero spots, the hedge gate, the spots'
    # shortcuts and the market keep their rules (plan section 5).
    for cid, did, p, _ in [c for c in CACHES if c[0] in CATALOGUED_OUTDOOR] + NEW_CACHES:
        check(p, cid)
        assert solid_floor_px(*p), cid
        assert district_at(*p) == did, cid
        assert min(math.dist(p, q) for q in CLUSTER_MEMBERS) >= 400, cid
    for sid, did, p, _ in HERO_SPOTS:
        check(p, sid)
        assert solid_floor_px(*p), sid
        assert district_at(*p) == did, sid
        assert min(math.dist(p, q) for q in CLUSTER_MEMBERS) >= 400, sid
        assert not in_rect(p, landing_rect(did), 0) and not near_stair(p, 120), sid
    for _, p, _ in HEDGE_BRAZIERS:
        check(p, "hedge brazier")
        assert district_at(*p) == "gilded_heights"
    for node, _, _, _, path in SPOT_SHORTCUTS:
        for q in (path[0], path[-1]):
            assert solid_floor_px(*q), node
            assert all(math.dist(q, d[3]) >= 100 for d in lay.doors), node
    for p in MARKET_STALLS:
        check(p, "market stall")
        assert district_at(*p) == "bakers_row"
    for p, did, what in [(CABBAGE_PROP, "outer_ward", "cabbage"), (JAM_PROP, "garrison_steps", "jam"),
                         (SENTRY_STATION, "outer_ward", "sentry")]:
        check(p, what)
        assert district_at(*p) == did, what
    for p in [CAMP_GATE, TAX_GATE, TAX_CLERK, TAX_LANDMARK, GREAT_TALLY, TALLY_DOOR,
              DRAWBRIDGE, BRIDGE_KEEPER, BRIAR_SIGN, FALLS_VOICE, MILLER]:
        lay.add(p)
    for p in MILLER_WALK + [FALLS_VOICE, QUAY_SPOT]:
        check(p, "vampire rescue")
    for cid, did, p, _ in CACHES:
        assert district_at(*p) == did, cid
        lay.add(p)
    for iid, name, did, p in STORY + [s for s in SHELLS if s[3] is not None]:
        check(p, iid)
        assert district_at(*p) == did, iid
        assert door_ok(p, lay), iid
        lay.doors.append((iid, name, did, p))
        lay.add(p)

    walk = walkable_cells()
    # 1. Shell doors fill uncovered screens of their district first.
    for did in DISTRICT_IDS:
        todo = [s for s in SHELLS if s[2] == did and s[3] is None]
        for pass_ in (0, 1):
            for cell in district_cells(did):
                if not todo:
                    break
                if cell not in walk or (pass_ == 0 and cell in lay.covered()):
                    continue
                for p in candidates_in_cell(cell, did):
                    if door_ok(p, lay):
                        iid, name, _, _ = todo.pop(0)
                        if iid in DOOR_MOVES:
                            p = (p[0] + DOOR_MOVES[iid][0], p[1] + DOOR_MOVES[iid][1])
                            assert door_ok(p, lay), iid
                        lay.doors.append((iid, name, did, p))
                        lay.add(p)
                        lay.report.append("shell %s -> cell %s" % (iid, cell))
                        break
        assert not todo, "no room for shells in %s" % did
    raise_cliff(lay)
    # 2. Citizens: each one's first waypoint goes to an uncovered screen of
    #    its district if there is one; the other two stay within 260 px.
    seed = 0
    for did in DISTRICT_IDS:
        n = CITIZEN_COUNTS[did]
        lines = CITIZEN_LINES.get(did, [])
        cells = [c for c in district_cells(did) if c in walk]
        for i in range(n):
            uncovered = [c for c in cells if c not in lay.covered()]
            pool = uncovered if uncovered else cells[i % len(cells):] + cells[:i % len(cells)]
            wps = None
            for cell in pool:
                for p in candidates_in_cell(cell, did):
                    if not citizen_ok(p):
                        continue
                    rest = companions(p, did, i)
                    if rest is not None:
                        wps = [p] + rest
                        break
                if wps:
                    break
            assert wps, "no room for a citizen in %s" % did
            for w in wps:
                lay.add(w)
            ln = [lines[(i + k) % len(lines)] for k in range(2)]
            col = CITIZEN_COLORS[seed % len(CITIZEN_COLORS)]
            ab = [CITIZEN_AFTER_BOSS[did][i]]
            lay.citizens.append(("citadel_citizen_%02d" % (seed + 1), did, wps, ln, seed, col, ab))
            seed += 1
    # 3. Anything still empty gets a reserved cache spot (doc section 10).
    for cell in sorted(walk):
        if cell in lay.covered():
            continue
        did_here = None
        best = None
        for did in DISTRICT_IDS:
            for p in candidates_in_cell(cell, did):
                best = p; did_here = did
                break
            if best:
                break
        if best is None:
            # A screen with floor but no room inside any district (the stub
            # beyond the bridge, a sliver of a wall gap).
            pts = [(x, y) for y in range(cell[1] * CELL_H + 16, (cell[1] + 1) * CELL_H, 32)
                   for x in range(cell[0] * CELL_W + 16, (cell[0] + 1) * CELL_W, 32)
                   if is_floor_px(x, y)]
            best = pts[len(pts) // 2]
            did_here = district_at(*best) or "outside"
        notes = CACHE_NOTES.get(did_here, ["a quiet corner"])
        n_here = sum(1 for c in lay.caches if c[0].startswith("screen_") and c[1] == did_here)
        cid = "screen_%d_%d" % cell
        lay.caches.append((cid, did_here, best, notes[n_here % len(notes)]))
        lay.add(best)
        lay.report.append("cache %s at %s (%s)" % (cid, best, did_here))
    missing = [c for c in walk if c not in lay.covered()]
    assert not missing, missing
    check_camps(lay)
    return lay, walk


def citizen_art(cid):
    """The art_id line of a citizen who is painted; none for the others."""
    return [("art_id", '&"%s"' % CITIZEN_ART[cid])] if cid in CITIZEN_ART else []


def citizen_ok(p):
    if near_stair(p, 40):
        return False
    if not all(math.dist(p, c) >= CLUSTER_CLEARANCE for c in CLUSTER_CENTRES):
        return False
    # Doc section 8: 300 px from every cluster member (chunk 17 placed them).
    return all(math.dist(p, q) >= 300 for q in CLUSTER_MEMBERS)


def solid_houses(lay):
    """The solid ground of every house on the Wharf, the rock at the falls and the
    funicular's stations."""
    toll = next(d[3] for d in lay.doors if d[0] == "toll_house")
    return [front_rect(d[0], d[3]) for d in lay.doors if d[0] in FRONTS] \
        + [(toll[0] - 140, toll[1] - 170, 280, 150)] + FALLS_FLANKS \
        + [(p[0] + STATION_SOLID[0], p[1] + STATION_SOLID[1]) + STATION_SOLID[2:] for _, p in FUNICULAR_STATIONS] \
        + [(p[0] + HOIST_SOLID[0], p[1] + HOIST_SOLID[1]) + HOIST_SOLID[2:]
           for s in SHORTCUTS if s[0] in HOISTS for p in s[4]] \
        + [(x + CLERK_SOLID[0], y + CLERK_SOLID[1]) + CLERK_SOLID[2:] for x, y in CLERK_CRATES]  # TollHouseSite.FRONT


def solid_things():
    """The solid ground of the things before the fronts and of the eel lady's stall,
    there or not (NetRack, EelStall)."""
    return [(EEL_STALL[0] - EEL_STALL_SOLID[0] // 2, EEL_STALL[1] - EEL_STALL_SOLID[1]) + EEL_STALL_SOLID] + [(x - w // 2, y - h, w, h) for x, y, w, h in FRONT_THINGS.values()] \
        + [(BOAT[0] - BOAT_SOLID[0] // 2, BOAT[1] - BOAT_SOLID[1]) + BOAT_SOLID]


def dig_ok(p):
    """Nobody who frightens him stands or walks near a place where he digs, and
    he does not dig on anybody's toes."""
    return all(math.dist(p, q) >= 300 for q in CLUSTER_MEMBERS) \
        and all(not g.path or path_dist(p, g.path, g.closed) >= 250 for g in COMBAT) \
        and all(math.dist(p, q) >= 70 for q in ROUND_KEEP_CLEAR)


# People and things a hero stands before: no citizen stops next to them.
ROUND_KEEP_CLEAR = [EDMUND, DIMBLE, NELL, REAPER, DOSSIE, HETTIE, GUS_BENCH, MORTIMER_WARDROBE, GALA_WALTZ,
                    AMBROSE, MILLER, AGNES, BRIDGE_KEEPER, FALLS_VOICE] \
    + [p for _, p, _ in SIGNPOSTS] + PEBBLES + [c[2] for c in CACHES + NEW_CACHES] \
    + [c[2] for c in HERO_SPOTS] + [c[1] for c in AUDITION_PENS]


def round_step_ok(p, did, houses):
    """Whether a citizen may walk here: floor of its district, off the stair and
    the landings, past every solid house and kettle, and 300 px from every
    cluster member (doc section 8)."""
    if district_at(*p) != did or near_stair(p, 40):
        return False
    return way_ok(p, houses)


def way_ok(p, houses):
    """round_step_ok's rules that hold for a visit too."""
    for dx, dy in ((-10, 0), (10, 0), (0, -10), (0, 10)):
        if not is_floor_px(p[0] + dx, p[1] + dy):
            return False
    return not any(in_rect(p, r, 10) for r in houses) \
        and not any(in_rect(p, (x + CAMP_BOX[0], y + CAMP_BOX[1], CAMP_BOX[2] - CAMP_BOX[0], CAMP_BOX[3] - CAMP_BOX[1]))
                    for _, (x, y), _ in ALL_CAMP_DOORS) \
        and all(math.dist(p, q) >= 300 for q in CLUSTER_MEMBERS)


def leg_ok(a, b, did, houses):
    n = max(1, int(math.dist(a, b) // 8))
    return all(round_step_ok((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n), did, houses)
               for k in range(n + 1))


def citizen_round(cid, did, lay):
    """The round of [cid] with its corners: (x, y, seconds, look, indoors)."""
    doors = {d[0]: d[3] for d in lay.doors}
    houses = solid_houses(lay) + solid_things()
    stops = []
    for a, b, secs, look, *indoors in CITIZEN_ROUNDS[cid]:
        if indoors and a not in doors:
            stops.append((a, b, secs, look, True))  # the boat
        elif indoors:
            # A little below the door's middle where a front stands behind it.
            x, y = doors[a]
            stops.append((x, y + 8 if a in FRONTS else y, secs, look, True))
        else:
            assert all(math.dist((a, b), q) >= 70 for q in ROUND_KEEP_CLEAR), "%s waits on somebody's toes at %r" % (cid, (a, b))
            stops.append((a, b, secs, look, False))
    out = []
    for i, stop in enumerate(stops):
        nxt = stops[(i + 1) % len(stops)]
        out.append(stop)
        a, b = stop[:2], nxt[:2]
        if a[0] == b[0] or a[1] == b[1]:
            assert leg_ok(a, b, did, houses), "%s: %r to %r is blocked" % (cid, a, b)
            continue
        for corner in ((b[0], a[1]), (a[0], b[1])):
            if leg_ok(a, corner, did, houses) and leg_ok(corner, b, did, houses):
                out.append(corner + (0, "", False))
                break
        else:
            raise AssertionError("%s: no way from %r to %r" % (cid, a, b))
    return out


def rack_round(stops, did, lay):
    """Her round with the ways to her rack put in: (stop, only), checked like any
    other: straight along and across, and past everything solid."""
    houses = solid_houses(lay) + solid_things()
    out = []
    for stop in stops:
        out.append((stop, "no_net" if stop[:2] in RACK_INSTEAD else ""))
        if stop[2] > 0:  # not the corner of the same name
            out += [(s + (False,), "net") for s in RACK_WAYS.get(stop[:2], [])]
    assert [o for _, o in out].count("no_net") == len(RACK_INSTEAD)
    way = [s[:2] for s, only in out if only != "no_net"]
    for a, b in zip(way, way[1:] + way[:1]):
        assert (a[0] == b[0] or a[1] == b[1]) and leg_ok(a, b, did, houses), "her rack: %r to %r" % (a, b)
    return out


def visit_legs(cid, did, lay):
    """The visit of [cid], (x, y, seconds, look), checked: from the first stop of
    its own round and on to the second, straight along and across; from its own district to
    the Wharf and back by the Grand Stair only; clear of everything a round is
    clear of, of every patrol, and of the way to the shop's door."""
    stops = CITIZEN_VISITS[cid][1]
    home = citizen_round(cid, did, lay)
    houses = solid_houses(lay) + solid_things()
    way = [home[0][:2]] + [s[:2] for s in stops] + [home[1][:2]]
    crossings = 0
    for a, b in zip(way, way[1:]):
        assert a[0] == b[0] or a[1] == b[1], "%s: %r to %r is diagonal" % (cid, a, b)
        assert district_at(*a) in (did, VISIT_DISTRICT) and district_at(*b) in (did, VISIT_DISTRICT), cid
        if district_at(*a) != district_at(*b):
            crossings += 1
            assert a[0] == b[0] and abs(a[0] - STAIR_X) <= 128 - 32, "%s crosses beside the stair" % cid
        n = max(1, int(math.dist(a, b) // 8))
        for k in range(n + 1):
            p = (a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n)
            assert way_ok(p, houses), "%s: blocked at %r" % (cid, p)
            for g in COMBAT:
                assert not g.path or path_dist(p, g.path, g.closed) >= 250, "%s: %s's way at %r" % (cid, g.gid, p)
    assert crossings == 2, "%s: down once and up once" % cid
    waits = [s for s in stops if s[2]]
    door = next(d[3] for d in lay.doors if d[0] == VISIT_SHOP)
    assert len(waits) == 1 and 64 <= abs(waits[0][0] - door[0]) <= FRONTS[VISIT_SHOP] // 2, \
        "%s waits in the doorway, or not at her house" % cid
    assert all(math.dist(waits[0][:2], q) >= 70 for q in ROUND_KEEP_CLEAR), cid
    return stops


def way_problems(lay, cid, way, closed=True, far=250):
    """Checks a way straight along and across: floor, past everything solid, clear of
    every cluster member and [far] px from every patrol."""
    houses = solid_houses(lay) + solid_things()
    for a, b in zip(way, way[1:] + (way[:1] if closed else [])):
        assert a[0] == b[0] or a[1] == b[1], "%s: %r to %r is diagonal" % (cid, a, b)
        n = max(1, int(math.dist(a, b) // 8))
        for k in range(n + 1):
            p = (a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n)
            assert way_ok(p, houses), "%s: blocked at %r" % (cid, p)
            for g in COMBAT:
                assert not g.path or path_dist(p, g.path, g.closed) >= far, "%s: %s's way at %r" % (cid, g.gid, p)


def mud_rounds(lay):
    """His other rounds, checked: (stop, mark, starts, visit)."""
    out = []
    for mark, stops in MUD_ROUND_WAYS.items():
        way_problems(lay, MUD_KID + " " + mark, [s[:2] for s in stops])
        longest = max((s for s in stops), key=lambda s: s[2])
        assert all(math.dist(longest[:2], q) >= 70 for q in ROUND_KEEP_CLEAR), mark
        crossings = 0
        for a, b in zip(stops, stops[1:] + stops[:1]):
            if district_at(*a[:2]) != district_at(*b[:2]):
                crossings += 1
                assert a[0] == b[0] and abs(a[0] - STAIR_X) <= 128 - 32, "%s: crosses beside the stair" % mark
        assert crossings == (2 if mark == "stall" else 0), mark
        for s in stops:
            indoors = len(s) > 4
            out.append((s[:4] + (indoors,), mark, s is longest and not indoors, mark == "stall" and not indoors))
    return out


def queue_ways(cid, did, stops, lay):
    """[cid]'s round with the way to the stall put in: (stop, mark)."""
    after, way = QUEUE_WAYS[cid]
    at = [i for i, s in enumerate(stops) if s[:2] == after]
    assert len(at) == 1, "%s: no stop %r" % (cid, after)
    # Her own round passes the Market Watch at 224 px; they take fright at 200.
    way_problems(lay, cid, [after] + [s[:2] for s in way] + [stops[(at[0] + 1) % len(stops)][:2]], False, 210)
    assert all(district_at(*s[:2]) == did for s in way), cid
    # Both rounds grow by the same time, or the two would no longer meet at her door.
    line = [after] + [s[:2] for s in way] + [stops[(at[0] + 1) % len(stops)][:2]]
    longer = sum(math.dist(p, q) for p, q in zip(line, line[1:])) - math.dist(line[0], line[-1])
    longer = longer / CITIZEN_SPEED + sum(s[2] for s in way)
    assert abs(longer - QUEUE_TIME) < 0.1, "%s: the stall takes %.1f s, not %.1f" % (cid, longer, QUEUE_TIME)
    out = [(s, "") for s in stops]
    out[at[0] + 1:at[0] + 1] = [(s + (False,), "queue") for s in way]
    return out


def clutter_ground(art, x, y):
    """The ground a piece of clutter lies on, in world px (its picture's width)."""
    with open(os.path.join(ROOT, "tools/sprites/houses.json")) as src:
        thing = json.load(src)["things"][art]
    w, h = thing["frame"][0] // 2, thing["foot"] // 2
    if art.startswith("flat_"):
        return (x - w // 2, y - h, w, h)
    return (x - w // 2, y - 12, w, 12)


def rect_path_dist(r, a, b):
    """From a rect to the way from a to b."""
    n = max(1, int(math.dist(a, b) // 8))
    return min(rect_dist((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n), r) for k in range(n + 1))


def check_clutter(lay):
    """Clutter and the clerk's crates keep off everything one walks to and every
    way somebody walks (Slice 5 plan section 4.6)."""
    things = [(art, clutter_ground(art, x, y)) for art, x, y in CLUTTER + FLAT_CLUTTER] \
        + [("mooring_post", clutter_ground("mooring_post", x, y)) for x, y in MOORING_POSTS] \
        + [("clerk_crates", (x + CLERK_SOLID[0], y + CLERK_SOLID[1]) + CLERK_SOLID[2:]) for x, y in CLERK_CRATES]
    spots = [(d[3], 60) for d in lay.doors] + [((d[3][0], d[3][1] + DOOR_SPAWN_OFFSET), 60) for d in lay.doors] \
        + [(c[2], 60) for c in lay.caches + NEW_CACHES] + [(q, 60) for q in ROUND_KEEP_CLEAR] \
        + [(q, 48) for q in CLUSTER_MEMBERS + CROWN_SOLDIERS + TIMBER + [QUAY_SPOT, WHIPPLE_ROW, AGNES, RACK_SPOT, CATCH_SPOT]] \
        + [(p, 48) for _, p in RUNNER_SPAWNS] + [(p, 60) for _, _, p in AUDIT_POSTS] \
        + [(p, 50) for s in SHORTCUTS for p in (s[4][0], s[4][-1])] + [(p, 90) for _, p, _ in ALL_CAMP_DOORS]
    ways = []
    for cid, did, *_ in lay.citizens:
        stops = citizen_round(cid, did, lay)
        ways.append((cid, [q[:2] for q in stops + stops[:1]], 14))
        if cid == MUD_KID:
            ways += [(cid, [q[:2] for q in way + way[:1]], 14) for way in MUD_ROUND_WAYS.values()]
        if cid == RACK_CITIZEN:
            ways.append((cid, [q[:2] for q, only in rack_round(stops, did, lay) if only != "no_net"], 14))
        if cid in CITIZEN_VISITS:
            ways.append((cid, [q[:2] for q in visit_legs(cid, did, lay)], 14))
    for name, (_, _, stops) in CATS.items():
        way = []
        for x, y, _, look, *hole in stops:
            way += [(x, y)] + ([(x + look * MOUSE_AT, y), (x, y)] if hole else [])
        ways.append((name, way + way[:1], 8))
    ways += [(g.gid, g.path + (g.path[:1] if g.closed else []), 48) for g in COMBAT if g.path]
    ways.append((MINNOW, [q[:2] for q in MINNOW_ROUND + MINNOW_ROUND[:1]], 14))
    ways += [("the Miller", MILLER_WALK, 20), ("Dossie", [DOSSIE_GATE_WALK, CAMP_GATE_SPAWN], 20)]
    free = [("the Grand Stair", (STAIR_X - 128, 6400, 256, 1700)), ("the landing", landing_rect("wharf")),
            ("the bargee's place", BARGEE_PLACE), ("the eel lady's rack", (6740, 6400, 440, 110)),
            ("the drawbridge", (10640, 7328, 176, 128)),
            ("the river", (3080, 6680, 7740, 150))] \
        + [("the gate at %d" % gate_x(g), (g[1] * TILE, 6400, g[2] * TILE, 160)) for g in CLIFF_GATES]
    wrong = []
    for i, (art, r) in enumerate(things):
        x, y, w, h = r
        if not all(is_floor_px(px, y + h) and district_at(px, y + h) == "wharf" for px in (x, x + w)):
            wrong.append((art, r, "no floor"))
        wrong += [(art, r, "too close to %r" % (q,)) for q, far in spots if rect_dist(q, r) < far]
        wrong += [(art, r, "in %s's way" % name) for name, way, far in ways
                  if any(rect_path_dist(r, a, b) < far for a, b in zip(way, way[1:]))]
        areas = free + [("other clutter", o) for _, o in things[:i]] \
            + [("a solid house", o) for o in solid_houses(lay) + solid_things() if o != r]
        wrong += [(art, r, "on " + name) for name, (fx, fy, fw, fh) in areas
                  if x < fx + fw and fx < x + w and y < fy + fh and fy < y + h]
    if wrong:
        sys.exit("clutter in the way:\n" + "\n".join("  %s at %r: %s" % each for each in wrong))


def write_clutter(sc, E, lay):
    """The quay's clutter, the clerk's crates and the two boats."""
    check_clutter(lay)
    prop = E(sc.res("Script", "res://src/world/art_prop.gd"))
    sc.node("Clutter", "Node2D", ".", YSORT)
    count = {}
    for art, x, y in CLUTTER + FLAT_CLUTTER + [("mooring_post", x, y) for x, y in MOORING_POSTS]:
        count[art] = count.get(art, 0) + 1
        sc.node(pascal(art) + str(count[art]), "Node2D", "Clutter", [("position", vec((x, y)))]
                + ([("z_index", "-1")] if art.startswith("flat_") else [])
                + [("script", prop), ("art_id", '&"%s"' % art)])
    for i, (x, y) in enumerate(CLERK_CRATES):
        sc.node("ClerkCrates%d" % (i + 1), "Node2D", "Clutter", [("position", vec((x, y))), ("script", prop),
                ("art_id", '&"clerk_crates"'), ("footprint", "Rect2(%d, %d, %d, %d)" % CLERK_SOLID), ("fades", "true")])
    sc.node("Boats", "Node2D", ".", YSORT)
    boat = E(sc.res("Script", "res://src/world/moored_boat.gd"))
    for node, art, (x, y), tied, post in BOATS:
        assert not is_floor_px(x, y), node
        px, py = MOORING_POSTS[post]
        sc.node(node, "Node2D", "Boats", [("position", vec((x, y))), ("script", boat), ("art_id", '&"%s"' % art),
                ("rope_from", vec(tied)), ("rope_to", vec((px - x, py - y - 22)))])


def write_cats(sc, E, lay):
    """The street cats, under Cats, their ways checked like a citizen's."""
    sc.node("Cats", "Node2D", ".", YSORT)
    houses = solid_houses(lay) + solid_things()
    ends = [p for s in SHORTCUTS for p in (s[4][0], s[4][-1])] + [p for _, p, _ in SIGNPOSTS]
    for name, (art, night, stops) in CATS.items():
        x0, y0 = stops[0][:2]
        way = []
        for x, y, does, look, *hole in stops:
            way.append((x, y))
            if hole:
                way.append((x + look * MOUSE_AT, y))
        for a, b in zip(way, way[1:] + way[:1]):
            n = max(1, int(math.dist(a, b) // 8))
            for k in range(n + 1):
                p = (a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n)
                assert way_ok(p, houses), "%s: blocked at %r" % (name, p)
                assert all(math.dist(p, q) >= 50 for q in ends), "%s: in something's way at %r" % (name, p)
        sc.node(name, "CharacterBody2D", "Cats", [("position", vec((x0, y0))),
                ("script", E(sc.res("Script", "res://src/npcs/street_cat.gd"))), ("art_id", '&"%s"' % art)])
        for k, (x, y, does, look, *hole) in enumerate(stops):
            sc.node("Stop%d" % (k + 1), "Marker2D", "Cats/" + name, [("position", vec((x - x0, y - y0))),
                    ("script", E(sc.res("Script", "res://src/npcs/cat_stop.gd")))]
                    + ([("does", '&"%s"' % does)] if does else []) + [("look", "%.1f" % look)]
                    + [("hole", vec((h[0] - x, h[1] - y))) for h in hole])
        if night:
            sc.node("PhaseOnly", "Node", "Cats/" + name,
                    [("script", E(sc.res("Script", "res://src/world/phase_only.gd"))), ("when", "1")])


def write_gulls(sc, E, lay):
    """The gulls, under Gulls. They fly, so only where they sit is checked."""
    sc.node("Gulls", "Node2D", ".", YSORT)
    houses = solid_houses(lay) + solid_things()
    busy = [d[3] for d in lay.doors] + [c[2] for c in lay.caches + NEW_CACHES] + [p for _, p, _ in SIGNPOSTS]
    tops = [(x, y) for _, x, y in CLUTTER] + MOORING_POSTS + [b[2] for b in BOATS]
    boats = [b[0] for b in BOATS]
    taken = [p[:2] for perches in GULLS.values() for p in perches]
    assert len(set(taken)) == len(taken), "two gulls on one perch"
    script = E(sc.res("Script", "res://src/npcs/gull_perch.gd"))
    for name, perches in GULLS.items():
        assert len(perches) >= 2, "%s has nowhere to fly to" % name
        x0, y0 = perches[0][:2]
        sc.node(name, "Node2D", "Gulls", [("position", vec((x0, y0))),
                ("script", E(sc.res("Script", "res://src/npcs/gull.gd")))])
        for k, (x, y, height, look, *boat) in enumerate(perches):
            if height == 0:
                assert way_ok((x, y), houses) and district_at(x, y) == "wharf", "%s: cannot stand at %r" % (name, (x, y))
                assert all(math.dist((x, y), q) >= 60 for q in busy), "%s: in the way at %r" % (name, (x, y))
            else:
                assert any(y == ty + 1 and abs(x - tx) < 180 for tx, ty in tops), "%s: nothing under %r" % (name, (x, y))
            assert not boat or boat[0] in boats, boat
            sc.node("Perch%d" % (k + 1), "Marker2D", "Gulls/" + name, [("position", vec((x - x0, y - y0))),
                    ("script", script)] + ([("height", "%.1f" % height)] if height else []) + [("look", "%.1f" % look)]
                    + [("boat", 'NodePath("../../../Boats/%s")' % b) for b in boat])
        sc.node("PhaseOnly", "Node", "Gulls/" + name,
                [("script", E(sc.res("Script", "res://src/world/phase_only.gd"))), ("when", "0")])


def write_citizen(sc, E, lay, cid, did, stops, lines, after, seed, colour, visit=()):
    """One citizen with its round, under Citizens."""
    name, own = CITIZEN_PEOPLE[cid]
    n = pascal(cid)
    x0, y0 = stops[0][:2]
    sc.node(n, "CharacterBody2D", "Citizens", [
        ("position", vec((x0, y0))), ("script", E(sc.res("Script", "res://src/npcs/citizen.gd"))),
        ("citizen_id", '&"%s"' % cid), ("speaker_name", gd_str(name))]
        + citizen_art(cid) + [
        ("district_id", '&"%s"' % did)]
        + ([("visit_district", '&"%s"' % VISIT_DISTRICT), ("visit_line", gd_str(CITIZEN_VISITS[cid][0]))]
           if visit else [])
        + ([("visit_district", '&"bakers_row"'), ("visit_line", gd_str(MUD_LINE))] if cid == MUD_KID else []) + [
        ("lines", "PackedStringArray(%s)" % ", ".join(gd_str(l) for l in [own] + lines)),
        ("after_boss_lines", "PackedStringArray(%s)" % gd_str(after)),
        ("spread_seed", str(seed)), ("body_color", colour)])
    marked = rack_round(stops, did, lay) if cid == RACK_CITIZEN else [(s, "") for s in stops]
    if cid in QUEUE_WAYS:
        marked = queue_ways(cid, did, stops, lay)
    elif cid == MUD_KID:
        marked = [(s, "mud") for s in stops]
    for k, ((x, y, secs, look, indoors), only) in enumerate(marked):
        if k == 1:
            write_visit(sc, E, n, visit, (x0, y0))
        sc.node("Stop%d" % (k + 1), "Marker2D", "Citizens/" + n,
                [("position", vec((x - x0, y - y0))), ("script", E(sc.res("Script", "res://src/npcs/round_stop.gd"))),
                 ("pause", "%.1f" % secs)]
                + ([("look", '&"%s"' % look)] if look else [])
                + ([("indoors", "true")] if indoors else [])
                + ([("catches", "true")] if (x, y) == CATCH_SPOT else [])
                + ([("sieve", "true")] if (x, y) == SIEVE_SPOT and secs else [])
                + ([("digs", "true")] if (x, y) in DIG_SPOTS and secs else [])
                + ([("only", '&"%s"' % only)] if only else [])
                + ([("rack", "true")] if (x, y) == RACK_SPOT else []))
    if cid == MUD_KID:
        for k, ((x, y, secs, look, indoors), mark, starts, visits) in enumerate(mud_rounds(lay)):
            sc.node("%s%d" % (mark.capitalize(), k + 1), "Marker2D", "Citizens/" + n,
                    [("position", vec((x - x0, y - y0))), ("script", E(sc.res("Script", "res://src/npcs/round_stop.gd"))),
                     ("pause", "%.1f" % secs)]
                    + ([("look", '&"%s"' % look)] if look else [])
                    + ([("indoors", "true")] if indoors else [])
                    + [("only", '&"%s"' % mark)]
                    + ([("starts", "true")] if starts else [])
                    + ([("visit", "true")] if visits else []))


def write_visit(sc, E, n, visit, start):
    x0, y0 = start
    for k, (x, y, secs, look) in enumerate(visit):
        sc.node("Visit%d" % (k + 1), "Marker2D", "Citizens/" + n,
                [("position", vec((x - x0, y - y0))), ("script", E(sc.res("Script", "res://src/npcs/round_stop.gd"))),
                 ("pause", "%.1f" % secs)]
                + ([("look", '&"%s"' % look)] if look else []) + [("visit", "true")])


def companions(p, did, i):
    out = []
    for ang in range(0, 360, 30):
        a = math.radians(ang + 47 * i)
        q = (round(p[0] + 240 * math.cos(a)), round(p[1] + 180 * math.sin(a)))
        if district_at(*q) == did and solid_floor_px(*q) and citizen_ok(q) \
                and all(math.dist(q, r) > 150 for r in out):
            out.append(q)
        if len(out) == 2:
            return out
    return None


# --- writing ---

def f(v):
    if isinstance(v, float):
        s = ("%.4f" % v).rstrip("0").rstrip(".")
        return s if s not in ("", "-0") else "0"
    return str(v)


def vec(p):
    return "Vector2(%s, %s)" % (f(p[0]), f(p[1]))


def col(c):
    return "Color(%s)" % ", ".join(f(float(x)) for x in c)


def gd_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def pascal(s):
    return "".join(w.capitalize() for w in re.split(r"[_\W]+", s) if w)


class Scene:
    def __init__(self):
        self.ext = []
        self.subs = []
        self.nodes = []

    def res(self, kind, path):
        for i, (k, p) in enumerate(self.ext):
            if p == path:
                return '"%d"' % (i + 1)
        self.ext.append((kind, path))
        return '"%d"' % len(self.ext)

    def node(self, name, type_=None, parent=".", props=None, instance=None, groups=None):
        head = '[node name="%s"' % name
        if type_:
            head += ' type="%s"' % type_
        if parent is not None:
            head += ' parent="%s"' % parent
        if instance:
            head += " instance=ExtResource(%s)" % instance
        if groups:
            head += " groups=[%s]" % ", ".join('"%s"' % g for g in groups)
        head += "]"
        lines = [head]
        for k, v in (props or []):
            lines.append("%s = %s" % (k, v))
        self.nodes.append("\n".join(lines))

    def text(self):
        out = ["[gd_scene load_steps=%d format=3]" % (len(self.ext) + len(self.subs) + 1), ""]
        for i, (k, p) in enumerate(self.ext):
            out.append('[ext_resource type="%s" path="%s" id="%d"]' % (k, p, i + 1))
        out.append("")
        for s in self.subs:
            out.append(s)
            out.append("")
        out.append("\n\n".join(self.nodes))
        return "\n".join(out) + "\n"


# Slice 4 chunk 10 (plan section 4.9): the Impound Vault is AME-1's arena,
# about 24 x 16 tiles, with door bars that lock like the boss fight's, the
# arena node and four guard spawn points. Slice 4 chunk 13: the Tax Arena is
# En Garde, En Gaol's, the same size with the same door bars (its arena node
# and people are INTERIOR_EXTRAS).
ARENA_INTERIORS = {"impound_vault": (24, 16), "tax_arena": (24, 16)}
# Slice 4.5 chunk 6: rooms as big as an arena, without door bars.
BIG_INTERIORS = {"toll_house": (24, 16)}
VAULT_GUARD_SPAWNS = [(160, 160), (608, 160), (160, 320), (608, 320)]


def write_interior(iid, name, did):
    cols, rows = {**ARENA_INTERIORS, **BIG_INTERIORS}.get(iid, (16, 10))
    cx = cols * 16
    bottom = rows * 32
    sc = Scene()
    region = sc.res("Script", "res://src/world/region.gd")
    rig = sc.res("PackedScene", "res://scenes/player_rig.tscn")
    spawn = sc.res("Script", "res://src/world/spawn_marker.gd")
    gate = sc.res("Script", "res://src/world/region_gate.gd")
    sign = sc.res("Script", "res://src/world/signpost.gd")
    panel = sc.res("Script", "res://src/ui/tuning_panel.gd")
    overlay = sc.res("Script", "res://src/ui/debug_overlay.gd")
    sc.node(pascal(iid), "Node2D", None, [
        ("y_sort_enabled", "true"), ("script", "ExtResource(%s)" % region),
        ("region_id", '&"%s"' % iid), ("cols", str(cols)), ("rows", str(rows))])
    sc.node("Ground", "TileMapLayer", ".", [("z_index", "-1")])
    sc.node("NameSign", "Node2D", ".", [("position", vec((cx, 96))),
            ("script", "ExtResource(%s)" % sign), ("text", gd_str(name))])
    sc.node("DoorSpawn", "Marker2D", ".", [("position", vec((cx, bottom - 120))),
            ("script", "ExtResource(%s)" % spawn), ("spawn_id", '&"door"')])
    sc.node("ExitGate", "Area2D", ".", [("position", vec((cx, bottom - 48))),
            ("script", "ExtResource(%s)" % gate), ("target_scene", '&"citadel"'),
            ("target_spawn", '&"%s_door"' % iid), ("size", vec((64, 32))), ("label", '"Out"')])
    if iid in ARENA_INTERIORS:
        bars_shape = "RectangleShape2D_bars"
        sc.subs.append('[sub_resource type="RectangleShape2D" id="%s"]\nsize = Vector2(64, 8)' % bars_shape)
        sc.node("DoorBars", "StaticBody2D", ".", [("position", vec((cx, bottom - 68))),
                ("collision_mask", "0")])
        sc.node("CollisionShape2D", "CollisionShape2D", "DoorBars",
                [("shape", 'SubResource("%s")' % bars_shape), ("disabled", "true")])
    if iid == "impound_vault":
        arena = sc.res("Script", "res://src/minibosses/ame1_arena.gd")
        sc.node("Ame1Arena", "Node2D", ".", [("script", "ExtResource(%s)" % arena),
                ("boss_at", vec((cx, 160))),
                ("fight_rect", "Rect2(32, 32, %d, %d)" % (cols * 32 - 64, bottom - 160)),
                ("rack_at", vec((cols * 32 - 96, 64)))])
        sc.node("GuardSpawns", "Node2D", ".")
        for i, gp in enumerate(VAULT_GUARD_SPAWNS):
            sc.node("Guard%d" % (i + 1), "Marker2D", "GuardSpawns", [("position", vec(gp))])
    for entry in INTERIOR_EXTRAS.get(iid, []):
        node, script, p, props = entry[:4]
        groups = entry[4] if len(entry) > 4 else None
        extra = sc.res("Script", script)
        area = ("/npcs/" in script or "/quests/" in script) and script not in NODE2D_EXTRAS
        sc.node(node, "Area2D" if area else "Node2D", ".",
                [("position", vec(p)), ("script", "ExtResource(%s)" % extra)] + props,
                groups=groups)
    sc.node("PlayerRig", None, ".", [("position", vec((cx, bottom - 120)))], instance=rig)
    sc.node("TuningPanel", "CanvasLayer", ".", [("script", "ExtResource(%s)" % panel)])
    sc.node("DebugOverlay", "CanvasLayer", ".", [("script", "ExtResource(%s)" % overlay)])
    path = os.path.join(ROOT, "scenes/regions/citadel/interiors/%s.tscn" % iid)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(sc.text())


# Slice 5: containers whose children stand in the world, so a hero can walk
# behind them.
YSORT = [("y_sort_enabled", "true")]


def rect2i(r):
    return "Rect2i(%d, %d, %d, %d)" % r


def write_citadel(lay):
    sc = Scene()
    R = lambda k, p: sc.res(k, p)
    region = R("Script", "res://src/world/region.gd")
    rig = R("PackedScene", "res://scenes/player_rig.tscn")
    kettle = R("Script", "res://src/world/camp_door.gd")
    spawn = R("Script", "res://src/world/spawn_marker.gd")
    gate = R("Script", "res://src/world/region_gate.gd")
    panel = R("Script", "res://src/ui/tuning_panel.gd")
    overlay = R("Script", "res://src/ui/debug_overlay.gd")
    talk = R("Script", "res://src/quests/talkable.gd")
    district = R("Script", "res://src/world/district.gd")
    stop = R("Script", "res://src/world/carriage_stop.gd")
    coach = R("Script", "res://src/npcs/coachman.gd")
    style = R("Resource", "res://src/data/carriage_style_citadel.tres")
    shortcut = R("Script", "res://src/world/travel_shortcut.gd")
    landmark = R("Script", "res://src/world/map_landmark.gd")
    clandmark = R("Script", "res://src/world/citadel_landmark.gd")
    tally = R("Script", "res://src/world/great_tally.gd")
    sign = R("Script", "res://src/world/signpost.gd")
    taxgate = R("Script", "res://src/world/tax_office_gate.gd")
    bridge = R("Script", "res://src/world/drawbridge.gd")
    keeper = R("Script", "res://src/npcs/bridge_keeper.gd")
    cache = R("Script", "res://src/world/cache_spot.gd")
    scenery = R("Script", "res://src/world/scenery.gd")
    loot = R("Script", "res://src/economy/loot_director.gd")
    falls = R("Script", "res://src/world/falls_curtain.gd")
    voice = R("Script", "res://src/npcs/falls_voice.gd")
    miller = R("Script", "res://src/npcs/miller.gd")
    rescue = R("Script", "res://src/quests/vampire_rescue.gd")
    E = lambda i: "ExtResource(%s)" % i

    walk = "Array[Rect2i]([%s])" % ", ".join(rect2i(r) for r in WALKABLE)
    walls = "Array[Rect2i]([%s])" % ", ".join(rect2i(r) for r in WALL_RECTS)
    sc.node("Citadel", "Node2D", None, [
        ("y_sort_enabled", "true"), ("script", E(region)), ("region_id", '&"citadel"'),
        ("is_combat_region", "true"), ("cols", str(COLS)), ("rows", str(ROWS)),
        ("wall_rects", walls), ("walkable_rects", walk)])
    sc.node("Ground", "TileMapLayer", ".", [("z_index", "-1")])
    write_scenery(sc, E(scenery))
    def ground_layer(name, laid):
        sc.node(name, "TileMapLayer", ".", [("z_index", "-1"),
                ("script", E(R("Script", "res://src/world/ground_art.gd"))),
                ("areas", "Array[Rect2i]([%s])" % ", ".join(rect2i(r) for _, r in laid)),
                ("materials", "PackedStringArray(%s)" % ", ".join('"%s"' % m for m, _ in laid))])
    ground_layer("WharfArt", WHARF_GROUND)
    ground_layer("WharfEdges", WHARF_EDGES)
    sc.node("Rivers", "Node2D", ".", [("z_index", "-1"),
            ("script", E(R("Script", "res://src/world/river_art.gd"))),
            ("areas", "Array[Rect2]([%s])" % ", ".join("Rect2(%d, %d, %d, %d)" % r for r in RIVER_AREAS)),
            ("thing_places", "PackedVector2Array(%s)" % ", ".join("%d, %d" % r[:2] for r in RIVER_THINGS)),
            ("thing_kinds", "PackedInt32Array(%s)" % ", ".join(str(r[2]) for r in RIVER_THINGS))])

    sc.node("Districts", "Node2D", ".")
    for did, name, rect, tint in DISTRICTS:
        sc.node(pascal(did), "Node2D", "Districts", [
            ("script", E(district)), ("district_id", '&"%s"' % did),
            ("display_name", gd_str(name)), ("rect", "Rect2(%d, %d, %d, %d)" % rect),
            ("tint", col(tint))])
    # Over the districts' tints: Baker's Row's would redden it.
    runs, x = [], _WEST * TILE
    for x0, x1 in sorted([(gate_x(g) - g[4], gate_x(g) + g[4]) for g in CLIFF_GATES]
                         + [(FALLS_CURTAIN[0] - 176, FALLS_CURTAIN[0] + 176)]) + [(RIVER_X0 * TILE + 6, 0)]:
        runs.append((x, x0))
        x = x1
    sc.node("Cliff", "Node2D", ".", [("z_index", "-1"), ("position", vec((0, CLIFF_TOP))),
            ("script", E(R("Script", "res://src/world/cliff_face.gd"))),
            ("runs", "PackedVector2Array(%s)" % ", ".join("%d, %d" % r for r in runs)),
            ("gates", "PackedFloat32Array(%s)" % ", ".join(str(gate_x(g)) for g in CLIFF_GATES)),
            ("gate_kinds", "PackedStringArray(%s)" % ", ".join('"%s"' % g[3] for g in CLIFF_GATES))])

    sc.node("TallyChain", "Node2D", ".", [("z_index", "-1"), ("position", vec((0, CLIFF_TOP + 8))),
            ("script", E(R("Script", "res://src/world/tally_chain.gd"))),
            ("chains", "PackedFloat32Array(%d, %d)" % TALLY_CHAINS), ("from_y", str(TALLY_CHAIN_Y[0])),
            ("to_y", str(TALLY_CHAIN_Y[1])), ("line_chains", "PackedFloat32Array(%d, %d)" % TALLY_LINES),
            ("line_to_y", str(TALLY_LINE_END))])

    sc.node("LootDirector", "Node2D", ".", [("y_sort_enabled", "true"), ("script", E(loot))])

    # Entrance, Keep, bridge.
    sc.node("CampGate", "Area2D", ".", [("position", vec(CAMP_GATE)), ("script", E(gate)),
            ("target_scene", '&"camp"'), ("target_spawn", '&"east_entry"'),
            ("size", vec((256, 32))), ("label", '"Camp"'), ("front_art", '&"camp_gate_arch"'), ("front_names", "true")])
    # At the very bottom, so that it is not over a hero who arrives.
    sc.node("CampGateArch", "Node2D", ".", [("position", vec((CAMP_GATE[0], CAMP_GATE[1] + 20))),
            ("script", E(R("Script", "res://src/world/camp_gate_arch.gd"))),
            ("art_id", '&"camp_gate_arch"'), ("fades", "true")])
    sc.node("CampGateSpawn", "Marker2D", ".", [("position", vec(CAMP_GATE_SPAWN)),
            ("script", E(spawn)), ("spawn_id", '&"camp_gate"')])
    sc.node("TaxOfficeGate", "StaticBody2D", ".", [("position", vec(TAX_GATE)),
            ("script", E(taxgate)), ("size", vec((256, 32)))])
    sc.node("GateClerk", "Area2D", ".", [("position", vec(TAX_CLERK)), ("script", E(talk)),
            ("npc_id", '&"tax_clerk"'), ("speaker_name", '"Gate Clerk"'),
            ("dialogue_file", '"res://dialogue/tax_clerk.dialogue"'),
            ("body_color", col((0.55, 0.45, 0.3, 1)))])
    sc.node("TaxOffice", "Node2D", ".", [("position", vec(TAX_LANDMARK)), ("script", E(landmark)),
            ("kind", "0"), ("landmark_id", '&"tax_office"'), ("label", '"Tax Office"')])
    sc.node("GreatTally", "Node2D", ".", [("position", vec(GREAT_TALLY)), ("script", E(tally)),
            ("landmark_id", '&"great_tally"'), ("label", '"The Great Tally"')])
    sc.node("TallyWorksDoor", "Area2D", ".", [("position", vec(TALLY_DOOR)), ("script", E(gate)),
            ("target_scene", '&"great_tally_works"'), ("target_spawn", '&"tally_works_door"'),
            ("size", vec((64, 32))), ("label", '"Great Tally Works"')])
    sc.node("KeepTallySpawn", "Marker2D", ".", [("position", vec(TALLY_SPAWN)),
            ("script", E(spawn)), ("spawn_id", '&"keep_tally"')])
    sc.node("Drawbridge", "StaticBody2D", ".", [("position", vec(DRAWBRIDGE)),
            ("script", E(bridge)), ("size", vec((704, 128))), ("painted", "true")])
    sc.node("BridgeKeeper", "Area2D", ".", [("position", vec(BRIDGE_KEEPER)), ("script", E(keeper))])
    # Slice 4 chunk 4: the Whipple reveal by the bridge, and Crier Pettibone.
    sc.node("WhippleReveal", "Node2D", ".", [("position", vec(WHIPPLE_ROW)),
            ("script", E(R("Script", "res://src/world/whipple_reveal.gd"))),
            ("bridge_path", 'NodePath("../Drawbridge")')])
    sc.node("Pettibone", "Area2D", ".", [("position", vec(PETTIBONE_WALK[0])),
            ("script", E(R("Script", "res://src/npcs/crier.gd"))),
            ("walk_from", vec(PETTIBONE_WALK[0])), ("walk_to", vec(PETTIBONE_WALK[1])),
            ("bench", vec(PETTIBONE_BENCH)), ("tally_path", 'NodePath("../GreatTally")')])
    sc.node("BriarSign", "Node2D", ".", [("position", vec(BRIAR_SIGN)), ("script", E(sign)),
            ("text", gd_str("WHISPERING BRIAR — Closed for audit. Reopening soon.")), ("points", '&"closed"')])

    sc.node("CampDoors", "Node2D", ".", [("y_sort_enabled", "true")])
    for fid, p, _ in ALL_CAMP_DOORS:
        n = pascal(fid)
        sc.node(n, "Area2D", "CampDoors", [("position", vec(p)), ("script", E(kettle)),
                ("door_id", '&"%s"' % fid)])
        # The marker ids are the old Campfires' (tests and F1 use them).
        sc.node(n + "Spawn", "Marker2D", "CampDoors", [("position", vec((p[0], p[1] + DOOR_STEP))),
                ("script", E(spawn)), ("spawn_id", '&"%s_fire"' % fid)])

    sc.node("CarriageStops", "Node2D", ".", [("y_sort_enabled", "true")])
    for sid, did, p, first, name in STOPS:
        n = pascal(sid)
        sc.node(n, "Node2D", "CarriageStops", [("position", vec(p)), ("script", E(stop)),
                ("stop_id", '&"%s"' % sid), ("style", E(style))])
        sc.node("Coachman", "Area2D", "CarriageStops/" + n, [("position", vec((0, 36))),
                ("script", E(coach)), ("family", '"Whipple"'), ("first_name", '"%s"' % first)])
        sc.node("Spawn", "Marker2D", "CarriageStops/" + n, [("position", vec((0, 72))),
                ("script", E(spawn)), ("spawn_id", '&"%s_stop"' % sid)])

    sc.node("Shortcuts", "Node2D", ".", YSORT)
    for node, flag, kind, label, path in SHORTCUTS:
        sc.node(node, "Node2D", "Shortcuts", YSORT + [("script", E(shortcut)), ("flag_id", '&"%s"' % flag),
                ("kind", str(kind)), ("sign_text", '"Operated from above."'),
                ("label", gd_str(label))]
                + ([("trestles", "PackedFloat32Array(%s)" % ", ".join(str(y) for y in FUNICULAR_TRESTLES))]
                   if kind == 0 else []) + ([("hoist", "true")] if node in HOISTS else []))
        pts = ", ".join("%s, %s" % (f(x), f(y)) for x, y in path)
        sc.node("Path", "Line2D", "Shortcuts/" + node, [("points", "PackedVector2Array(%s)" % pts)])
    sc.node("Stations", "Node2D", ".", YSORT)
    for node, p in FUNICULAR_STATIONS:
        sc.node(node, "Node2D", "Stations", [("position", vec(p)),
                ("script", E(R("Script", "res://src/world/art_prop.gd"))), ("art_id", '&"funicular_station"'),
                ("footprint", "Rect2(%d, %d, %d, %d)" % STATION_SOLID), ("fades", "true")])

    sc.node("WharfProps", "Node2D", ".", YSORT)
    for i, p in enumerate(BRIDGE_POSTS):
        sc.node("BridgePost%d" % (i + 1), "Node2D", "WharfProps", [("position", vec(p)),
                ("script", E(R("Script", "res://src/world/art_prop.gd"))), ("art_id", '&"bridge_post"')])
    for side, (x, outward) in BRIDGE_SIDES.items():
        sc.node("BridgeSide" + side, "Node2D", "WharfProps", [
                ("position", vec((x, BRIDGE_POST_LINES[0]))),
                ("script", E(R("Script", "res://src/world/bridge_side.gd"))),
                ("length", "%.1f" % (BRIDGE_POST_LINES[-1] - BRIDGE_POST_LINES[0])),
                ("outward", "%.1f" % outward)])
    sc.node("WallFall", "Node2D", "WharfProps", [("position", vec(WALL_FALL)),
            ("script", E(R("Script", "res://src/world/wall_fall.gd")))])
    sc.node("Landmarks", "Node2D", ".", YSORT)
    for node, label, look, p in LANDMARKS:
        sc.node(node, "Node2D", "Landmarks", [("position", vec(p)), ("script", E(clandmark)),
                ("landmark_id", '&"%s"' % re.sub(r"(?<!^)(?=[A-Z])", "_", node).lower()),
                ("label", gd_str(label)), ("look", str(LOOKS[look]))])

    sc.node("Signposts", "Node2D", ".", YSORT)
    for node, p, text in SIGNPOSTS:
        sc.node(node, "Node2D", "Signposts", [("position", vec(p)), ("script", E(sign)),
                ("text", gd_str(text)), ("points", '&"%s"' % SIGN_POINTS.get(node, "left"))])

    # Slice 4 chunk 6: Edmund (Collateral), by day only.
    phase_only = R("Script", "res://src/world/phase_only.gd")
    sc.node("Edmund", "Area2D", ".", [("position", vec(EDMUND)),
            ("script", E(R("Script", "res://src/quests/citadel/edmund.gd")))])
    sc.node("PhaseOnly", "Node", "Edmund", [("script", E(phase_only)), ("when", "0")])

    # Slice 4 chunk 8: Off With His Head. Dimble and the show by day only.
    sc.node("Dimble", "Area2D", ".", [("position", vec(DIMBLE)),
            ("script", E(R("Script", "res://src/quests/citadel/dimble.gd")))])
    sc.node("PhaseOnly", "Node", "Dimble", [("script", E(phase_only)), ("when", "0")])
    sc.node("ScaffoldShow", "Node2D", ".", [("position", vec(SCAFFOLD_SHOW)),
            ("script", E(R("Script", "res://src/quests/citadel/scaffold_show.gd")))])
    sc.node("PhaseOnly", "Node", "ScaffoldShow", [("script", E(phase_only)), ("when", "0")])
    prop = R("Script", "res://src/quests/quest_prop.gd")
    for node, p, item, guard, label in [
            ("CabbageProp", CABBAGE_PROP, "cabbage", "outer_ward_c2", "Cabbage"),
            ("JamProp", JAM_PROP, "raspberry_jam", "garrison_c3", "Jam")]:
        sc.node(node, "Area2D", ".", [("position", vec(p)), ("script", E(prop)),
                ("item_id", '&"%s"' % item), ("quest_id", '&"quest_off_with_his_head"'),
                ("stage", "1"), ("guard_cluster", '&"%s"' % guard), ("label", gd_str(label))])
    # Slice 4 chunk 9: Kill #34. Nell at the barracks gate by night; the
    # region's MilitiaWatch.
    sc.node("Nell", "Area2D", ".", [("position", vec(NELL)),
            ("script", E(R("Script", "res://src/quests/citadel/nell.gd")))])
    sc.node("PhaseOnly", "Node", "Nell", [("script", E(phase_only)), ("when", "1")])
    sc.node("MilitiaWatch", "Node", ".", [
            ("script", E(R("Script", "res://src/quests/citadel/militia_watch.gd")))])
    # Slice 4 chunk 10: Death and Taxes. The Reaper on the stair by day; the
    # yard's pending zone with its coffin carts; the stage's squad.
    sc.node("Reaper", "Area2D", ".", [("position", vec(REAPER)),
            ("script", E(R("Script", "res://src/quests/citadel/reaper.gd")))])
    sc.node("PhaseOnly", "Node", "Reaper", [("script", E(phase_only)), ("when", "0")])
    zx, zy, zw, zh = PENDING_ZONE
    sc.node("PendingZone", "Node2D", ".", [("position", vec((zx, zy))),
            ("script", E(R("Script", "res://src/quests/citadel/pending_zone.gd"))),
            ("size", vec((zw, zh))), ("ledge_y", "%d.0" % zh)])
    cart = R("Script", "res://src/quests/citadel/coffin_cart.gd")
    for i, (cx, cy) in enumerate(COFFIN_CARTS):
        sc.node("CoffinCart%d" % (i + 1), "Node2D", "PendingZone",
                [("position", vec((cx - zx, cy - zy))), ("script", E(cart))])
    sc.node("PendingSquad", "Node2D", ".", [("position", vec(PENDING_SQUAD)),
            ("script", E(R("Script", "res://src/quests/citadel/pending_squad.gd")))])

    # Slice 4 chunk 11: The Glorious Heritage Tour. Dossie (by day at her
    # post; she keeps both phases while the tour runs) and the outdoor
    # stops' exhibits and plaques.
    sc.node("Dossie", "Area2D", ".", [("position", vec(DOSSIE)),
            ("script", E(R("Script", "res://src/quests/citadel/dossie.gd")))])
    sc.node("PhaseOnly", "Node", "Dossie", [("script", E(phase_only)), ("when", "0")])
    tour_prop = R("Script", "res://src/quests/citadel/tour_prop.gd")
    for node, p, kind, stop, ambush in TOUR_PROPS:
        props = [("position", vec(p)), ("script", E(tour_prop)), ("kind", str(kind)),
                 ("stop", str(stop))]
        if ambush is not None:
            props.append(("ambush_offset", vec(ambush)))
        sc.node(node, "Area2D", ".", props)

    # Slice 4 chunk 12: Light Tax. Baker's Row's dark street at night, the
    # lamp row (lamps, Wardens, Monk, notice), Old Hettie and Gus's bench by
    # night, and the flare alley.
    dark = R("Script", "res://src/world/dark_zone.gd")
    bx, by, bw, bh = BAKERS_ROW_RECT
    sc.node("BakersRowDark", "Node2D", ".", [("position", vec((bx, by))), ("script", E(dark)),
            ("size", vec((bw, bh))), ("lit_flag", '&"bakers_row_lit"'), ("night_only", "true")])
    sc.node("BakersRowLamps", "Node2D", ".", [
            ("script", E(R("Script", "res://src/quests/citadel/bakers_row_lamps.gd")))])
    sc.node("OldHettie", "Area2D", ".", [("position", vec(HETTIE)),
            ("script", E(R("Script", "res://src/quests/citadel/old_hettie.gd")))])
    sc.node("PhaseOnly", "Node", "OldHettie", [("script", E(phase_only)), ("when", "1")])
    sc.node("GusBench", "Area2D", ".", [("position", vec(GUS_BENCH)),
            ("script", E(R("Script", "res://src/quests/citadel/gus_bench.gd")))])
    sc.node("PhaseOnly", "Node", "GusBench", [("script", E(phase_only)), ("when", "1")])
    ax, ay, aw, ah = ALLEY_ZONE
    sc.node("BakersAlley", "Node2D", ".", [("position", vec((ax, ay))), ("script", E(dark)),
            ("size", vec((aw, ah))), ("lit_flag", '&"bakers_alley_lit"')])
    sc.node("AlleyBrazier", "Node2D", ".", [("position", vec(ALLEY_BRAZIER)),
            ("script", E(R("Script", "res://src/world/flammable.gd"))),
            ("lit_flag", '&"bakers_alley_lit"')])
    sc.node("FlareBakersAlley", "Area2D", ".", [("position", vec(ALLEY_SPOT)),
            ("script", E(R("Script", "res://src/world/hero_spot.gd"))),
            ("spot_id", '&"flare_bakers_alley"'),
            ("flammables", 'Array[NodePath]([NodePath("../AlleyBrazier")])')])

    # Slice 4 chunk 14: The Skeleton in the Closet. By night: Mortimer's
    # wardrobe, the music stand (the Dance stand-in), the Gala set and the
    # makeover's pieces.
    sc.node("MortimerWardrobe", "Area2D", ".", [("position", vec(MORTIMER_WARDROBE)),
            ("script", E(R("Script", "res://src/quests/citadel/mortimer_wardrobe.gd")))])
    sc.node("PhaseOnly", "Node", "MortimerWardrobe", [("script", E(phase_only)), ("when", "1")])
    sc.node("GalaWaltz", "Area2D", ".", [("position", vec(GALA_WALTZ)),
            ("script", E(R("Script", "res://src/quests/citadel/gala_waltz.gd")))],
            groups=["hero_standin"])
    sc.node("PhaseOnly", "Node", "GalaWaltz", [("script", E(phase_only)), ("when", "1")])
    sc.node("GalaSet", "Node2D", ".", [
            ("script", E(R("Script", "res://src/quests/citadel/gala_set.gd")))])
    sc.node("PhaseOnly", "Node", "GalaSet", [("script", E(phase_only)), ("when", "1")])
    gala_prop = R("Script", "res://src/quests/citadel/gala_prop.gd")
    for node, p, kind in GALA_PROPS:
        sc.node(node, "Area2D", ".", [("position", vec(p)), ("script", E(gala_prop)),
                ("kind", str(kind))])
        sc.node("PhaseOnly", "Node", node, [("script", E(phase_only)), ("when", "1")])

    sc.node("TrapdoorSentry", "Node2D", ".", [("position", vec(SENTRY_STATION)),
            ("script", E(R("Script", "res://src/quests/quest_enemy_spawner.gd"))),
            ("enemy_scene", '"res://scenes/clockwork_sentry.tscn"'),
            ("quest_id", '&"quest_off_with_his_head"'), ("stage", "1"),
            ("unless_item", '&"trapdoor_key"'), ("loot_item", '&"trapdoor_key"'),
            ("loot_label", '"TRAPDOOR KEY"')])

    # Slice 4 chunk 16: Ambrose by day and his four pebbles; Horace's three
    # audition pens.
    sc.node("Ambrose", "Area2D", ".", [("position", vec(AMBROSE)),
            ("script", E(R("Script", "res://src/quests/citadel/ambrose.gd")))])
    sc.node("PhaseOnly", "Node", "Ambrose", [("script", E(phase_only)), ("when", "0")])
    for i, p in enumerate(PEBBLES):
        sc.node("Pebble%d" % (i + 1), "Area2D", ".", [("position", vec(p)), ("script", E(prop)),
                ("item_id", '&"pebble_%d"' % (i + 1)), ("quest_id", '&"quest_small_favour_1"'),
                ("stage", "1"), ("label", gd_str("Pebble"))])
    pen = R("Script", "res://src/quests/citadel/audition_pen.gd")
    for node, p, kind, _ in AUDITION_PENS:
        sc.node(node, "Node2D", ".", [("position", vec(p)), ("script", E(pen)),
                ("kind", str(kind))])

    # Slice 4 chunk 17: the hero spots (the alley's above), the hedge maze's
    # Night Gate braziers, the two shortcuts the spots open, the market.
    hero_spot = R("Script", "res://src/world/hero_spot.gd")
    flammable = R("Script", "res://src/world/flammable.gd")
    for node, p, flag in HEDGE_BRAZIERS:
        sc.node(node, "Node2D", ".", [("position", vec(p)), ("script", E(flammable)),
                ("lit_flag", '&"%s"' % flag), ("night_only", "true")])
    for sid, did, p, standin in HERO_SPOTS:
        if sid == "flare_bakers_alley":
            continue
        props = [("position", vec(p)), ("script", E(hero_spot)), ("spot_id", '&"%s"' % sid)]
        if sid == "flare_hedge_gate":
            props.append(("flammables", "Array[NodePath]([%s])" % ", ".join(
                'NodePath("../%s")' % b for b, _, _ in HEDGE_BRAZIERS)))
        sc.node(pascal(sid), "Area2D", ".", props, groups=["hero_standin"] if standin else None)
    for node, flag, label, sign_text, path in SPOT_SHORTCUTS:
        sc.node(node, "Node2D", "Shortcuts", YSORT + [("script", E(shortcut)), ("flag_id", '&"%s"' % flag),
                ("kind", "1"), ("sign_text", gd_str(sign_text)), ("label", gd_str(label)),
                ("opens_from_top", "false")])
        pts = ", ".join("%s, %s" % (f(x), f(y)) for x, y in path)
        sc.node("Path", "Line2D", "Shortcuts/" + node, [("points", "PackedVector2Array(%s)" % pts)])
    sc.node("MarketStalls", "Node2D", ".", [
            ("script", E(R("Script", "res://src/world/market_stalls.gd"))),
            ("stalls", "PackedVector2Array(%s)" % ", ".join(
                "%s, %s" % (f(x), f(y)) for x, y in MARKET_STALLS))])

    sc.node("EelStall", "Node2D", ".", [("position", vec(EEL_STALL)),
            ("script", E(R("Script", "res://src/world/eel_stall.gd"))), ("art_id", '&"eel_stall"'),
            ("footprint", "Rect2(%d, %d, %d, %d)" % (-EEL_STALL_SOLID[0] // 2, -EEL_STALL_SOLID[1], *EEL_STALL_SOLID))])

    sc.node("Fronts", "Node2D", ".", YSORT)
    prop = E(R("Script", "res://src/world/art_prop.gd"))
    for iid, name, did, p in lay.doors:
        if iid in FRONTS:
            x, y, w, h = front_rect(iid, p)
            sc.node(pascal(iid) + "Front", "Node2D", "Fronts", [
                ("position", vec((p[0], y + h))),
                ("script", E(R("Script", FRONT_SCRIPTS[iid])) if iid in FRONT_SCRIPTS else prop),
                ("art_id", '&"%s_front"' % iid),
                ("footprint", "Rect2(%d, %d, %d, %d)" % (x - p[0], -h, w, h + DOORWAY[1])),
                ("doorway", vec(DOORWAY)), ("fades", "true")])
    sc.node("CliffGates", "Node2D", ".", YSORT)
    for g in CLIFF_GATES:
        sc.node(g[0], "Node2D", "CliffGates", [("position", vec((gate_x(g), CLIFF_LINE))), ("script", prop),
                ("art_id", '&"gate_%s"' % g[3]), ("fades", "true")])
    sc.node("CliffPeaks", "Node2D", ".", YSORT)
    for i, (kind, x) in enumerate(CLIFF_PEAKS):
        sc.node("Peak%d" % (i + 1), "Node2D", "CliffPeaks", [("position", vec((x, 6218))), ("script", prop),
                ("art_id", '&"cliff_peak_%d"' % kind), ("fades", "true")])
    sc.node("FrontThings", "Node2D", ".", YSORT)
    for art, (x, y, w, h) in FRONT_THINGS.items():
        sc.node(pascal(art), "Node2D", "FrontThings", [
            ("position", vec((x, y))),
            ("script", E(R("Script", FRONT_SCRIPTS[art])) if art in FRONT_SCRIPTS else prop), ("art_id", '&"%s"' % art),
            ("footprint", "Rect2(%d, %d, %d, %d)" % (-w // 2, -h, w, h))])

    # The mud kid's boat, with his sister's cough.
    assert all(dig_ok(p) for p in DIG_SPOTS)
    sc.node("MudlarkBoat", "Node2D", ".", [("position", vec(BOAT)),
            ("script", E(R("Script", "res://src/world/mudlark_boat.gd"))), ("art_id", '&"mudlark_boat"'),
            ("footprint", "Rect2(%d, %d, %d, %d)" % (-BOAT_SOLID[0] // 2, -BOAT_SOLID[1], *BOAT_SOLID))])

    assert all(dig_ok(p) and all(math.dist(p, q) >= 90 for q in DIG_SPOTS + [BOAT]) for p in GLINT_SPOTS)
    sc.node("MudGlint", "Area2D", ".", [("position", vec(GLINT_SPOTS[0])),
            ("script", E(R("Script", "res://src/world/mud_glint.gd"))),
            ("spots", "PackedVector2Array(%s)" % ", ".join("%d, %d" % p for p in GLINT_SPOTS))])

    sc.node("Doors", "Node2D", ".", YSORT)
    for iid, name, did, p in sorted(lay.doors, key=lambda d: (DISTRICT_IDS.index(d[2]), d[0])):
        n = pascal(iid)
        sc.node(n + "Door", "Area2D", "Doors", [("position", vec(p)), ("script", E(gate)),
                ("target_scene", '&"%s"' % iid), ("target_spawn", '&"door"'),
                ("size", vec(DOOR_SIZE)), ("label", gd_str(name))]
                + ([("front_art", '&"%s_front"' % iid)] if iid in FRONTS or iid in SITE_FRONTS else [])
                + ([("front_art", '&"%s"' % DOOR_ART[iid])] if iid in DOOR_ART else []))
        sc.node(n + "Spawn", "Marker2D", "Doors", [("position", vec((p[0], p[1] + DOOR_SPAWN_OFFSET))),
                ("script", E(spawn)), ("spawn_id", '&"%s_door"' % iid)])

    sc.node("Caches", "Node2D", ".", YSORT)
    for cid, did, p, note in lay.caches + NEW_CACHES:
        sc.node(pascal(cid), "Node2D", "Caches", [("position", vec(p)), ("script", E(cache)),
                ("cache_id", '&"%s"' % cid), ("note", gd_str(note))])

    write_clutter(sc, E, lay)
    write_cats(sc, E, lay)
    write_gulls(sc, E, lay)
    sc.node("Citizens", "Node2D", ".", [("y_sort_enabled", "true")])
    for cid, did, wps, lines, seed, c, ab in lay.citizens:
        n = pascal(cid)
        write_citizen(sc, E, lay, cid, did, citizen_round(cid, did, lay), lines, ab[0], seed, col(c + (1,)),
                      visit_legs(cid, did, lay) if cid in CITIZEN_VISITS else ())
        # Slice 4 chunk 17: a swapped citizen keeps the day only.
        if cid in [d for d, _, _, _ in NIGHT_SWAPS]:
            sc.node("PhaseOnly", "Node", "Citizens/" + n, [("script", E(phase_only)), ("when", "0")])
    # The mud kid's sister, once she is well (MinnowOut).
    way_problems(lay, MINNOW, [s[:2] for s in MINNOW_ROUND])
    write_citizen(sc, E, lay, MINNOW, "wharf", [s[:4] + (len(s) > 4,) for s in MINNOW_ROUND], MINNOW_LINES, MINNOW_AFTER, 40,
                  col((0.9, 0.8, 0.6, 1)))
    sc.node("PhaseOnly", "Node", "Citizens/" + pascal(MINNOW),
            [("script", E(sc.res("Script", "res://src/world/minnow_out.gd"))), ("when", "0")])
    # Slice 4 chunk 17: the night citizens walk the swapped ones' waypoints.
    by_id = {c[0]: c for c in lay.citizens}
    for day_id, nid, lines, ab in NIGHT_SWAPS:
        _, did, _, _, seed, _, _ = by_id[day_id]
        n = pascal(nid)
        # By night every door is shut: they stop outside it.
        stops = [stop[:4] + (False,) for stop in citizen_round(day_id, did, lay)]
        write_citizen(sc, E, lay, nid, did, stops, lines, ab, seed, col((0.35, 0.38, 0.55, 1)))
        sc.node("PhaseOnly", "Node", "Citizens/" + n, [("script", E(phase_only)), ("when", "1")])

    write_combat(sc, E)

    # The Vampire rescue quest (chunk 18).
    sc.node("FallsCurtain", "StaticBody2D", ".", [("position", vec(FALLS_CURTAIN)),
            ("script", E(falls)), ("size", vec(FALLS_SIZE)),
            ("door_path", 'NodePath("../Doors/WaterGaolDoor")')])
    sc.node("FallsVoice", "Area2D", ".", [("position", vec(FALLS_VOICE)), ("script", E(voice)),
            ("falls_path", 'NodePath("../FallsCurtain")')])
    pts = ", ".join("%s, %s" % (f(x), f(y)) for x, y in MILLER_WALK)
    sc.node("Miller", "Area2D", ".", [("position", vec(MILLER)), ("script", E(miller)),
            ("walk_path", "PackedVector2Array(%s)" % pts),
            ("falls_voice_path", 'NodePath("../FallsVoice")')])
    sc.node("VampireRescue", "Node2D", ".", [("position", vec(QUAY_SPOT)), ("script", E(rescue))])

    # Slice 4.5 chunk 5: the soup pot in front of the Mess Hall.
    mess = next(d[3] for d in lay.doors if d[0] == "mess_hall")
    pot = (mess[0] + SOUP_POT_OFFSET[0], mess[1] + SOUP_POT_OFFSET[1])
    assert solid_floor_px(*pot) and district_at(*pot) == "garrison_steps", pot
    sc.node("SoupPot", "Area2D", ".", [("position", vec(pot)),
            ("script", E(R("Script", "res://src/world/soup_pot.gd")))])

    # Slice 4.5 chunk 6: the Toll House's front and the chase to it; Agnes.
    toll = next(d[3] for d in lay.doors if d[0] == "toll_house")
    for q in [AGNES] + CROWN_SOLDIERS + TIMBER:
        assert solid_floor_px(*q) and district_at(*q) == "wharf", q
    for q in CROWN_SOLDIERS:
        assert min(math.dist(q, m) for m in CLUSTER_MEMBERS) >= 400, q
    sc.node("TollHouseSite", "Node2D", ".", [("position", vec(toll)),
            ("script", E(R("Script", "res://src/quests/citadel/toll_house_site.gd")))])
    sc.node("Agnes", "Area2D", ".", [("position", vec(AGNES)),
            ("script", E(R("Script", "res://src/quests/citadel/agnes.gd")))])

    sc.node("PlayerRig", None, ".", [("position", vec(CAMP_GATE_SPAWN))], instance=rig)
    sc.node("TuningPanel", "CanvasLayer", ".", [("script", E(panel))])
    sc.node("DebugOverlay", "CanvasLayer", ".", [("script", E(overlay))])
    # Slice 4 chunk 19: the cap beats (the kill-90 bark, the first poop's
    # OVER QUOTA stamp and its count for Over Quota, the poop quips), which
    # only the Test Field had.
    sc.node("CapBeats", "Node", ".", [
            ("script", E(R("Script", "res://src/economy/cap_beats.gd")))])

    open(os.path.join(ROOT, "scenes/regions/citadel/citadel.tscn"), "w").write(sc.text())


def write_combat(sc, E):
    """Chunk 17: the clusters (the siege in linked sub-groups), patrols, Audit
    Notice posts and the Loot Runner's spawner (doc section 5)."""
    cluster = E(sc.res("Script", "res://src/entities/encounter_cluster.gd"))
    sub = E(sc.res("Script", "res://src/entities/cluster_sub_group.gd"))
    audit = E(sc.res("Script", "res://src/economy/audit_challenge.gd"))
    runner = E(sc.res("Script", "res://src/economy/runner_spawner.gd"))
    scenes = {c: sc.res("PackedScene", path) for c, path in ENEMY_SCENES.items()}

    def members(parent, origin, ms, did, on_stair=False, rich=False):
        counts = {}
        for code, p in ms:
            base = code[1:] if code.startswith("g") else code
            counts[base] = counts.get(base, 0) + 1
            name = {"W": "Walker", "S": "Shielded", "F": "Flyer", "D": "Digger",
                    "Sh": "Shooter", "H": "Heavy", "M": "Monk"}[base]
            if counts[base] > 1:
                name += str(counts[base])
            props = [("position", vec((p[0] - origin[0], p[1] - origin[1])))]
            if code.startswith("g"):
                props.append(("garlic", str(GARLIC_KIND[base])))
            if base in ("Sh", "H") and did in RICH_DISTRICTS:
                props.append(("rich", "true"))
            if base == "S":
                props.append(("initial_facing", vec(facing_for(origin, on_stair))))
            if base == "D" and rich:
                props.append(("rich", "true"))
            sc.node(name, None, parent, props, instance=scenes[base])

    sc.node("Encounters", "Node2D", ".", [("y_sort_enabled", "true")])
    for g in COMBAT:
        node = pascal(g.gid)
        parent = "Encounters/" + node
        props = [("y_sort_enabled", "true"), ("position", vec(g.centre)), ("script", cluster),
                 ("cluster_name", '&"%s"' % g.gid)]
        if g.gid == "wharf_c2":
            props.append(("hidden_until_flag", '&"%s"' % KEEPERS_GATE_FLAG))
        sc.node(node, "Node2D", "Encounters", props)
        if g.path:
            pts = ", ".join("%s, %s" % (f(x - g.centre[0]), f(y - g.centre[1])) for x, y in g.path)
            props = [("visible", "false"), ("points", "PackedVector2Array(%s)" % pts)]
            if g.closed:
                props.append(("closed", "true"))
            sc.node("Path", "Line2D", parent, props)
        if g.subs:
            for sid, sc_, ms, link in g.subs:
                sc.node(sid, "Node2D", parent, [("position", vec((sc_[0] - g.centre[0], sc_[1] - g.centre[1]))),
                        ("script", sub), ("group_id", '&"%s"' % sid), ("wake_link", '&"%s"' % link)])
                members(parent + "/" + sid, sc_, ms, g.did, on_stair=(sc_[0] == STAIR_X))
        else:
            members(parent, g.centre, g.members, g.did, rich=(g.gid == RICH_DIGGER))

    sc.node("AuditPosts", "Node2D", ".", YSORT)
    for name, ch, p in AUDIT_POSTS:
        sc.node(name, "Node2D", "AuditPosts", [("position", vec(p)), ("script", audit),
                ("challenge_id", '&"%s"' % ch)])

    sc.node("RunnerSpawner", "Node2D", ".", [("y_sort_enabled", "true"), ("script", runner)])
    for name, p in RUNNER_SPAWNS:
        sc.node(name, "Marker2D", "RunnerSpawner", [("position", vec(p))])


def write_scenery(sc, script):
    rects, rcols, lines, lcols, widths = [], [], [], [], []
    water = (0.35, 0.55, 0.85, 0.8)
    stone = (0.75, 0.72, 0.66, 0.55)
    # The Grand Stair, bottom to top, and the landings.
    rects.append((5632, 720, 256, 7380)); rcols.append(stone)
    for did, (cx, cy) in LANDINGS.items():
        rects.append((cx - 560, cy - 160, 1120, 320)); rcols.append((0.8, 0.76, 0.68, 0.5))
    # Parallax shadow under each retaining wall (the lower tiers below).
    for did, row in WALL_ROWS.items():
        x, y, w, h = DISTRICTS[DISTRICT_IDS.index(did)][2]
        rects.append((x, row * TILE + TILE, w, 24)); rcols.append((0, 0, 0, 0.25))
    # The east river under the drawbridge and the stub.
    rects.append((RIVER_X0 * TILE, 6304, (360 - RIVER_X0) * TILE, 1792)); rcols.append(water)
    # The river from the great falls east along y 6750 (the Stair Bridge
    # crosses it), then into the east river.
    lines.append([(3200, 6320), (3200, 6750), (10816, 6750)]); lcols.append(water); widths.append(48)
    rects.append((5600, 6720, 320, 60)); rcols.append((0.55, 0.42, 0.28, 0.9))  # Stair Bridge
    # Canals, one look per tier, all running to the mill-race (doc section 4).
    lines.append([(1000, 5700), (10500, 5700)]); lcols.append(water); widths.append(28)  # market canal
    lines.append([(2800, 5700), (2800, 6200), (3090, 6204)]); lcols.append(water); widths.append(20)  # mill-race
    lines.append([(1500, 4500), (9800, 4500)]); lcols.append((0.4, 0.33, 0.22, 0.8)); widths.append(14)  # ditch
    for k in range(8):
        x = 2400 + k * 900
        lines.append([(x, 3300), (x, 3900)]); lcols.append(water); widths.append(10)  # numbered channels
    lines.append([(2900, 2200), (8600, 2200)]); lcols.append(water); widths.append(18)  # ornamental
    lines.append([(3400, 800), (8100, 800), (8100, 1750), (3400, 1750), (3400, 800)])
    lcols.append(water); widths.append(16)  # moat ring
    lines.append([(4600, 120), (6900, 120)]); lcols.append(water); widths.append(20)  # cistern
    # Small waterfalls where canals drop over a wall (different x per wall).
    # The Wharf's own is painted (WallFall).
    for x, row in [(2800, 168), (9200, 168), (7200, 123), (4100, 101), (6900, 56)]:
        lines.append([(x, row * TILE - 30), (x, row * TILE + 60)]); lcols.append(water); widths.append(22)
    sc.node("Scenery", "Node2D", ".", [
        ("script", script),
        ("rects", "Array[Rect2]([%s])" % ", ".join("Rect2(%d, %d, %d, %d)" % r for r in rects)),
        ("rect_colors", "PackedColorArray(%s)" % ", ".join(", ".join(f(float(v)) for v in c) for c in rcols)),
        ("lines", "Array[PackedVector2Array]([%s])" % ", ".join(
            "PackedVector2Array(%s)" % ", ".join("%d, %d" % p for p in l) for l in lines)),
        ("line_colors", "PackedColorArray(%s)" % ", ".join(", ".join(f(float(v)) for v in c) for c in lcols)),
        ("line_widths", "PackedFloat32Array(%s)" % ", ".join(f(float(w)) for w in widths)),
    ])


def replace_block(text, tag, body):
    pat = re.compile(r"(\t# BEGIN %s \(generated[^\n]*\n)(.*?)(\t# END %s\n)" % (tag, tag), re.S)
    new, n = pat.subn(lambda m: m.group(1) + body + m.group(3), text)
    assert n == 1, tag
    return new


def write_world_map(lay):
    p = os.path.join(ROOT, "src/world/world_map.gd")
    s = open(p).read()
    interiors = sorted(STORY + SHELLS, key=lambda d: (DISTRICT_IDS.index(d[2]), d[0]))
    s = s.replace("\t# BEGIN citadel interiors", "\t# BEGIN citadel interiors", 2)
    parts = s.split("\t# BEGIN citadel interiors")
    assert len(parts) == 3
    scenes = "".join('\t&"%s": "res://scenes/regions/citadel/interiors/%s.tscn",\n' % (i[0], i[0])
                     for i in interiors)
    names = "".join('\t&"%s": %s,\n' % (i[0], gd_str(i[1])) for i in interiors)
    # The first block is SCENES, the second SCENE_NAMES.
    first = replace_block("\t# BEGIN citadel interiors" + parts[1], "citadel interiors", scenes)
    second = replace_block("\t# BEGIN citadel interiors" + parts[2], "citadel interiors", names)
    s = parts[0] + first + second
    s = replace_block(s, "citadel camp doors", "".join(
        '\t&"%s": [CITADEL, &"%s_fire", %s],\n' % (fid, fid, gd_str(name)) for fid, _, name in ALL_CAMP_DOORS))
    s = replace_block(s, "citadel stops", "".join(
        '\t&"%s": [CITADEL, &"%s_stop", %s],\n' % (sid, sid, gd_str(name)) for sid, _, _, _, name in STOPS))
    s = replace_block(s, "citadel districts", "".join(
        '\t&"%s": CITADEL,\n' % did for did in DISTRICT_IDS))
    open(p, "w").write(s)


def main():
    problems = combat_problems(COMBAT)
    if problems:
        sys.exit("combat layout breaks the doc's rules:\n  " + "\n  ".join(problems))
    lay, walk = plan()
    write_citadel(lay)
    for iid, name, did, _ in STORY + SHELLS:
        write_interior(iid, name, did)
    write_world_map(lay)
    print("walkable screens: %d, points of interest placed: %d" % (len(walk), len(lay.pois)))
    print("doors: %d, citizens: %d, caches: %d" % (len(lay.doors), len(lay.citizens), len(lay.caches)))
    kills = sum(len(g.members) for g in COMBAT)
    garlic = sum(1 for g in COMBAT for c, _ in g.members if c.startswith("g") or c == "M")
    print("combat: %d clusters, %d patrols, %d counted enemies, %d with garlic (%.0f%%)" % (
        sum(1 for g in COMBAT if g.kind == "cluster"), sum(1 for g in COMBAT if g.kind == "patrol"),
        kills, garlic, 100.0 * garlic / kills))
    for line in lay.report:
        print("  " + line)


if __name__ == "__main__":
    main()
