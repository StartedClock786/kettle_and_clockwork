class_name Ame1
extends Enemy
## AME-1, the Automated Mortality Engine (Slice 4 plan section 4.9; Side
## Quests doc, Side Quest 4, stage 3): *Death and Taxes*' mini-boss in the
## Impound Vault. The numbers are the live [Ame1Stats]
## ([code]Tuning.ame1[/code], read every tick); the tag is the pure
## [DueTag].
##
## - **DUE:** it stamps DUE on the active hero of the nearest player and
##   chases whoever holds it at [member Ame1Stats.move_speed].
## - **Scythe sweep:** within reach of the holder it telegraphs for
##   [member Ame1Stats.sweep_telegraph] (its facing locked), then sweeps a
##   [member Ame1Stats.sweep_arc_deg] arc of [member Ame1Stats.sweep_radius]:
##   [member Ame1Stats.sweep_damage] to every player in it.
## - **Quick-swap:** the tag stays on the benched hero; it stands
##   "re-filing" for [member Ame1Stats.refile_time], then stamps the new
##   active hero.
## - **Dash through a guard:** the holder's player dashing through one of
##   its guards moves the tag to that guard.
## - **Reap:** a sweep that catches the tagged guard kills it in one stroke;
##   then it files paperwork for [member Ame1Stats.file_time], standing
##   still and taking [member Ame1Stats.file_damage_taken_mult] damage.
## - **Guards:** [member Ame1Stats.guard_count] Pending Militia (scarfed
##   Walkers, quest enemies of the AME-1 stage), a new one every
##   [member Ame1Stats.guard_interval] s while fewer.
##
## Matchups are 1.00 both ways (boss rule: it has no rows). It ignores a
## flare's scare and never goes pending. It starts dormant: its
## [Ame1Arena] wakes it when the fight starts and resets it on a wipe.

## It is beaten (its arena turns this into the DEFEAT quest event).
signal defeated(boss_id: StringName)
## A sweep landed: the players it hit and the guard it reaped (or null).
signal swept(hit: Array[Player], reaped: Enemy)
## DUE went on [param target] (a player rig or a guard).
signal tagged(target: Node2D)

enum State { CHASE, TELEGRAPH, RECOVER }

const BOSS_ID: StringName = DeathAndTaxes.AME1
const DISPLAY_NAME: String = "AME-1"
const GUARD_SCENE: String = "res://scenes/walker.tscn"
const BODY_RADIUS: float = 16.0
## It starts a sweep once the holder is within this share of its reach.
const SWEEP_START: float = 0.8
## A dash this close to a guard passes through it.
const DASH_TOUCH: float = 28.0
## A beat after each sweep before it chases again.
const RECOVER_TIME: float = 0.25
const DUE_TEXT: String = "DUE"
const REFILE_TEXT: String = "RE-FILING"
const FILE_TEXT: String = "FILING PAPERWORK"
const DONE_TEXT: String = "CASE CLOSED"
const BODY_COLOR: Color = Color(0.5, 0.52, 0.56)
const DUE_COLOR: Color = Color(0.9, 0.15, 0.1)

var ame: Ame1Stats
var due: DueTag
var state: State = State.CHASE
## Seconds left of the telegraph or the recovery.
var state_left: float = 0.0
## The sweep's direction, locked when its telegraph starts.
var sweep_dir: Vector2 = Vector2.DOWN
## Where it stands at the start of a fight (a reset puts it back).
var start_position: Vector2 = Vector2.ZERO
## Points its guards come in at (world), from the arena; empty = around it.
var guard_points: Array[Vector2] = []
## Its guards alive now.
var guards: Array[Enemy] = []
## Seconds counted toward the next guard while fewer than the count.
var guard_timer: float = 0.0
## The last world stamp it showed (tests read its text).
var last_stamp: WorldStamp = null

var _next_guard: int = 0


func _init() -> void:
	enemy_id = BOSS_ID
	counts_for_loot = false


func _enter_tree() -> void:
	add_to_group(&"bosses")
	add_to_group(&"ame1")


