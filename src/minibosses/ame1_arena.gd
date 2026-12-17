class_name Ame1Arena
extends Node2D
## AME-1's fight in the Impound Vault (Slice 4 plan sections 4.8 quest 5 and
## 4.9), placed in the vault's [Region] scene. The doors lock as in the
## Slice 3 boss fight ([BossArena]):
##
## - **Present** only while *Death and Taxes*' AME-1 stage runs: the arena
##   places [Ame1] (dormant) at [member boss_at] when the scene loads.
##   Before the stage, and after it, the vault holds only the scythe rack.
## - **Start:** the first player to walk into [member fight_rect] (or the
##   first hit on it) starts the fight: it wakes (its guards come in), the
##   doors lock (the exit gate stops working and its bars block the way)
##   and every player's HUD gets a [BossBar].
## - **Wipe:** the fight resets (full HP, no tag, guards gone, dormant at
##   its start, doors open, bars gone); the region sends the party to the
##   last rested Campfire.
## - **Win:** "CASE CLOSED"; the doors unlock and the arena reports the
##   DEFEAT quest event for [constant DeathAndTaxes.AME1] (the quest moves
##   to the Reaper's return; nothing is paid here).
## - **The scythe rack:** the Reaper's scythe hangs there, tagged
##   "IMPOUNDED", until AME-1 is beaten; then the rack is empty.

enum State { IDLE, FIGHTING, WON }

signal fight_started
signal fight_reset
signal fight_won

const AME1_SCENE: String = "res://scenes/ame1.tscn"
const BARS_COLOR: Color = Color(0.25, 0.22, 0.2)

@export var exit_gate_path: NodePath = ^"../ExitGate"
@export var bars_path: NodePath = ^"../DoorBars"
@export var guard_spawns_path: NodePath = ^"../GuardSpawns"
## Where AME-1 stands (world).
@export var boss_at: Vector2 = Vector2(384, 160)
## Players inside this rect (world) start the fight.
@export var fight_rect: Rect2 = Rect2(32, 32, 704, 352)
## Where the scythe rack stands (local).
@export var rack_at: Vector2 = Vector2(672, 64)

var state: State = State.IDLE
var boss: Ame1 = null
var exit_gate: RegionGate = null
var bars: StaticBody2D = null
var boss_bars: Array[BossBar] = []

var _set_up: bool = false
var _locked: bool = false


func _ready() -> void:
	z_index = -1
	add_to_group(&"ame1_arenas")
	exit_gate = get_node_or_null(exit_gate_path) as RegionGate
	bars = get_node_or_null(bars_path) as StaticBody2D
	_set_bars(false)
	_setup.call_deferred()


## Reads the save once the region is ready: AME-1 is placed only while its
## stage runs.
func _setup() -> void:
	if _set_up:
		return
	_set_up = true
	_wire_players()
	if DeathAndTaxes.ame1_runs(_data()) and boss == null:
		place_boss()
	queue_redraw()


## Places AME-1 (dormant) at [member boss_at]. Returns it.
func place_boss() -> Ame1:
	var packed: PackedScene = load(AME1_SCENE) as PackedScene
	boss = packed.instantiate() as Ame1
	boss.name = "Ame1"
	boss.position = boss_at
	boss.guard_points = _guard_points()
	var parent: Node = get_parent() if get_parent() != null else self
	parent.add_child(boss)
	boss.died.connect(_on_boss_died)
	boss.damaged.connect(_on_boss_damaged)
	return boss


func _physics_process(_delta: float) -> void:
	if not _set_up:
		_setup()
	_wire_players()
	if state == State.IDLE and boss != null and is_instance_valid(boss) and boss.alive:
		for p: Player in _players():
			if fight_rect.has_point(p.global_position):
				start_fight()
				break
	queue_redraw()


func is_fighting() -> bool:
	return state == State.FIGHTING


func doors_locked() -> bool:
	return _locked


