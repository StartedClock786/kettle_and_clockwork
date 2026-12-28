class_name TaxCollector
extends Enemy
## The Clockwork Tax Collector, the Citadel's boss (Slice 3 plan section
## 4.11). Three phases on his HP; the rhythm and every timer are the pure
## [BossPhases], the numbers the live [TaxCollectorStats]
## ([code]Tuning.tax_collector[/code], read every tick).
##
## - **Ledger shield:** a [ShieldState] on his front (+/-60 degrees, facing
##   where he faces) absorbs 60% of a hit and stops Gunslinger ricochets; the
##   Brute's charged Shockwave breaks it for 6 s.
## - **Stamp slam:** a red circle under the target (locked when the
##   telegraph starts) for 0.8 s, then 24 to every player in it.
## - **Filing:** after every slam, 2.0 s standing still, ledger lowered (no
##   shield), taking x1.5 damage.
## - **Coin fan:** 7 coins across 70 degrees toward the target, enemy bullets
##   (a dashing hero takes half).
## - **In Triplicate** (phase 2 on, in place of the slam): three smaller
##   circles one after another, each locked when its own 0.6 s telegraph
##   starts, 16 each, then 3.0 s of filing.
## - **Phase 2 on:** a suction ends every round: 0.6 s telegraph, then every
##   player within 300 px is pulled toward him at 90 px/s for 2.5 s.
## - **Phase 3:** actions 20% faster; every [signal slammed] in phase 3 is
##   the arena's cue to stamp a FORECLOSED patch ([BossArena]).
##
## He walks at the nearest player only between actions; during an action
## his facing (and so his ledger) is locked. Normal knockback does not move
## him. He fights alone. He starts dormant: his [BossArena] wakes him when
## the fight starts. On death he emits [signal defeated] (a DEFEAT quest
## event; he is in the [code]quest_bosses[/code] group); the arena pays the
## Seal, the Core and the flag.

## The fight is won ([QuestDirector]: a DEFEAT event for [param boss_id]).
signal defeated(boss_id: StringName)
## A slam's telegraph began at [param point] (world).
signal slam_telegraphed(point: Vector2)
## A slam went live at [param point] (world), in [param phase].
signal slammed(point: Vector2, phase: int)
## The coins left his hand (already in the tree, flying).
signal coins_fired(coins: Array[EnemyBullet])
## The phase went up.
signal phase_changed(phase: int)

const BOSS_ID: StringName = &"tax_collector"
const DISPLAY_NAME: String = "The Clockwork Tax Collector"
const BODY_RADIUS: float = 20.0
## He stops walking this close to his target.
const KEEP_DISTANCE: float = 48.0
## A pull never brings a player closer than this to his centre.
const PULL_STOP: float = 28.0
## Where a slam lands when he has no target: this far ahead.
const NO_TARGET_REACH: float = 60.0
const BODY_COLOR: Color = Color(0.72, 0.58, 0.28)
const LEDGER_COLOR: Color = Color(0.45, 0.25, 0.15)
const COIN_COLOR: Color = Color(1.0, 0.82, 0.25)
const PAID_TEXT: String = "PAID"

var boss: TaxCollectorStats
var phases: BossPhases
## Where the current slam lands (world), locked when its telegraph starts.
var slam_point: Vector2 = Vector2.ZERO
## Where he stands at the start of a fight (a reset puts him back).
var start_position: Vector2 = Vector2.ZERO
## Coins of his still flying.
var coins: Array[EnemyBullet] = []
## Players being pulled this tick (tests read it).
var pulled: Array[Player] = []

var _fan_dir: Vector2 = Vector2.DOWN


func _init() -> void:
	enemy_id = BOSS_ID
	counts_for_loot = false


func _enter_tree() -> void:
	add_to_group(QuestDirector.BOSS_GROUP)
	add_to_group(&"bosses")


func _ready() -> void:
	super._ready()
	start_position = global_position
	dormant = true
	facing = Vector2.DOWN
	shield = ShieldState.new(facing, boss.shield_arc_deg * 0.5)
	phases = BossPhases.new()
	phases.configure(boss)
	phases.reset()
	phases.action_started.connect(_on_action_started)
	phases.slam_telegraphed.connect(_on_slam_telegraphed)
	phases.slammed.connect(_on_slammed)
	phases.opening_started.connect(_on_opening_started)
	phases.fan_fired.connect(_on_fan_fired)
	phases.phase_changed.connect(_on_phase_changed)
	HeroKit.set_hitbox_radius(_hitbox, boss.slam_radius)


## His [EnemyStats] view for the base class, built from the boss stats.
func _load_stats() -> EnemyStats:
	boss = Tuning.tax_collector
	var s := EnemyStats.new()
	s.enemy_id = BOSS_ID
	s.knockback_immune = true
	_sync_stats(s)
	return s


