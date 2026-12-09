class_name Enemy
extends CharacterBody2D
## Base class for enemies. Chases the nearest node in group "players", telegraphs
## melee with a red wind-up, and takes damage through its Hurtbox with the
## hero-vs-enemy matchup multiplier. Subclasses set [member enemy_id].
##
## All per-tick logic is in [method step], so tests can drive it with an
## injected delta.

## Emitted once when health reaches 0.
signal died(enemy: Enemy)
## Emitted for every hit that landed, with the resolved damage.
signal damaged(result: DamageResult)


## Shown instead of a damage number when a charged Shockwave shatters a
## shield on its front arc (the shield soaks the whole hit).
const BREAK_TEXT: String = "BREAK"
const BREAK_COLOR: Color = Color(1.0, 0.75, 0.3)
## Bleed tick numbers and the stack drops over the head.
const BLEED_COLOR: Color = Color(0.85, 0.1, 0.2)

@export var enemy_id: StringName = &"walker"
## Whether killing it counts toward its region's kill count and drops loot
## (Slice 2 section 3). The Loot Runner and later bosses, mini-bosses and
## challenge-spawned targets set it to false.
@export var counts_for_loot: bool = true
## The garlic this enemy carries (Slice 3 section 4.5): a ring (garlic
## chasers, Heavies), yellow bullets (garlic Shooters) or a censer cloud
## (Garlic-Censer Monks). Any base can carry it: [method _ready] adds a
## [GarlicSource] child for it.
@export var garlic: GarlicRules.Kind = GarlicRules.Kind.NONE

var stats: EnemyStats
var health: Health
var cycle: MeleeCycle
## The player currently chased (nearest), or null.
var target: Node2D
## Direction of the current attack, locked when the wind-up starts.
var facing: Vector2 = Vector2.RIGHT
var alive: bool = true
## A directional shield, or null. The Shielded enemy owns one; any enemy with
## a shield gets it ticked here, absorbs front-arc hits with it, and has it
## broken by a shield-breaking hit.
var shield: ShieldState
## A dormant enemy stands still and does not attack: it has not noticed a
## player yet. Its [EncounterCluster] sets this and clears it on aggro.
## Enemies placed outside a cluster are awake from the start.
var dormant: bool = false
## The node behind the last hit that reached this enemy (a player rig for
## hero attacks), so a kill can be credited to its player (Slice 2 rule 8:
## the kill-90 bark comes from the triggering player). Null if never hit.
var last_hit_source: Node2D = null
## The Vampire's bleed on this enemy (Slice 3 section 4.2), or null until
## the first stack. Ticks in [method tick_bleed], bypasses shields, and is
## credited to the hero that applied it.
var bleed: BleedState = null
## The garlic component (a child), or null when [member garlic] is NONE.
var garlic_source: GarlicSource = null

var _bleed_stats: HeroStats = null
var _bleed_source: Node2D = null
var _bleed_source_id: StringName = &""
var _drawn_bleed: int = 0

var _knockback_velocity: Vector2 = Vector2.ZERO
var _knockback_remaining: float = 0.0

var _to_target: Vector2 = Vector2.ZERO
var _drawn_state: int = -1

@onready var _hitbox: Hitbox = $Hitbox
@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = CollisionLayers.ENEMIES
	collision_mask = CollisionLayers.WORLD | CollisionLayers.ENEMIES
	add_to_group(&"enemies")
	stats = _load_stats()
	health = Health.new(stats.max_hp)
	cycle = MeleeCycle.new(stats.windup, stats.attack_active, stats.attack_interval)
	cycle.windup_started.connect(_on_windup_started)
	cycle.strike_started.connect(_on_strike_started)
	cycle.strike_ended.connect(_on_strike_ended)

	_hitbox.source_id = enemy_id
	_hitbox.source = self
	_hitbox.damage = stats.damage
	# Each enemy needs its own shape, because scene sub-resources are shared.
	var hit_shape: CollisionShape2D = _hitbox.get_node("CollisionShape2D") as CollisionShape2D
	var circle: CircleShape2D = (hit_shape.shape as CircleShape2D).duplicate() as CircleShape2D
	circle.radius = stats.hitbox_radius
	hit_shape.shape = circle
	_hurtbox.hit_received.connect(receive_hit)
	if garlic != GarlicRules.Kind.NONE and garlic_source == null:
		garlic_source = GarlicSource.new(garlic)
		garlic_source.carrier = self
		add_child(garlic_source)


func _physics_process(delta: float) -> void:
	tick_bleed(delta)
	step(delta)


