class_name BruteKit
extends HeroKit
## The Brute: an arc punch and the Shockwave skill. Plan section 4.2.
##
## Punch: one press = one punch (Slice 2 section 4.10); holding does not
## repeat. Aim-assisted direction, locked when the punch starts; 0.10 s
## wind-up, then a 90 degree / 56 px arc is live for 0.12 s. When it goes
## live it hits only the [member HeroStats.punch_max_targets] enemies
## [TargetPicker] picks inside the arc (default 1: smallest angle to the
## punch direction, ties nearest). The attack interval (0.45 s, start to
## start) is the hero's attack cooldown; a press in its last
## [member GlobalTuning.attack_buffer] seconds is buffered ([AttackTrigger]).
##
## Shockwave: press to start charging (only when the skill is ready). While
## charging the Brute moves at 50% speed and cannot punch, and a faint cone
## outline shows where the wave will go. Letting go before 0.8 s fires the tap
## wave (120 degree cone, 80 px, 20 damage); at 0.8 s or later it fires the
## charged wave (120 degree cone, 130 px, 35 damage, knockback) that breaks
## shields and staggers the Heavy (Slice 3 section 4.4). Both waves point
## along the aim-assisted aim, locked on release, and neither passes through
## an intact shield that faces the Brute (shield cover, plan section 4.4).
## The skill cooldown starts on release.

## A punch started, toward [param dir] (after aim-assist).
signal punched(dir: Vector2)
## A shockwave fired.
signal shockwave_released(charged: bool)

var punch: StrikeCycle
var charge: ChargeState
var trigger: AttackTrigger
## Direction of the current or last punch.
var punch_dir: Vector2 = Vector2.RIGHT
var punch_hitbox: Hitbox
var wave_hitbox: Hitbox
## True while the last fired shockwave was the charged one (for drawing).
var last_wave_charged: bool = false
## Where a wave would go right now while charging (aim-assisted), for the
## cone outline.
var charge_aim: Vector2 = Vector2.RIGHT

var _wave_remaining: float = 0.0


func _init() -> void:
	punch = StrikeCycle.new()
	charge = ChargeState.new()
	trigger = AttackTrigger.new()
	punch.strike_started.connect(_on_punch_strike_started)
	punch.strike_ended.connect(_on_punch_strike_ended)
	punch_hitbox = HeroKit.make_hitbox("PunchHitbox")
	wave_hitbox = HeroKit.make_hitbox("ShockwaveHitbox")
	add_child(punch_hitbox)
	add_child(wave_hitbox)


func setup(p_player: Node2D, p_slot: HeroSlot) -> void:
	super.setup(p_player, p_slot)
	for hitbox: Hitbox in [punch_hitbox, wave_hitbox]:
		hitbox.source = p_player
		hitbox.source_id = p_slot.hero_id()
	_sync_stats()


func is_punching() -> bool:
	return not punch.is_idle()


func is_wave_active() -> bool:
	return _wave_remaining > 0.0


func step(delta: float, aim: Vector2, attack_held: bool, skill_held: bool) -> void:
	_sync_stats()
	var release: ChargeState.Release = charge.update(skill_held, delta, slot.skill_cd.is_ready())
	if release != ChargeState.Release.NONE:
		fire_shockwave(release == ChargeState.Release.CHARGED, aim)
	if charge.is_charging():
		charge_aim = wave_direction(aim)

	var can_punch: bool = not charge.is_charging() and punch.is_idle()
	if trigger.update(attack_held, slot.attack_cd.remaining, Tuning.globals.attack_buffer, can_punch):
		start_punch(aim)
	punch.tick(delta)

	if _wave_remaining > 0.0:
		_wave_remaining -= delta
		if _wave_remaining <= StrikeCycle.EPSILON:
			_wave_remaining = 0.0
			wave_hitbox.deactivate()
	queue_redraw()


func move_mult() -> float:
	return stats().charge_move_mult if charge.is_charging() else 1.0


## Starts a punch toward [param aim] (bent by aim-assist) and starts the attack
## interval. Does not check readiness; [method step] does.
func start_punch(aim: Vector2) -> void:
	punch_dir = assisted(aim) if not aim.is_zero_approx() else punch_dir
	slot.attack_cd.duration = stats().attack_interval
	slot.attack_cd.start()
	punch.start()
	punched.emit(punch_dir)


## The direction a shockwave fired now would take: [param aim] bent by
## aim-assist, or the last punch direction when there is no aim.
func wave_direction(aim: Vector2) -> Vector2:
	return assisted(aim) if not aim.is_zero_approx() else punch_dir


