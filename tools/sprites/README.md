# Hero sprites

`sprite_cleanup.py` turns the AI-generated sheets in `source/` into the
game-ready strips in `res://assets/heroes/`. Godot ignores this folder
(`.gdignore`).

```bash
pip install pillow numpy scipy
cd tools/sprites
python3 sprite_cleanup.py sprites.json out/
cp out/brute/brute_*.png ../../assets/heroes/brute/      # not *_palette.png
cp out/vampire/vampire_*.png ../../assets/heroes/vampire/
```

A new animation also needs a line in `HeroSprite.ART`
(`src/entities/hero_sprite.gd`): frame count, frame width, fps, loop.
To check sizes, open `scenes/debug/sprite_preview.tscn` and press F6.
