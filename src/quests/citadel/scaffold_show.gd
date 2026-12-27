class_name ScaffoldShow
extends Node2D
## The show at the scaffold (Slice 4 plan section 4.8 quest 3; Side Quests
## doc, Side Quest 3, stage 3), on Garrison Steps by day (a [PhaseOnly]
## child in the scene). It sits on the Scaffold landmark and holds:
##
## - the four [ScaffoldSpot]s (trapdoor, Fennick, the basket, the block),
##   built in [method _ready] along the front of the platform;
## - Quota Inspector Crackwell on her balcony north-east of it while the
##   show runs (stage 2), on a [ClipboardWatch] built from the save's
##   progress (the counter [constant OffWithHisHead.SHOW_ACTIONS]) and the
##   live [member Tuning.quest_minigames] cycle: drawn with her eyes on the
##   clipboard, or up with the opera glass;
## - Fennick Tumbly on the boards, waving, until he is dropped; the crowd
##   in front, chanting;
## - the stage gag: while the show runs, the Brute or the Vampire as a
##   player's active hero (or F1 Pretend active) pressing E on the stage
##   ([constant STAGE_RADIUS]) skips her next look-up, once per show (the
##   crowd looks away / weeps);
## - the finale when the fourth action completes the stage: the cabbage in
##   the basket, the crowd roars, Crackwell stamps QUOTA MET and leaves
##   ("Splendid. Next week, twelve."), Dimble sees the jam and faints;
## - after the quest, the certificate framed above the block with the cause
##   chosen.
##
## Time is injected through [method tick] ([member auto_step] runs it from
## [method _process]).

const CAUGHT_LINE: String = "Again, from the top."
const FINALE_LINE: String = "Splendid. Next week, twelve."
const SLIP_LINE: String = "And your slip, while I'm stamping. QUOTA MET."
const QUOTA_MET: String = "QUOTA MET"
const NOT_YET: String = "NOT YET"
const BUBBLE_TIME: float = 3.0
const STAMP_TIME: float = 1.4
## What each done action stamps over the scaffold.
const DONE_TEXT: Dictionary = {
	&"trapdoor": "TRAPDOOR OPEN",
	&"fennick": "FENNICK DROPPED",
	&"cabbage": "CABBAGE IN",
	&"jam": "SPLAT",
}
## What the crowd does for each hero's gag.
const GAG_TEXT: Dictionary = {
	&"brute": "THE CROWD LOOKS AWAY",
	&"vampire": "THE CROWD WEEPS",
}
## The spots, left to right along the front of the platform (local).
const SPOT_OFFSETS: Dictionary = {
	&"trapdoor": Vector2(-84, 24),
	&"fennick": Vector2(-28, 24),
	&"cabbage": Vector2(28, 24),
	&"jam": Vector2(84, 24),
}
## Crackwell's balcony (local).
const BALCONY := Vector2(190, -150)
## The block, where the certificate hangs (local).
const BLOCK := Vector2(52, -14)
## What the Guide calls the scaffold.
const GUIDE_ID: StringName = &"scaffold"
## A player this close to the scaffold is on the stage (the gag).
const STAGE_RADIUS: float = 160.0

## Crackwell's watch for the show running now.
var watch: ClipboardWatch
var auto_step: bool = true
## Crackwell's bubble (over the balcony).
var bubble: SpeechBubble
## The last world stamp shown (tests read its text).
var last_stamp: WorldStamp = null
## Players whose E this show listens to.
var _heard: Array[Player] = []


func _ready() -> void:
	add_to_group(&"scaffold_show")
	add_to_group(Guide.PLACES)
	for action: StringName in ClipboardWatch.ACTIONS:
		var spot := ScaffoldSpot.new()
		spot.name = "Spot" + String(action).capitalize()
		spot.action = action
		spot.position = SPOT_OFFSETS[action]
		add_child(spot)
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = BALCONY + Vector2(0, -50)
	_sync_watch()


## The Guide leads to the scaffold, never to one of its spots.
func guide_place(id: StringName) -> Node2D:
	return self if id == GUIDE_ID else null


## The spot for [param action].
func spot(action: StringName) -> ScaffoldSpot:
	return get_node_or_null(NodePath("Spot" + String(action).capitalize())) as ScaffoldSpot


## True while the show runs (stage 2) by day.
func is_running() -> bool:
	var data: SaveData = _data()
	return data != null and OffWithHisHead.show_runs(data) and data.time_phase == DayPhase.DAY


