class_name ApplauseHud
extends Control
## The Applause Meter on a player's screen (Slice 4 plan sections 3 rule 8
## and 4.8 quest 8): a bar at the top centre, shown by the [EnGardeArena]
## on the rig of every player inside the Tax Arena while a bout runs, and
## taken away otherwise. It reads the arena's [ApplauseMeter] every frame,
## so both players' bars agree. Ticks mark where the cabbages stop and the
## roses start.

const SIZE: Vector2 = Vector2(260, 34)
const MARGIN: float = 14.0
const BACK_COLOR: Color = Color(0.12, 0.1, 0.12, 0.85)
const FILL_COLOR: Color = Color(0.92, 0.35, 0.45)
const FULL_COLOR: Color = Color(1.0, 0.85, 0.3)
const TICK_COLOR: Color = Color(1, 1, 1, 0.6)
const TEXT_COLOR: Color = Color(1, 0.95, 0.85)
const TITLE: String = "CROWD"

var meter: ApplauseMeter = null


static func create(p_meter: ApplauseMeter) -> ApplauseHud:
	var hud := ApplauseHud.new()
	hud.name = "ApplauseHud"
	hud.meter = p_meter
	return hud


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -SIZE.x / 2.0
	offset_right = SIZE.x / 2.0
	offset_top = MARGIN
	offset_bottom = MARGIN + SIZE.y
	add_to_group(&"applause_huds")


func _process(_delta: float) -> void:
	queue_redraw()


## "CROWD 42/100".
func text() -> String:
	if meter == null:
		return TITLE
	return "%s %d/%d" % [TITLE, roundi(meter.value), roundi(meter.max_value)]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK_COLOR)
	var bar := Rect2(Vector2(8, 18), Vector2(SIZE.x - 16, 10))
	draw_rect(bar, Color(0.3, 0.28, 0.3))
	if meter != null:
		var f: float = meter.fraction()
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)),
			FULL_COLOR if meter.is_full() else FILL_COLOR)
		for at: float in [meter.cabbage_threshold, meter.rose_threshold]:
			var x: float = bar.position.x + bar.size.x * clampf(at / meter.max_value, 0.0, 1.0)
			draw_line(Vector2(x, bar.position.y - 2), Vector2(x, bar.end.y + 2), TICK_COLOR, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(8, 13), text(), HORIZONTAL_ALIGNMENT_LEFT,
		SIZE.x - 16, 11, TEXT_COLOR)
