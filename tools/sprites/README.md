# Sprites and tiles

`sprite_cleanup.py` turns the AI-generated sheets in `source/` into the
game-ready strips in `res://assets/heroes/`. Godot ignores this folder
(`.gdignore`).

```bash
pip install pillow numpy scipy
cd tools/sprites
python3 sprite_cleanup.py sprites.json out/
cp out/brute/brute_*.png ../../assets/heroes/brute/      # not *_palette.png or *_x_*.png
cp out/vampire/vampire_*.png ../../assets/heroes/vampire/
```

Sprites labelled `x_...` in `sprites.json` are slices the game doesn't use
(duplicate walks, the old one-direction attacks); don't copy them. A sheet
whose sprites touch can be split at fixed x lines per row with `"cuts"`.

A new animation also needs a line in `ArtCatalog.TABLE`
(`src/data/art_catalog.gd`): frame count, frame width, fps, loop. No other
script names an art file. To check sizes, open
`scenes/debug/sprite_preview.tscn` and press F6.

Per character, `"mirror": true` writes the `_left` strips by flipping the
`_right` ones (not for the Brute: his gauntlet would change arms), and
`"folder": "enemies"` (or `people`, `props`, `fx`) writes to
`out/enemies/<name>/`.

## Ground tiles

`tile_cleanup.py` cuts a sheet of ground textures into 16 x 16 tiles in one
shared palette and refuses tiles whose edges do not meet. Its header explains
the config. Copy the atlas to `res://assets/tiles/` and list its rows in
`ArtCatalog.TILES`; look at the `_repeat.png` pictures first.

## Tests

`python3 tools/sprites/test_tools.py` (the game's test suite does not run it).
