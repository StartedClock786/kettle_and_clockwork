#!/usr/bin/env python3
"""Tests of the art scripts. Run: python3 tools/sprites/test_tools.py"""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

import build_art
import cat_art
import cliff_art
import digger_rich_steps
import eel_lady_art
import falls_art
import funicular_art
import quay_art
import stall_art
import ground_tiles
import heavy_rich_steps
import heavy_steps
import house_kit
import hero_poses
import dossie_art
import people_steps
import shooter_f_steps
import shooter_rich_steps
import shielded_steps
import shooter_steps
import sprite_cleanup
import vampire_steps
import walker_f_steps
import brute_steps
import whipple_wave

HERE = Path(__file__).resolve().parent


def run(script, cfg, out):
    return subprocess.run([sys.executable, str(HERE / script), str(cfg), str(out)],
                          capture_output=True, text=True)


class Ground(unittest.TestCase):
    def test_variants_meet_each_other_and_themselves(self):
        rng = np.random.default_rng(5)
        tiles = [rng.normal(120, 30, (96, 96, 3)).astype(np.float32) for _ in range(3)]
        base, m = ground_tiles.repeating(tiles[0]), ground_tiles.rim_mask(96, 0.22)
        done = [t * m + base * (1 - m) for t in tiles]
        for t in done:      # every variant has the shared texture's rim
            for a, b in ((t[0], base[0]), (t[-1], base[-1]), (t[:, 0], base[:, 0]), (t[:, -1], base[:, -1])):
                np.testing.assert_allclose(a, b, atol=0.01)
        # and that one repeats: its rim is the unbroken middle of the picture.
        np.testing.assert_allclose(base[0], np.roll(tiles[0], 48, 1)[48], atol=0.01)
        np.testing.assert_allclose(base[-1], np.roll(tiles[0], 48, 1)[47], atol=0.01)


class Falls(unittest.TestCase):
    def test_the_water_repeats_from_top_to_bottom(self):
        rng = np.random.default_rng(2)
        img = Image.fromarray(rng.integers(0, 255, (100, 20, 3), np.uint8))
        out = np.array(falls_art.repeating(img, 20))
        self.assertEqual(len(out), 80)
        # The row after the last one is the first.
        np.testing.assert_array_equal(out[0], np.array(img)[80])
        np.testing.assert_array_equal(out[-1], np.array(img)[79])

    def test_the_bars_have_holes_and_the_basin_a_way_out(self):
        rock, water = falls_art.build(Image.new("RGB", (256, 256), (30, 50, 60)))
        size = {name: picture.size for name, picture in rock.items()}
        self.assertEqual(set(size.values()), {falls_art.FRAME})
        bars = np.array(rock["great_falls_bars"])[..., 3]
        row = bars[250, 440:590]                        # across the door
        self.assertGreater((row > 200).sum(), 40)
        self.assertGreater((row == 0).sum(), 60)
        self.assertEqual(bars[348:].max(), 0)           # nothing before their foot
        face = np.array(rock["great_falls_rock"])[..., 3]
        self.assertEqual(face[400, 512], 0)             # the pool
        self.assertEqual(face[230, 512], 255)
        self.assertEqual(water["falls_trickles"].width % 3, 0)


class Cliff(unittest.TestCase):
    def test_stretches_are_rock_from_edge_to_edge_and_gates_are_open(self):
        props, tiles = cliff_art.build()
        for name in ("cliff_plain", "cliff_tall", "cliff_ledge", "cliff_wet", "cliff_timber"):
            a = np.array(tiles[name])[..., 3]
            self.assertEqual(a.shape, (cliff_art.HIGH, cliff_art.BLOCK))
            self.assertGreater(a[60:340, cliff_art.SOFT:].min(), 200, name)
        for name, spec in cliff_art.SPECS.items():
            a = np.array(props["gate_" + name])[..., 3]
            line = spec["rise"] * 2 + cliff_art.HIGH
            middle = a.shape[1] // 2
            self.assertLess(a[line - 120, middle], 10, name)            # through the arch
            self.assertGreater(a[line - 120, middle - 150], 200, name)  # the stone beside it
            self.assertGreaterEqual(tiles["steps_" + name].width, 180)