func _ready() -> void:
	super._ready()
	start_position = global_position
	dormant = true
	facing = Vector2.DOWN
	due = DueTag.new(ame.refile_time, ame.file_time)


## Its [EnemyStats] view for the base class, built from [Ame1Stats].
func _load_stats() -> EnemyStats:
	ame = Tuning.ame1
	var s := EnemyStats.new()
	s.enemy_id = BOSS_ID
	_sync_stats(s)
	return s


func _sync_stats(s: EnemyStats) -> void:
	s.max_hp = ame.max_hp
	s.move_speed = ame.move_speed
	s.damage = ame.sweep_damage
	s.hitbox_radius = ame.sweep_radius
	s.hitbox_reach = 0.0
	s.attack_range = ame.sweep_radius


func step(delta: float) -> void:
	if not alive:
		return
	ame = Tuning.ame1
	_sync_stats(stats)
	due.configure(ame.refile_time, ame.file_time)
	_prune_guards()
	if dormant:
		return
	tick_guards(delta)
	watch_players()
	if due.tick(delta) == DueTag.Event.REFILED:
		var holder: Player = _player(due.player)
		if holder != null:
			stamp_player(holder)
	if due.needs_stamp():
		var nearest: Player = _nearest_player() as Player
		if nearest != null:
			stamp_player(nearest)
	var motion := Vector2.ZERO
	if due.is_still():
		state = State.CHASE
		state_left = 0.0
	else:
		motion = _step_attack(delta)
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()


## Chase, telegraph, sweep, recover. Returns this tick's walk.
func _step_attack(delta: float) -> Vector2:
	match state:
		State.TELEGRAPH:
			state_left -= delta
			if state_left <= DueTag.EPSILON:
				sweep()
				state = State.RECOVER
				state_left = RECOVER_TIME
			return Vector2.ZERO
		State.RECOVER:
			state_left -= delta
			if state_left <= DueTag.EPSILON:
				state = State.CHASE
			return Vector2.ZERO
	var t: Node2D = holder_node()
	if t == null:
		return Vector2.ZERO
	var to: Vector2 = t.global_position - global_position
	if not to.is_zero_approx():
		facing = to.normalized()
	if to.length() <= ame.sweep_radius * SWEEP_START:
		state = State.TELEGRAPH
		state_left = ame.sweep_telegraph
		sweep_dir = facing
		return Vector2.ZERO
	return facing * minf(ame.move_speed * delta, to.length())


## Wakes it: the fight is on (its arena calls this). Its guards come in.
func wake() -> void:
	if not dormant or not alive:
		return
	dormant = false
	guard_timer = 0.0
	while guards.size() < ame.guard_count:
		spawn_guard()


## Who it hunts: the holder's player rig, or the tagged guard; null when
## nobody holds DUE.
func holder_node() -> Node2D:
	match due.holder:
		DueTag.Holder.HERO:
			return _player(due.player)
		DueTag.Holder.GUARD:
			var g: Enemy = instance_from_id(due.guard) as Enemy
			return g if g != null and is_instance_valid(g) and g.alive else null
	return null


## DUE on [param p]'s active hero, with a red stamp over the player.
func stamp_player(p: Player) -> bool:
	if p == null or not due.stamp(p.player_index, p.active_hero_id()):
		return false
	_show(DUE_TEXT, p.mark_at(64.0, 24.0), WorldStamp.COLOR_RED)
	tagged.emit(p)
	return true


## Every player's active hero (a quick-swap starts re-filing) and every
## dash through a guard (the tag moves to it).
func watch_players() -> void:
	for p: Player in _players():
		if due.notice_active(p.player_index, p.active_hero_id()):
			_show(REFILE_TEXT, global_position + Vector2(0, -44), WorldStamp.COLOR_RED)
		if not is_dashing(p):
			continue
		for g: Enemy in guards:
			if g.alive and g.global_position.distance_to(p.global_position) <= DASH_TOUCH \
					and due.dash_through(p.player_index, g.get_instance_id()):
				_show(DUE_TEXT, g.global_position + Vector2(0, -40), WorldStamp.COLOR_RED)
				tagged.emit(g)
				break


