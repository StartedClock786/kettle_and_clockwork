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
## Where the drawn musket ends while he aims, from his feet (px).
const MUZZLES: Dictionary = {
	&"right": Vector2(58, -64), &"left": Vector2(-58, -64),
	&"down": Vector2(24, -58), &"up": Vector2(-24, -76),
}
## The same for the woman, whose musket is drawn shorter.
const MUZZLES_F: Dictionary = {
	&"right": Vector2(50, -66), &"left": Vector2(-50, -66),
	&"down": Vector2(33, -65), &"up": Vector2(-32, -66),
}

## Drawn as a woman. Half of them are, like the Walkers ([member Walker.female]);
## changes nothing in play.
var female: bool = SoldierLooks.pick_female():
	set(value):
		female = value
		if body_sprite != null:
			body_sprite.set_art(art_id())
var brain: ShooterBrain

var _drawn_glow: bool = false
## Seconds the shooting pose is still held (looks only).
var _shoot_pose_left: float = 0.0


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
		_shoot_pose_left = Tuning.art.shoot_pose_time
	queue_redraw()


func art_id() -> StringName:
	return _own_art(Shooter, &"shooter_f" if female else &"shooter")


## Where the drawn musket ends, from the feet (px).
func muzzle() -> Vector2:
	return (MUZZLES_F if female else MUZZLES)[body_sprite.facing]


func _body_color() -> Color:
	return Color(0.8, 0.6, 0.3)


## Aiming while he glows, then the shot for a moment.
func _sprite_pose() -> StringName:
	if brain != null and brain.is_glowing():
		return &"aim"
	return &"shoot" if _shoot_pose_left > 0.0 else &""


func update_sprite(delta: float = 0.0) -> void:
	_shoot_pose_left = maxf(_shoot_pose_left - delta, 0.0)
	super.update_sprite(delta)


func _draw() -> void:
	_drawn_glow = brain != null and brain.is_glowing()
	super._draw()


func _draw_body() -> void:
	super._draw_body()
	# The gun barrel.
	draw_line(Vector2.ZERO, facing * 18.0, Color(0.25, 0.2, 0.15), 4.0)
	if _drawn_glow:
		var t: float = brain.glow_progress()
		draw_circle(Vector2.ZERO, 12.0 + 4.0 * t, Color(GLOW_COLOR, 0.25 + 0.5 * t))
		draw_circle(facing * 18.0, 3.0 + 3.0 * t, Color(GLOW_COLOR, 0.6 + 0.4 * t))


## A sprite's glow is at the drawn musket's muzzle.
func _draw_overhead(on: CanvasItem) -> void:
	super._draw_overhead(on)
	if shows_art() and brain != null and brain.is_glowing():
		var t: float = brain.glow_progress()
		on.draw_circle(muzzle(), 4.0 + 5.0 * t,
			Color(GLOW_COLOR, 0.5 + 0.5 * t))
