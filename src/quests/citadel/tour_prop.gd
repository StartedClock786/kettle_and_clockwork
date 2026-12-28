class_name TourProp
extends Talkable
## One of *The Glorious Heritage Tour*'s props at a stop (Slice 4 plan
## section 4.8 quest 6; Side Quests doc, Side Quest 5, "The Stops"): the
## stop's exhibit or its plaque. Both are read (their dialogue, in
## [constant HeritageTour.DIALOGUE], shows what they say now); when the
## conversation ends the prop acts ([method use]):
##
## - **the exhibit**, at the current stop, shows its truth: inspected
##   (saved, [constant HeritageTour.EXHIBITS]);
## - **the plaque**, at the current stop once its exhibit is inspected, is
##   chalked with the truth: the stage's COUNT goes up
##   ([constant HeritageTour.PLAQUES]), a green "CORRECTED" stamp, and
##   [constant HeritageTour.AMBUSH_SIZE] Brass Shield-Guards come from
##   [member ambush_offset] (the next street, or the door) and walk to this
##   plaque. Before its exhibit, a red "EXHIBIT FIRST" stamp.
##
## Anywhere else (another stop, before or after the tour) they are only
## read. Reading one is also a TALK event for its id, which no stage waits
## for.

enum Kind { EXHIBIT, PLAQUE }

const INSPECT: String = "Inspect"
const READ: String = "Read"
const CHALK: String = "Chalk"
const BRASS_GUARD_SCENE: String = "res://scenes/brass_shield_guard.tscn"
## The ambush stands in a row this far apart.
const AMBUSH_SPACING: float = 40.0

@export var kind: Kind = Kind.EXHIBIT
## The stop it belongs to ([constant HeritageTour.FOUNTAIN] and so on).
@export var stop: int = 0
## Plaques only: where its ambush comes from, relative to the plaque.
@export var ambush_offset: Vector2 = Vector2(320, 0)

## The guards of this plaque's ambush (the last one sent).
var ambush: Array[Enemy] = []
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null


func is_person() -> bool:
	return false


func _ready() -> void:
	var sid: String = String(HeritageTour.STOP_IDS[stop])
	var k: String = "exhibit" if kind == Kind.EXHIBIT else "plaque"
	if npc_id == &"":
		npc_id = StringName("tour_%s_%s" % [k, sid])
	if speaker_name == "":
		speaker_name = "Exhibit" if kind == Kind.EXHIBIT else "Plaque"
	if dialogue_file == "":
		dialogue_file = HeritageTour.DIALOGUE
	if start_title == "start":
		start_title = "%s_%s" % [k, sid]
	draw_body = false
	super._ready()
	add_to_group(&"tour_props")
	queue_redraw()


func prompt_text() -> String:
	var data: SaveData = _data()
	if kind == Kind.EXHIBIT:
		return INSPECT if TourRoute.can_inspect(stop, HeritageTour.exhibits(data),
			HeritageTour.plaques(data), HeritageTour.tour_runs(data)) else READ
	return CHALK if TourRoute.plaque(stop, HeritageTour.exhibits(data),
		HeritageTour.plaques(data), HeritageTour.tour_runs(data)) == TourRoute.Plaque.CHALK \
		else READ


## Acts as the end of a conversation does (see the class notes); saves.
## Returns true when it changed the tour (an exhibit inspected, a plaque
## chalked).
func use() -> bool:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	if rules == null:
		return false
	var changed: bool = false
	if kind == Kind.EXHIBIT:
		changed = HeritageTour.inspect(rules, stop)
	else:
		match HeritageTour.chalk(rules, stop):
			TourRoute.Plaque.CHALK:
				changed = true
				_stamp("CORRECTED", WorldStamp.COLOR_GREEN)
				send_ambush()
			TourRoute.Plaque.NEED_EXHIBIT:
				_stamp("EXHIBIT FIRST", WorldStamp.COLOR_RED)
	if changed and gs.has_method(&"save"):
		gs.call(&"save")
	queue_redraw()
	return changed


