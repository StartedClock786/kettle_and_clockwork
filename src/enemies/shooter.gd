class_name Shooter
extends Enemy
## The Shooter (Slice 3 section 4.3): keeps 160 to 240 px from the nearest
## player, strafing slowly in its band; to shoot it stops and glows for 0.5 s,
## then fires one [EnemyBullet] at where the player stood when the glow began.
## Shots are 2.2 s apart. All numbers come from the "shooter" EnemyStats
## (read live every tick); the behaviour is the pure [ShooterBrain].
##
## It has no melee: the base class's Hitbox is never switched on.

## A bullet left the gun (it is already in the tree, flying).
signal shot(bullet: EnemyBullet)

const GLOW_COLOR: Color = Color(1.0, 0.85, 0.3)

var brain: ShooterBrain

var _drawn_glow: bool = false


func _init() -> void:
	enemy_id = &"shooter"


func _ready() -> void:
	super._ready()
	brain = ShooterBrain.new()
	brain.configure(stats)
	brain.glow_started.connect(_on_glow_started)
	brain.fired.connect(_on_fired)


func step(delta: float) -> void:
	if not alive:
		return
	if shield != null:
		shield.tick(delta)
	brain.configure(stats)
	target = _pick_target()
	var target_pos: Vector2 = target.global_position if target != null else Vector2.ZERO
	var velocity_wanted: Vector2 = brain.tick(delta, global_position, target_pos, target != null)
	if target != null and not brain.is_glowing():
		var to_target: Vector2 = target.global_position - global_position
		if not to_target.is_zero_approx():
			facing = to_target.normalized()
	var motion: Vector2 = velocity_wanted * delta + _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	if brain.is_glowing() or _drawn_glow:
		queue_redraw()


## Fires one bullet from here toward [param aim_point] now (the brain calls
## this at the end of the glow; tests may call it directly).
func fire_at(aim_point: Vector2) -> EnemyBullet:
	var dir: Vector2 = aim_point - global_position
	if dir.is_zero_approx():
		dir = facing
	var bullet := EnemyBullet.new()
	bullet.name = "EnemyBullet"
	bullet.launch(Vector2.ZERO, dir, stats.bullet_speed, stats.bullet_range, stats.damage,
		self, enemy_id)
	# A garlic Shooter (section 4.5) fires yellow garlic bullets.
	bullet.garlic = garlic == GarlicRules.Kind.BULLETS
	var parent: Node = get_parent() if get_parent() != null else self
	parent.add_child(bullet)
	bullet.global_position = global_position
	shot.emit(bullet)
	return bullet


func _die() -> void:
	if brain != null:
		brain.reset()
	super._die()


## A leash drops a glow in progress (no shot).
func _cancel_actions() -> void:
	if brain != null:
		brain.reset()
	super._cancel_actions()


func _on_glow_started(aim_point: Vector2) -> void:
	var to_aim: Vector2 = aim_point - global_position
	if not to_aim.is_zero_approx():
		facing = to_aim.normalized()
	queue_redraw()


func _on_fired(aim_point: Vector2) -> void:
	if alive:
		fire_at(aim_point)
	queue_redraw()


func _body_color() -> Color:
	return Color(0.8, 0.6, 0.3)


func _draw() -> void:
	if brain == null:
		super._draw()
		return
	_drawn_glow = brain.is_glowing()
	# The base draws the shadow and body; the melee cycle never leaves CHASE.
	super._draw()
	# The gun barrel.
	draw_line(Vector2.ZERO, facing * 18.0, Color(0.25, 0.2, 0.15), 4.0)
	if _drawn_glow:
		var t: float = brain.glow_progress()
		draw_circle(Vector2.ZERO, 12.0 + 4.0 * t, Color(GLOW_COLOR, 0.25 + 0.5 * t))
		draw_circle(facing * 18.0, 3.0 + 3.0 * t, Color(GLOW_COLOR, 0.6 + 0.4 * t))
