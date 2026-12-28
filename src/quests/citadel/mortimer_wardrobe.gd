class_name MortimerWardrobe
extends Talkable
## Great-Grandpa Mortimer Pompington in the old wardrobe at Pompington
## Manor's back gate (Slice 4 plan section 4.8 quest 9; Side Quests doc, Side
## Quest 8): a cheerful skeleton in a moth-eaten dinner jacket and a dusty
## top hat. He gives *The Skeleton in the Closet*: talking to him is the TALK
## event for [constant SkeletonCloset.MORTIMER]. He is out on Gala nights
## only (a [PhaseOnly] child, night).
##
## This node is Mortimer; the wardrobe is drawn at [member wardrobe_at].
##
## - **Before the quest** the wardrobe knocks; until the Necromancer is
##   recruited (or an F1 stand-in) he plays his "not now" title.
## - **The Gala stage:**
##   - a talk with all three makeover pieces held dresses him
##     ([constant SkeletonCloset.DRESSED], saved) and he follows his leg
##     to the front door at [member QuestMinigameTuning.follow_speed],
##     waiting like Dossie while the nearest player is farther than
##     [member QuestMinigameTuning.follow_wait_distance]; at the door the
##     footman asks his name (three bubbles) and he goes in (the Makeover);
##   - the Brute (the rig's own body) picks the wardrobe up instead of
##     talking ("Pick up"), carries it at
##     [member QuestMinigameTuning.carry_speed_mult] of his speed and puts
##     it down with Interact; within [constant SkeletonCloset.DOOR_REACH] of
##     the front door he sets it down, "Ta-da!" (the Delivery). Swapping off
##     the Brute or leaving puts it down where it is; a wipe puts it back by
##     the gate. Nothing of the carry is saved;
##   - the [GalaWaltz] stand-in dances him in through the back gate (the
##     Dance): [method start_dance], [method pop_bone],
##     [method finish_dance].
## - **In the Gala** (the reunion stage on) he is gone from the city; a
##   scene loaded then has no wardrobe.
##
## Time is injected through [method tick].

enum State { WARDROBE, WALKING, AT_DOOR, DANCING, CARRIED, TA_DA, GONE }

const PICK_UP: String = "Pick up"
const PUT_DOWN: String = "Put down"
const NAME_LINE: String = "Name?"
const MORTIMER_LINE: String = "Mortimer Pompington."
const LIST_LINE: String = "...You're on the list, sir. You've been on it for two hundred years."
const TA_DA_LINE: String = "Ta-da!"
const POP_TEXT: String = "POP! *applause*"
const DANCE_DONE_LINE: String = "*He spins, catches his own skull, and waltzes in.*"
## The footman exchange: when each line starts (s) and when he goes in.
const EXCHANGE_TIMES: Array[float] = [0.0, 1.5, 3.0]
const EXCHANGE_END: float = 6.0
## How long he stands by the door after "Ta-da!" (or after the dance)
## before he is gone.
const TA_DA_TIME: float = 1.5
const BUBBLE_TIME: float = 2.5
## The wardrobe rides this far above the carrier's feet.
const CARRY_OFFSET: Vector2 = Vector2(0, -6)

## The front door (global) and how close the carried wardrobe must come.
@export var door_at: Vector2 = SkeletonCloset.FRONT_DOOR
@export var door_reach: float = SkeletonCloset.DOOR_REACH
## Where the footman with the list stands (his bubble), global.
@export var list_footman_at: Vector2 = SkeletonCloset.LIST_FOOTMAN
## His walk to the door (global points; the first is replaced by where he
## stands when he sets off).
@export var leg_path: PackedVector2Array = PackedVector2Array(SkeletonCloset.LEG)

var state: State = State.WARDROBE
var auto_step: bool = true
## The wardrobe's place (global): the back gate, or wherever the Brute put
## it down this visit.
var wardrobe_at: Vector2 = Vector2.INF
## The gate's spot (where he was placed).
var home: Vector2 = Vector2.ZERO
## His walk to the door while he walks.
var route: TourRoute = null
## The rig carrying the wardrobe, or null.
var carrier: Player = null
## Seconds into the footman exchange, the "Ta-da!" or the dance's end.
var timer: float = 0.0
## The exchange lines said so far.
var said: int = 0
## Bones popped off during this visit's dance.
var bones_popped: int = 0
## His own bubble and the list footman's.
var bubble: SpeechBubble
var footman_bubble: SpeechBubble
## The route he left by this visit (drawn: the empty wardrobe stays where
## he left it until the scene is left).
var left_by: StringName = &""
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null