## Sends this plaque's ambush: three Brass Shield-Guards (quest enemies of
## the tour, for any of its stages) at [member ambush_offset], walking to
## this plaque. Returns them.
func send_ambush() -> Array[Enemy]:
	ambush = []
	var region: Region = Region.of(self)
	if region == null:
		return ambush
	var scene: PackedScene = load(BRASS_GUARD_SCENE) as PackedScene
	var from: Vector2 = global_position + ambush_offset
	var across: Vector2 = ambush_offset.orthogonal().normalized() if not ambush_offset.is_zero_approx() \
		else Vector2.RIGHT
	for i: int in HeritageTour.AMBUSH_SIZE:
		var g: BrassShieldGuard = scene.instantiate() as BrassShieldGuard
		g.name = "BrassShieldGuard%d_%d" % [stop + 1, i + 1]
		g.quest_enemy = true
		g.quest_id = HeritageTour.QUEST
		g.quest_stage = -1
		g.goal = global_position
		region.add_child(g)
		g.global_position = from + across * AMBUSH_SPACING * float(i - 1)
		ambush.append(g)
	var shout := WorldStamp.create("VANDALS!", from + Vector2(0, -40), 1.6, WorldStamp.COLOR_RED)
	region.add_child(shout)
	return ambush


func _on_finished(player: Player) -> void:
	use()
	super._on_finished(player)


func _stamp(text: String, color: Color) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -44), 1.6, color)
	region.add_child(last_stamp)


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var data: SaveData = _data()
	if kind == Kind.PLAQUE:
		# Placeholder: a brass plaque on a post; chalk scrawled over it once
		# corrected (washed off again by the restored lies).
		draw_rect(Rect2(-2, -12, 4, 14), Color(0.35, 0.3, 0.25))
		draw_rect(Rect2(-14, -26, 28, 14), Color(0.75, 0.6, 0.25))
		draw_rect(Rect2(-14, -26, 28, 14), Color(0.4, 0.3, 0.1), false, 1.0)
		if HeritageTour.chalk_shows(data, stop):
			for i: int in 3:
				draw_line(Vector2(-12, -23 + i * 4), Vector2(11, -21 + i * 4),
					Color(0.97, 0.97, 0.95), 1.5)
		return
	var seen: bool = HeritageTour.exhibits(data) > stop or HeritageTour.is_done(data)
	match stop:
		HeritageTour.FOUNTAIN:
			# The coin slot in the fountain's rim, moss scraped off once seen.
			draw_rect(Rect2(-12, -10, 24, 10), Color(0.55, 0.55, 0.58))
			draw_rect(Rect2(-5, -8, 10, 3), Color(0.1, 0.1, 0.1))
			if not seen:
				draw_rect(Rect2(-12, -10, 24, 6), Color(0.3, 0.5, 0.25, 0.85))
		HeritageTour.HALL_OF_SMILES:
			# A portrait of a smiling citizen; the frown under the paint.
			draw_rect(Rect2(-12, -34, 24, 28), Color(0.55, 0.38, 0.2))
			draw_rect(Rect2(-9, -31, 18, 22), Color(0.9, 0.82, 0.7))
			var mouth: float = 1.0 if seen else -1.0
			draw_arc(Vector2(0, -17 + 2 * mouth), 4.0, PI if mouth < 0 else 0.0,
				TAU if mouth < 0 else PI, 6, Color(0.3, 0.1, 0.1), 1.5)
		HeritageTour.GUEST_WING:
			# A cell door with a "complimentary chains" sign; the star rating
			# scratched on the wall.
			draw_rect(Rect2(-12, -32, 24, 32), Color(0.3, 0.3, 0.33))
			for i: int in 4:
				draw_line(Vector2(-9 + i * 6, -30), Vector2(-9 + i * 6, -2), Color(0.15, 0.15, 0.17), 2.0)
			if seen:
				draw_string(ThemeDB.fallback_font, Vector2(-8, -36), "*", HORIZONTAL_ALIGNMENT_LEFT, -1,
					12, Color(0.9, 0.85, 0.3))
		HeritageTour.FIRST_COIN:
			# A glass case on a stand with one small coin.
			draw_rect(Rect2(-4, -12, 8, 12), Color(0.4, 0.3, 0.2))
			draw_rect(Rect2(-12, -26, 24, 14), Color(0.75, 0.88, 0.95, 0.45))
			draw_rect(Rect2(-12, -26, 24, 14), Color(0.8, 0.9, 1.0), false, 1.0)
			draw_circle(Vector2(0, -19), 3.0, Color(0.85, 0.7, 0.3))
