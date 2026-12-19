class_name MarketStalls
extends Node2D
## The day market's stalls on Baker's Row (Slice 4 plan section 4.1, chunk
## 17): open by day, shuttered at night. Scenery: no collision, not a point
## of interest. Each stall stands at one of [member stalls] (local
## positions); placeholder drawing.

## Where each stall stands, from this node.
@export var stalls: PackedVector2Array = PackedVector2Array()

const AWNING_COLORS: Array[Color] = [Color(0.85, 0.35, 0.3), Color(0.3, 0.6, 0.85),
	Color(0.85, 0.75, 0.3), Color(0.45, 0.75, 0.4)]


func _ready() -> void:
	add_to_group(&"market_stalls")


func _process(_delta: float) -> void:
	queue_redraw()


## True by day (the stalls are open); false at night.
func is_open() -> bool:
	var region: Region = Region.of(self)
	var phase: StringName = region.phase() if region != null else DayPhase.DAY
	return not DayPhase.is_night(phase)


func _draw() -> void:
	var open: bool = is_open()
	var font: Font = ThemeDB.fallback_font
	for i: int in stalls.size():
		var at: Vector2 = stalls[i]
		var c: Color = AWNING_COLORS[i % AWNING_COLORS.size()]
		draw_rect(Rect2(at + Vector2(-36, -8), Vector2(72, 24)), Color(0.5, 0.38, 0.25))
		if open:
			for k: int in 4:
				var stripe: Color = c if k % 2 == 0 else Color(0.95, 0.92, 0.85)
				draw_rect(Rect2(at + Vector2(-40 + k * 20, -28), Vector2(20, 16)), stripe)
		else:
			draw_rect(Rect2(at + Vector2(-38, -26), Vector2(76, 40)), Color(0.32, 0.26, 0.2))
			draw_string(font, at + Vector2(-36, 0), "SHUT", HORIZONTAL_ALIGNMENT_CENTER, 72, 10,
				Color(0.9, 0.85, 0.7))
