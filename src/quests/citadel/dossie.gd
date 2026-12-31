class_name Dossie
extends Talkable
## Docent-7, "Dossie" (Slice 4 plan section 4.8 quest 6; Side Quests doc,
## Side Quest 5): a cheerful brass tour-guide automaton with a little flag
## on a stick. She gives *The Glorious Heritage Tour* and ends it: talking
## to her is the TALK event for [constant HeritageTour.DOSSIE] (stage 0, and
## stage 2 at the last stop).
##
## **The city's Dossie** ([member stop] = -1) stands where the save puts her
## ([method HeritageTour.resting_spot]): at her post on the Bureau Terrace
## landing before the tour, by day; while the tour runs she walks the
## current stop's leg ([method HeritageTour.leg], a [TourRoute]) at
## [member QuestMinigameTuning.follow_speed], waiting while the nearest
## player is farther than [member QuestMinigameTuning.follow_wait_distance],
## and waits at its end (outside an interior stop's door, she lets you go
## in first). During the tour she keeps both phases. After the kept truth
## she runs the "Citadel Atrocities Walk" by the camp gate with three
## listeners; after the restored lies she is back at her post, winking.
## Outside the tour she keeps the day (her [PhaseOnly]).
##
## **A twin** ([member stop] = an interior stop) stands in that interior
## while its stop is current, and walks out to [member exit_at] once its
## plaque is chalked, then is gone.
##
## She has no hurtbox and is on the [code]npcs[/code] layer: nothing can
## hurt her. Time is injected through [method tick].

const ART: StringName = &"dossie"
## How she stands once the tour is over: her flag black, or winking.
const END_ART: Dictionary[StringName, StringName] = {
	HeritageTour.TRUTH: &"dossie_truth", HeritageTour.LIES: &"dossie_lies",
}
## Over her while she waits for the party to catch up.
const WAITING_TEXT: String = "This way!"

enum State { PRESENT, LEAVING, HIDDEN }

## -1 for the city's Dossie; else the interior stop this twin stands at.
@export var stop: int = -1
## A twin's way out (the interior's door), global.
@export var exit_at: Vector2 = Vector2(256, 272)

var state: State = State.PRESENT
var auto_step: bool = true
## The leg she walks now (the city's Dossie while the tour runs), or null.
var route: TourRoute = null
## The stop whose leg [member route] is.
var route_stop: int = -1
## A twin's spot in its interior (where it was placed).
var home: Vector2 = Vector2.INF
var _motion: Vector2 = Vector2.ZERO


func _ready() -> void:
	if npc_id == &"":
		npc_id = HeritageTour.DOSSIE if stop < 0 \
			else StringName("dossie_%s" % HeritageTour.STOP_IDS[stop])
	if speaker_name == "":
		speaker_name = "Dossie"
	if dialogue_file == "":
		dialogue_file = HeritageTour.DIALOGUE
	start_title = "dossie"
	draw_body = false
	art_id = art()
	super._ready()
	add_to_group(&"tour_guides")
	add_to_group(RiverArt.WALKERS)
	home = global_position
	if is_twin():
		_set_shown(HeritageTour.current_stop(_data()) == stop)
		state = State.PRESENT if visible else State.HIDDEN
	else:
		_place_city(true)
	queue_redraw()


func is_twin() -> bool:
	return stop >= 0


## True while she can be talked to.
func is_present() -> bool:
	return state == State.PRESENT


## True while she waits on her leg for a player to come back within range.
func is_waiting() -> bool:
	return route != null and route.waiting


## True once she stands at the end of her current leg (or has no leg).
func has_arrived() -> bool:
	return route == null or route.arrived()


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	_motion = Vector2.ZERO
	if is_twin():
		_tick_twin(delta)
	elif not is_talking():
		_place_city(false)
		if route != null:
			var from: Vector2 = global_position
			global_position = route.step(delta, nearest_player_distance(),
				Tuning.quest_minigames.follow_speed, Tuning.quest_minigames.follow_wait_distance)
			if delta > 0.0:
				_motion = (global_position - from) / delta
	art_id = art()
	body_sprite.set_art(art_id)
	queue_redraw()


## Her picture now: after the tour, what the party chose shows on her.
func art() -> StringName:
	var data: SaveData = _data()
	var end: StringName = END_ART.get(HeritageTour.choice(data), &"") if HeritageTour.is_done(data) else &""
	return end if ArtCatalog.has_art(end) else ART


func motion() -> Vector2:
	return _motion


## Waiting, she looks back for the party; at a stop and at her post she faces us.
func resting_look() -> Vector2:
	var p: Player = _nearest_player() if is_waiting() else null
	return p.global_position - global_position if p != null else Vector2.DOWN


## The distance to the nearest player in this scene (INF with none).
func nearest_player_distance() -> float:
	var p: Player = _nearest_player()
	return p.global_position.distance_to(global_position) if p != null else INF


