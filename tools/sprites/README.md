# Hero sprites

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

A new animation also needs a line in `HeroSprite.ART`
(`src/entities/hero_sprite.gd`): frame count, frame width, fps, loop.
To check sizes, open `scenes/debug/sprite_preview.tscn` and press F6.