class HighRes(unittest.TestCase):
    def test_the_shadow_goes_and_the_boots_keep_their_outline(self):
        spr = np.zeros((200, 100, 4), np.uint8)
        y, x = np.mgrid[0:200, 0:100]
        spr[((x - 50) / 48) ** 2 + ((y - 188) / 11) ** 2 <= 1] = (20, 20, 30, 255)
        for left in (30, 56):
            spr[20:192, left - 2:left + 16] = (22, 20, 30, 255)
            spr[20:190, left:left + 14] = (150, 90, 60, 255)
        out = sprite_cleanup.remove_shadow(spr)
        self.assertEqual(out[188, 5, 3], 0)            # beside the boots
        self.assertEqual(out[188, 50, 3], 0)           # between them
        self.assertEqual(out[185, 35, 3], 255)
        self.assertEqual(out[185, 29, 3], 255)         # the outline
        self.assertEqual(out[100, 29, 3], 255)

    def test_shrinking_keeps_soft_edges_and_no_dark_fringe(self):
        spr = np.zeros((64, 64, 4), np.uint8)
        spr[10:51, 10:51] = (200, 100, 50, 255)
        out = sprite_cleanup.shrink_soft(spr, 2.5)
        soft = (out[..., 3] > 60) & (out[..., 3] < 250)
        self.assertTrue(soft.any())
        self.assertLess(np.abs(out[soft][:, :3].astype(int) - (200, 100, 50)).max(), 8)


class SpriteCleanup(unittest.TestCase):
    def make(self, rows):
        d = Path(self.enterContext(tempfile.TemporaryDirectory()))
        sheet = np.zeros((300 * len(rows), 400, 4), np.uint8)
        for r in range(len(rows)):
            for c in range(2):  # a body with a mark on its right side
                x, y = 60 + 180 * c, 40 + 300 * r
                sheet[y:y + 200, x:x + 80] = (120, 90, 60, 255)
                sheet[y + 40 + 40 * c:y + 70 + 40 * c, x + 50:x + 80] = (220, 40, 40, 255)
        Image.fromarray(sheet).save(d / "s.png")
        cfg = {"characters": [{"name": "w", "folder": "enemies", "mirror": True,
               "target_height": 44, "frame": [64, 64], "attack_frame": [96, 64],
               "fx_frame": [16, 16], "anchor_y": 60,
               "sheets": [{"file": "s.png", "remove_shadow": False, "rows": rows}]}]}
        (d / "c.json").write_text(json.dumps(cfg))
        return d, run("sprite_cleanup.py", d / "c.json", d / "out")

    def test_mirror_flips_each_frame_in_place_and_the_folder_is_used(self):
        d, res = self.make(["walk_right"])
        self.assertEqual(res.returncode, 0, res.stderr)
        right = np.asarray(Image.open(d / "out/enemies/w/w_walk_right.png"))
        left = np.asarray(Image.open(d / "out/enemies/w/w_walk_left.png"))
        self.assertEqual(right.shape, (64, 128, 4))
        for i in range(2):
            f = slice(64 * i, 64 * (i + 1))
            np.testing.assert_array_equal(left[:, f], right[:, f][:, ::-1])
        self.assertFalse(np.array_equal(left, right))

    def test_a_drawn_left_is_never_overwritten(self):
        _, res = self.make(["walk_right", "walk_left"])
        self.assertIn("walk_left is drawn", res.stderr)


