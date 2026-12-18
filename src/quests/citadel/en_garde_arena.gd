class_name EnGardeArena
extends Node2D
## The Tax Arena's bouts (Slice 4 plan sections 4.8 quest 8 and 4.9; Side
## Quests doc, Side Quest 7, stage 2), placed in the arena's [Region] scene.
##
## - **Calling a bout:** while *En Garde, En Gaol*'s bouts stage runs,
##   Herald Trumpington calls the next bout when a talk with him ends
##   ([method call_bout]): bout 1 **the Tithe Twins** ([TitheTwin] x2), bout
##   2 **Brother Pungent** on his cart ([PungentCart]), bout 3 **Sir
##   Brassbottom** ([SirBrassbottom], with a boss bar). The Duelist's Right
##   of Challenge ([ChallengeRulebook], a stand-in) calls a lone bout against
##   Sir Brassbottom instead, before bout 1 ([method invoke_challenge]). Every
##   bout's enemies are quest enemies of the bouts stage.
## - **During a bout** the doors lock (as in the boss fight) and every
##   player in the arena gets an [ApplauseHud]. The [ApplauseMeter] counts
##   style: a ricochet chain of 3, kills, finishers (a charged Shockwave or
##   a dash-strike), no-hit streaks; it drains while nobody deals damage.
##   Happy nobles throw roses (a hero who walks over one heals
##   [member QuestMinigameTuning.rose_heal]); bored ones throw cabbages
##   (harmless, "SPLAT!").
## - **Win:** every enemy of the bout down. On the Fight route the bout is
##   counted (saved, [constant EnGarde.BOUTS]); the third pardons him. A
##   won duel pardons him at once (the Duel route).
## - **Crowd:** a full meter in any bout pardons him on the spot ("POINTE!
##   POINTE! POINTE!"): the bout's enemies leave, the remaining bouts are
##   skipped (the Crowd route).
## - **Wipe:** the bout resets (its enemies gone, doors open, the meter back
##   to its start); the region sends the party to the last rested Campfire.
##   Bouts already won stay won.
##
## The meter is kept from bout to bout during a visit (the crowd warms up)
## and starts again at [member QuestMinigameTuning.applause_start] on a new
## visit or after a wipe. Nothing is paid here (the pardon is the FLAG that
## ends the stage; Florian pays at stage 2).

enum State { IDLE, BOUT }

signal bout_started(bout: int, duel: bool)
signal bout_won(bout: int)
signal bout_reset
signal pardoned(route: StringName)
## The nobles threw [param kind] ([enum ApplauseMeter.Throw]) at [param at].
signal thrown(kind: int, at: Vector2)

const TWIN_SCENE: String = "res://scenes/tithe_twin.tscn"
const BRASSBOTTOM_SCENE: String = "res://scenes/sir_brassbottom.tscn"
## A hero this close to a rose picks it up.
const ROSE_PICK_RADIUS: float = 22.0
## A cabbage lies splatted this long.
const CABBAGE_TIME: float = 1.5
## The twins start this far either side of the pit's centre.
const TWIN_GAP: float = 24.0
## Golden angle, for the throws' scatter (no RNG).
const SCATTER_ANGLE: float = 2.399963
const CHANT: String = "POINTE! POINTE! POINTE!"
const WON_TEXT: String = "BOUT WON!"
const PARDON_TEXT: String = "PARDONED!"
const SPLAT_TEXT: String = "SPLAT!"
const CHALLENGE_TEXT: String = "THE RIGHT OF CHALLENGE"
const BANNER: String = "GLADIATORIAL REVENUE COLLECTION - ADMISSION 2 COPPERS"
const BARS_COLOR: Color = Color(0.25, 0.22, 0.2)

@export var exit_gate_path: NodePath = ^"../ExitGate"
@export var bars_path: NodePath = ^"../DoorBars"
## The middle of the sand pit (world): where every bout starts.
@export var pit_centre: Vector2 = Vector2(384, 220)
## Throws land inside this rect (world).
@export var throw_rect: Rect2 = Rect2(64, 112, 640, 256)

var state: State = State.IDLE
## The bout running now, or -1.
var bout: int = -1
## True while the bout running is the Right of Challenge.
var duel: bool = false
var meter: ApplauseMeter = ApplauseMeter.new()
## The enemies of the bout running.
var foes: Array[Enemy] = []
var cart: PungentCart = null
var champion: SirBrassbottom = null
## Roses lying on the sand (world positions).
var roses: Array[Vector2] = []
## Cabbages splatted on the sand: [position, seconds left].
var cabbages: Array = []
var exit_gate: RegionGate = null
var bars: StaticBody2D = null
var huds: Array[ApplauseHud] = []
var boss_bars: Array[BossBar] = []
## The last world stamp shown (tests read its text).
var last_stamp: WorldStamp = null

