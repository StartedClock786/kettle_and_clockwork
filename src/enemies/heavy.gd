class_name Heavy
extends Enemy
## The Heavy (Slice 3 section 4.4): slow, big HP, a ground slam. It walks at
## the nearest player; within [member EnemyStats.attack_range] it plants,
## flashes red and shows a red circle on the ground for the 0.9 s wind-up,
## then slams: every player inside a 60 px circle 30 px ahead (direction
## locked when the wind-up starts) takes 22. Slams are 2.5 s apart, start to
## start. It ignores normal knockback ([member EnemyStats.knockback_immune]).
##
## The Brute's charged Shockwave staggers it for 1.2 s: a wind-up in progress
## is cancelled, it stands still and takes normal damage. Nothing else
## staggers it. All numbers come from the "heavy" EnemyStats (read live every
## tick); the rhythm is the pure [HeavyCycle].

## A slam went live at [param point] (world position).
signal slammed(point: Vector2)
## A stagger began; [param interrupted] is true when it cancelled a wind-up.
signal staggered(interrupted: bool)

const STAGGER_TEXT: String = "STAGGER"
const STAGGER_COLOR: Color = Color(0.75, 0.85, 1.0)
const BODY_RADIUS: float = 16.0

var heavy: HeavyCycle

var _drawn_heavy_state: int = -1


func _init() -> void:
	enemy_id = &"heavy"


func _ready() -> void:
	super._ready()
	heavy = HeavyCycle.new()
	heavy.configure(stats)
	heavy.windup_started.connect(_on_heavy_windup_started)
	heavy.slam_started.connect(_on_slam_started)
	heavy.slam_ended.connect(_on_slam_ended)
	heavy.stagger_started.connect(_on_stagger_started)
	heavy.stagger_ended.connect(queue_redraw)
	HeroKit.set_hitbox_radius(_hitbox, stats.slam_radius)


func step(delta: float) -> void:
	if not alive:
		return
	if shield != null:
		shield.tick(delta)
	heavy.configure(stats)
	target = _pick_target()
	var can_attack: bool = false
	_to_target = Vector2.ZERO
	if target != null:
		_to_target = target.global_position - global_position
		can_attack = _to_target.length() <= stats.attack_range
	heavy.tick(delta, can_attack)

	var motion := Vector2.ZERO
	if heavy.state == HeavyCycle.State.CHASE and target != null \
			and not can_attack and not _to_target.is_zero_approx():
		facing = _to_target.normalized()
		motion = facing * stats.move_speed * delta
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO

	if int(heavy.state) != _drawn_heavy_state or heavy.is_planted():
		queue_redraw()


## The charged Shockwave landed and it survived: stagger for
## [member EnemyStats.stagger_time].
func stagger() -> void:
	if not alive or heavy == null:
		return
	heavy.configure(stats)
	heavy.stagger()


func is_staggered() -> bool:
	return heavy != null and heavy.is_staggered()


## Where the slam lands now (world position): [member EnemyStats.slam_offset]
## px ahead along the locked facing.
func slam_point() -> Vector2:
	return global_position + facing * stats.slam_offset


func _die() -> void:
	if heavy != null:
		heavy.reset()
	super._die()


## A leash drops a wind-up, a slam or a stagger in progress.
func _cancel_actions() -> void:
	if heavy != null:
		heavy.reset()
	super._cancel_actions()


func _on_heavy_windup_started() -> void:
	if not _to_target.is_zero_approx():
		facing = _to_target.normalized()
	_hitbox.position = facing * stats.slam_offset
	queue_redraw()


func _on_slam_started() -> void:
	_hitbox.damage = stats.damage
	_hitbox.position = facing * stats.slam_offset
	HeroKit.set_hitbox_radius(_hitbox, stats.slam_radius)
	_hitbox.activate()
	slammed.emit(slam_point())
	queue_redraw()


func _on_slam_ended() -> void:
	_hitbox.deactivate()
	queue_redraw()


func _on_stagger_started(interrupted: bool) -> void:
	_hitbox.deactivate()
	DamageNumber.spawn_text(self, global_position + Vector2(0, -40), STAGGER_TEXT, STAGGER_COLOR)
	staggered.emit(interrupted)
	queue_redraw()


func _body_color() -> Color:
	return Color(0.55, 0.4, 0.35)


func _draw() -> void:
	if heavy == null:
		return
	_drawn_heavy_state = int(heavy.state)
	var shadow := PackedVector2Array()
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		shadow.append(Vector2(cos(a) * 20.0, sin(a) * 9.0 + 11.0))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))

	var color: Color = _body_color()
	var at: Vector2 = facing * stats.slam_offset
	match heavy.state:
		HeavyCycle.State.WINDUP:
			# Red flash plus the red circle on the ground, filling in.
			var t: float = heavy.windup_progress()
			color = color.lerp(Color(1.0, 0.1, 0.1), 0.4 + 0.6 * t)
			draw_circle(at, stats.slam_radius, Color(1.0, 0.1, 0.1, 0.15 + 0.25 * t))
			draw_arc(at, stats.slam_radius, 0.0, TAU, 40, Color(1.0, 0.15, 0.1, 0.9), 2.0)
			draw_circle(at, stats.slam_radius * t, Color(1.0, 0.1, 0.1, 0.25))
		HeavyCycle.State.SLAM:
			draw_circle(at, stats.slam_radius, Color(1.0, 0.9, 0.2, 0.6))
		HeavyCycle.State.STAGGER:
			color = color.lerp(Color(0.6, 0.7, 0.9), 0.5)
	draw_circle(Vector2.ZERO, BODY_RADIUS, color)
	draw_line(Vector2.ZERO, facing * 22.0, Color.WHITE, 3.0)
	if heavy.state == HeavyCycle.State.STAGGER:
		# Three little stars circling the head.
		var spin: float = heavy.stagger_remaining() * 6.0
		for i: int in 3:
			var p: Vector2 = Vector2(0, -24) + Vector2.from_angle(spin + TAU * i / 3.0) * Vector2(12, 4)
			draw_circle(p, 2.5, Color(1.0, 0.95, 0.4))
	_draw_bleed(Vector2(0, -6))