## Not while he is carried or dances: he moves with the hero then.
func is_solid() -> bool:
	return is_visible_in_tree() and state in [State.WARDROBE, State.WALKING, State.AT_DOOR]


func _ready() -> void:
	if npc_id == &"":
		npc_id = SkeletonCloset.MORTIMER
	if speaker_name == "":
		speaker_name = "Mortimer"
	if dialogue_file == "":
		dialogue_file = SkeletonCloset.DIALOGUE
	start_title = "mortimer"
	gated_quest = SkeletonCloset.QUEST
	not_now_title = "mortimer_waiting"
	draw_body = false
	super._ready()
	add_to_group(&"skeleton_closet_people")
	home = global_position
	wardrobe_at = home
	bubble = SpeechBubble.new()
	add_child(bubble)
	footman_bubble = SpeechBubble.new()
	footman_bubble.top_level = true
	add_child(footman_bubble)
	footman_bubble.global_position = list_footman_at + SpeechBubble.OFFSET
	talked.connect(_on_talked_self)
	if SkeletonCloset.at_gala(_data()):
		_leave()
		state = State.GONE
	elif SkeletonCloset.dressed(_data()) and SkeletonCloset.gala_runs(_data()):
		_set_off()
	queue_redraw()


func is_gone() -> bool:
	return state == State.GONE


func is_carried() -> bool:
	return state == State.CARRIED


func is_walking() -> bool:
	return state == State.WALKING


func is_dancing() -> bool:
	return state == State.DANCING


## True while he is in the wardrobe, where a talk, a pick-up or the waltz
## can reach him.
func in_wardrobe() -> bool:
	return state == State.WARDROBE


## True when [param player] would pick the wardrobe up rather than talk.
func wants_carry(player: Player) -> bool:
	return player != null and SkeletonCloset.can_carry(_data(), player.active_hero_id())


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	var data: SaveData = _data()
	match state:
		State.WARDROBE:
			if is_talking():
				return
			if SkeletonCloset.at_gala(data):
				_leave()
				state = State.GONE
			elif SkeletonCloset.dressed(data) and SkeletonCloset.gala_runs(data):
				_set_off()
		State.WALKING:
			if SkeletonCloset.at_gala(data):
				_leave()
				state = State.GONE
			else:
				global_position = route.step(delta, nearest_player_distance(),
					Tuning.quest_minigames.follow_speed, Tuning.quest_minigames.follow_wait_distance)
				if route.arrived():
					state = State.AT_DOOR
					timer = 0.0
					said = 0
					_exchange(0.0)
		State.AT_DOOR:
			_exchange(delta)
		State.CARRIED:
			_carry_tick()
		State.TA_DA:
			timer += delta
			if timer >= TA_DA_TIME:
				_leave()
				state = State.GONE
		State.DANCING:
			if not SkeletonCloset.gala_runs(data):
				state = State.WARDROBE
				_set_interactable(true)
	queue_redraw()


## The distance to the nearest player in this scene (INF with none).
func nearest_player_distance() -> float:
	var best: float = INF
	if not is_inside_tree():
		return best
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null:
			best = minf(best, p.global_position.distance_to(global_position))
	return best


func interact(player: Player) -> DialogueBox:
	match state:
		State.CARRIED:
			if player == carrier:
				put_down()
			return null
		State.WARDROBE:
			if wants_carry(player):
				pick_up(player)
				return null
			return super.interact(player)
	return null


func prompt_text() -> String:
	if state == State.CARRIED:
		return PUT_DOWN
	for p: Player in _players():
		if p.global_position.distance_to(global_position) <= prompt_radius and wants_carry(p):
			return PICK_UP
	return PROMPT


func update_prompt() -> void:
	if state != State.WARDROBE and state != State.CARRIED:
		_prompt.visible = false
		return
	if state == State.CARRIED:
		_prompt.text = PUT_DOWN
		_prompt.visible = carrier != null and not carrier.has_modal()
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


func _exit_tree() -> void:
	_release_carrier()


# --- the Makeover ---


