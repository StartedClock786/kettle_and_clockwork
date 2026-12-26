#!/usr/bin/env python3
"""Tests of the art scripts. Run: python3 tools/sprites/test_tools.py"""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent


def run(script, cfg, out):
    return subprocess.run([sys.executable, str(HERE / script), str(cfg), str(out)],
                          capture_output=True, text=True)


def square(seamless):
    """A 160 px texture: waves that repeat, or a ramp that does not."""
    y, x = np.mgrid[0:160, 0:160] / 160.0
    if seamless:
        v = 110 + 30 * np.sin(2 * np.pi * x) + 30 * np.cos(2 * np.pi * y)
    else:
        v = 30 + 200 * x
    return np.dstack([v, v * 0.8, v * 0.6, np.full_like(v, 255)]).astype(np.uint8)


class TileCleanup(unittest.TestCase):
    def make(self, *rows):
        """rows: lists of booleans (seamless?), one list per material."""
        self.dir = Path(self.enterContext(tempfile.TemporaryDirectory()))
        sheet = np.zeros((200 * len(rows) + 40, 200 * max(map(len, rows)) + 40, 4), np.uint8)
        for r, row in enumerate(rows):
            for c, ok in enumerate(row):
                sheet[40 + 200 * r:200 + 200 * r, 40 + 200 * c:200 + 200 * c] = square(ok)
        Image.fromarray(sheet).save(self.dir / "sheet.png")
        cfg = {"name": "t", "palette": "pal.png", "colours": 16,
               "sheets": [{"file": "sheet.png", "rows": [f"m{i}" for i in range(len(rows))]}]}
        (self.dir / "c.json").write_text(json.dumps(cfg))
        return run("tile_cleanup.py", self.dir / "c.json", self.dir / "out")

    def test_seamless_tiles_make_an_atlas_in_the_shared_palette(self):
        res = self.make([True, True], [True])
        self.assertEqual(res.returncode, 0, res.stderr)
        atlas = np.asarray(Image.open(self.dir / "out/t.png"))
        self.assertEqual(atlas.shape, (32, 32, 4))
        self.assertTrue((atlas[:16, :, 3] == 255).all() and (atlas[16:, 16:, 3] == 0).all())
        pal = np.asarray(Image.open(self.dir / "pal.png").convert("RGB")).reshape(-1, 3)
        used = np.unique(atlas[atlas[..., 3] == 255][:, :3], axis=0)
        self.assertLessEqual({tuple(c) for c in used}, {tuple(c) for c in pal})
        self.assertEqual(Image.open(self.dir / "out/t_m0_repeat.png").size, (384, 384))

    def test_a_tile_whose_edges_do_not_meet_is_refused(self):
        res = self.make([True, False])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("m0 1: left and right edges do not meet", res.stderr)
        self.assertNotIn("m0 0:", res.stderr)
        self.assertFalse((self.dir / "out/t.png").exists())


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


if __name__ == "__main__":
    unittest.main()