## Starts the fight (once): AME-1 wakes, the doors lock, the boss bars show.
func start_fight() -> void:
	if state != State.IDLE or boss == null or not boss.alive:
		return
	state = State.FIGHTING
	boss.wake()
	_lock_doors(true)
	_show_bars()
	fight_started.emit()


## A wipe: everything back to before the fight.
func reset_fight() -> void:
	if state != State.FIGHTING:
		return
	state = State.IDLE
	if boss != null and is_instance_valid(boss):
		boss.reset_fight()
	_lock_doors(false)
	_hide_bars()
	fight_reset.emit()


func _on_boss_damaged(_result: DamageResult) -> void:
	if state == State.IDLE:
		start_fight()


func _on_boss_died(_dead: Enemy) -> void:
	state = State.WON
	_lock_doors(false)
	_hide_bars()
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"quest_event", QuestStageDef.Objective.DEFEAT, DeathAndTaxes.AME1)
	queue_redraw()
	fight_won.emit()


func _on_player_wiped() -> void:
	reset_fight()


func _lock_doors(locked: bool) -> void:
	_locked = locked
	if exit_gate != null:
		exit_gate.set_deferred(&"monitoring", not locked)
	_set_bars(locked)
	queue_redraw()


func _set_bars(on: bool) -> void:
	if bars == null:
		return
	for child: Node in bars.get_children():
		var shape: CollisionShape2D = child as CollisionShape2D
		if shape != null:
			shape.set_deferred(&"disabled", not on)


func _show_bars() -> void:
	_hide_bars()
	for p: Player in _players():
		var hud: Node = p.get_node_or_null(^"HUD")
		if hud == null:
			continue
		var bar: BossBar = BossBar.create(boss, Ame1.DISPLAY_NAME)
		hud.add_child(bar)
		boss_bars.append(bar)


func _hide_bars() -> void:
	for bar: BossBar in boss_bars:
		if is_instance_valid(bar):
			bar.queue_free()
	boss_bars.clear()


func _wire_players() -> void:
	for p: Player in _players():
		if not p.wiped.is_connected(_on_player_wiped):
			p.wiped.connect(_on_player_wiped)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	if region != null:
		return region.players()
	return []


func _guard_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var holder: Node = get_node_or_null(guard_spawns_path)
	if holder == null:
		return out
	for child: Node in holder.get_children():
		var m: Node2D = child as Node2D
		if m != null:
			out.append(m.global_position)
	return out


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# The scythe rack: the Reaper's scythe, impounded, until AME-1 is beaten.
	var wood := Color(0.36, 0.24, 0.14)
	draw_rect(Rect2(rack_at + Vector2(-20, -24), Vector2(40, 4)), wood)
	draw_line(rack_at + Vector2(-18, -20), rack_at + Vector2(-18, 20), wood, 3.0)
	draw_line(rack_at + Vector2(18, -20), rack_at + Vector2(18, 20), wood, 3.0)
	if not DeathAndTaxes.scythe_back(_data()):
		draw_line(rack_at + Vector2(-10, 18), rack_at + Vector2(6, -22), Color(0.45, 0.32, 0.2), 3.0)
		draw_arc(rack_at + Vector2(14, -18), 10.0, PI, TAU * 0.98, 10, Color(0.8, 0.82, 0.86), 3.0)
		draw_string(ThemeDB.fallback_font, rack_at + Vector2(-40, 36), "IMPOUNDED",
			HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color(0.9, 0.2, 0.15))
	if _locked and bars != null:
		var at: Vector2 = bars.position
		for i: int in 5:
			var x: float = -28.0 + 14.0 * float(i)
			draw_line(at + Vector2(x, -10), at + Vector2(x, 10), BARS_COLOR, 4.0)
		draw_line(at + Vector2(-32, -6), at + Vector2(32, -6), BARS_COLOR, 3.0)
