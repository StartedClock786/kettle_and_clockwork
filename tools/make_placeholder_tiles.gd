extends SceneTree
## Generates the placeholder tileset PNG (floor + wall, 32x32 each).
## Run from the project root:
##   $GODOT_BIN --headless --path . -s tools/make_placeholder_tiles.gd
## then import once so Godot picks up the PNG:
##   $GODOT_BIN --headless --path . --import

const TILE: int = 32
const OUT_PATH: String = "res://assets/tiles/placeholder_tiles.png"


func _init() -> void:
	var img := Image.create(TILE * 2, TILE, false, Image.FORMAT_RGBA8)
	_fill_tile(img, 0, Color(0.20, 0.23, 0.27), Color(0.24, 0.28, 0.33))  # floor
	_fill_tile(img, 1, Color(0.42, 0.30, 0.22), Color(0.28, 0.19, 0.14))  # wall
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_PATH.get_base_dir()))
	var err: int = img.save_png(OUT_PATH)
	if err != OK:
		push_error("Could not save %s (error %d)" % [OUT_PATH, err])
		quit(1)
		return
	print("Wrote %s" % OUT_PATH)
	quit(0)


func _fill_tile(img: Image, column: int, base: Color, edge: Color) -> void:
	var x0: int = column * TILE
	for y: int in TILE:
		for x: int in TILE:
			var on_edge: bool = x == 0 or y == 0 or x == TILE - 1 or y == TILE - 1
			img.set_pixel(x0 + x, y, edge if on_edge else base)