class HeroPoses(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        made = hero_poses.make(hero_poses.SOURCE)
        for name in hero_poses.SHEETS:
            with Image.open(hero_poses.SOURCE / name) as there:
                self.assertEqual(there.size, made[name].size, name)
                d = np.abs(np.asarray(there).astype(int) - np.asarray(made[name]).astype(int))
                self.assertLess(d.mean(), 0.5, name)

    def test_her_shadow_goes_and_a_boot_as_dark_as_it_stays(self):
        a = np.zeros((120, 120, 4), np.uint8)
        y, x = np.mgrid[0:120, 0:120]
        a[((x - 60) / 50) ** 2 + ((y - 106) / 9) ** 2 <= 1] = (36, 32, 44, 255)
        a[10:110, 48:72] = (8, 4, 10, 255)           # the outline
        a[12:108, 50:70] = (38, 34, 42, 255)         # the boot
        out = np.asarray(hero_poses.off_the_ground(Image.fromarray(a)))
        self.assertEqual(out[106, 20, 3], 0)
        self.assertEqual(out[106, 100, 3], 0)
        self.assertEqual(out[106, 60, 3], 255)
        self.assertEqual(out[109, 60, 3], 255)


class WhippleWave(unittest.TestCase):
    def test_the_sheet_in_source_is_what_the_script_makes(self):
        painted = np.array(Image.open(whipple_wave.SOURCE / "whipple_painted.png").convert("RGBA"))
        made = whipple_wave.make(painted)
        np.testing.assert_array_equal(
            made, np.array(Image.open(whipple_wave.SOURCE / "whipple.png")))

    def test_only_the_arm_moves_and_each_swing_goes_its_own_way(self):
        painted = np.array(Image.open(whipple_wave.SOURCE / "whipple_painted.png").convert("RGBA"))
        x0, y0, x1, y1 = whipple_wave.WAVE
        still = painted[y0:y1, x0:x1]
        ends = []
        for degrees in whipple_wave.SWINGS:
            out = whipple_wave.swing(painted, degrees)
            same = np.ones(still.shape[:2], bool)
            same[:whipple_wave.ARM[1] - y0, whipple_wave.ARM[0] - x0:] = False
            seen = still[..., 3] > 0
            np.testing.assert_allclose(out[same & seen].astype(int), still[same & seen], atol=1)
            ends.append(np.where((out[..., 3] > 127).any(0))[0][-1])
        rest = np.where((still[..., 3] > 127).any(0))[0][-1]
        self.assertLess(ends[0], rest)
        self.assertGreater(ends[1], rest)


class WalkerFSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, repair in walker_f_steps.REPAIRS.items():
            painted = np.array(Image.open(walker_f_steps.SOURCE / f"{name}_painted.png").convert("RGBA"))
            np.testing.assert_array_equal(
                repair(painted), np.array(Image.open(walker_f_steps.SOURCE / f"{name}.png")), name)


class ShooterSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name in shooter_steps.REPAIRS:
            with Image.open(shooter_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(shooter_steps.made(name), np.asarray(there), name)


class ShooterRichSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, made in shooter_rich_steps.walks().items():
            with Image.open(shooter_rich_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(made, np.asarray(there), name)


class ShooterFSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, made in shooter_f_steps.walks().items():
            with Image.open(shooter_f_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_allclose(made.astype(int), np.asarray(there).astype(int), atol=1, err_msg=name)

    def test_a_foot_on_the_ground_moves_back_as_fast_as_the_ground(self):
        steps = [i / 100 for i in range(8, 36)]
        for a, b in zip(steps, steps[1:]):
            self.assertAlmostEqual(shooter_f_steps.ankle(a)[0] - shooter_f_steps.ankle(b)[0],
                                   shooter_f_steps.TRAVEL * (b - a), 6)


class HeavySteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name in heavy_steps.REPAIRS:
            with Image.open(heavy_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(heavy_steps.made(name), np.asarray(there), name)


class HeavyRichSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name in heavy_rich_steps.REPAIRS:
            with Image.open(heavy_rich_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(heavy_rich_steps.made(name), np.asarray(there), name)


class DiggerRichSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name in digger_rich_steps.REPAIRS:
            with Image.open(digger_rich_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(digger_rich_steps.made(name), np.asarray(there), name)


class ShieldedSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name in shielded_steps.REPAIRS:
            with Image.open(shielded_steps.SOURCE / f"{name}.png") as there:
                np.testing.assert_array_equal(shielded_steps.made(name), np.asarray(there), name)


class PeopleSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, rows in people_steps.REPAIRS.items():
            painted = np.array(Image.open(people_steps.SOURCE / f"{name}_painted.png").convert("RGBA"))
            made = people_steps.repair(painted, rows)
            np.testing.assert_array_equal(
                made, np.array(Image.open(people_steps.SOURCE / f"{name}.png")), name)


class Dossie(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, sheet in dossie_art.sheets().items():
            np.testing.assert_array_equal(
                sheet, np.array(Image.open(dossie_art.SOURCE / f"{name}.png")), name)

    def test_the_wheel_turns_and_nothing_else_of_her_moves(self):
        sheet = dossie_art.sheets()["dossie_roll"].astype(int)
        for row, (_stands, hub) in dossie_art.HUBS.items():
            wheel = dossie_art.reach(hub) <= dossie_art.CLEAR + 1
            pictures = [dossie_art.cell(sheet, row, i) for i in (2, 3, 4)]
            for a, b in ((0, 1), (1, 2), (2, 0)):
                apart = np.abs(pictures[a] - pictures[b]).mean(2)
                self.assertGreater(apart[wheel].mean(), 8, row)
                self.assertEqual(apart[~wheel].max(), 0, row)

    def test_only_her_flag_turns_black(self):
        made = dossie_art.sheets()
        plain, truth = made["dossie_roll"][:, :dossie_art.CELL], made["dossie_truth"]
        changed = (plain != truth).any(2)
        self.assertTrue(dossie_art.reds(plain)[changed].mean() > 0.6)
        for row in range(4):
            cell = changed[row * dossie_art.CELL:(row + 1) * dossie_art.CELL]
            self.assertGreater(cell.sum(), 500)
            self.assertFalse(cell[100:].any())


class VampireSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for direction in vampire_steps.DIRECTIONS:
            with Image.open(vampire_steps.SOURCE / f"vampire_walk_{direction}_6.png") as there:
                np.testing.assert_array_equal(
                    np.asarray(vampire_steps.repaired(direction)), np.asarray(there), direction)

    def test_her_head_keeps_still_and_her_arms_swing_evenly(self):
        """Both twitched with every step (user, 29 Dec 2026). An arm goes back the way
        it came: pictures 2 and 6 have it in one place, and so have 3 and 5."""
        front = [(105, 45, 150, 85), (80, 125, 102, 168), (154, 125, 180, 168)]
        boxes = {"down": front, "up": front,
                 "right": [(122, 45, 160, 85), (102, 125, 120, 160), (145, 115, 172, 158)],
                 "left": [(95, 45, 135, 85), (138, 125, 158, 160), (76, 115, 108, 158)]}
        for direction, (head, *arms) in boxes.items():
            with Image.open(HERE.parents[1] / f"assets/heroes/vampire/vampire_walk_{direction}.png") as im:
                strip = np.asarray(im).astype(int)

            def apart(a, b, box):
                x0, y0, x1, y1 = box
                return np.abs(strip[y0:y1, (a - 1) * 256 + x0:(a - 1) * 256 + x1]
                              - strip[y0:y1, (b - 1) * 256 + x0:(b - 1) * 256 + x1]).mean()
            for picture in range(2, 7):
                self.assertLess(apart(1, picture, head), 1, f"{direction}, head, {picture}")
            for arm in arms:
                self.assertLess(apart(2, 6, arm), 5, direction)
                self.assertLess(apart(3, 5, arm), 5, direction)
                self.assertGreater(apart(1, 4, arm), 4, direction)


class BruteSteps(unittest.TestCase):
    def test_the_sheets_in_source_are_what_the_script_makes(self):
        for name, picture in brute_steps.made().items():
            with Image.open(brute_steps.SOURCE / name) as there:
                np.testing.assert_array_equal(np.asarray(picture), np.asarray(there), name)


class Strips(unittest.TestCase):
    def test_a_strip_repeats_without_a_seam(self):
        cfg = json.loads((HERE / "wharf_ground.json").read_text())
        for spec in cfg["strips"]:
            if "file" not in spec or "steps" in spec:
                continue
            rgba = np.asarray(Image.open(HERE / spec["file"]).convert("RGBA"))
            band = ground_tiles.strip(rgba, dict(spec, turn=0)).astype(int)
            joint = np.abs(band[:, 0, :3] - band[:, -1, :3]).mean()
            inside = np.abs(band[:, 1:, :3] - band[:, :-1, :3]).mean((0, 2))
            self.assertLess(joint, max(12, np.percentile(inside, 98)), spec["name"])

    def test_the_rivers_textures_repeat(self):
        for name, img in ground_tiles.rivers(HERE / "wharf_ground.json").items():
            if name == "river_things":
                continue
            a = np.asarray(img).astype(int)
            # The bank runs on sideways only.
            for b in (a,) if name == "river_bank" else (a, a.swapaxes(0, 1)):
                joint = np.abs(b[:, 0] - b[:, -1]).mean()
                inside = np.abs(b[:, 1:] - b[:, :-1]).mean((0, 2))
                self.assertLess(joint, inside.max() * 1.5, name)


class Stall(unittest.TestCase):
    def test_the_stall_in_its_three_states(self):
        made = stall_art.states()["eel_stall"]
        self.assertEqual(list(made), ["open", "rich", "shut"])
        mid, head = stall_art.FRAME[0] // 2, stall_art.FOOT - 2 * 108  # the mud kid behind it
        for state, picture in made.items():
            art = np.asarray(picture)
            self.assertEqual(picture.size, stall_art.FRAME)
            self.assertFalse(art[stall_art.FOOT:, :, 3].any(), state)  # it stands on its foot
            # The counter has no gap, and between it and the awning one sees him.
            counter = art[stall_art.FOOT - 60:stall_art.FOOT - 6, mid - 130:mid + 130, 3]
            self.assertGreater(counter.min(), 240, state)
            self.assertEqual(art[head:head + 90, mid - 30:mid + 30, 3].max(), 0, state)


class Houses(unittest.TestCase):
    def test_every_recipe_uses_known_blocks_and_builds_a_house_of_its_size(self):
        kit = house_kit.Kit()
        for name, house in kit.cfg["houses"].items():
            if "stack" in house:
                continue
            for block in sum(house["walls"], []):
                self.assertIn(block, kit.blocks, name)
            for block in house["roof"]:
                self.assertIn(block.rstrip("~"), kit.roofs, name)
            for item in house["on"]:
                self.assertTrue(item[0] in kit.pieces or item[0] in kit.roofs, item[0])
            picture = np.asarray(kit.build(name))
            self.assertEqual((picture.shape[1], picture.shape[0]), kit.size(name))
            if house.get("tilt"):
                continue
            # No gap between two blocks.
            middle = picture[-kit.block // 2, kit.inset + 4:-kit.inset - 4, 3]
            self.assertGreater(middle.min(), 250, name)

    def test_the_ridge_runs_on_from_one_roof_block_to_the_next(self):
        kit = house_kit.Kit()
        for name, house in kit.cfg["houses"].items():
            if not house.get("roof"):
                continue
            wide, high = kit.size(name)
            size = kit.block
            roof = np.asarray(kit._whole_roof(house["roof"], wide, high))
            for x in range(size, wide, size):
                left, right = house_kit.ridge(roof[:, x - 12:x - 4]), house_kit.ridge(roof[:, x + 4:x + 12])
                self.assertLessEqual(abs(left - right), 2, (name, x))

    def test_a_house_in_another_state_has_its_size_and_its_door(self):
        kit = house_kit.Kit()
        states = house_kit.states()
        self.assertEqual(list(states["eel_mongers_shack_front"]), ["mended", "nice"])
        for name, house in kit.cfg["houses"].items():
            if "of" not in house:
                continue
            plain = kit.cfg["houses"][house["of"][0]]
            self.assertEqual(kit.size(name), kit.size(house["of"][0]))
            # Mended, she keeps her walls; the proper little house of stage 5 has new ones.
            if house["of"][1] != "nice":
                self.assertEqual(house["walls"], plain["walls"])
            door = lambda h: [p[1:] for p in h["on"] if p[0].startswith("door")]  # its place, not its look
            self.assertEqual(door(house), door(plain))
            self.assertFalse(np.array_equal(np.asarray(kit.build(name)), np.asarray(kit.build(house["of"][0]))))

    def test_the_net_rack_is_whole_and_empty(self):
        rack = np.asarray(house_kit.Kit().thing("net_rack"))[..., 3] > 128
        self.assertTrue(rack[14, 10:182].all(), "a gap in the beam")
        for post in (16, 176):
            self.assertTrue(rack[30:172, post].all(), "a gap in a post")
        self.assertFalse(rack[176:].any(), "below its foot")
        self.assertFalse(rack[:, 0].any() or rack[:, -1].any(), "cut off")
        self.assertFalse(rack[40:172, 40:152].any(), "the net is a picture of its own")

    def test_the_doors_are_as_tall_as_the_brute(self):
        # He is 91 world px tall; one picture px is half a world px.
        kit = house_kit.Kit()
        for name in ("leaky_ledger", "bargees_flophouse", "eel_mongers_shack", "knot_exactly", "customs_house",
                     "toll_house_ground"):
            door = next(p for p in kit.cfg["houses"][name]["on"] if p[0].startswith("door"))
            art = kit.pieces[door[0]]
            high = art.shape[0] / art.shape[1] * door[3] * house_kit.BLOCK / 100
            self.assertGreaterEqual(high / 2, 90, name)


    def test_the_toll_house_falls_into_four_storeys_and_a_roof_that_make_the_whole(self):
        kit = house_kit.Kit()
        whole = kit.build("toll_house")
        walls, roof = kit.storeys("toll_house")
        self.assertEqual([w.size for w in walls], [(576, 192)] + [(512, 128)] * 3)
        self.assertEqual(sum(w.height for w in walls) + 128, whole.height)
        # Below the shadow of the eaves, the pieces are the same pixels.
        foot, picture = whole.height, np.asarray(whole)
        for wall in walls:
            x = (whole.width - wall.width) // 2
            part = picture[foot - wall.height:foot, x:x + wall.width]
            self.assertTrue(np.array_equal(part[40:], np.asarray(wall)[40:]))
            foot -= wall.height


class EelLadyArt(unittest.TestCase):
    def test_the_eel_in_source_is_what_the_script_makes(self):
        painted = np.array(Image.open(eel_lady_art.SOURCE / "fish_eel_painted.png").convert("RGBA"))
        made = eel_lady_art.repair_eel(painted)
        np.testing.assert_array_equal(made, np.array(Image.open(eel_lady_art.SOURCE / "fish_eel.png")))
        self.assertGreater(made[made[..., 3] == 255][:, :3].mean(),
                           1.3 * painted[painted[..., 3] == 255][:, :3].mean())

    def test_the_net_sheet_in_source_is_what_the_script_makes(self):
        painted = np.array(Image.open(eel_lady_art.SOURCE / "eel_seller_net_painted.png").convert("RGBA"))
        np.testing.assert_array_equal(eel_lady_art.part_net(painted),
                                      np.array(Image.open(eel_lady_art.SOURCE / "eel_seller_net.png")))

    def test_the_basket_she_sets_down_is_as_wide_as_the_one_on_her_head(self):
        painted = np.array(Image.open(eel_lady_art.SOURCE / "eel_seller_basket_painted.png").convert("RGBA"))
        sheet, fronts = eel_lady_art.set_down(painted)
        np.testing.assert_array_equal(sheet, np.array(Image.open(eel_lady_art.SOURCE / "eel_seller_basket.png")))
        self.assertEqual(len(fronts), 5)
        # The last picture, without the basket, stays as painted.
        np.testing.assert_array_equal(sheet[430:, 850:], painted[430:, 850:])
        people = eel_lady_art.SOURCE.parents[2] / "assets" / "people" / "eel_seller_basket"
        for i, strip in enumerate(eel_lady_art.set_strips().values()):
            front = np.asarray(strip)[..., 3] > 127
            wide = np.where(front[-60:].any(0))[0]
            self.assertGreaterEqual(wide[-1] - wide[0] + 1, eel_lady_art.HEAD_BASKET - 3)
            # It lies on her own picture, pixel for pixel.
            whole = np.asarray(Image.open(people / f"eel_seller_basket_set_{i + 1}.png"))
            foot = eel_lady_art.FEET - eel_lady_art.SET_LOW[i]
            up = eel_lady_art.SET_RIM_HIGH
            part = np.pad(whole, ((up, 0), (0, 0), (0, 0)))[foot:foot + up]
            d = np.abs(part.astype(int) - np.asarray(strip).astype(int))[front]
            self.assertLess(d.mean(), 16, i)  # to half a picture px

    def test_with_the_net_she_is_as_tall_as_without_it(self):
        people = eel_lady_art.SOURCE.parents[2] / "assets" / "people"

        def height(path):
            rows = np.where((np.asarray(Image.open(people / path))[..., 3] > 127).any(1))[0]
            return rows[-1] - rows[0] + 1
        self.assertAlmostEqual(height("eel_seller_net/eel_seller_net_idle.png"), 176, delta=2)
        self.assertAlmostEqual(height("eel_seller_net/eel_seller_net_idle.png"),
                               height("eel_seller_catch/eel_seller_catch_idle.png"), delta=2)

    def test_the_eel_swims_left_as_it_swims_right(self):
        strips = eel_lady_art.fish("fish_eel")
        right, left = np.asarray(strips["right"]), np.asarray(strips["left"])
        for i in range(3):
            a, b = right[:, i * 128:(i + 1) * 128], left[:, i * 128:(i + 1) * 128][:, ::-1]
            self.assertLess(np.abs(a.astype(int) - b.astype(int)).mean(), 6.0)

    def test_she_is_the_same_size_on_every_sheet(self):
        people = HERE.parents[1] / "assets" / "people"
        def frame(name):
            return np.asarray(Image.open(people / name).convert("RGBA"))[:, :256]
        def height(a):
            rows = np.where((a[..., 3] > 127).any(1))[0]
            return rows[-1] + 1 - rows[0]
        for way in eel_lady_art.WAYS:
            old = frame(f"citizen_eel_seller/citizen_eel_seller_walk_{way}.png")
            new = frame(f"eel_seller_empty/eel_seller_empty_walk_{way}.png")
            # Under the basket, picture for picture.
            self.assertLess(np.abs(old[70:].astype(int) - new[70:].astype(int)).mean(), 8.0, way)
        self.assertAlmostEqual(height(frame("eel_seller_catch/eel_seller_catch_idle.png")), 176, delta=2)

    def test_with_her_hands_in_the_water_she_is_the_same_woman(self):
        folder = HERE.parents[1] / "assets" / "people" / "eel_seller_catch"

        def scarf(name):
            a = np.asarray(Image.open(folder / f"eel_seller_catch_{name}.png")).astype(int)
            rows = np.where(((a[..., 3] > 200) & (a[..., 2] > a[..., 0] * 1.25) & (a[..., 2] > 70)).any(1))[0]
            return rows[-1] - rows[0]
        for name in ("dip", "snatch", "rise"):
            self.assertAlmostEqual(scarf(name), scarf("idle"), delta=4)

    def test_a_held_fish_is_as_long_as_the_swimming_one_and_hangs_from_one_place(self):
        for name, long in eel_lady_art.FISH.items():
            strip = np.asarray(eel_lady_art.held(name))[..., 3] > 127
            rows = np.where(strip[:, :128].any(1))[0]
            self.assertAlmostEqual(rows[-1] + 1 - rows[0], long, delta=2)
            x, y = eel_lady_art.GRIP_AT
            for i in range(3):
                cols = np.where(strip[y, i * 128:(i + 1) * 128])[0]
                self.assertAlmostEqual((cols[0] + cols[-1] + 1) / 2, x, delta=2)

    def test_the_rim_is_the_front_of_the_basket_on_her_head(self):
        props = HERE.parents[1] / "assets"
        for way in eel_lady_art.WAYS:
            walk = np.asarray(Image.open(props / f"people/eel_seller_empty/eel_seller_empty_walk_{way}.png"))
            rim = np.asarray(Image.open(props / f"props/eel_seller_rim/eel_seller_rim_walk_{way}.png"))
            seen = rim[..., 3] > 0
            np.testing.assert_array_equal(rim[seen], walk[seen])
            for i in range(4):
                _, top = eel_lady_art.basket_spot(walk[:, i * 256:(i + 1) * 256])
                rows = np.where(seen[:, i * 256:(i + 1) * 256].any(1))[0]
                self.assertGreater(rows[0], top + 5)
                self.assertLess(rows[-1], top + eel_lady_art.BASKET_DOWN)


class CatArt(unittest.TestCase):
    def test_the_walk_in_source_is_what_the_script_makes(self):
        painted = np.array(Image.open(HERE / "source" / "cat_walk_painted.png").convert("RGBA"))
        np.testing.assert_array_equal(cat_art.repair(painted), np.asarray(Image.open(HERE / "source" / "cat_walk.png")))

    def test_the_two_strides_differ_only_in_which_legs_are_in_the_shade(self):
        sheet = np.asarray(Image.open(HERE / "source" / "cat_walk.png")).astype(int)
        one, other = (sheet[576:864, i * 288:(i + 1) * 288] for i in (1, 2))
        np.testing.assert_array_equal(one[..., 3], other[..., 3])
        np.testing.assert_array_equal(one[:cat_art.LEGS_FROM], other[:cat_art.LEGS_FROM])
        apart = np.abs(one - other)[cat_art.LEGS_FROM + 20:].max(2) > 20
        self.assertGreater(apart.sum(), 2000)

    def test_a_coat_changes_the_fur_and_keeps_shape_and_eyes(self):
        animals = HERE.parents[1] / "assets" / "animals"
        grey = np.asarray(Image.open(animals / "cat_grey" / "cat_grey_walk_down.png")).astype(int)
        colour = grey[..., :3].max(2) - grey[..., :3].min(2)
        eyes = (grey[..., 3] > 200) & (colour > cat_art.NOT_FUR)
        fur = (grey[..., 3] > 200) & (colour < cat_art.FUR) & (grey[..., :3].max(2) > 90)
        self.assertGreater(eyes.sum(), 20)
        for name in cat_art.COATS:
            cat = np.asarray(Image.open(animals / name / f"{name}_walk_down.png")).astype(int)
            np.testing.assert_array_equal(cat[..., 3], grey[..., 3])
            np.testing.assert_array_equal(cat[eyes], grey[eyes])
            self.assertGreater(np.abs(cat - grey)[fur].max(1).mean(), 25, name)


class GullArt(unittest.TestCase):
    def test_its_body_stays_where_it_is_while_the_wings_beat(self):
        gull = HERE.parents[1] / "assets" / "animals" / "gull"
        fly = np.asarray(Image.open(gull / "gull_fly.png")).astype(int)

        def beak(img):
            """The middle of the beak: the yellow on the right."""
            yellow = (img[..., 3] > 200) & (img[..., 0] - img[..., 2] > 90)
            yellow[:, :60] = False
            ys, xs = np.where(yellow)
            return xs.mean(), ys.mean()
        one, two = beak(fly[:, :96]), beak(fly[:, 96:])
        self.assertAlmostEqual(one[0], two[0], delta=2)
        self.assertAlmostEqual(one[1], two[1], delta=2)
        # Nothing is cut off at the edge of a picture.
        for name in ("idle", "cry", "fly"):
            strip = np.asarray(Image.open(gull / f"gull_{name}.png"))[..., 3]
            for x in range(0, strip.shape[1], 96):
                cell = strip[:, x:x + 96] > 127
                self.assertFalse(cell[[0, -1]].any() or cell[:, [0, -1]].any(), name)


class Funicular(unittest.TestCase):
    def test_the_track_repeats_and_the_wheels_stand_on_its_rails(self):
        track = np.asarray(funicular_art.track()).astype(int)
        # It begins in a gap between two sleepers, where only the rails are solid,
        # and ends with a whole sleeper.
        solid = np.where(track[0, :, 3] > 127)[0]
        rails = [r.mean() - track.shape[1] / 2 for r in np.split(solid, np.where(np.diff(solid) > 3)[0] + 1)]
        self.assertEqual(len(rails), 3)
        self.assertGreater((track[-1, :, 3] > 127).mean(), 0.9)
        car = np.asarray(funicular_art.props()["funicular_car"])
        foot = np.where(car[funicular_art.CAR_FRAME[2] * 4 - 6, :, 3] > 127)[0] - car.shape[1] / 2
        self.assertLess(abs(foot[foot < 0].mean() - rails[0]), 8)
        self.assertLess(abs(foot[foot > 0].mean() - rails[-1]), 8)

    def test_the_trestle_has_one_storey_and_is_open_between_its_timbers(self):
        w, h, feet = (n * 4 for n in funicular_art.TRESTLE_FRAME)
        trestle = np.asarray(funicular_art.props()["funicular_trestle"])
        self.assertEqual(trestle.shape[:2], (h, w))
        top = np.where((trestle[..., 3] > 127).any(1))[0][0]
        self.assertEqual((feet - top) // 2, 155)  # FunicularArt.HEIGHT
        self.assertEqual(trestle[top + 80, w // 2, 3], 0)


class Quay(unittest.TestCase):
    def test_the_chains_repeat(self):
        for name in ("tally_chain", "iron_chain"):
            chain = np.asarray(quay_art.tiles()[name]).astype(int)
            # The step from its last row to its first is no bigger than those inside it.
            steps = np.abs(np.diff(chain, axis=0)).mean((1, 2))
            self.assertLess(np.abs(chain[0] - chain[-1]).mean(), steps.max() * 1.3, name)

    def test_the_drawbridges_floor_and_front_have_no_gaps_and_the_same_length(self):
        tiles = quay_art.tiles()
        for name, rows in (("drawbridge_deck", slice(20, 240)), ("drawbridge_front", slice(12, 44))):
            alpha = np.asarray(tiles[name])[..., 3]
            self.assertEqual(alpha.shape[1], 2 * 704, name)  # Drawbridge.size, 2 px to a world px
            self.assertTrue((alpha[rows] > 200).all(), name)

    def test_the_crates_front_hides_only_its_lower_part(self):
        crate = quay_art.hoist_crate()
        whole, front = (np.asarray(crate[k])[..., 3] > 127 for k in ("idle", "front"))
        self.assertFalse((front & ~whole).any())
        first = lambda a: np.where(a.any(1))[0][0]
        self.assertGreater(first(front), first(whole) + 20)
        np.testing.assert_array_equal(whole[-60:], front[-60:])

    def test_every_pile_stands_whole_in_its_frame(self):
        things = json.loads((HERE / "houses.json").read_text())["things"]
        kit = house_kit.Kit()
        for name in things:
            alpha = np.asarray(kit.thing(name))[..., 3] > 60
            self.assertFalse(alpha[0].any() or alpha[:, 0].any() or alpha[:, -1].any(), name)


class BuildArt(unittest.TestCase):
    def test_it_makes_the_art_that_is_in_the_game(self):
        with tempfile.TemporaryDirectory() as tmp:
            build_art.build(HERE, Path(tmp) / "assets", Path(tmp) / "out")
            game = HERE.parents[1] / "assets"
            made = sorted((Path(tmp) / "assets").rglob("*.png"))
            self.assertGreater(len(made), 35)
            for p in made:
                with Image.open(p) as a, Image.open(game / p.relative_to(Path(tmp) / "assets")) as b:
                    self.assertEqual(a.size, b.size, p.name)
                    d = np.abs(np.asarray(a).astype(int) - np.asarray(b).astype(int))
                    self.assertLess(d.mean(), 0.5, p.name)

    def test_a_waiting_sheet_is_left_out_until_it_is_there(self):
        characters = json.loads((HERE / "sprites.json").read_text())["characters"]
        # Every wired sheet is painted now; two of them stand in for the next ones.
        self.assertEqual([c["name"] for c in characters if c.get("waiting")], [])
        waiting = [dict(c, waiting=True) for c in characters
                   if c["name"] in ("citizen_queuer", "citizen_market_shopper")]
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "source").mkdir()
            (Path(tmp) / "source" / "citizen_queuer.png").touch()
            left = [c["name"] for c in sprite_cleanup.drawn(waiting, tmp)]
            self.assertEqual(left, ["citizen_queuer"])

    def test_a_missing_image_stops_it_before_anything_is_written(self):
        with tempfile.TemporaryDirectory() as tmp:
            here = Path(tmp) / "sprites"
            (here / "source").mkdir(parents=True)
            shutil.copy(HERE / "sprites.json", here)
            with self.assertRaises(SystemExit) as stop:
                build_art.build(here, Path(tmp) / "assets", Path(tmp) / "out")
            self.assertIn("walker_attack.png", str(stop.exception))
            self.assertFalse((Path(tmp) / "assets").exists())


if __name__ == "__main__":
    unittest.main()
