class_name DarkZone
extends Node2D
## A dark place (Slice 4 plan section 4.6): a dark room, the Baker's Row alley
## or, at night, a dark street. Drawn as a multiply over everything under it
## (heroes included; the heroes' own light does not reach in), so the place
## ends up at its target brightness whatever the ambient ([DayPhase]).
##
## It stays dark until [member lit_flag] is set in the save (a brazier lit by
## a flare, chunk 5; Light Tax for Baker's Row). The colours are read from
## [member Tuning.day_night] every frame, so F1 changes show at once.

## The area, from this node's position.
@export var size: Vector2 = Vector2(128, 128)
## The save flag that lights it for good; empty = never lit.
@export var lit_flag: StringName = &""
## Dark only at night (a dark street, at [member DayNightTuning.dark_street_tint]);
## otherwise dark day and night at [member DayNightTuning.dark_zone_tint].
@export var night_only: bool = false

## The multiply colour drawn now (alpha 0 = not dark).
var multiply: Color = Color(0, 0, 0, 0)


func _ready() -> void:
	add_to_group(&"dark_zones")
	# Over the heroes and props, under the HUD (a CanvasLayer).
	z_index = 50
	z_as_relative = false
	# Lights never brighten the shade itself.
	light_mask = 0
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	refresh()


func _process(_delta: float) -> void:
	refresh()


func world_rect() -> Rect2:
	return Rect2(global_position, size)


## True when [param point] (world position) is inside.
func contains(point: Vector2) -> bool:
	return world_rect().has_point(point)


## True while it is lit for good.
func is_lit() -> bool:
	if lit_flag == &"":
		return false
	var region: Region = Region.of(self)
	return region != null and region.flag(lit_flag)


## True while it is dark now.
func is_dark() -> bool:
	return multiply.a > 0.0


## The absolute colour of the place now (alpha 0 when not dark).
func target_color() -> Color:
	var region: Region = Region.of(self)
	var phase: StringName = region.phase() if region != null else DayPhase.DAY
	var tuning: DayNightTuning = _tuning()
	var colour: Color = tuning.dark_street_tint if night_only else tuning.dark_zone_tint
	return DayPhase.zone_target(phase, is_lit(), night_only, colour)


## Re-reads the phase, the flag and the tuning; redraws on a change.
func refresh() -> void:
	var target: Color = target_color()
	var next: Color = Color(0, 0, 0, 0)
	if target.a > 0.0:
		var region: Region = Region.of(self)
		var ambient: Color = region.ambient() if region != null else Color.WHITE
		next = DayPhase.zone_multiply(target, ambient)
	if next != multiply:
		multiply = next
		queue_redraw()


func _draw() -> void:
	if multiply.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), multiply)


func _tuning() -> DayNightTuning:
	var tuning: Node = get_node_or_null(^"/root/Tuning")
	var t: DayNightTuning = tuning.get(&"day_night") as DayNightTuning if tuning != null else null
	return t if t != null else DayNightTuning.new()