## Adds [param stacks] bleed stacks from the hero [param source_id] (stats
## [param hero_stats], rig [param source]). Nothing on a dead enemy, and
## nothing while a garlic bullet blocks that hero's bleed (Slice 3 section
## 4.5: the rig answers [code]garlic_bleed_blocked(hero_id)[/code]).
func add_bleed(stacks: int, hero_stats: HeroStats, source: Node2D,
		source_id: StringName) -> void:
	if not alive or stacks <= 0 or hero_stats == null:
		return
	if is_instance_valid(source) and source.has_method(&"garlic_bleed_blocked") \
			and bool(source.call(&"garlic_bleed_blocked", source_id)):
		return
	if bleed == null:
		bleed = BleedState.new()
	_bleed_stats = hero_stats
	_bleed_source = source
	_bleed_source_id = source_id
	_sync_bleed()
	bleed.add(stacks)
	queue_redraw()


## Bleed stacks on this enemy now.
func bleed_stacks() -> int:
	return bleed.stacks if bleed != null else 0


## One tick of the bleed. Its damage takes the bleeding hero's "dealt"
## matchup and the bleed multiplier (the Heavy's x1.5), ignores shields (it is
## internal), shows a bleed-red number, and is credited to the bleeding hero
## ([member last_hit_source]), so a bleed kill is that hero's kill.
func tick_bleed(delta: float) -> void:
	if bleed == null or not alive or not bleed.is_active():
		return
	_sync_bleed()
	var raw: float = bleed.tick(delta)
	if bleed.stacks != _drawn_bleed:
		queue_redraw()
	if raw <= 0.0:
		return
	var mult: float = Tuning.matchups.get_dealt(_bleed_source_id, enemy_id) \
			* Tuning.matchups.get_bleed(_bleed_source_id, enemy_id)
	var result: DamageResult = DamageCalc.resolve(raw, mult)
	if is_instance_valid(_bleed_source):
		last_hit_source = _bleed_source
	health.damage(result.final_damage)
	DamageNumber.spawn(self, global_position + Vector2(0, -24), result.final_damage, BLEED_COLOR)
	damaged.emit(result)
	if health.is_dead():
		_die()


func _sync_bleed() -> void:
	var s: HeroStats = _bleed_stats
	if s != null:
		bleed.configure(s.bleed_dps_per_stack, s.bleed_duration, s.bleed_max_stacks, s.bleed_tick)


## One tick: pick the nearest player, advance the attack cycle, then chase.
func step(delta: float) -> void:
	if not alive:
		return
	if shield != null:
		shield.tick(delta)
	target = _pick_target()
	var can_attack: bool = false
	_to_target = Vector2.ZERO
	if target != null:
		_to_target = target.global_position - global_position
		can_attack = _to_target.length() <= stats.attack_range
	cycle.tick(delta, can_attack)

	var motion := Vector2.ZERO
	if cycle.state == MeleeCycle.State.CHASE and not can_attack and not _to_target.is_zero_approx():
		motion = _to_target.normalized() * stats.move_speed * delta
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO

	if int(cycle.state) != _drawn_state or cycle.is_planted():
		queue_redraw()


## This tick's share of a knockback push (zero when none is running).
func _knockback_motion(delta: float) -> Vector2:
	if _knockback_remaining <= 0.0:
		return Vector2.ZERO
	var push_time: float = minf(delta, _knockback_remaining)
	_knockback_remaining -= push_time
	return _knockback_velocity * push_time


## Aim-assist and ricochet may pick this enemy. The Digger overrides this:
## it is targetable only while surfaced.
func is_targetable() -> bool:
	return alive


## True when a bullet that hit this enemy ends here instead of ricocheting
## on. [param hit_dir] points from this enemy toward where the hit came from.
## Only a hit on an intact shield's front arc stops a chain.
func stops_ricochet(hit_dir: Vector2) -> bool:
	return shield != null and shield.absorbs(hit_dir)


## Plain-data view of this enemy's shield for the opportunity cue, or null
## when it has none.
func shield_info() -> ShieldInfo:
	if shield == null:
		return null
	return ShieldInfo.new(get_instance_id(), global_position, alive and not shield.is_broken(),
		shield.facing, shield.arc_half_angle_deg)


## Plain-data view of this enemy for the pure aim and ricochet logic.
func target_info() -> TargetInfo:
	return TargetInfo.new(get_instance_id(), global_position, is_targetable(), alive)