## A talk ended: with the three pieces held he puts them on and sets off.
func _on_talked_self(_id: StringName, _player: Player) -> void:
	if state != State.WARDROBE or not SkeletonCloset.can_dress(_data()):
		return
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"set_flag", SkeletonCloset.DRESSED, true)
	_set_off()


## He steps out and walks to the door from where he stands.
func _set_off() -> void:
	var path := PackedVector2Array(leg_path)
	path[0] = global_position
	route = TourRoute.new(path)
	state = State.WALKING
	_set_interactable(false)


## The footman exchange at the door, then in he goes.
func _exchange(delta: float) -> void:
	timer += delta
	while said < EXCHANGE_TIMES.size() and timer >= EXCHANGE_TIMES[said]:
		match said:
			0:
				footman_bubble.say(NAME_LINE, BUBBLE_TIME)
			1:
				bubble.say(MORTIMER_LINE, BUBBLE_TIME)
			2:
				footman_bubble.say(LIST_LINE, BUBBLE_TIME + 0.5)
		said += 1
	if timer >= EXCHANGE_END:
		_arrive(SkeletonCloset.MAKEOVER)
		_leave()
		state = State.GONE


# --- the Delivery ---


## The Brute lifts the wardrobe, him inside.
func pick_up(player: Player) -> bool:
	if state != State.WARDROBE or not wants_carry(player):
		return false
	carrier = player
	player.carrying = self
	player.carry_mult = Tuning.quest_minigames.carry_speed_mult
	if not player.wiped.is_connected(_on_carrier_wiped):
		player.wiped.connect(_on_carrier_wiped)
	state = State.CARRIED
	_carry_tick()
	return true


## The wardrobe goes down where it is (him still inside).
func put_down() -> void:
	if state != State.CARRIED:
		return
	_release_carrier()
	state = State.WARDROBE
	_set_interactable(true)
	queue_redraw()


## A wipe: the wardrobe is back by the gate.
func _on_carrier_wiped() -> void:
	if state != State.CARRIED:
		return
	put_down()
	global_position = home
	wardrobe_at = home


func _carry_tick() -> void:
	if not _carrier_ok():
		put_down()
		return
	global_position = carrier.global_position + CARRY_OFFSET
	wardrobe_at = global_position
	carrier.carry_mult = Tuning.quest_minigames.carry_speed_mult
	if global_position.distance_to(door_at) <= door_reach:
		_release_carrier()
		if _arrive(SkeletonCloset.DELIVERY):
			bubble.say(TA_DA_LINE, BUBBLE_TIME)
			state = State.TA_DA
			timer = 0.0
		else:
			state = State.WARDROBE
			_set_interactable(true)


## The carrier still carries: in the tree, the Brute as its body, the Gala
## stage running.
func _carrier_ok() -> bool:
	return carrier != null and is_instance_valid(carrier) and carrier.is_inside_tree() \
		and carrier.active_hero_id() == SkeletonCloset.BRUTE \
		and SkeletonCloset.gala_runs(_data())


func _release_carrier() -> void:
	if carrier != null and is_instance_valid(carrier):
		if carrier.carrying == self:
			carrier.carrying = null
			carrier.carry_mult = 1.0
		if carrier.wiped.is_connected(_on_carrier_wiped):
			carrier.wiped.disconnect(_on_carrier_wiped)
	carrier = null


# --- the Dance (the stand-in drives these) ---


## He steps out of the wardrobe to dance. False unless he is in it.
func start_dance() -> bool:
	if state != State.WARDROBE:
		return false
	state = State.DANCING
	bones_popped = 0
	_set_interactable(false)
	return true


## A miss: a bone pops off, and the guests applaud.
func pop_bone() -> void:
	bones_popped += 1
	_stamp(POP_TEXT, WorldStamp.COLOR_GREEN)


## The last beat: he spins, catches his skull and waltzes in through the
## back gate. True when he got in.
func finish_dance() -> bool:
	if state != State.DANCING:
		return false
	if not _arrive(SkeletonCloset.DANCE):
		state = State.WARDROBE
		_set_interactable(true)
		return false
	bubble.say(DANCE_DONE_LINE, BUBBLE_TIME)
	state = State.TA_DA
	timer = 0.0
	return true


# --- shared ---


## He is in by [param route] (the save, through QuestRules). True when the
## Gala stage ended now.
func _arrive(p_route: StringName) -> bool:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	if rules == null or not SkeletonCloset.arrive(rules, p_route):
		return false
	left_by = p_route
	if gs.has_method(&"save"):
		gs.call(&"save")
	return true