var _throws: int = 0
var _warm: bool = false
var _set_up: bool = false
var _locked: bool = false


func _ready() -> void:
	z_index = -1
	add_to_group(&"en_garde_arenas")
	exit_gate = get_node_or_null(exit_gate_path) as RegionGate
	bars = get_node_or_null(bars_path) as StaticBody2D
	_set_bars(false)
	meter.configure(Tuning.quest_minigames)
	meter.reset(Tuning.quest_minigames.applause_start)
	_setup.call_deferred()


func _setup() -> void:
	if _set_up:
		return
	_set_up = true
	_wire_players()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _set_up:
		_setup()
	_wire_players()
	tick(delta)


func is_fighting() -> bool:
	return state == State.BOUT


func doors_locked() -> bool:
	return _locked


## True when Herald Trumpington may call a bout now (the bouts stage runs,
## one is left and none is running).
func can_call() -> bool:
	return state == State.IDLE and EnGarde.next_bout(_data()) >= 0


## True when the Right of Challenge may be invoked now (before bout 1, no
## bout running). Who may invoke it is the rulebook's check.
func can_challenge() -> bool:
	return state == State.IDLE and EnGarde.challenge_open(_data())


## The Herald calls the next bout. Returns true when one started.
func call_bout() -> bool:
	if not can_call():
		return false
	start_bout(EnGarde.next_bout(_data()), false)
	return true


## The Right of Challenge: a lone bout against Sir Brassbottom, who salutes
## before every attack. Returns true when it started.
func invoke_challenge() -> bool:
	if not can_challenge():
		return false
	start_bout(EnGarde.BRASSBOTTOM, true)
	_stamp(CHALLENGE_TEXT, pit_centre + Vector2(0, -90), WorldStamp.COLOR_GREEN)
	return true


## Starts bout [param p_bout] ([param p_duel] for the Right of Challenge):
## its enemies come in, the doors lock, the meters and (bout 3) the boss
## bar show.
func start_bout(p_bout: int, p_duel: bool) -> void:
	if state == State.BOUT or p_bout < 0 or p_bout >= EnGarde.BOUT_COUNT:
		return
	state = State.BOUT
	bout = p_bout
	duel = p_duel
	meter.configure(Tuning.quest_minigames)
	if not _warm:
		meter.reset(Tuning.quest_minigames.applause_start)
		_warm = true
	else:
		meter.dealt()
		meter.hurt()
	foes = _spawn(p_bout, p_duel)
	for e: Enemy in foes:
		e.damaged.connect(_on_foe_damaged.bind(e))
		e.died.connect(_on_foe_died)
	_lock_doors(true)
	_show_huds()
	if not p_duel:
		_stamp("%s: %s" % [EnGarde.BOUT_CALLS[p_bout], EnGarde.BOUT_NAMES[p_bout].to_upper()],
			pit_centre + Vector2(0, -90), WorldStamp.COLOR_GREEN)
	bout_started.emit(p_bout, p_duel)


## One tick: the cart rolls, the meter ticks and the nobles throw; a full
## meter pardons him; every enemy down wins the bout. Roses are picked up
## and cabbages fade whether a bout runs or not.
func tick(delta: float) -> void:
	if cart != null and is_instance_valid(cart):
		cart.tick(delta)
	if state == State.BOUT:
		meter.configure(Tuning.quest_minigames)
		var t: ApplauseMeter.Throw = meter.tick(delta)
		if t != ApplauseMeter.Throw.NONE:
			throw(t)
		if meter.is_full():
			crowd_pardon()
		elif _all_down():
			_win()
	_pick_roses()
	for c: Array in cabbages:
		c[1] = float(c[1]) - delta
	cabbages = cabbages.filter(func(c: Array) -> bool: return float(c[1]) > 0.0)
	queue_redraw()


## The nobles throw [param kind] within the drop radius of a player in the
## arena (in turn), kept on the sand. Returns where it landed.
func throw(kind: ApplauseMeter.Throw) -> Vector2:
	var at: Vector2 = _throw_point()
	if kind == ApplauseMeter.Throw.ROSE:
		roses.append(at)
	elif kind == ApplauseMeter.Throw.CABBAGE:
		cabbages.append([at, CABBAGE_TIME])
		_stamp(SPLAT_TEXT, at + Vector2(0, -20), WorldStamp.COLOR_RED)
	thrown.emit(int(kind), at)
	return at