## Fires a shockwave now and starts the skill cooldown.
func fire_shockwave(charged: bool, aim: Vector2) -> void:
	var s: HeroStats = stats()
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	last_wave_charged = charged
	wave_hitbox.damage = s.charge_damage if charged else s.tap_damage
	wave_hitbox.arc_deg = s.charge_cone_deg if charged else s.tap_cone_deg
	wave_hitbox.arc_radius = s.charge_radius if charged else s.tap_radius
	wave_hitbox.arc_dir = wave_direction(aim)
	wave_hitbox.breaks_shield = charged
	wave_hitbox.staggers = charged
	wave_hitbox.finisher = charged
	wave_hitbox.shield_break_duration = Tuning.globals.shield_break_duration
	wave_hitbox.knockback = s.charge_knockback if charged else 0.0
	wave_hitbox.shield_cover = true
	wave_hitbox.cover_half_width = Tuning.globals.shield_block_half_width
	HeroKit.set_hitbox_radius(wave_hitbox, wave_hitbox.arc_radius)
	wave_hitbox.activate()
	_wave_remaining = s.skill_active
	shockwave_released.emit(charged)


func cancel() -> void:
	trigger.clear()
	charge.cancel()
	punch.cancel()
	punch_hitbox.deactivate()
	wave_hitbox.deactivate()
	_wave_remaining = 0.0
	queue_redraw()


## Timing values come from the live tuning resource every tick.
func _sync_stats() -> void:
	var s: HeroStats = stats()
	punch.windup_time = s.attack_windup
	punch.active_time = s.attack_active
	charge.charge_time = s.charge_time


func _on_punch_strike_started() -> void:
	var s: HeroStats = stats()
	punch_hitbox.damage = s.attack_damage
	punch_hitbox.knockback = s.knockback
	punch_hitbox.arc_dir = punch_dir
	punch_hitbox.arc_deg = s.attack_arc_deg
	punch_hitbox.arc_radius = s.attack_range
	HeroKit.set_hitbox_radius(punch_hitbox, s.attack_range)
	punch_hitbox.filter_targets = true
	punch_hitbox.target_ids.clear()
	for info: TargetInfo in punch_targets():
		punch_hitbox.target_ids[info.id] = true
	punch_hitbox.activate()


## The enemies the punch hits if it goes live now, in pick order.
func punch_targets() -> Array[TargetInfo]:
	var s: HeroStats = stats()
	return TargetPicker.pick(global_position, punch_dir, enemy_targets(),
		s.attack_arc_deg, s.attack_range, s.punch_max_targets)


func _on_punch_strike_ended() -> void:
	punch_hitbox.deactivate()


func _draw() -> void:
	if slot == null:
		return
	var s: HeroStats = stats()
	match punch.state:
		StrikeCycle.State.WINDUP:
			_draw_arc_fan(punch_dir, s.attack_arc_deg, s.attack_range, Color(1, 1, 1, 0.12))
		StrikeCycle.State.ACTIVE:
			_draw_arc_fan(punch_dir, s.attack_arc_deg, s.attack_range, Color(1.0, 0.85, 0.4, 0.5))
	if charge.is_charging():
		# Faint outline of the cone the wave will fill; it grows with the
		# charge and turns orange when full.
		var t: float = charge.progress()
		var line: Color = Color(1.0, 0.6, 0.2, 0.9) if charge.is_full() else Color(1, 1, 1, 0.4)
		var cone_deg: float = s.charge_cone_deg if charge.is_full() else s.tap_cone_deg
		_draw_cone_outline(charge_aim, cone_deg, lerpf(s.tap_radius * 0.5, s.charge_radius, t), line)
	if _wave_remaining > 0.0:
		var color: Color = Color(1.0, 0.5, 0.1, 0.45) if last_wave_charged else Color(1, 1, 1, 0.35)
		_draw_arc_fan(wave_hitbox.arc_dir, wave_hitbox.arc_deg, wave_hitbox.arc_radius, color)


func _draw_cone_outline(dir: Vector2, arc_deg: float, radius: float, color: Color) -> void:
	if arc_deg >= 360.0:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, color, 2.0)
		return
	var half: float = deg_to_rad(arc_deg) / 2.0
	var a: float = dir.angle()
	draw_line(Vector2.ZERO, Vector2.from_angle(a - half) * radius, color, 1.5)
	draw_line(Vector2.ZERO, Vector2.from_angle(a + half) * radius, color, 1.5)
	draw_arc(Vector2.ZERO, radius, a - half, a + half, 20, color, 1.5)


func _draw_arc_fan(dir: Vector2, arc_deg: float, radius: float, color: Color) -> void:
	if arc_deg >= 360.0:
		draw_circle(Vector2.ZERO, radius, color)
		return
	var points := PackedVector2Array([Vector2.ZERO])
	var half: float = deg_to_rad(arc_deg) / 2.0
	var steps: int = 16
	for i: int in steps + 1:
		var a: float = dir.angle() - half + 2.0 * half * float(i) / float(steps)
		points.append(Vector2.from_angle(a) * radius)
	draw_colored_polygon(points, color)