func _set_interactable(on: bool) -> void:
	if on:
		if not is_in_group(&"interactables"):
			add_to_group(&"interactables")
		if not is_in_group(&"talkables"):
			add_to_group(&"talkables")
	else:
		remove_from_group(&"interactables")
		remove_from_group(&"talkables")
		if _prompt != null:
			_prompt.visible = false


## Gone for good: out of the interactables, hidden in every phase (his
## [PhaseOnly] goes with him). The empty wardrobe stays drawn this visit if
## he left it now.
func _leave() -> void:
	_release_carrier()
	_set_interactable(false)
	remove_from_group(&"poi")
	monitorable = false
	var po: PhaseOnly = PhaseOnly.of(self)
	if po != null:
		po.remove_from_group(&"phase_only")
		remove_child(po)
		po.queue_free()
	visible = left_by != &""


func _stamp(text: String, color: Color) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -56), 1.2, color)
	region.add_child(last_stamp)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	return region.players() if region != null else []


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var w: Vector2 = wardrobe_at - global_position if wardrobe_at != Vector2.INF else Vector2.ZERO
	var wood := Color(0.42, 0.28, 0.16)
	var bone := Color(0.93, 0.91, 0.84)
	# The wardrobe (placeholder): tall, dark wood, two doors; open once he
	# is out of it.
	var lifted: Vector2 = w + (Vector2(0, -14) if state == State.CARRIED else Vector2.ZERO)
	if state != State.CARRIED:
		draw_colored_polygon(_ellipse(w + Vector2(0, 2), Vector2(18, 6)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(lifted + Vector2(-16, -62), Vector2(32, 62)), wood)
	draw_rect(Rect2(lifted + Vector2(-16, -62), Vector2(32, 62)), wood.darkened(0.5), false, 1.5)
	var out: bool = state != State.WARDROBE and state != State.CARRIED
	if out:
		draw_rect(Rect2(lifted + Vector2(-13, -58), Vector2(26, 56)), Color(0.12, 0.08, 0.05))
		if state == State.GONE:
			return
	else:
		draw_line(lifted + Vector2(0, -60), lifted + Vector2(0, -2), wood.darkened(0.5), 1.5)
		# A skull in a top hat peering out of the door's gap.
		draw_circle(lifted + Vector2(4, -44), 5.0, bone)
		draw_rect(Rect2(lifted + Vector2(-1, -56), Vector2(10, 6)), Color(0.15, 0.15, 0.18))
		return
	# Mortimer out of the wardrobe: a skeleton in a dinner jacket and top hat;
	# the makeover's wig, mask and cravat once dressed.
	var data: SaveData = _data()
	var sway: float = sin(timer * 6.0) * 4.0 if state == State.DANCING else 0.0
	var body := Vector2(sway, 0)
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(10, 4)), Color(0, 0, 0, 0.3))
	draw_line(body + Vector2(-4, 0), body + Vector2(-3, -14), bone, 2.0)
	draw_line(body + Vector2(4, 0), body + Vector2(3, -14), bone, 2.0)
	draw_rect(Rect2(body + Vector2(-7, -28), Vector2(14, 14)), Color(0.15, 0.15, 0.2))
	draw_circle(body + Vector2(0, -34), 7.0, bone)
	draw_circle(body + Vector2(-2.5, -35), 1.5, Color(0.1, 0.1, 0.1))
	draw_circle(body + Vector2(2.5, -35), 1.5, Color(0.1, 0.1, 0.1))
	if SkeletonCloset.dressed(data):
		draw_circle(body + Vector2(0, -40), 8.0, Color(0.96, 0.96, 0.98))
		draw_rect(Rect2(body + Vector2(-6, -37), Vector2(12, 4)), Color(0.35, 0.1, 0.35))
		draw_rect(Rect2(body + Vector2(-3, -28), Vector2(6, 5)), Color(0.98, 0.96, 0.9))
	else:
		draw_rect(Rect2(body + Vector2(-6, -48), Vector2(12, 8)), Color(0.15, 0.15, 0.18))
	for i: int in mini(bones_popped, 6):
		draw_line(Vector2(-20 + 8 * i, 2), Vector2(-15 + 8 * i, 0), bone, 2.0)