## The crowd route: a full meter pardons him on the spot; the bout's
## enemies leave and the remaining bouts are skipped.
func crowd_pardon() -> void:
	if state != State.BOUT:
		return
	_clear_foes()
	_end_bout()
	var rules: QuestRules = _rules()
	if rules != null and EnGarde.pardon(rules, EnGarde.CROWD):
		_save()
	_stamp(CHANT, pit_centre + Vector2(0, -90), WorldStamp.COLOR_GREEN)
	pardoned.emit(EnGarde.CROWD)


## A wipe: the bout running resets (its enemies gone, the doors open, the
## meter back to its start). Bouts already won stay won.
func reset_bout() -> void:
	if state != State.BOUT:
		return
	_clear_foes()
	_end_bout()
	_warm = false
	meter.reset(Tuning.quest_minigames.applause_start)
	roses.clear()
	cabbages.clear()
	bout_reset.emit()


func _win() -> void:
	var won: int = bout
	var was_duel: bool = duel
	_clear_foes()
	_end_bout()
	var rules: QuestRules = _rules()
	var route: StringName = &""
	if rules != null:
		if was_duel:
			if EnGarde.pardon(rules, EnGarde.DUEL):
				route = EnGarde.DUEL
		elif EnGarde.win_bout(rules, won) and EnGarde.pardoned(rules.data):
			route = EnGarde.FIGHT
		_save()
	_stamp(PARDON_TEXT if route != &"" else WON_TEXT, pit_centre + Vector2(0, -90),
		WorldStamp.COLOR_GREEN)
	bout_won.emit(won)
	if route != &"":
		pardoned.emit(route)


func _end_bout() -> void:
	state = State.IDLE
	bout = -1
	duel = false
	_lock_doors(false)
	_hide_huds()


## The bout's enemies, built and placed.
func _spawn(p_bout: int, p_duel: bool) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var parent: Node = get_parent() if get_parent() != null else self
	match p_bout:
		EnGarde.TWINS:
			var packed: PackedScene = load(TWIN_SCENE) as PackedScene
			var a: TitheTwin = packed.instantiate() as TitheTwin
			var b: TitheTwin = packed.instantiate() as TitheTwin
			for i: int in 2:
				var t: TitheTwin = a if i == 0 else b
				t.name = "TitheTwin%d" % (i + 1)
				t.initial_facing = Vector2.DOWN
				_mark(t)
				parent.add_child(t, true)
				t.global_position = pit_centre + Vector2(TWIN_GAP * (-1.0 if i == 0 else 1.0), 0)
				out.append(t)
			TitheTwin.chain_pair(a, b)
		EnGarde.PUNGENT:
			cart = PungentCart.new()
			cart.name = "PungentCart"
			parent.add_child(cart)
			cart.global_position = pit_centre
			cart.set_physics_process(false)
			out = cart.build(parent, EnGarde.QUEST, EnGarde.BOUTS_STAGE)
		EnGarde.BRASSBOTTOM:
			champion = (load(BRASSBOTTOM_SCENE) as PackedScene).instantiate() as SirBrassbottom
			champion.name = "SirBrassbottom"
			champion.duel = p_duel
			_mark(champion)
			parent.add_child(champion, true)
			champion.global_position = pit_centre + Vector2(0, -40)
			out.append(champion)
	return out


func _mark(e: Enemy) -> void:
	e.quest_enemy = true
	e.quest_id = EnGarde.QUEST
	e.quest_stage = EnGarde.BOUTS_STAGE


func _all_down() -> bool:
	for e: Enemy in foes:
		if is_instance_valid(e) and e.alive:
			return false
	return true


func _clear_foes() -> void:
	for e: Enemy in foes:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			e.queue_free()
	foes.clear()
	if cart != null and is_instance_valid(cart):
		cart.clear()
		cart.queue_free()
	cart = null
	champion = null


func _on_foe_damaged(_result: DamageResult, foe: Enemy) -> void:
	if state != State.BOUT:
		return
	meter.dealt()
	meter.chain(foe.last_hit_chain)


func _on_foe_died(foe: Enemy) -> void:
	if state != State.BOUT:
		return
	meter.kill(foe.last_hit_finisher)


func _on_player_hurt(_amount: float) -> void:
	if state == State.BOUT:
		meter.hurt()


func _on_player_wiped() -> void:
	reset_bout()