## True while [param p] dashes (a plain dash, or a kit move that moves the
## hero, such as the Vampire's dash-strike).
static func is_dashing(p: Player) -> bool:
	if p == null or p.party == null:
		return false
	var kit: HeroKit = p.active_kit()
	return p.party.active_slot().dash.is_dashing() or (kit != null and kit.controls_motion())


## The sweep lands now: every player in the arc takes the damage; the tagged
## guard in it is reaped (one stroke) and the paperwork starts.
func sweep() -> Array[Player]:
	var hit: Array[Player] = []
	_hitbox.source = self
	_hitbox.source_id = BOSS_ID
	_hitbox.damage = ame.sweep_damage
	for p: Player in _players():
		if ArcUtil.contains(global_position, sweep_dir, p.global_position,
				ame.sweep_arc_deg, ame.sweep_radius):
			p.receive_hit(_hitbox)
			hit.append(p)
	var reaped: Enemy = null
	if due.holder == DueTag.Holder.GUARD:
		var g: Enemy = holder_node() as Enemy
		if g != null and ArcUtil.contains(global_position, sweep_dir, g.global_position,
				ame.sweep_arc_deg, ame.sweep_radius) and due.reap(g.get_instance_id()):
			reaped = g
			g.health.damage(g.health.current)
			g._die()
			_show(FILE_TEXT, global_position + Vector2(0, -44), WorldStamp.COLOR_RED)
	queue_redraw()
	swept.emit(hit, reaped)
	return hit


## One tick of the guards: while fewer than the count, a new one every
## [member Ame1Stats.guard_interval] s.
func tick_guards(delta: float) -> void:
	_prune_guards()
	if guards.size() >= ame.guard_count:
		guard_timer = 0.0
		return
	guard_timer += delta
	if guard_timer >= ame.guard_interval - DueTag.EPSILON:
		guard_timer = 0.0
		spawn_guard()


## A Pending Militia guard comes in (a scarfed Walker, a quest enemy of the
## AME-1 stage: no kill count, no loot).
func spawn_guard() -> Enemy:
	var packed: PackedScene = load(GUARD_SCENE) as PackedScene
	var g: Enemy = packed.instantiate() as Enemy
	g.name = "PendingMilitia"
	g.quest_enemy = true
	g.quest_id = DeathAndTaxes.QUEST
	g.quest_stage = DeathAndTaxes.AME1_STAGE
	g.scarf = true
	g.died.connect(_on_guard_died)
	var parent: Node = get_parent() if get_parent() != null else self
	parent.add_child(g, true)
	g.global_position = _next_guard_position()
	guards.append(g)
	return g


## Back to before the fight (a wipe): full HP, no tag, no timer, guards
## gone, dormant at its start.
func reset_fight() -> void:
	if not alive:
		return
	health = Health.new(ame.max_hp)
	due.reset()
	clear_guards()
	state = State.CHASE
	state_left = 0.0
	guard_timer = 0.0
	_hitbox.deactivate()
	_knockback_remaining = 0.0
	if bleed != null:
		bleed.clear()
	dormant = true
	facing = Vector2.DOWN
	global_position = start_position
	queue_redraw()


## Every guard gone (its death, a wipe).
func clear_guards() -> void:
	for g: Enemy in guards:
		if is_instance_valid(g):
			g.queue_free()
	guards.clear()


## True while it files paperwork (x1.5 damage).
func is_filing() -> bool:
	return due != null and due.is_filing()


func is_refiling() -> bool:
	return due != null and due.is_refiling()


## AME-1 ignores a flare's scare (a mini-boss, plan section 4.6).
func scare_immune() -> bool:
	return true


func _damage_taken_mult() -> float:
	return due.damage_mult(ame.file_damage_taken_mult) if due != null else 1.0


func _cancel_actions() -> void:
	state = State.CHASE
	state_left = 0.0
	super._cancel_actions()


func _die() -> void:
	clear_guards()
	if due != null:
		due.reset()
	super._die()
	var parent: Node = get_parent()
	if parent != null:
		var s: WorldStamp = WorldStamp.create(DONE_TEXT, global_position + Vector2(0, -32), 2.0,
			WorldStamp.COLOR_GREEN)
		parent.add_child(s)
		last_stamp = s
	defeated.emit(BOSS_ID)