## True while Crackwell watches from her balcony (the show runs).
func crackwell_here() -> bool:
	return is_running()


## True while she is looking up (an action now is caught).
func looking_up() -> bool:
	return watch != null and watch.looking_up()


## An Interact at [param action]'s spot by [param player]: saved, stamped
## over the scaffold, and the finale when it completes the show.
func act(player: Player, action: StringName) -> ClipboardWatch.Result:
	if not is_running():
		return ClipboardWatch.Result.UNKNOWN
	_sync_watch()
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	var stamps_before: int = rules.data.stamps.size() if rules != null else 0
	var result: ClipboardWatch.Result = OffWithHisHead.act(rules, watch, action)
	match result:
		ClipboardWatch.Result.DONE:
			_stamp(String(DONE_TEXT.get(action, "")), WorldStamp.COLOR_GREEN, player)
			if OffWithHisHead.show_over(rules.data):
				_finale(rules.data.stamps.size() > stamps_before)
		ClipboardWatch.Result.CAUGHT:
			_stamp(CAUGHT_LINE.to_upper(), WorldStamp.COLOR_RED, player)
			bubble.say(CAUGHT_LINE, BUBBLE_TIME)
		ClipboardWatch.Result.NOT_YET:
			_stamp(NOT_YET, WorldStamp.COLOR_RED, player)
	if gs != null and (result == ClipboardWatch.Result.DONE or result == ClipboardWatch.Result.CAUGHT):
		gs.call(&"save")
	queue_redraw()
	return result


## The stage gag for [param player]: while the show runs, on the stage,
## with a hero who has one; once per show. Returns true when it was used.
func try_gag(player: Player) -> bool:
	if player == null or not is_running():
		return false
	if player.global_position.distance_to(global_position) > STAGE_RADIUS:
		return false
	var hero: StringName = _hero_for(player)
	if not OffWithHisHead.has_gag(hero):
		return false
	_sync_watch()
	if not watch.use_gag():
		return false
	_stamp(String(GAG_TEXT.get(hero, "")), WorldStamp.COLOR_GREEN, player)
	queue_redraw()
	return true


func tick(delta: float) -> void:
	_listen()
	if is_running():
		_sync_watch()
		watch.tick(delta)
	queue_redraw()


func _process(delta: float) -> void:
	if auto_step:
		tick(delta)


## Keeps [member watch] in step with the save (a load, F1, a stage change)
## and with the live tuning (F1 sliders).
func _sync_watch() -> void:
	var data: SaveData = _data()
	var tuning: QuestMinigameTuning = Tuning.quest_minigames
	if watch == null or watch.done != OffWithHisHead.actions_done(data):
		watch = OffWithHisHead.watch(data, tuning)
	elif tuning != null:
		watch.downs = tuning.clip_down
		watch.up_time = tuning.clip_up


## Connects every player's E in the region to the gag (once each).
func _listen() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p == null or _heard.has(p):
			continue
		_heard.append(p)
		p.skill_pressed.connect(func() -> void: try_gag(p))


func _finale(stamped: bool) -> void:
	var region: Region = Region.of(self)
	if region != null:
		last_stamp = WorldStamp.create(QUOTA_MET, global_position + Vector2(0, -110), 2.4,
			WorldStamp.COLOR_RED)
		region.add_child(last_stamp)
	bubble.say(SLIP_LINE if stamped else FINALE_LINE, BUBBLE_TIME)


func _hero_for(player: Player) -> StringName:
	var gs: Node = _game_state()
	if gs != null and gs.has_method(&"active_hero_for"):
		return gs.call(&"active_hero_for", player)
	return player.active_hero_id()


