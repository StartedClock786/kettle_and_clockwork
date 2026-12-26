class_name LootRunner
extends Enemy
## The Loot Runner: the Panicked Tax Auditor (Slice 2 plan section 4.7).
##
## Idles near his spawn point until a player comes within 220 px, then flees
## straight away from the nearest player at 175 px/s, sliding along walls
## (corners trap him), in a rhythm of 2.2 s running and 0.9 s stumbling
## (standing still, fully hittable). 14 s after he was first spotted he
## vanishes ([signal escaped]). He never fights back. A gold glint marks him
## until he is caught for the first time in the region (the
## [RunnerSpawner] sets [member glint]).
##
## He is an [Enemy] for everything heroes do (aim-assist, punches,
## ricochets, knockback, damage numbers) but does not count for loot
## ([member Enemy.counts_for_loot] is false), belongs to no cluster and so
## never wakes one, and enemies ignore him. His drops are the
## [RunnerSpawner]'s business. The brain is the pure [RunnerBrain]; its
## values come from [code]Tuning.runner[/code] ([RunnerStats]) every tick.
##
## Time is injected through [method step]; [member auto_step] off lets a
## test or the spawner drive it.

## Emitted once when he vanishes (escape time up). He is out of play from
## then on; the spawner frees him.
signal escaped(runner: LootRunner)

const GLINT_COLOR := Color(1.0, 0.85, 0.25)
const SUIT_COLOR := Color(0.42, 0.45, 0.55)
const CASE_COLOR := Color(0.36, 0.24, 0.14)
## Seconds per glint sparkle.
const GLINT_PERIOD: float = 1.2

var brain: RunnerBrain
## The values he runs on; null = the live [code]Tuning.runner[/code].
var runner_stats: RunnerStats = null
## The "he's worth something" sparkle (until first caught in the region).
var glint: bool = true
## False lets a test or the [RunnerSpawner] drive [method step].
var auto_step: bool = true

var _glint_time: float = 0.0


func _init() -> void:
	enemy_id = &"runner"
	counts_for_loot = false


func _ready() -> void:
	super()
	counts_for_loot = false
	brain = RunnerBrain.new(global_position)
	tuning().apply_to(brain)


## The live Runner values.
func tuning() -> RunnerStats:
	if runner_stats != null:
		return runner_stats
	return Tuning.runner


## Puts him at [param at] and makes it his spawn point (idle wander centre).
func place_at(at: Vector2) -> void:
	global_position = at
	if brain != null:
		brain.home = at


func _physics_process(delta: float) -> void:
	if auto_step:
		tick_bleed(delta)
		step(delta)


## One tick: the brain decides where to run; walls slide him; a hit's
## knockback still pushes him. Nothing else (he never attacks).
func step(delta: float) -> void:
	if not alive:
		return
	tuning().apply_to(brain)
	_glint_time = fmod(_glint_time + delta, GLINT_PERIOD)
	var was: RunnerBrain.State = brain.state
	var velocity_wanted: Vector2 = brain.tick(delta, global_position, _player_positions())
	if brain.state == RunnerBrain.State.ESCAPED:
		_vanish()
		return
	var motion: Vector2 = velocity_wanted * delta
	if not velocity_wanted.is_zero_approx():
		facing = velocity_wanted.normalized()
	if _knockback_remaining > 0.0:
		var push_time: float = minf(delta, _knockback_remaining)
		motion += _knockback_velocity * push_time
		_knockback_remaining -= push_time
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	if was != brain.state or glint or brain.is_active():
		queue_redraw()


func state() -> RunnerBrain.State:
	return brain.state if brain != null else RunnerBrain.State.IDLE


func _die() -> void:
	if brain != null:
		brain.catch()
	super()


## Out of play without dying: no drop, no target, gone from view.
func _vanish() -> void:
	alive = false
	cycle.reset()
	_knockback_remaining = 0.0
	_hitbox.deactivate()
	collision_layer = 0
	_hurtbox.set_deferred("monitorable", false)
	hide()
	escaped.emit(self)


func _load_stats() -> EnemyStats:
	var s := EnemyStats.new()
	s.enemy_id = enemy_id
	s.max_hp = tuning().max_hp
	s.move_speed = 0.0
	s.damage = 0.0
	s.attack_range = 0.0
	return s


func _player_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null:
			out.append(p.global_position)
	return out


func art_id() -> StringName:
	return _own_art(LootRunner, &"loot_runner")


## Running, or a stumble he stands still for.
func _sprite_pose() -> StringName:
	return &"stumble" if brain != null and brain.is_stumbling() else &""


func _body_color() -> Color:
	return SUIT_COLOR


func _draw() -> void:
	if brain == null:
		return
	_draw_shadow(Vector2(12.0, 5.0), 8.0)
	if not shows_art():
		_draw_body()


func _draw_body() -> void:
	# Placeholder: a grey-suited clerk with a briefcase.
	var stumbling: bool = brain.is_stumbling()
	var lean: Vector2 = Vector2(0, 4) if stumbling else Vector2.ZERO
	draw_circle(lean, 9.0, SUIT_COLOR)
	draw_circle(lean + Vector2(0, -12), 6.0, Color(0.95, 0.82, 0.7))
	var side: float = -1.0 if facing.x < 0.0 else 1.0
	draw_rect(Rect2(lean + Vector2(7.0 * side - 4.0, 0), Vector2(8, 6)), CASE_COLOR)
	if stumbling:
		# Panting: two sweat drops.
		draw_circle(Vector2(-9, -16), 2.0, Color(0.6, 0.8, 1.0))
		draw_circle(Vector2(9, -18), 2.0, Color(0.6, 0.8, 1.0))


func _draw_overhead(on: CanvasItem) -> void:
	if brain == null:
		return
	if shows_art():
		super._draw_overhead(on)
	if glint:
		var t: float = _glint_time / GLINT_PERIOD
		var r: float = 3.0 + 4.0 * sin(t * PI)
		var at := Vector2(10, -mark_height(20.0, 6.0))
		on.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), GLINT_COLOR, 2.0)
		on.draw_line(at - Vector2(0, r), at + Vector2(0, r), GLINT_COLOR, 2.0)
