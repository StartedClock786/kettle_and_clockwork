class_name BossArena
extends Node2D
## The fight in the Great Tally Works (Slice 3 plan section 4.11), placed in
## the arena's [Region] scene next to its [TaxCollector]:
##
## - **Start:** the first player to walk into [member fight_rect] (or the
##   first hit on him) starts the fight: he wakes, the doors lock (the exit
##   gate stops working and its bars block the way) and every player's HUD
##   gets a [BossBar].
## - **Phase 3:** every slam stamps a FORECLOSED patch ([ForeclosureGrid]); a
##   player standing on one takes [member TaxCollectorStats.patch_dps]
##   (in ticks of [constant PATCH_TICK]; a dash over one is safe).
## - **Wipe:** the fight resets (he is back at full HP and dormant, adds,
##   coins and patches gone, doors open, bars gone); the region sends the
##   party to the last rested Campfire.
## - **Win:** he stamps "PAID" on himself; the arena gives the Foreclosure
##   Seal (key item), drops 1 Core, sets [member defeated_flag] (saved),
##   clears the patches, unlocks the doors, takes the bars away and puts his
##   ledger on the floor.
## - **Re-entry after a win:** he is gone, the doors stay open, only the
##   ledger is there. No rematch.
##
## - **The Vampire's intro (chunk 18, Vampire Rescue Quest doc section 5):**
##   if the Vampire is in a party when the fight starts, the Collector and he
##   trade three lines in speech bubbles ([member intro]). Flavor only: the
##   fight runs meanwhile.
##
## "The Tally stops" (the Great Tally's face freezing) needs the Tally,
## which comes with the Citadel greybox (chunk 16); it reads the same flag.

enum State { IDLE, FIGHTING, WON }

## The fight started (doors locked).
signal fight_started
## A wipe reset the fight.
signal fight_reset
## He is beaten and everything is paid.
signal fight_won

const DEFEATED_FLAG: StringName = &"boss_tax_collector_defeated"
const SEAL: StringName = &"foreclosure_seal"
const SEAL_TEXT: String = "FORECLOSURE SEAL"
const PATCH_TICK: float = 0.5
const PATCH_COLOR: Color = Color(0.55, 0.05, 0.05, 0.55)
const PATCH_EDGE: Color = Color(0.9, 0.2, 0.15, 0.9)
const BARS_COLOR: Color = Color(0.25, 0.22, 0.2)
## The intro exchange with the Vampire (placeholder name until the naming
## session): the Collector, the Vampire, the Collector.
const INTRO_LINES: Array[String] = [
	"The Count. Your file is marked DECEASED, PENDING.",
	"I am neither. And I believe YOUR file is marked OVERDUE.",
	"Creditor accounts are closed for audit. Until further notice.",
]
const INTRO_LINE_TIME: float = 2.5

@export var boss_path: NodePath = ^"../TaxCollector"
@export var exit_gate_path: NodePath = ^"../ExitGate"
@export var bars_path: NodePath = ^"../DoorBars"
@export var ledger_path: NodePath = ^"../Ledger"
@export var add_spawns_path: NodePath = ^"../AddSpawns"
## Players inside this rect (world) start the fight.
@export var fight_rect: Rect2 = Rect2(32, 32, 896, 448)
@export var defeated_flag: StringName = DEFEATED_FLAG

var state: State = State.IDLE
var boss: TaxCollector = null
var exit_gate: RegionGate = null
var bars: StaticBody2D = null
var ledger: BossLedger = null
var grid: ForeclosureGrid = null
## Boss bars shown now, one per player HUD.
var boss_bars: Array[BossBar] = []
## The Vampire intro playing now, or null.
var intro: LineSequence = null

var _set_up: bool = false
var _locked: bool = false
## Seconds each player has stood on a patch since the last damage tick.
var _patch_time: Dictionary = {}
## Without a GameState (opened on its own): the flag kept here.
var _won_local: bool = false


func _ready() -> void:
	z_index = -1
	add_to_group(&"boss_arenas")
	boss = get_node_or_null(boss_path) as TaxCollector
	exit_gate = get_node_or_null(exit_gate_path) as RegionGate
	bars = get_node_or_null(bars_path) as StaticBody2D
	ledger = get_node_or_null(ledger_path) as BossLedger
	_set_bars(false)
	_setup.call_deferred()


## Reads the save once the region is ready: a beaten boss is gone for good.
func _setup() -> void:
	if _set_up:
		return
	_set_up = true
	grid = ForeclosureGrid.new(_floor_cells(), float(PlaceholderTileset.TILE_SIZE))
	grid.configure(Tuning.tax_collector)
	_wire_players()
	if boss != null:
		boss.died.connect(_on_boss_died)
		boss.damaged.connect(_on_boss_damaged)
		boss.slammed.connect(_on_slammed)
		boss.add_points = _add_points()
	if is_defeated():
		state = State.WON
		if boss != null:
			boss.queue_free()
			boss = null
		if ledger != null:
			ledger.show_ledger()


func _physics_process(delta: float) -> void:
	if not _set_up:
		_setup()
	_wire_players()
	match state:
		State.IDLE:
			for p: Player in _players():
				if fight_rect.has_point(p.global_position):
					start_fight()
					break
		State.FIGHTING:
			grid.configure(Tuning.tax_collector)
			tick_patches(delta)
	queue_redraw()


# --- the fight ---

func is_fighting() -> bool:
	return state == State.FIGHTING


func is_won() -> bool:
	return state == State.WON


## True when the saved flag says he is beaten.
func is_defeated() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return (gs.get(&"data") as SaveData).flag(defeated_flag)
	return _won_local


