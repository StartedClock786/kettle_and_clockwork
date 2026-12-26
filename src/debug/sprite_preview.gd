extends Node2D
## Art check: plays every [ArtCatalog] animation side by side on a 32 px floor grid,
## at the same 2x scale the game uses, so sizes can be judged against tiles.
## Open scenes/debug/sprite_preview.tscn and press F6. Not part of the game.
## Starts zoomed out to show everything; Z toggles the game's real zoom, and
## the arrow keys pan.

const CELL: Vector2 = Vector2(200.0, 176.0)
const PER_ROW: int = 9
const ORIGIN: Vector2 = Vector2(112.0, 140.0)
const PAN_SPEED: float = 900.0

var _camera: Camera2D


func _ready() -> void:
	_camera = Camera2D.new()
	_camera.zoom = Vector2(0.5, 0.5)
	# Zoomed out, the 960x540 view covers 1920x1080: frame the grid from the top left.
	_camera.position = Vector2(960.0, 540.0)
	add_child(_camera)
	var cells: Array = []
	for id: StringName in ArtCatalog.entries:
		for anim: StringName in ArtCatalog.entry(id)["anims"]:
			if ArtCatalog.has_strip(id, anim):
				cells.append([id, anim])
	for i: int in cells.size():
		var id: StringName = cells[i][0]
		var anim: StringName = cells[i][1]
		var at: Vector2 = ORIGIN + Vector2(i % PER_ROW, i / PER_ROW) * CELL
		var sprite := ActorSprite.new()
		var frames: SpriteFrames = ArtCatalog.build_frames(id)
		for a: StringName in frames.get_animation_names():
			frames.set_animation_loop(a, true)
		sprite.sprite_frames = frames
		sprite.visible = true
		sprite.position = at
		sprite.scale = Vector2.ONE * ArtCatalog.draw_scale(id)
		sprite.offset = ActorSprite._offset_for(id)
		add_child(sprite)
		sprite.play(anim)
		var label := Label.new()
		label.text = "%s\n%s" % [id, anim]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 12)
		label.position = at + Vector2(-80.0, 6.0)
		label.size = Vector2(160.0, 32.0)
		add_child(label)


func _process(delta: float) -> void:
	var pan := Vector2(
		Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_up", &"ui_down"))
	_camera.position += pan * PAN_SPEED * delta / _camera.zoom.x


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_Z:
		_camera.zoom = Vector2.ONE if _camera.zoom.x < 1.0 else Vector2(0.5, 0.5)


func _draw() -> void:
	var area: Vector2 = Vector2(2048.0, 1088.0)
	draw_rect(Rect2(Vector2.ZERO, area), Color(0.16, 0.15, 0.18))
	for x: int in int(area.x / 32.0):
		for y: int in int(area.y / 32.0):
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * 32.0, y * 32.0, 32.0, 32.0), Color(0.20, 0.19, 0.22))