## A hit from a Hitbox (connected to the Hurtbox). Applies the hero-vs-enemy
## "dealt" matchup multiplier, then the shield: a hit on an intact shield's
## front arc loses [member GlobalTuning.shield_absorb] of its damage. A
## shield-breaking hit (the charged Shockwave) breaks the shield; if it lands
## on the intact front arc the shield soaks all of it (0 damage, "BREAK"
## instead of a number), from the side or back it lands in full (plan chunk
## 9b). A hit with knockback pushes the enemy away from the attacker, unless
## its stats are [member EnemyStats.knockback_immune] (the Heavy). A
## staggering hit calls [method stagger] when the enemy survives. Shows a
## tinted damage number.
func receive_hit(hitbox: Hitbox) -> void:
	if not alive:
		return
	if hitbox.source != null:
		last_hit_source = hitbox.source
	var hit_dir: Vector2 = hitbox.incoming_dir(global_position)
	var front_hit: bool = shield != null and shield.absorbs(hit_dir)
	var breaking: bool = hitbox.breaks_shield and shield != null
	if breaking:
		shield.break_shield(hitbox.shield_break_duration)
	if hitbox.knockback > 0.0 and hitbox.source != null and not stats.knockback_immune:
		var away: Vector2 = global_position - hitbox.source.global_position
		if not away.is_zero_approx():
			_knockback_velocity = away.normalized() * hitbox.knockback
			_knockback_remaining = Tuning.globals.knockback_duration
	var mult: float = Tuning.matchups.get_dealt(hitbox.source_id, enemy_id)
	var absorb: float = 0.0
	if front_hit:
		absorb = 1.0 if breaking else Tuning.globals.shield_absorb
	var result: DamageResult = DamageCalc.resolve(hitbox.damage, mult, absorb)
	health.damage(result.final_damage)
	var number_at: Vector2 = global_position + Vector2(0, -24)
	if breaking and front_hit:
		DamageNumber.spawn_text(self, number_at, BREAK_TEXT, BREAK_COLOR)
	else:
		DamageNumber.spawn(self, number_at, result.final_damage, result.tint)
	damaged.emit(result)
	if health.is_dead():
		_die()
		return
	if hitbox.bleed_stacks > 0:
		add_bleed(hitbox.bleed_stacks, hitbox.bleed_stats, hitbox.source, hitbox.source_id)
	if hitbox.staggers:
		stagger()


## A staggering hit landed and this enemy survived (Slice 3 section 4.4).
## Only the Heavy reacts; every other enemy ignores it.
func stagger() -> void:
	pass


func _die() -> void:
	if bleed != null:
		bleed.clear()
	alive = false
	cycle.reset()
	_knockback_remaining = 0.0
	_hitbox.deactivate()
	collision_layer = 0
	_hurtbox.set_deferred("monitorable", false)
	hide()
	died.emit(self)


## The stats this enemy runs on. The training dummy overrides this.
func _load_stats() -> EnemyStats:
	return Tuning.enemy(enemy_id)


## The player to chase this tick: none while dormant, else the nearest.
func _pick_target() -> Node2D:
	return null if dormant else _nearest_player()


func _nearest_player() -> Node2D:
	var players: Array[Node2D] = []
	var positions: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player != null:
			players.append(player)
			positions.append(player.global_position)
	var index: int = NearestTarget.index_of(global_position, positions)
	return players[index] if index >= 0 else null


func _on_windup_started() -> void:
	if not _to_target.is_zero_approx():
		facing = _to_target.normalized()
	_hitbox.position = facing * stats.hitbox_reach
	queue_redraw()


func _on_strike_started() -> void:
	_hitbox.damage = stats.damage
	_hitbox.position = facing * stats.hitbox_reach
	_hitbox.activate()
	queue_redraw()


func _on_strike_ended() -> void:
	_hitbox.deactivate()
	queue_redraw()


## Where the body sprite is drawn relative to the node (the ground position).
## The Flyer lifts it above its shadow.
func _body_offset() -> Vector2:
	return Vector2.ZERO


## Size of the ground shadow; the Flyer shrinks it while hovering.
func _shadow_scale() -> float:
	return 1.0


## Placeholder body color; subclasses override.
func _body_color() -> Color:
	return Color(0.7, 0.7, 0.7)


func _draw() -> void:
	if cycle == null:
		return
	_drawn_state = int(cycle.state)
	var shadow := PackedVector2Array()
	var shadow_scale: float = _shadow_scale()
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		shadow.append(Vector2(cos(a) * 13.0, sin(a) * 6.0 + 7.0) * shadow_scale)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))

	var color: Color = _body_color()
	var reach: Vector2 = facing * stats.hitbox_reach
	match cycle.state:
		MeleeCycle.State.WINDUP:
			# Red wind-up flash plus the danger zone, growing more opaque.
			var t: float = cycle.windup_progress()
			color = color.lerp(Color(1.0, 0.1, 0.1), 0.4 + 0.6 * t)
			draw_circle(reach, stats.hitbox_radius, Color(1.0, 0.1, 0.1, 0.2 + 0.25 * t))
		MeleeCycle.State.STRIKE:
			draw_circle(reach, stats.hitbox_radius, Color(1.0, 0.9, 0.2, 0.6))
	var lift: Vector2 = _body_offset()
	draw_circle(lift, 10.0, color)
	draw_line(lift, lift + facing * 14.0, Color.WHITE, 2.0)
	_draw_bleed(lift)


## One red drop per bleed stack over the head (placeholder).
func _draw_bleed(lift: Vector2) -> void:
	_drawn_bleed = bleed_stacks()
	for i: int in _drawn_bleed:
		var at: Vector2 = lift + Vector2(-6.0 + 6.0 * float(i), -16.0)
		draw_circle(at, 2.5, BLEED_COLOR)