func _sync_stats(s: EnemyStats) -> void:
	s.max_hp = boss.max_hp
	s.move_speed = boss.move_speed
	s.damage = boss.slam_damage
	s.attack_active = BossPhases.SLAM_ACTIVE
	s.hitbox_radius = boss.slam_radius
	s.hitbox_reach = 0.0


func step(delta: float) -> void:
	if not alive:
		return
	boss = Tuning.tax_collector
	_sync_stats(stats)
	phases.configure(boss)
	shield.arc_half_angle_deg = boss.shield_arc_deg * 0.5
	shield.tick(delta)
	_prune()
	if dormant:
		shield.lowered = false
		return
	phases.update_phase(health.fraction())
	target = _pick_target()
	_to_target = target.global_position - global_position if target != null else Vector2.ZERO
	if not phases.is_planted() and not _to_target.is_zero_approx():
		facing = _to_target.normalized()
	phases.tick(delta)
	shield.facing = facing
	shield.lowered = phases.is_open()

	pulled.clear()
	if phases.is_pulling():
		_pull_players(delta)
	var motion := Vector2.ZERO
	if not phases.is_planted() and target != null and _to_target.length() > KEEP_DISTANCE:
		motion = _to_target.normalized() * boss.move_speed * delta
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()


## Wakes him: the fight is on (his arena calls this).
func wake() -> void:
	dormant = false


## Back to the start of a fight (a wipe): full HP, phase 1, ledger up and
## intact, dormant at his start position; coins gone.
func reset_fight() -> void:
	if not alive:
		return
	health = Health.new(boss.max_hp)
	phases.reset()
	shield.break_shield(0.0)
	shield.lowered = false
	shield.facing = Vector2.DOWN
	facing = Vector2.DOWN
	_hitbox.deactivate()
	if bleed != null:
		bleed.clear()
	clear_coins()
	pulled.clear()
	dormant = true
	global_position = start_position
	queue_redraw()


## Every coin still flying gone (a wipe).
func clear_coins() -> void:
	for c: EnemyBullet in coins:
		if is_instance_valid(c) and not c.is_done():
			c.queue_free()
	coins.clear()


## Fires the coin fan toward [param dir] now (the rhythm calls it at the end
## of the flourish; tests may call it directly).
func fire_coins(dir: Vector2) -> Array[EnemyBullet]:
	var out: Array[EnemyBullet] = []
	var parent: Node = get_parent() if get_parent() != null else self
	for d: Vector2 in FanUtil.directions(dir, boss.coin_count, boss.coin_spread_deg):
		var coin := EnemyBullet.new()
		coin.name = "Coin"
		coin.launch(Vector2.ZERO, d, boss.coin_speed, boss.coin_range, boss.coin_damage,
			self, enemy_id)
		parent.add_child(coin, true)
		coin.global_position = global_position
		coins.append(coin)
		out.append(coin)
	coins_fired.emit(out)
	return out


## True during an opening (no shield, x1.5 damage).
func is_open() -> bool:
	return phases != null and phases.is_open()


## Radius of the circle he slams now: the slam's, or a stamp's of In
## Triplicate.
func slam_radius() -> float:
	return boss.stamp_radius if _is_triplicate() else boss.slam_radius


func _is_triplicate() -> bool:
	return phases.action == BossPhases.Action.TRIPLICATE


## His ledger shield is up and intact.
func ledger_up() -> bool:
	return shield != null and shield.is_up()


## The Tax Collector ignores a flare's scare (Slice 4 plan section 4.6).
func scare_immune() -> bool:
	return true


func _shield_absorb() -> float:
	return boss.shield_absorb


func _shield_break_time(_hitbox_in: Hitbox) -> float:
	return boss.shield_break_time


func _damage_taken_mult() -> float:
	return boss.weak_damage_mult if is_open() else 1.0


func _die() -> void:
	phases.reset()
	pulled.clear()
	super._die()
	var parent: Node = get_parent()
	if parent != null:
		var stamp: WorldStamp = WorldStamp.create(PAID_TEXT, global_position + Vector2(0, -32),
			2.0, WorldStamp.COLOR_RED)
		parent.add_child(stamp)
	defeated.emit(BOSS_ID)


func _cancel_actions() -> void:
	if phases != null:
		phases.reset()
	super._cancel_actions()


## Every player within the suction radius slides toward him this tick.
func _pull_players(delta: float) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p == null:
			continue
		var to_me: Vector2 = global_position - p.global_position
		var dist: float = to_me.length()
		if dist > boss.suction_radius or dist <= PULL_STOP:
			continue
		var step_len: float = minf(boss.suction_speed * delta, dist - PULL_STOP)
		BodyMotion.move(p, to_me / dist * step_len)
		pulled.append(p)


func _prune() -> void:
	var flying: Array[EnemyBullet] = []
	for c: EnemyBullet in coins:
		if is_instance_valid(c) and not c.is_done():
			flying.append(c)
	coins = flying