func _stamp(text: String, color: Color, player: Player) -> void:
	var region: Region = Region.of(self)
	if region == null or text == "":
		return
	var at: Vector2 = (player.global_position if player != null else global_position) \
			+ Vector2(0, -48)
	last_stamp = WorldStamp.create(text, at, STAMP_TIME, color)
	region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	var data: SaveData = _data()
	var stage: int = OffWithHisHead.stage(data)
	var done: int = OffWithHisHead.actions_done(data)
	var font: Font = ThemeDB.fallback_font
	var wood := Color(0.35, 0.25, 0.15)
	# The trapdoor: a dark hole once open.
	var trap: Vector2 = Vector2(-28, -22)
	draw_rect(Rect2(trap - Vector2(16, 8), Vector2(32, 16)),
		Color(0.05, 0.05, 0.06) if done >= 1 else wood.lightened(0.15))
	draw_rect(Rect2(trap - Vector2(16, 8), Vector2(32, 16)), wood, false, 2.0)
	# Fennick on the trapdoor, waving, until he is dropped.
	if stage >= 0 and done < 2 and not OffWithHisHead.is_done(data):
		draw_circle(trap + Vector2(0, -10), 7.0, Color(0.85, 0.75, 0.6))
		draw_rect(Rect2(trap + Vector2(-6, -4), Vector2(12, 12)), Color(0.75, 0.7, 0.55))
		draw_line(trap + Vector2(6, -6), trap + Vector2(14, -16), Color(0.85, 0.75, 0.6), 2.0)
	# The basket, with the cabbage in it once swapped.
	var basket: Vector2 = Vector2(12, -14)
	draw_rect(Rect2(basket - Vector2(10, 6), Vector2(20, 12)), Color(0.6, 0.48, 0.25))
	if done >= 3:
		draw_circle(basket + Vector2(0, -6), 7.0, Color(0.45, 0.75, 0.3))
	# The block, the jam on it, and the certificate framed above it.
	draw_rect(Rect2(BLOCK - Vector2(12, 8), Vector2(24, 16)), wood.darkened(0.2))
	if done >= 4:
		draw_circle(BLOCK + Vector2(0, -4), 9.0, Color(0.75, 0.05, 0.15, 0.85))
		draw_circle(BLOCK + Vector2(10, 4), 4.0, Color(0.75, 0.05, 0.15, 0.85))
	var cause: StringName = OffWithHisHead.cause(data)
	if OffWithHisHead.is_done(data) and cause != &"":
		var frame := Rect2(BLOCK + Vector2(-34, -62), Vector2(68, 30))
		draw_rect(frame, Color(0.95, 0.92, 0.82))
		draw_rect(frame, Color(0.55, 0.4, 0.15), false, 3.0)
		draw_string(font, frame.position + Vector2(0, 12), "Cause of death:",
			HORIZONTAL_ALIGNMENT_CENTER, frame.size.x, 8, Color(0.2, 0.15, 0.1))
		draw_string(font, frame.position + Vector2(0, 25), String(OffWithHisHead.CAUSE_TEXT[cause]),
			HORIZONTAL_ALIGNMENT_CENTER, frame.size.x, 10, Color(0.2, 0.15, 0.1))
	# The crowd, chanting, in front of the scaffold while the show runs.
	if is_running():
		for i: int in 9:
			var at := Vector2(-120 + i * 30, 96 + (i % 2) * 10)
			draw_circle(at, 7.0, Color(0.5 + 0.04 * float(i % 3), 0.45, 0.4))
		_draw_crackwell(font)


func _draw_crackwell(font: Font) -> void:
	# Placeholder: a balcony, and Crackwell in a grey suit with a clipboard:
	# head bowed over it, or up with the opera glass (a red eye).
	draw_rect(Rect2(BALCONY + Vector2(-34, 6), Vector2(68, 10)), Color(0.45, 0.42, 0.4))
	for i: int in 5:
		draw_line(BALCONY + Vector2(-30 + i * 15, 16), BALCONY + Vector2(-30 + i * 15, 30),
			Color(0.45, 0.42, 0.4), 2.0)
	draw_rect(Rect2(BALCONY + Vector2(-8, -18), Vector2(16, 24)), Color(0.4, 0.4, 0.45))
	draw_rect(Rect2(BALCONY + Vector2(6, -10), Vector2(10, 12)), Color(0.85, 0.8, 0.65))
	if looking_up():
		draw_circle(BALCONY + Vector2(0, -26), 8.0, Color(0.85, 0.72, 0.6))
		draw_circle(BALCONY + Vector2(4, -28), 4.0, Color(0.9, 0.1, 0.1))
		draw_string(font, BALCONY + Vector2(-40, -44), "WATCHING",
			HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(0.95, 0.2, 0.15))
	else:
		draw_circle(BALCONY + Vector2(2, -22), 8.0, Color(0.85, 0.72, 0.6))
		draw_string(font, BALCONY + Vector2(-40, -44), "writing...",
			HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(0.8, 0.8, 0.8))