func _pick_roses() -> void:
	if roses.is_empty():
		return
	var heal: float = Tuning.quest_minigames.rose_heal
	for p: Player in _players():
		var kept: Array[Vector2] = []
		for r: Vector2 in roses:
			if p.global_position.distance_to(r) <= ROSE_PICK_RADIUS:
				var hp: Health = p.party.active_slot().health if p.party != null else null
				if hp != null and not hp.is_dead():
					hp.heal(heal)
					p.refresh_hud()
				_stamp("+%d" % roundi(heal), r + Vector2(0, -20), WorldStamp.COLOR_GREEN)
			else:
				kept.append(r)
		roses = kept


## The next throw's spot: within [member QuestMinigameTuning.rose_drop_radius]
## of the players in turn, scattered by the golden angle, kept inside
## [member throw_rect].
func _throw_point() -> Vector2:
	var ps: Array[Player] = _players()
	var around: Vector2 = ps[_throws % ps.size()].global_position if not ps.is_empty() else pit_centre
	var r: float = Tuning.quest_minigames.rose_drop_radius
	var d: float = r * (0.35 + 0.65 * fposmod(float(_throws) * 0.618034, 1.0))
	var at: Vector2 = around + Vector2.from_angle(float(_throws) * SCATTER_ANGLE) * d
	_throws += 1
	return Vector2(clampf(at.x, throw_rect.position.x, throw_rect.end.x),
		clampf(at.y, throw_rect.position.y, throw_rect.end.y))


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


func _show_huds() -> void:
	_hide_huds()
	for p: Player in _players():
		var hud: Node = p.get_node_or_null(^"HUD")
		if hud == null:
			continue
		var h: ApplauseHud = ApplauseHud.create(meter)
		hud.add_child(h)
		huds.append(h)
		if champion != null:
			var bar: BossBar = BossBar.create(champion, SirBrassbottom.DISPLAY_NAME)
			hud.add_child(bar)
			boss_bars.append(bar)


func _hide_huds() -> void:
	for h: ApplauseHud in huds:
		if is_instance_valid(h):
			h.queue_free()
	huds.clear()
	for b: BossBar in boss_bars:
		if is_instance_valid(b):
			b.queue_free()
	boss_bars.clear()


func _wire_players() -> void:
	for p: Player in _players():
		if not p.wiped.is_connected(_on_player_wiped):
			p.wiped.connect(_on_player_wiped)
		if not p.hurt.is_connected(_on_player_hurt):
			p.hurt.connect(_on_player_hurt)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	if region != null:
		return region.players()
	return []


func _stamp(text: String, at: Vector2, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, at, 1.6, color)
	parent.add_child(last_stamp)


func _save() -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method(&"save"):
		gs.call(&"save")


func _rules() -> QuestRules:
	var gs: Node = _game_state()
	return gs.get(&"quests") as QuestRules if gs != null else null


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: the sand pit, the nobles' box along the top with the
	# banner, the roses and cabbages on the sand, the bars while locked.
	draw_rect(Rect2(throw_rect.position - Vector2(16, 16), throw_rect.size + Vector2(32, 32)),
		Color(0.86, 0.78, 0.55, 0.35))
	draw_rect(Rect2(Vector2(96, 8), Vector2(576, 30)), Color(0.45, 0.2, 0.25))
	for i: int in 9:
		draw_circle(Vector2(136 + 62 * i, 22), 7.0, Color(0.85, 0.75, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(96, 52), BANNER, HORIZONTAL_ALIGNMENT_CENTER,
		576, 10, Color(0.95, 0.85, 0.4))
	for r: Vector2 in roses:
		var at: Vector2 = to_local(r)
		draw_line(at + Vector2(0, 2), at + Vector2(0, 10), Color(0.2, 0.55, 0.2), 2.0)
		draw_circle(at, 5.0, Color(0.85, 0.1, 0.2))
	for c: Array in cabbages:
		var at2: Vector2 = to_local(c[0] as Vector2)
		draw_circle(at2, 9.0, Color(0.45, 0.7, 0.3, clampf(float(c[1]) / CABBAGE_TIME, 0.2, 1.0)))
		draw_circle(at2 + Vector2(10, 4), 3.0, Color(0.45, 0.7, 0.3, 0.6))
	if _locked and bars != null:
		var at3: Vector2 = to_local(bars.global_position)
		for i: int in 5:
			var x: float = -28.0 + 14.0 * float(i)
			draw_line(at3 + Vector2(x, -10), at3 + Vector2(x, 10), BARS_COLOR, 4.0)
		draw_line(at3 + Vector2(-32, -6), at3 + Vector2(32, -6), BARS_COLOR, 3.0)
