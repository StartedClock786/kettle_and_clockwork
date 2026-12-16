class_name FlorianResident
extends CampResident
## Florian at camp after *En Garde, En Gaol* (Slice 4 plan section 4.3): a
## fencing piste where, by day, he corrects each hero's posture once per
## visit, and his stall, shut with a sign "Closed until the Duelist arrives"
## (locked: merchants for heroes not in the game stay closed). The piste and
## the stall stay at night; only Florian himself keeps the day.

const STALL_SIGN: String = "Closed until the Duelist arrives"
## One correction per hero ("" key: any other hero).
const CORRECTIONS: Dictionary = {
	&"brute": "Elbows in, monsieur. You fence like a wardrobe falling over.",
	&"gunslinger": "Square the shoulders. You stand as if the pistol will do it all.",
	&"vampire": "Exquisite. Two centuries of practice? It shows. Chin down, still.",
	&"": "Your stance, my friend. Bend the knee. No, the other knee.",
}

## Hero ids corrected on this visit.
var corrected: Array[StringName] = []
## The stall offset from the piste.
@export var stall_offset: Vector2 = Vector2(96, -40)


func _init() -> void:
	resident_id = &"florian"
	line = ""
	line_radius = 110.0
	body_color = Color(0.7, 0.2, 0.25)


## The stall stays whatever the phase; only Florian goes.
func _apply_present() -> void:
	visible = true
	if not present and bubble != null:
		bubble.clear()
	queue_redraw()


## The correction [param hero] gets.
static func correction_for(hero: StringName) -> String:
	return CORRECTIONS.get(hero, CORRECTIONS[&""]) as String


## Florian's stall is shut: nothing is sold (always true).
func stall_closed() -> bool:
	return true


func _tick(_delta: float) -> void:
	for p: Player in players():
		var hero: StringName = p.active_hero_id()
		if hero == &"" or corrected.has(hero):
			continue
		if p.global_position.distance_to(global_position) <= line_radius:
			corrected.append(hero)
			say(correction_for(hero))
			return


func _draw() -> void:
	# The piste (always) and the shut stall with its sign.
	draw_rect(Rect2(-80, 6, 160, 14), Color(0.82, 0.78, 0.7))
	var s: Vector2 = stall_offset
	draw_rect(Rect2(s + Vector2(-34, -30), Vector2(68, 44)), Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(s + Vector2(-38, -36), Vector2(76, 8)), Color(0.7, 0.2, 0.25))
	draw_line(s + Vector2(-30, -20), s + Vector2(30, 10), Color(0.3, 0.2, 0.1), 3.0)
	draw_line(s + Vector2(30, -20), s + Vector2(-30, 10), Color(0.3, 0.2, 0.1), 3.0)
	draw_string(ThemeDB.fallback_font, s + Vector2(-90, 30), STALL_SIGN,
		HORIZONTAL_ALIGNMENT_CENTER, 180, 10, Color(1, 0.95, 0.8))
	if present:
		super._draw()
		draw_line(Vector2(10, -14), Vector2(30, -30), Color(0.85, 0.85, 0.9), 2.0)
