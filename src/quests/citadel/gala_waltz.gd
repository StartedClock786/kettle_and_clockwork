class_name GalaWaltz
extends Area2D
## The music stand by Mortimer's wardrobe (Slice 4 plan sections 4.5 and 4.8
## quest 9): the Dance route of *The Skeleton in the Closet*, built as a
## **stand-in** (tagged [code]hero_standin[/code] in the scene) until the
## Necromancer's slice. While the Gala stage runs and Mortimer is in his
## wardrobe (not dressed), the Necromancer (the rig's active hero, or F1
## Pretend active) strikes up the waltz with one Interact; anyone else gets
## a red "NECROMANCERS ONLY" stamp.
##
## Then every Interact here is a step ([WaltzBeat]): on the beat it is a
## hit; off it (or a beat let pass) a bone pops off Mortimer and the guests
## applaud. At [member QuestMinigameTuning.waltz_hits] hits he spins,
## catches his own skull and waltzes in through the back gate
## ([method MortimerWardrobe.finish_dance]). No limit on misses. Nothing of
## a dance in progress is saved. Time is injected through [method tick].

const RADIUS: float = 20.0
const PROMPT: String = "Strike up the waltz"
const STEP_PROMPT: String = "Interact on the beat"
const REFUSED_TEXT: String = "NECROMANCERS ONLY"
const HIT_TEXT: String = "STEP!"

@export var mortimer_path: NodePath = ^"../MortimerWardrobe"

## The dance running, or null.
var beat: WaltzBeat = null
var auto_step: bool = true
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
var _prompt: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"gala_waltz")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(160, 0)
	_prompt.position = Vector2(-80, 14)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	refresh()


func mortimer() -> MortimerWardrobe:
	return get_node_or_null(mortimer_path) as MortimerWardrobe


func is_dancing() -> bool:
	return beat != null


## True while a dance can start here: the Gala stage runs, Mortimer is in
## his wardrobe and not dressed. The hero check is [method is_necromancer].
func can_start() -> bool:
	var m: MortimerWardrobe = mortimer()
	var data: SaveData = _data()
	return m != null and m.in_wardrobe() and SkeletonCloset.gala_runs(data) \
		and not SkeletonCloset.dressed(data)


## True when [param player]'s active hero reads as the Necromancer (F1
## Pretend active counts).
func is_necromancer(player: Player) -> bool:
	var gs: Node = _game_state()
	var hero: StringName = gs.call(&"active_hero_for", player) as StringName \
		if gs != null and gs.has_method(&"active_hero_for") else player.active_hero_id()
	return hero == SkeletonCloset.NECROMANCER


func is_prompt_showing() -> bool:
	return _prompt.visible


func refresh() -> void:
	var on: bool = is_dancing() or can_start()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	var near: bool = false
	if on and is_inside_tree():
		for p: Player in _players():
			if not p.has_modal() and p.global_position.distance_to(global_position) <= 56.0 \
					and (is_dancing() or is_necromancer(p)):
				near = true
				break
	_prompt.text = STEP_PROMPT if is_dancing() else PROMPT
	_prompt.visible = near
	queue_redraw()


## Called by a player's interact sensor: starts the dance, or (dancing) a
## step. Returns true when it did either.
func interact(player: Player) -> bool:
	if is_dancing():
		step()
		return true
	if not can_start():
		return false
	if not is_necromancer(player):
		_stamp(REFUSED_TEXT, WorldStamp.COLOR_RED)
		return false
	if not mortimer().start_dance():
		return false
	var t: QuestMinigameTuning = Tuning.quest_minigames
	beat = WaltzBeat.new(t.waltz_beat, t.waltz_window, t.waltz_hits)
	refresh()
	return true


## One step now: a hit, or a bone off.
func step() -> WaltzBeat.Press:
	if beat == null:
		return WaltzBeat.Press.OVER
	var m: MortimerWardrobe = mortimer()
	var got: WaltzBeat.Press = beat.press()
	match got:
		WaltzBeat.Press.HIT:
			_stamp(HIT_TEXT, WorldStamp.COLOR_GREEN)
		WaltzBeat.Press.MISS:
			if m != null:
				m.pop_bone()
		WaltzBeat.Press.DONE:
			beat = null
			if m != null:
				m.finish_dance()
	refresh()
	return got


## One tick (every physics tick; tests call it): beats let pass pop bones;
## the dance stops if Mortimer stopped dancing (the stage ended).
func tick(delta: float) -> void:
	if beat != null:
		var m: MortimerWardrobe = mortimer()
		if m == null or not m.is_dancing():
			beat = null
		else:
			for i: int in beat.tick(delta):
				m.pop_bone()
	refresh()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


func _stamp(text: String, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -40), 0.8, color)
	parent.add_child(last_stamp)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	return region.players() if region != null else []


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: a music stand with a waltz on it; while dancing, a ring
	# that closes on each beat (green inside the window).
	draw_line(Vector2(0, 0), Vector2(0, -22), Color(0.25, 0.22, 0.2), 2.0)
	draw_rect(Rect2(-10, -32, 20, 12), Color(0.95, 0.93, 0.86))
	for i: int in 3:
		draw_line(Vector2(-8, -29 + 3 * i), Vector2(8, -29 + 3 * i), Color(0.3, 0.3, 0.3), 1.0)
	if beat != null:
		var r: float = lerpf(30.0, 8.0, beat.progress())
		var c: Color = Color(0.4, 0.9, 0.4) if beat.in_window() else Color(0.95, 0.85, 0.5)
		draw_arc(Vector2(0, -44), r, 0.0, TAU, 24, c, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(-30, -62), "%d / %d" % [beat.hits, beat.target],
			HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.95, 0.9, 0.7))
