# Sprites, ground and buildings

`source/` holds the original AI-generated sheets; `source/PROMPTS.md` says how
they were made. One command turns them into the game's art in `assets/`
(Godot ignores this folder, `.gdignore`):

```bash
pip install pillow numpy scipy
python3 tools/sprites/build_art.py
```

The art is **high-res**: 2 picture px to a world px, 4 to an "art px". Every size
in the configs and in `ArtCatalog` is in art px (1 art px = 2 world px).

- `sprite_cleanup.py` with `sprites.json`: figures. Cuts a sheet into frames
  along its empty gaps (or at fixed lines, `"cuts"`), takes out a painted ground
  shadow, brings all of a character to one height, sets the feet on one line.
  `"mirror": true` makes the `_left` strips from the `_right` ones (not for the
  Brute: his gauntlet would change arms); `"folder"` is where it goes
  (`enemies`, `people`, `props`, `fx`; heroes by default). Slices named `x_...`
  or listed in `"unused"` are not copied.
- `ground_tiles.py` with `wharf_ground.json`: ground. Evens out the light and
  makes variants fit beside each other. Look at the `_repeat.png` previews.
- `leaky_ledger.py`: builds the tavern's front from pieces of `wharf_kit.png`.
- `camp_art.py`: paints a camp's fire, flame and tent, and cuts its crates and
  barrels from `wharf_kit.png`.

A new animation or material also needs its line in `src/data/art_catalog.gd`. To
check sizes, open `scenes/debug/sprite_preview.tscn` and press F6.

`wharf_props.png` and `wharf_water.png` are for later chunks of Slice 5.

## Tests

`python3 tools/sprites/test_tools.py` (the game's test suite does not run it).