func _on_action_started(action: BossPhases.Action) -> void:
	match action:
		BossPhases.Action.FAN:
			_fan_dir = _to_target.normalized() if not _to_target.is_zero_approx() else facing
	queue_redraw()


## A circle locks under the target; the stamp before it (if any) is over.
func _on_slam_telegraphed() -> void:
	_hitbox.deactivate()
	slam_point = target.global_position if target != null \
			else global_position + facing * NO_TARGET_REACH
	_hitbox.position = slam_point - global_position
	slam_telegraphed.emit(slam_point)
	queue_redraw()


func _on_slammed() -> void:
	_hitbox.damage = boss.stamp_damage if _is_triplicate() else boss.slam_damage
	_hitbox.position = slam_point - global_position
	HeroKit.set_hitbox_radius(_hitbox, slam_radius())
	_hitbox.activate()
	slammed.emit(slam_point, phases.phase)
	queue_redraw()


func _on_opening_started(_opening: BossPhases.Opening) -> void:
	_hitbox.deactivate()
	queue_redraw()


func _on_fan_fired() -> void:
	if alive:
		fire_coins(_fan_dir)


func _on_phase_changed(phase: int) -> void:
	phase_changed.emit(phase)


func _draw() -> void:
	if phases == null or boss == null:
		return
	# Telegraphs on the ground first.
	var local_slam: Vector2 = slam_point - global_position
	match phases.state:
		BossPhases.State.SLAM_TELEGRAPH:
			var t: float = phases.telegraph_progress()
			draw_circle(local_slam, slam_radius(), Color(1.0, 0.1, 0.1, 0.15 + 0.25 * t))
			draw_arc(local_slam, slam_radius(), 0.0, TAU, 48, Color(1.0, 0.15, 0.1, 0.9), 2.0)
			draw_circle(local_slam, slam_radius() * t, Color(1.0, 0.1, 0.1, 0.25))
		BossPhases.State.SLAM:
			draw_circle(local_slam, slam_radius(), Color(1.0, 0.9, 0.2, 0.6))
		BossPhases.State.SUCTION_TELEGRAPH:
			var t2: float = phases.telegraph_progress()
			for i: int in 6:
				var a: float = TAU * float(i) / 6.0 + t2 * TAU
				draw_circle(Vector2.from_angle(a) * (40.0 - 20.0 * t2), 3.0, COIN_COLOR)
			draw_arc(Vector2.ZERO, boss.suction_radius, 0.0, TAU, 64,
				Color(COIN_COLOR, 0.3 + 0.4 * t2), 2.0)
		BossPhases.State.SUCTION:
			draw_arc(Vector2.ZERO, boss.suction_radius, 0.0, TAU, 64, Color(COIN_COLOR, 0.5), 2.0)
			var spin: float = phases.time_left() * 4.0
			for i: int in 8:
				var a2: float = TAU * float(i) / 8.0 - spin
				draw_circle(Vector2.from_angle(a2) * 34.0, 3.0, COIN_COLOR)
	# Shadow and body.
	var shadow := PackedVector2Array()
	for i: int in 24:
		var a3: float = TAU * float(i) / 24.0
		shadow.append(Vector2(cos(a3) * 26.0, sin(a3) * 11.0 + 14.0))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	var color: Color = BODY_COLOR
	if phases.state == BossPhases.State.FAN_TELEGRAPH:
		color = color.lerp(COIN_COLOR, 0.5)
	draw_circle(Vector2.ZERO, BODY_RADIUS, color)
	# The clock face on his chest.
	draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 24, Color(0.2, 0.15, 0.1), 2.0)
	draw_line(Vector2.ZERO, Vector2(0, -8), Color(0.2, 0.15, 0.1), 2.0)
	draw_line(Vector2.ZERO, facing * 8.0, Color(0.2, 0.15, 0.1), 2.0)
	# The ledger: up in front, lowered in an opening, cracked while broken.
	var half: float = deg_to_rad(shield.arc_half_angle_deg)
	var fa: float = shield.facing.angle()
	if is_open():
		draw_rect(Rect2(Vector2(-12, 14), Vector2(24, 8)), LEDGER_COLOR)
		if phases.opening == BossPhases.Opening.FILING:
			draw_string(ThemeDB.fallback_font, Vector2(-30, -30), "filing...",
				HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color(0.95, 0.95, 0.8))
	elif shield.is_broken():
		for i: int in 3:
			var from: float = fa - half + 2.0 * half * float(i) / 3.0
			draw_arc(Vector2.ZERO, 26.0, from, from + 2.0 * half / 3.0 * 0.6, 4,
				Color(0.5, 0.4, 0.3, 0.6), 3.0)
	else:
		draw_arc(Vector2.ZERO, 26.0, fa - half, fa + half, 24, LEDGER_COLOR, 6.0)


func _draw_overhead(on: CanvasItem) -> void:
	_draw_bleed(on, Vector2(0, -26))
