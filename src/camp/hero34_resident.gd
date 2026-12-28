class_name Hero34Resident
extends CampResident
## The #34 hero (Slice 4 plan section 4.3), after *Kill #34*: when the hero
## who killed Tobin is a player's active hero near the fire, that hero says
## "...Thirty-four." (the real kill number, [member RegionState.tobin_kill])
## in their own bubble, at most once per camp visit. Draws nothing: the
## node sits at the fire.

const REGION: StringName = &"citadel"

## True once the line was said on this visit.
var said: bool = false
## The player who said it (tests).
var said_by: Player = null


func body_spot() -> Vector2:
	return PersonBody.NOWHERE


func _init() -> void:
	resident_id = &"hero_34"
	line = ""
	line_radius = 140.0


## The hero credited with Tobin, and the kill number (0 when untagged).
func tobin() -> Array:
	var data: SaveData = save_data()
	if data == null or not data.has_region(REGION):
		return [&"", 0]
	var r: RegionState = data.region(REGION)
	return [r.tobin_hero, r.tobin_kill]


func _tick(_delta: float) -> void:
	if said:
		return
	var t: Array = tobin()
	var hero: StringName = t[0]
	var kill: int = t[1]
	if hero == &"" or kill <= 0:
		return
	for p: Player in players():
		if p.active_hero_id() == hero \
				and p.global_position.distance_to(global_position) <= line_radius:
			said = true
			said_by = p
			var text: String = ResidentRules.tobin_line(kill)
			p.say(text, LINE_TIME)
			line_said.emit(text)
			return


func _draw() -> void:
	pass
