class_name Flammable
extends Node2D
## A prop a flare lights (Slice 4 plan section 4.6): a lamp-post or a
## brazier, on the [code]world[/code] layer as scenery (it blocks nothing in
## the greybox) and in the group [code]flammables[/code] so a [FlareBurst]
## finds it. A burst within [member FlareTuning.ignite_radius] lights it.
##
## Lit with a [member lit_flag] it is saved through GameState (a FLAG event):
## the Baker's Row alley brazier lights its [DarkZone], which reads the same
## flag. Without a flag it stays lit for the scene (a Lab lamp). A
## [member night_only] prop (the hedge gate's braziers) takes a flare only at
## night. Only a Lamp Warden snuffs a lit lamp ([method snuff], chunk 12).

## It was lit (by a flare).
signal lit_up(prop: Flammable)
## It was snuffed (by a Lamp Warden).
signal snuffed(prop: Flammable)

enum Kind { LAMP, BRAZIER }

@export var kind: Kind = Kind.BRAZIER
## The save flag that keeps it lit; empty = lit for this scene only.
@export var lit_flag: StringName = &""
## Takes a flare only at night.
@export var night_only: bool = false

var _lit_local: bool = false


func _enter_tree() -> void:
	add_to_group(&"flammables")


func _process(_delta: float) -> void:
	queue_redraw()


## True while it burns.
func is_lit() -> bool:
	if lit_flag != &"":
		var region: Region = Region.of(self)
		if region != null and region.game_state != null:
			return region.flag(lit_flag)
	return _lit_local


## True when a flare would light it now: not lit, and (night only) it is
## night.
func can_ignite() -> bool:
	if is_lit():
		return false
	if night_only:
		var region: Region = Region.of(self)
		var phase: StringName = region.phase() if region != null else DayPhase.DAY
		return DayPhase.is_night(phase)
	return true


## A flare burst reached it: it lights (saved through its flag). False when
## it could not light now.
func ignite() -> bool:
	if not can_ignite():
		return false
	var gs: Node = _game_state()
	if lit_flag != &"" and gs != null:
		gs.call(&"set_flag", lit_flag, true)
	else:
		_lit_local = true
	queue_redraw()
	lit_up.emit(self)
	return true


## A Lamp Warden snuffs it (chunk 12). False when it was not lit.
func snuff() -> bool:
	if not is_lit():
		return false
	var gs: Node = _game_state()
	if lit_flag != &"" and gs != null:
		gs.call(&"set_flag", lit_flag, false)
	_lit_local = false
	queue_redraw()
	snuffed.emit(self)
	return true


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	var lit: bool = is_lit()
	var flame := Color(1.0, 0.6, 0.15) if lit else Color(0.25, 0.22, 0.2)
	match kind:
		Kind.LAMP:
			draw_rect(Rect2(-2, -40, 4, 40), Color(0.2, 0.2, 0.22))
			draw_rect(Rect2(-7, -52, 14, 12), Color(0.2, 0.2, 0.22))
			draw_rect(Rect2(-5, -50, 10, 8), flame)
		Kind.BRAZIER:
			draw_rect(Rect2(-12, -14, 24, 14), Color(0.3, 0.28, 0.26))
			if lit:
				draw_colored_polygon(PackedVector2Array([Vector2(-9, -14), Vector2(0, -32),
					Vector2(9, -14)]), flame)
	if lit:
		draw_circle(Vector2(0, -20), 30.0, Color(1.0, 0.6, 0.2, 0.15))
