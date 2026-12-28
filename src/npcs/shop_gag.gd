class_name ShopGag
extends Talkable
## A gag shop's interactable gag (Slice 4 plan section 4.10; the table in
## [ShopSecrets]): the eel licence form, the candle that taxes the dark, the
## collateral tooth jar, the asterisk that is a door, the complaint mangle,
## the form dispenser, the PENDING drawer, the *Eau de Sans-Ail* tester and
## the paint-a-smile mirror. Its title of [constant ShopSecrets.DIALOGUE]
## plays the gag with an answer from the active hero; when that talk ends
## the gag is spent: its flag is saved (a FLAG event no quest waits for) and
## a green stamp shows. From then on the same title only shows what it left
## behind. It gives and takes nothing (Slice 3 section 3 rule 2).

## The gag shop this prop is in (its interior id).
@export var shop: StringName = &""

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null


func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = StringName("%s_gag" % shop)
	if speaker_name == "":
		speaker_name = ShopSecrets.speaker(shop)
	if dialogue_file == "":
		dialogue_file = ShopSecrets.DIALOGUE
	if start_title == "start":
		start_title = ShopSecrets.title(shop)
	draw_body = false
	super._ready()
	add_to_group(&"shop_gags")
	queue_redraw()


func prompt_text() -> String:
	return ShopSecrets.prompt(_data(), shop)


## True once the gag has played (saved).
func is_used() -> bool:
	return ShopSecrets.is_used(_data(), shop)


## Spends the gag as the end of a talk does: the first time, saves its flag
## and shows its stamp; returns true. Afterwards nothing (false).
func use() -> bool:
	var gs: Node = _game_state()
	var data: SaveData = _data()
	if gs == null or data == null or not ShopSecrets.plays(data, shop):
		return false
	gs.call(&"set_flag", ShopSecrets.flag(shop))
	var region: Region = Region.of(self)
	if region != null:
		last_stamp = WorldStamp.create(ShopSecrets.stamp_text(shop),
			global_position + Vector2(0, -48), 1.6, WorldStamp.COLOR_GREEN)
		region.add_child(last_stamp)
	queue_redraw()
	return true


func _on_finished(player: Player) -> void:
	use()
	super._on_finished(player)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder props, one shape per gag; a spent gag is drawn greyed.
	var used: bool = is_used()
	var ink := Color(0.25, 0.22, 0.2)
	match ShopSecrets.index(shop):
		0:  # the eel licence form on a slab, an eel's tail beside it
			draw_rect(Rect2(-14, -22, 28, 18), Color(0.93, 0.9, 0.8))
			for i: int in 3:
				draw_line(Vector2(-10, -18 + i * 5), Vector2(10, -18 + i * 5), ink, 1.0)
			if not used:
				draw_arc(Vector2(18, -10), 6.0, 0.0, PI, 8, Color(0.3, 0.4, 0.3), 3.0)
		1:  # a candle on a dish, with a price tag
			draw_rect(Rect2(-12, -4, 24, 4), Color(0.6, 0.55, 0.45))
			draw_rect(Rect2(-4, -22, 8, 18), Color(0.95, 0.92, 0.8))
			if not used:
				draw_circle(Vector2(0, -26), 3.5, Color(1.0, 0.75, 0.2))
			draw_rect(Rect2(6, -16, 10, 6), Color(0.85, 0.8, 0.6))
		2:  # a big jar of tagged teeth
			draw_rect(Rect2(-12, -28, 24, 26), Color(0.7, 0.85, 0.9, 0.6))
			for i: int in 6:
				draw_circle(Vector2(-7 + (i % 3) * 7, -8.0 - floorf(i / 3.0) * 8.0), 2.5, Color(0.98, 0.97, 0.9))
			draw_rect(Rect2(-12, -30, 24, 4), Color(0.4, 0.4, 0.45))
		3:  # an ENLIST poster with a door-sized asterisk
			draw_rect(Rect2(-16, -44, 32, 40), Color(0.75, 0.15, 0.12))
			draw_string(ThemeDB.fallback_font, Vector2(-16, -32), "ENLIST",
				HORIZONTAL_ALIGNMENT_CENTER, 32, 8, Color(0.98, 0.95, 0.85))
			var door := Rect2(-5, -24, 10, 16)
			draw_rect(door, Color(0.1, 0.08, 0.06) if used else Color(0.98, 0.95, 0.85))
			draw_string(ThemeDB.fallback_font, Vector2(-5, -12), "*",
				HORIZONTAL_ALIGNMENT_CENTER, 10, 12, Color(0.75, 0.15, 0.12))
		4:  # a mangle with a crank and a pressed pile
			draw_rect(Rect2(-14, -20, 28, 16), Color(0.45, 0.45, 0.5))
			draw_line(Vector2(14, -16), Vector2(22, -24), ink, 2.0)
			draw_rect(Rect2(-12, -2, 24, 4 + (4 if used else 0)), Color(0.92, 0.92, 0.95))
		5:  # a brass dispenser with a lever
			draw_rect(Rect2(-10, -32, 20, 28), Color(0.72, 0.58, 0.25))
			draw_rect(Rect2(-6, -10, 12, 3), Color(0.15, 0.12, 0.08))
			draw_line(Vector2(10, -24), Vector2(18, -30 if not used else -18), ink, 2.0)
		6:  # a filing cabinet, one drawer labelled PENDING
			draw_rect(Rect2(-14, -36, 28, 34), Color(0.4, 0.42, 0.45))
			for i: int in 3:
				draw_rect(Rect2(-11, -33 + i * 11, 22, 8), Color(0.5, 0.52, 0.55))
			if used:
				draw_rect(Rect2(-11, -13, 22, 12), Color(0.55, 0.57, 0.6))
		7:  # a cut-glass tester bottle on a velvet cushion
			draw_rect(Rect2(-12, -6, 24, 6), Color(0.5, 0.1, 0.25))
			draw_circle(Vector2(0, -14), 7.0, Color(0.85, 0.75, 0.95, 0.8 if not used else 0.4))
			draw_rect(Rect2(-2, -26, 4, 6), Color(0.8, 0.7, 0.3))
		8:  # a gilt mirror; a painted smile once used
			draw_rect(Rect2(-14, -44, 28, 40), Color(0.8, 0.65, 0.25))
			draw_rect(Rect2(-11, -41, 22, 34), Color(0.75, 0.82, 0.88))
			if used:
				draw_arc(Vector2(0, -26), 6.0, 0.2, PI - 0.2, 8, Color(0.85, 0.15, 0.2), 2.0)
		_:
			draw_rect(Rect2(-10, -20, 20, 20), Color(0.5, 0.5, 0.5))
