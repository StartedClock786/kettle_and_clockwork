extends Node2D
## Art check: plays every hero animation side by side on a 32 px floor grid,
## at the same 2x scale the game uses, so sizes can be judged against tiles.
## Open scenes/debug/sprite_preview.tscn and press F6. Not part of the game.

const CELL: Vector2 = Vector2(184.0, 176.0)
const PER_ROW: int = 5
const ORIGIN: Vector2 = Vector2(112.0, 140.0)


func _ready() -> void:
	var cells: Array = []
	for id: StringName in HeroSprite.ART:
		for anim: StringName in HeroSprite.ART[id]:
			cells.append([id, anim])
	for i: int in cells.size():
		var id: StringName = cells[i][0]
		var anim: StringName = cells[i][1]
		var at: Vector2 = ORIGIN + Vector2(i % PER_ROW, i / PER_ROW) * CELL
		var sprite := HeroSprite.new()
		var frames: SpriteFrames = HeroSprite.build_frames(id)
		for a: StringName in frames.get_animation_names():
			frames.set_animation_loop(a, true)
		sprite.sprite_frames = frames
		sprite.visible = true
		sprite.position = at
		add_child(sprite)
		sprite.play(anim)
		var label := Label.new()
		label.text = "%s\n%s" % [id, anim]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 12)
		label.position = at + Vector2(-80.0, 6.0)
		label.size = Vector2(160.0, 32.0)
		add_child(label)


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.16, 0.15, 0.18))
	for x: int in int(view.x / 32.0) + 1:
		for y: int in int(view.y / 32.0) + 1:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * 32.0, y * 32.0, 32.0, 32.0), Color(0.20, 0.19, 0.22))