func _on_guard_died(g: Enemy) -> void:
	guards.erase(g)
	due.guard_gone(g.get_instance_id())


func _prune_guards() -> void:
	var kept: Array[Enemy] = []
	for g: Enemy in guards:
		if is_instance_valid(g) and not g.is_queued_for_deletion() and g.alive:
			kept.append(g)
	guards = kept


func _next_guard_position() -> Vector2:
	if guard_points.is_empty():
		var a: float = TAU * float(_next_guard % 4) / 4.0
		_next_guard += 1
		return global_position + Vector2.from_angle(a) * 120.0
	var at: Vector2 = guard_points[_next_guard % guard_points.size()]
	_next_guard += 1
	return at


func _show(text: String, at: Vector2, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, at, 1.2, color)
	parent.add_child(last_stamp)


func _players() -> Array[Player]:
	var out: Array[Player] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if node is Player:
			out.append(node as Player)
	return out


func _player(index: int) -> Player:
	for p: Player in _players():
		if p.player_index == index:
			return p
	return null


func _draw() -> void:
	if ame == null or due == null:
		return
	# The sweep's telegraph on the ground: the arc, filling up.
	if state == State.TELEGRAPH:
		var t: float = 1.0 - clampf(state_left / maxf(ame.sweep_telegraph, 0.01), 0.0, 1.0)
		var half: float = deg_to_rad(ame.sweep_arc_deg) / 2.0
		var a: float = sweep_dir.angle()
		var fan := PackedVector2Array([Vector2.ZERO])
		for i: int in 17:
			fan.append(Vector2.from_angle(a - half + 2.0 * half * float(i) / 16.0)
				* ame.sweep_radius * (0.3 + 0.7 * t))
		draw_colored_polygon(fan, Color(1.0, 0.1, 0.1, 0.15 + 0.25 * t))
		draw_arc(Vector2.ZERO, ame.sweep_radius, a - half, a + half, 24,
			Color(1.0, 0.15, 0.1, 0.9), 2.0)
	elif state == State.RECOVER:
		var half2: float = deg_to_rad(ame.sweep_arc_deg) / 2.0
		draw_arc(Vector2.ZERO, ame.sweep_radius, sweep_dir.angle() - half2,
			sweep_dir.angle() + half2, 24, Color(1.0, 0.9, 0.2, 0.8), 4.0)
	# Placeholder: a grey filing cabinet on wheels, a ticket slot for a face,
	# a scythe arm.
	draw_colored_polygon(Talkable._ellipse(Vector2(0, 12), Vector2(20, 7)), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-14, -20, 28, 32), BODY_COLOR)
	draw_rect(Rect2(-8, -14, 16, 3), Color(0.1, 0.1, 0.1))
	draw_line(Vector2.ZERO, facing * 22.0, Color(0.35, 0.3, 0.25), 3.0)
	draw_arc(facing * 22.0, 8.0, facing.angle() - 1.6, facing.angle() + 0.2, 8,
		Color(0.82, 0.84, 0.88), 3.0)
	if dormant:
		draw_string(ThemeDB.fallback_font, Vector2(-20, -26), "idle",
			HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color(0.9, 0.9, 1.0, 0.8))
	elif is_filing():
		draw_string(ThemeDB.fallback_font, Vector2(-30, -30), "filing...",
			HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color(0.95, 0.95, 0.8))
	elif is_refiling():
		draw_string(ThemeDB.fallback_font, Vector2(-30, -30), "re-filing...",
			HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color(0.95, 0.95, 0.8))
	# DUE over whoever holds it.
	var holder: Node2D = holder_node()
	if holder != null and not dormant:
		draw_string(ThemeDB.fallback_font, holder.global_position - global_position
			+ Vector2(-16, -36), DUE_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 32, 12, DUE_COLOR)


func _draw_overhead(on: CanvasItem) -> void:
	_draw_bleed(on, Vector2(0, -40))
