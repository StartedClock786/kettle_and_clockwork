class_name PendingHall
extends Node2D
## The Hall of Windows itself for *Pending Deceased* (Slice 4 plan section
## 4.8 quest 2; Side Quests doc, Side Quest 1): the display over the windows
## ("NOW SERVING: 1" for forty years), the ticket machine, the benches full
## of waiting ghosts, the Stamp Card HUD and the montage.
##
## - The Stamp Card ([StampCard]) is in the HUD of every player in the hall
##   while stage 1 runs, and nowhere else (it lives and dies with the hall).
## - When the quest is done in this hall (Pendleworth's talk at Window 1
##   ends), the montage runs: THUNK, THUNK, THUNK, one ghost after another
##   takes its papers and fades, the display flips faster and faster up to
##   the heroes' ticket ([method PendingDeceased.display_number]), and last
##   Pendleworth fades (Mrs. Higgle goes with him). A hall loaded with the quest done is empty and shows
##   the ticket at once.
##
## Time is injected through [method tick].

## Ghosts waiting on the benches (Pendleworth and Mrs. Higgle are apart).
const GHOSTS: int = 8
## The first THUNK after the talk ends, then one ghost every
## [constant GHOST_STEP] seconds; Pendleworth fades [constant LAST_STEP]
## after the last ghost.
const FIRST_THUNK: float = 0.6
const GHOST_STEP: float = 0.5
const LAST_STEP: float = 1.0
const THUNK: String = "THUNK"
## Where the display hangs (local).
const DISPLAY_POINT: Vector2 = Vector2(256, 18)
## The ghosts' seats (local).
const SEATS: Array[Vector2] = [
	Vector2(136, 188), Vector2(160, 188), Vector2(184, 188), Vector2(208, 188),
	Vector2(312, 188), Vector2(336, 188), Vector2(360, 188), Vector2(432, 188),
]
const MACHINE_POINT: Vector2 = Vector2(464, 236)

enum State { WAITING, MONTAGE, EMPTY }

var state: State = State.WAITING
## Seconds into the montage.
var montage_time: float = 0.0
## Ghosts still waiting.
var ghosts_left: int = GHOSTS
var auto_step: bool = true
## The last THUNK shown (tests read it).
var last_stamp: WorldStamp = null


func _ready() -> void:
	add_to_group(&"pending_hall")
	z_index = -1
	if PendingDeceased.is_done(_data()):
		state = State.EMPTY
		ghosts_left = 0
	queue_redraw()


## The number the display shows now.
func display_number() -> int:
	var data: SaveData = _data()
	match state:
		State.EMPTY:
			return PendingDeceased.display_number(data)
		State.MONTAGE:
			var final: int = PendingDeceased.ticket(data)
			var t: float = clampf(montage_time / montage_length(), 0.0, 1.0)
			return clampi(int(round(lerpf(float(PendingDeceased.STUCK_NUMBER), float(final), t * t))),
				PendingDeceased.STUCK_NUMBER, final)
	return PendingDeceased.STUCK_NUMBER


## "NOW SERVING: 9,812".
func display_text() -> String:
	return "NOW SERVING: %s" % StampChain.format_number(display_number())


## The montage's length, Pendleworth's fade included.
func montage_length() -> float:
	return FIRST_THUNK + GHOST_STEP * float(GHOSTS - 1) + LAST_STEP


func is_montage_running() -> bool:
	return state == State.MONTAGE


## The Stamp Cards in the players' HUDs now.
func cards() -> Array[StampCard]:
	var out: Array[StampCard] = []
	for p: Player in _players():
		var hud: Node = p.get_node_or_null(^"HUD")
		if hud == null:
			continue
		var card: StampCard = hud.get_node_or_null(^"StampCard") as StampCard
		if card != null and not card.is_queued_for_deletion():
			out.append(card)
	return out


func tick(delta: float) -> void:
	var data: SaveData = _data()
	_update_cards(PendingDeceased.card_runs(data))
	match state:
		State.WAITING:
			if PendingDeceased.is_done(data):
				state = State.MONTAGE
				montage_time = 0.0
		State.MONTAGE:
			var before: float = montage_time
			montage_time += delta
			for i: int in GHOSTS:
				var at: float = FIRST_THUNK + GHOST_STEP * float(i)
				if before < at and montage_time >= at:
					ghosts_left = GHOSTS - 1 - i
					_thunk(ghosts_left)
			if montage_time >= montage_length():
				state = State.EMPTY
				ghosts_left = 0
				for node: Node in get_tree().get_nodes_in_group(&"pending_people"):
					if node is Pendleworth:
						(node as Pendleworth).fade_out()
				for node: Node in get_tree().get_nodes_in_group(&"pending_clues"):
					if node is HallClue:
						(node as HallClue).leave()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


func _exit_tree() -> void:
	_update_cards(false)


func _update_cards(want: bool) -> void:
	for p: Player in _players():
		var hud: Node = p.get_node_or_null(^"HUD")
		if hud == null:
			continue
		var card: Node = hud.get_node_or_null(^"StampCard")
		if want and card == null:
			hud.add_child(StampCard.create(_game_state()))
		elif not want and card != null:
			hud.remove_child(card)
			card.queue_free()


func _thunk(i: int) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	last_stamp = WorldStamp.create(THUNK, to_global(SEATS[i] + Vector2(0, -40)), 0.6,
		WorldStamp.COLOR_RED)
	region.add_child(last_stamp)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	if region == null:
		return []
	return region.players()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	# The display over the windows.
	draw_rect(Rect2(DISPLAY_POINT + Vector2(-90, -12), Vector2(180, 22)), Color(0.08, 0.08, 0.1))
	draw_string(ThemeDB.fallback_font, DISPLAY_POINT + Vector2(-90, 4), display_text(),
		HORIZONTAL_ALIGNMENT_CENTER, 180, 13, Color(0.95, 0.7, 0.2))
	# The benches.
	draw_rect(Rect2(72, 194, 152, 8), Color(0.4, 0.28, 0.16))
	draw_rect(Rect2(296, 194, 152, 8), Color(0.4, 0.28, 0.16))
	# The ticket machine.
	draw_rect(Rect2(MACHINE_POINT + Vector2(-10, -20), Vector2(20, 26)), Color(0.55, 0.15, 0.12))
	draw_rect(Rect2(MACHINE_POINT + Vector2(-4, -14), Vector2(8, 3)), Color(0.95, 0.92, 0.8))
	# The waiting ghosts, fading one by one in the montage.
	for i: int in SEATS.size():
		var gone: bool = i >= ghosts_left if state != State.WAITING else false
		if state == State.EMPTY or gone:
			continue
		draw_circle(SEATS[i] + Vector2(0, -12), 8.0, Color(0.82, 0.88, 0.95, 0.45))
		draw_rect(Rect2(SEATS[i] + Vector2(5, -8), Vector2(5, 6)), Color(0.95, 0.92, 0.8, 0.5))