func doors_locked() -> bool:
	return _locked


## Starts the fight (once): he wakes, the doors lock, the boss bars show.
func start_fight() -> void:
	if state != State.IDLE or boss == null or not boss.alive:
		return
	state = State.FIGHTING
	boss.wake()
	_lock_doors(true)
	_show_bars()
	_play_vampire_intro()
	fight_started.emit()


## The Collector and the Vampire trade lines when a party with the Vampire
## starts the fight (the first such player says his line).
func _play_vampire_intro() -> void:
	var vampire: Player = null
	for p: Player in _players():
		if p.party_ids().has(&"vampire"):
			vampire = p
			break
	if vampire == null or boss == null:
		return
	var said: SpeechBubble = boss.get_node_or_null(^"SpeechBubble") as SpeechBubble
	if said == null:
		said = SpeechBubble.new()
		boss.add_child(said)
	intro = LineSequence.new()
	intro.name = "VampireIntro"
	intro.add(said, INTRO_LINES[0], INTRO_LINE_TIME)
	intro.add(vampire.speech_bubble, INTRO_LINES[1], INTRO_LINE_TIME)
	intro.add(said, INTRO_LINES[2], INTRO_LINE_TIME)
	add_child(intro)
	intro.step(0.0)


## A wipe: everything back to before the fight.
func reset_fight() -> void:
	if state != State.FIGHTING:
		return
	state = State.IDLE
	if boss != null:
		boss.reset_fight()
	grid.clear()
	_patch_time.clear()
	_lock_doors(false)
	_hide_bars()
	fight_reset.emit()


## One tick of FORECLOSED damage: every player standing on a patch (not
## dashing or otherwise invulnerable) takes [member TaxCollectorStats.patch_dps]
## times [constant PATCH_TICK] every [constant PATCH_TICK] seconds.
func tick_patches(delta: float) -> void:
	var dps: float = Tuning.tax_collector.patch_dps
	for p: Player in _players():
		if not grid.is_foreclosed(p.global_position) or p.is_invulnerable():
			_patch_time[p] = 0.0
			continue
		var t: float = float(_patch_time.get(p, 0.0)) + delta
		while t >= PATCH_TICK - BossPhases.EPSILON:
			t -= PATCH_TICK
			var amount: float = dps * PATCH_TICK
			p.take_damage(amount)
			DamageNumber.spawn(p, p.global_position + Vector2(0, -24), amount, PATCH_EDGE)
		_patch_time[p] = maxf(t, 0.0)


# --- internals ---

func _on_boss_damaged(_result: DamageResult) -> void:
	if state == State.IDLE:
		start_fight()


func _on_slammed(point: Vector2, phase: int) -> void:
	if phase >= 3 and state == State.FIGHTING:
		grid.stamp(point)
		queue_redraw()


func _on_boss_died(dead: Enemy) -> void:
	state = State.WON
	grid.clear()
	_patch_time.clear()
	_lock_doors(false)
	_hide_bars()
	var gs: Node = _game_state()
	var at: Vector2 = dead.global_position
	if gs != null:
		gs.call(&"give_key_item", SEAL)
		var director: LootDirector = _region().loot_director() if _region() != null else null
		if director != null:
			director.spawn(PickupRules.Kind.CORE, at, Vector2(0, 28))
		else:
			gs.call(&"add_cores", 1)
		gs.call(&"set_flag", defeated_flag)
	else:
		_won_local = true
	for p: Player in _players():
		var stamp: WorldStamp = WorldStamp.create(SEAL_TEXT, p.global_position + Vector2(0, -80),
			2.0, WorldStamp.COLOR_GREEN)
		add_sibling(stamp)
	if ledger != null:
		ledger.show_ledger()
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
		var bar: BossBar = BossBar.create(boss, TaxCollector.DISPLAY_NAME)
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
	var region: Region = _region()
	if region != null:
		return region.players()
	var out: Array[Player] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			if node is Player:
				out.append(node as Player)
	return out


func _region() -> Region:
	return Region.of(self)


func _game_state() -> Node:
	var region: Region = _region()
	return region.game_state if region != null else null


## The arena's walkable tiles: everything but its border and interior walls.
func _floor_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var region: Region = _region()
	if region == null:
		return out
	for y: int in range(1, region.rows - 1):
		for x: int in range(1, region.cols - 1):
			var c := Vector2i(x, y)
			if not region.is_interior_wall(c):
				out.append(c)
	return out


func _add_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var holder: Node = get_node_or_null(add_spawns_path)
	if holder == null:
		return out
	for child: Node in holder.get_children():
		var m: Node2D = child as Node2D
		if m != null:
			out.append(m.global_position)
	return out


func _draw() -> void:
	if grid != null:
		var tile: float = float(PlaceholderTileset.TILE_SIZE)
		for c: Vector2i in grid.cells():
			var r := Rect2(Vector2(c) * tile, Vector2(tile, tile))
			draw_rect(r, PATCH_COLOR)
			draw_rect(r, PATCH_EDGE, false, 1.0)
			draw_string(ThemeDB.fallback_font, r.position + Vector2(1, 19), "FORECL.",
				HORIZONTAL_ALIGNMENT_CENTER, tile - 2, 7, Color(1.0, 0.85, 0.8))
	if _locked and bars != null:
		var at: Vector2 = bars.position
		for i: int in 5:
			var x: float = -28.0 + 14.0 * float(i)
			draw_line(at + Vector2(x, -10), at + Vector2(x, 10), BARS_COLOR, 4.0)
		draw_line(at + Vector2(-32, -6), at + Vector2(32, -6), BARS_COLOR, 3.0)
