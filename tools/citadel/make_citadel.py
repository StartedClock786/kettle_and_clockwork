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
CAMPFIRES = [  # id, position, display name
    ("citadel_wharf", (6250, 7600), "Wharf Campfire"),
    ("citadel_garrison", (6250, 4700), "Garrison Campfire"),
    ("citadel_bureau", (6250, 3600), "Bureau Campfire"),
    ("citadel_gilded", (6250, 2500), "Gilded Campfire"),
    ("citadel_outer_ward", (6250, 1550), "Outer Ward Campfire"),
]

# --- shortcuts (doc 2.1): node, flag, kind (0 funicular, 1 lift), label, path top -> bottom ---
SHORTCUTS = [
    ("GrandFunicular", "shortcut_funicular", 0, "Grand Funicular",
     [(4800, 1650), (4720, 2700), (4660, 4100), (4620, 5600), (4600, 6500)]),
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
SIGNPOSTS = [
    ("SignWharfLanding", (5480, 7490), "Up: Baker's Row. Down: the camp gate. Mill-race Steps: west."),
    ("SignBakersLanding", (5480, 5740), "Up: Garrison Steps. Down: Floodgate Wharf. Towpath Ramp: east."),
    ("SignGarrisonLanding", (5480, 4590), "Up: Bureau Terrace. Down: Baker's Row. Recruits' Stair: west."),
    ("SignBureauLanding", (5480, 3700), "Up: Gilded Heights. Down: Garrison Steps. Recruits' Stair: west."),
    ("SignGildedLanding", (5480, 2390), "Up: The Outer Ward. Down: Bureau Terrace. Tradesmen's Stair: west."),
    ("SignOuterLanding", (5480, 1440), "Up: The Keep (Tax Office). Down: Gilded Heights. Tradesmen's Stair: west."),
    ("SignKeepLanding", (6600, 450), "Down: The Outer Ward."),
    ("SignMillRace", (2700, 6380), "Mill-race Steps: up to Baker's Row."),
    ("SignCargoRamp", (9500, 6380), "Cargo Ramp: up to Baker's Row."),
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
NOTARIES = [
    ("NotaryBakersRow", "notary_bakers_row", "Notary Crumb", "bakers_row", (4550, 5850)),
    ("NotaryBureauTerrace", "notary_bureau_terrace", "Notary Quill", "bureau_terrace", (4200, 3700)),
    ("NotaryGildedHeights", "notary_gilded_heights", "Notary Gilt", "gilded_heights", (3200, 2500)),
]

# --- interiors (doc section 7): id, name, district, door position or None ---
STORY = [
    ("water_gaol", "The Water Gaol", "wharf", (3200, 6420)),
    ("toll_house", "Bridge-Keeper's Toll House", "wharf", (10450, 7250)),
    ("edmunds_bakery", "Edmund's Bakery", "bakers_row", (4550, 5720)),
    ("collateral_ward", "The Collateral Ward", "bakers_row", (4150, 5720)),
    ("the_mill", "The Mill", "bakers_row", (3460, 6060)),
    ("barracks", "The Barracks", "garrison_steps", (8200, 4600)),
    ("infirmary", "The Infirmary", "garrison_steps", (7000, 4350)),
    ("lost_and_found", "Lost & Found", "garrison_steps", (6900, 5200)),
    ("quartermasters", "The Quartermaster's", "garrison_steps", (4200, 4800)),
    ("hall_of_windows", "The Hall of Windows", "bureau_terrace", (4200, 3560)),
    ("pompington_manor", "Pompington Manor", "gilded_heights", (3600, 2620)),
    ("tax_arena", "The Tax Arena", "gilded_heights", (7600, 2420)),
    ("hall_of_smiles", "The Hall of Smiles", "gilded_heights", (6500, 1880)),
    ("castle_kitchens", "The Castle Kitchens", "outer_ward", (7000, 1100)),
    ("impound_vault", "The Impound Vault", "outer_ward", (3800, 1300)),
    ("guest_wing", "The Guest Wing", "outer_ward", (6800, 800)),
]
SHELLS = [
    ("leaky_ledger", "The Leaky Ledger", "wharf", None),
    ("eel_mongers_shack", "Eel-Monger's Shack", "wharf", None),
    ("bargees_flophouse", "The Bargee's Flophouse", "wharf", None),
    ("knot_exactly", "Knot Exactly", "wharf", None),
    ("customs_house", "The Half-Sunk Customs House", "wharf", None),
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
    "bakers_row": ["Fresh bread! Well, Tuesday's.", "Flour's up a copper again.",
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
    ("behind_the_falls", "wharf", (3200, 6360), "behind the great falls (once dry)"),
    ("under_the_stair_bridge", "wharf", (5960, 6780), "under the Stair Bridge"),
    ("funicular_trestle", "bakers_row", (4660, 5600), "on the funicular's trestles"),
    ("mill_race", "bakers_row", (2760, 6200), "in the mill-race, by the falls"),
    ("lift_a_top", "garrison_steps", (1560, 5300), "at the top of the Goods Hoist"),
    ("scaffold_trapdoor", "garrison_steps", (3460, 4460), "under the scaffold's trapdoor"),
    ("under_the_fountain", "bureau_terrace", (5760, 3520), "under Founders' Fountain"),
    ("archive_attic", "bureau_terrace", (9150, 3420), "behind the Archive, by Lift B"),
    ("lift_b_top", "gilded_heights", (8760, 3100), "at the top of the Staff Only lift"),
    ("hedge_maze_heart", "gilded_heights", (7300, 3150), "in the hedge maze's heart"),
    ("west_battlements", "outer_ward", (3360, 1000), "on the west battlements"),
    ("moat_ring", "outer_ward", (7700, 800), "in the moat ring"),
    ("tally_gears", "keep", (5980, 300), "inside the Tally's gears"),
    ("keep_cistern", "keep", (4700, 200), "in the Tally's cistern"),
]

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
    for fid, p, _ in CAMPFIRES:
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
    for _, _, _, did, p in NOTARIES:
        check(p, "notary")
        assert district_at(*p) == did
        lay.add(p)
    for p in [CAMP_GATE, TAX_GATE, TAX_CLERK, TAX_LANDMARK, GREAT_TALLY, TALLY_DOOR,
              DRAWBRIDGE, BRIDGE_KEEPER, BRIAR_SIGN]:
        lay.add(p)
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
                        lay.doors.append((iid, name, did, p))
                        lay.add(p)
                        lay.report.append("shell %s -> cell %s" % (iid, cell))
                        break
        assert not todo, "no room for shells in %s" % did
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
            lay.citizens.append(("citadel_citizen_%02d" % (seed + 1), did, wps, ln, seed, col))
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
    return lay, walk


def citizen_ok(p):
    if near_stair(p, 40):
        return False
    return all(math.dist(p, c) >= CLUSTER_CLEARANCE for c in CLUSTER_CENTRES)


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


def write_interior(iid, name, did):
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
        ("region_id", '&"%s"' % iid), ("cols", "16"), ("rows", "10")])
    sc.node("Ground", "TileMapLayer", ".", [("z_index", "-1")])
    sc.node("NameSign", "Node2D", ".", [("position", vec((256, 96))),
            ("script", "ExtResource(%s)" % sign), ("text", gd_str(name))])
    sc.node("DoorSpawn", "Marker2D", ".", [("position", vec((256, 200))),
            ("script", "ExtResource(%s)" % spawn), ("spawn_id", '&"door"')])
    sc.node("ExitGate", "Area2D", ".", [("position", vec((256, 272))),
            ("script", "ExtResource(%s)" % gate), ("target_scene", '&"citadel"'),
            ("target_spawn", '&"%s_door"' % iid), ("size", vec((64, 32))), ("label", '"Out"')])
    sc.node("PlayerRig", None, ".", [("position", vec((256, 200)))], instance=rig)
    sc.node("TuningPanel", "CanvasLayer", ".", [("script", "ExtResource(%s)" % panel)])
    sc.node("DebugOverlay", "CanvasLayer", ".", [("script", "ExtResource(%s)" % overlay)])
    path = os.path.join(ROOT, "scenes/regions/citadel/interiors/%s.tscn" % iid)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(sc.text())


def rect2i(r):
    return "Rect2i(%d, %d, %d, %d)" % r


def write_citadel(lay):
    sc = Scene()
    R = lambda k, p: sc.res(k, p)
    region = R("Script", "res://src/world/region.gd")
    rig = R("PackedScene", "res://scenes/player_rig.tscn")
    fire = R("PackedScene", "res://scenes/campfire.tscn")
    spawn = R("Script", "res://src/world/spawn_marker.gd")
    gate = R("Script", "res://src/world/region_gate.gd")
    panel = R("Script", "res://src/ui/tuning_panel.gd")
    overlay = R("Script", "res://src/ui/debug_overlay.gd")
    talk = R("Script", "res://src/quests/talkable.gd")
    district = R("Script", "res://src/world/district.gd")
    citizen = R("Script", "res://src/npcs/citizen.gd")
    stop = R("Script", "res://src/world/carriage_stop.gd")
    coach = R("Script", "res://src/npcs/coachman.gd")
    style = R("Resource", "res://src/data/carriage_style_citadel.tres")
    shortcut = R("Script", "res://src/world/travel_shortcut.gd")
    landmark = R("Script", "res://src/world/map_landmark.gd")
    clandmark = R("Script", "res://src/world/citadel_landmark.gd")
    tally = R("Script", "res://src/world/great_tally.gd")
    sign = R("Script", "res://src/world/signpost.gd")
    taxgate = R("Script", "res://src/world/tax_office_gate.gd")
    notary = R("Script", "res://src/quests/stand_in_notary.gd")
    bridge = R("Script", "res://src/world/drawbridge.gd")
    keeper = R("Script", "res://src/npcs/bridge_keeper.gd")
    cache = R("Script", "res://src/world/cache_spot.gd")
    scenery = R("Script", "res://src/world/scenery.gd")
    loot = R("Script", "res://src/economy/loot_director.gd")
    E = lambda i: "ExtResource(%s)" % i

    walk = "Array[Rect2i]([%s])" % ", ".join(rect2i(r) for r in WALKABLE)
    walls = "Array[Rect2i]([%s])" % ", ".join(rect2i(r) for r in WALL_RECTS)
    sc.node("Citadel", "Node2D", None, [
        ("y_sort_enabled", "true"), ("script", E(region)), ("region_id", '&"citadel"'),
        ("is_combat_region", "true"), ("cols", str(COLS)), ("rows", str(ROWS)),
        ("wall_rects", walls), ("walkable_rects", walk)])
    sc.node("Ground", "TileMapLayer", ".", [("z_index", "-1")])
    write_scenery(sc, E(scenery))

    sc.node("Districts", "Node2D", ".")
    for did, name, rect, tint in DISTRICTS:
        sc.node(pascal(did), "Node2D", "Districts", [
            ("script", E(district)), ("district_id", '&"%s"' % did),
            ("display_name", gd_str(name)), ("rect", "Rect2(%d, %d, %d, %d)" % rect),
            ("tint", col(tint))])

    sc.node("LootDirector", "Node2D", ".", [("y_sort_enabled", "true"), ("script", E(loot))])

    # Entrance, Keep, bridge.
    sc.node("CampGate", "Area2D", ".", [("position", vec(CAMP_GATE)), ("script", E(gate)),
            ("target_scene", '&"camp"'), ("target_spawn", '&"east_entry"'),
            ("size", vec((256, 32))), ("label", '"Camp"')])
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
            ("script", E(bridge)), ("size", vec((704, 128)))])
    sc.node("BridgeKeeper", "Area2D", ".", [("position", vec(BRIDGE_KEEPER)), ("script", E(keeper))])
    sc.node("BriarSign", "Node2D", ".", [("position", vec(BRIAR_SIGN)), ("script", E(sign)),
            ("text", gd_str("WHISPERING BRIAR — Closed for audit. Reopening soon."))])

    sc.node("Campfires", "Node2D", ".", [("y_sort_enabled", "true")])
    for fid, p, _ in CAMPFIRES:
        n = pascal(fid)
        sc.node(n, None, "Campfires", [("position", vec(p)), ("campfire_id", '&"%s"' % fid)],
                instance=fire)
        sc.node(n + "Spawn", "Marker2D", "Campfires", [("position", vec((p[0] - 50, p[1]))),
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

    sc.node("Shortcuts", "Node2D", ".")
    for node, flag, kind, label, path in SHORTCUTS:
        sc.node(node, "Node2D", "Shortcuts", [("script", E(shortcut)), ("flag_id", '&"%s"' % flag),
                ("kind", str(kind)), ("sign_text", '"Operated from above."'),
                ("label", gd_str(label))])
        pts = ", ".join("%s, %s" % (f(x), f(y)) for x, y in path)
        sc.node("Path", "Line2D", "Shortcuts/" + node, [("points", "PackedVector2Array(%s)" % pts)])

    sc.node("Landmarks", "Node2D", ".")
    for node, label, look, p in LANDMARKS:
        sc.node(node, "Node2D", "Landmarks", [("position", vec(p)), ("script", E(clandmark)),
                ("landmark_id", '&"%s"' % re.sub(r"(?<!^)(?=[A-Z])", "_", node).lower()),
                ("label", gd_str(label)), ("look", str(LOOKS[look]))])

    sc.node("Signposts", "Node2D", ".")
    for node, p, text in SIGNPOSTS:
        sc.node(node, "Node2D", "Signposts", [("position", vec(p)), ("script", E(sign)),
                ("text", gd_str(text))])

    for node, source, speaker, did, p in NOTARIES:
        sc.node(node, "Area2D", ".", [("position", vec(p)), ("script", E(notary)),
                ("stamp_source", '&"%s"' % source), ("speaker_name", gd_str(speaker)),
                ("start_title", '"%s"' % did)], groups=["temporary_stand_in"])

    sc.node("Doors", "Node2D", ".")
    for iid, name, did, p in sorted(lay.doors, key=lambda d: (DISTRICT_IDS.index(d[2]), d[0])):
        n = pascal(iid)
        sc.node(n + "Door", "Area2D", "Doors", [("position", vec(p)), ("script", E(gate)),
                ("target_scene", '&"%s"' % iid), ("target_spawn", '&"door"'),
                ("size", vec((48, 32))), ("label", gd_str(name))])
        sc.node(n + "Spawn", "Marker2D", "Doors", [("position", vec((p[0], p[1] + DOOR_SPAWN_OFFSET))),
                ("script", E(spawn)), ("spawn_id", '&"%s_door"' % iid)])

    sc.node("Caches", "Node2D", ".")
    for cid, did, p, note in lay.caches:
        sc.node(pascal(cid), "Node2D", "Caches", [("position", vec(p)), ("script", E(cache)),
                ("cache_id", '&"%s"' % cid), ("note", gd_str(note))])

    sc.node("Citizens", "Node2D", ".", [("y_sort_enabled", "true")])
    for cid, did, wps, lines, seed, c in lay.citizens:
        n = pascal(cid)
        sc.node(n, "CharacterBody2D", "Citizens", [
            ("position", vec(wps[0])), ("script", E(citizen)), ("citizen_id", '&"%s"' % cid),
            ("district_id", '&"%s"' % did),
            ("lines", "PackedStringArray(%s)" % ", ".join(gd_str(l) for l in lines)),
            ("spread_seed", str(seed)), ("body_color", col(tuple(c) + (1,)))])
        for k, w in enumerate(wps):
            sc.node("Waypoint%d" % (k + 1), "Marker2D", "Citizens/" + n,
                    [("position", vec((w[0] - wps[0][0], w[1] - wps[0][1])))])

    sc.node("PlayerRig", None, ".", [("position", vec(CAMP_GATE_SPAWN))], instance=rig)
    sc.node("TuningPanel", "CanvasLayer", ".", [("script", E(panel))])
    sc.node("DebugOverlay", "CanvasLayer", ".", [("script", E(overlay))])
    open(os.path.join(ROOT, "scenes/regions/citadel/citadel.tscn"), "w").write(sc.text())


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
    lines.append([(2800, 5700), (2800, 6200), (3200, 6280)]); lcols.append(water); widths.append(20)  # mill-race
    lines.append([(1500, 4500), (9800, 4500)]); lcols.append((0.4, 0.33, 0.22, 0.8)); widths.append(14)  # ditch
    for k in range(8):
        x = 2400 + k * 900
        lines.append([(x, 3300), (x, 3900)]); lcols.append(water); widths.append(10)  # numbered channels
    lines.append([(2900, 2200), (8600, 2200)]); lcols.append(water); widths.append(18)  # ornamental
    lines.append([(3400, 800), (8100, 800), (8100, 1750), (3400, 1750), (3400, 800)])
    lcols.append(water); widths.append(16)  # moat ring
    lines.append([(4600, 120), (6900, 120)]); lcols.append(water); widths.append(20)  # cistern
    # Small waterfalls where canals drop over a wall (different x per wall).
    for x, row in [(1200, 196), (2800, 168), (9200, 168), (7200, 123), (4100, 101), (6900, 56)]:
        lines.append([(x, row * TILE - 30), (x, row * TILE + 60)]); lcols.append(water); widths.append(22)
    # The Tally's chains beside the stair, through every tier.
    for x in (5960, 6040):
        lines.append([(x, 420), (x, 8000)]); lcols.append((0.5, 0.45, 0.35, 0.9)); widths.append(6)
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
    s = replace_block(s, "citadel campfires", "".join(
        '\t&"%s": [CITADEL, &"%s_fire", %s],\n' % (fid, fid, gd_str(name)) for fid, _, name in CAMPFIRES))
    s = replace_block(s, "citadel stops", "".join(
        '\t&"%s": [CITADEL, &"%s_stop", %s],\n' % (sid, sid, gd_str(name)) for sid, _, _, _, name in STOPS))
    s = replace_block(s, "citadel districts", "".join(
        '\t&"%s": CITADEL,\n' % did for did in DISTRICT_IDS))
    open(p, "w").write(s)


def main():
    lay, walk = plan()
    write_citadel(lay)
    for iid, name, did, _ in STORY + SHELLS:
        write_interior(iid, name, did)
    write_world_map(lay)
    print("walkable screens: %d, points of interest placed: %d" % (len(walk), len(lay.pois)))
    print("doors: %d, citizens: %d, caches: %d" % (len(lay.doors), len(lay.citizens), len(lay.caches)))
    for line in lay.report:
        print("  " + line)


if __name__ == "__main__":
    main()