func _nearest_player() -> Player:
	var best: Player = null
	if not is_inside_tree():
		return best
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and (best == null or p.global_position.distance_to(global_position)
				< best.global_position.distance_to(global_position)):
			best = p
	return best


func interact(player: Player) -> DialogueBox:
	if not is_present():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not is_present():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## The city's Dossie: picks her leg (or her resting spot) from the save,
## and her phases. [param fresh]: the scene just loaded, so a leg starts at
## its first point; later a new leg starts where she stands.
func _place_city(fresh: bool) -> void:
	var data: SaveData = _data()
	var s: int = HeritageTour.current_stop(data)
	if s >= 0:
		if route == null or route_stop != s:
			var path: PackedVector2Array = HeritageTour.leg(s)
			if not fresh and route != null:
				path.insert(0, global_position)
			route = TourRoute.new(path)
			route_stop = s
			global_position = route.position
	else:
		route = null
		route_stop = -1
		global_position = HeritageTour.resting_spot(data)
	_sync_phase(data)


## During the tour she keeps both phases; otherwise the day.
func _sync_phase(data: SaveData) -> void:
	var po: PhaseOnly = PhaseOnly.of(self)
	if po == null:
		return
	var touring: bool = HeritageTour.stage_runs(data, HeritageTour.TOUR_STAGE) \
		or HeritageTour.stage_runs(data, HeritageTour.HONEST_STAGE)
	var want: DayPhase.Show = DayPhase.Show.BOTH if touring else DayPhase.Show.DAY
	if po.when != want:
		po.when = want
		po.apply(data.time_phase if data != null else DayPhase.DAY)


func _tick_twin(delta: float) -> void:
	var here: bool = HeritageTour.current_stop(_data()) == stop
	match state:
		State.PRESENT:
			if not here and not is_talking():
				_set_talkable(false)
				state = State.LEAVING
		State.LEAVING:
			var from: Vector2 = global_position
			global_position = global_position.move_toward(exit_at,
				Tuning.quest_minigames.follow_speed * delta)
			if delta > 0.0:
				_motion = (global_position - from) / delta
			if global_position.is_equal_approx(exit_at):
				_set_shown(false)
				state = State.HIDDEN
		State.HIDDEN:
			if here:
				global_position = home
				_set_shown(true)
				state = State.PRESENT


func _set_shown(on: bool) -> void:
	visible = on
	_set_talkable(on)


func _set_talkable(on: bool) -> void:
	for g: StringName in [&"interactables", &"talkables", &"poi"]:
		if on and not is_in_group(g):
			add_to_group(g)
		elif not on and is_in_group(g):
			remove_from_group(g)
	if not on and _prompt != null:
		_prompt.visible = false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if state == State.HIDDEN:
		return
	var data: SaveData = _data()
	# "This way!" over her while she waits for the party (a "?" means a quest to
	# give, [QuestMark]).
	if not draw_picture_shadow():
		_draw_placeholder(data)
	if is_waiting():
		draw_string(ThemeDB.fallback_font, Vector2(-40, -mark_height(52.0, 6.0)), WAITING_TEXT,
			HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(1, 1, 1))
	if not is_twin() and HeritageTour.is_done(data) and HeritageTour.choice(data) == HeritageTour.TRUTH:
		# The Citadel Atrocities Walk: a crowd of three.
		for at: Vector2 in [Vector2(-40, 18), Vector2(0, 30), Vector2(40, 18)]:
			draw_circle(at + Vector2(0, -10), 8.0, Color(0.5, 0.55, 0.45))
			draw_rect(Rect2(at.x - 7, at.y - 24, 14, 5), Color(0.3, 0.32, 0.28))


func _draw_placeholder(data: SaveData) -> void:
	var brass := Color(0.82, 0.66, 0.3)
	# A small brass automaton on a round base, a little flag on a stick held high.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(11, 5)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-8, -24, 16, 24), brass)
	draw_circle(Vector2(0, -30), 7.0, brass.lightened(0.15))
	draw_circle(Vector2(-3, -31), 1.5, Color(0.15, 0.15, 0.2))
	var winking: bool = HeritageTour.is_done(data) and HeritageTour.choice(data) == HeritageTour.LIES
	if winking:
		draw_line(Vector2(1, -31), Vector2(5, -31), Color(0.15, 0.15, 0.2), 1.5)
	else:
		draw_circle(Vector2(3, -31), 1.5, Color(0.15, 0.15, 0.2))
	draw_line(Vector2(9, -14), Vector2(12, -46), Color(0.4, 0.3, 0.2), 2.0)
	var flag: Color = Color(0.2, 0.2, 0.22) if HeritageTour.choice(data) == HeritageTour.TRUTH \
		else Color(0.85, 0.15, 0.15)
	draw_colored_polygon(PackedVector2Array([Vector2(12, -46), Vector2(24, -42), Vector2(12, -38)]),
		flag)
