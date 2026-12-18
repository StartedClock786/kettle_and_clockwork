class_name VampireKit
extends HeroKit
## The Vampire: claw and bleed, life-steal bite, dash-strike. Slice 3 plan
## section 4.2. His longer dash (130 px over 0.18 s) is just his
## [HeroStats] dash values.
##
## Claw (basic): one press = one claw (Slice 2 section 4.10, [AttackTrigger],
## buffer 0.10 s). Aim-assisted direction, locked when the claw starts;
## 0.06 s wind-up, then a 70 degree / 44 px arc is live for 0.10 s and hits
## only the enemy [TargetPicker] picks (like the punch). Damage 9, and the
## enemy it lands on gets one bleed stack ([BleedState] on the [Enemy]). A
## front shield absorbs the claw like a punch; the bleed ticks are internal
## and ignore shields. Interval 0.30 s.
##
## Signature (shared 5.0 s cooldown, started on release, ticking in the
## background like every cooldown in a [HeroSlot]): press and let go before
## 0.4 s = Bite; hold 0.4 s or longer, then let go = Dash-strike.
## - Bite: on the nearest targetable enemy within 56 px
##   ([method TargetPicker.nearest]), 16 damage, heals 50% of the damage
##   dealt after matchups ([LifeSteal]), never above max HP; nothing inside
##   a garlic ring (section 4.5). No target in range: no bite and no
##   cooldown.
## - Dash-strike: lunges 160 px along the aim (aim-assisted, locked on
##   release) in 0.2 s, invulnerable, through enemies, and hits every enemy
##   it passes once for 14 with one bleed stack each.
##
## While the signature is held the Vampire walks at full speed but cannot
## claw (as the Brute cannot punch while charging).

## How far to each side of the lunge's path an enemy's hurtbox is reached,
## in px (the strike hitbox's radius). Not in the plan; a placeholder.
const STRIKE_HIT_RADIUS: float = 20.0
## How long the bite's flash shows, in seconds.
const BITE_FLASH_TIME: float = 0.15

## A claw started, toward [param dir] (after aim-assist).
signal clawed(dir: Vector2)
## A bite landed on [param target]: [param dealt] damage, [param healed] HP.
signal bit(target: Enemy, dealt: float, healed: float)
## A dash-strike started, along [param dir].
signal strike_started(dir: Vector2)

var claw: StrikeCycle
var hold: ChargeState
var trigger: AttackTrigger
var lunge: DashState
## Direction of the current or last claw.
var claw_dir: Vector2 = Vector2.RIGHT
## Direction of the current or last dash-strike.
var strike_dir: Vector2 = Vector2.RIGHT
var claw_hitbox: Hitbox
var strike_hitbox: Hitbox
## The bite's hit. It is never activated (it detects nothing); the bite hands
## it straight to the bitten enemy.
var bite_hit: Hitbox

var _bite_flash: float = 0.0
var _bite_at: Vector2 = Vector2.ZERO


func _init() -> void:
	claw = StrikeCycle.new()
	hold = ChargeState.new()
	trigger = AttackTrigger.new()
	lunge = DashState.new(160.0, 0.2, 0.0)
	claw.strike_started.connect(_on_claw_strike_started)
	claw.strike_ended.connect(_on_claw_strike_ended)
	claw_hitbox = HeroKit.make_hitbox("ClawHitbox")
	strike_hitbox = HeroKit.make_hitbox("StrikeHitbox")
	add_child(claw_hitbox)
	add_child(strike_hitbox)
	bite_hit = HeroKit.make_hitbox("BiteHit")
	add_child(bite_hit)


func setup(p_player: Node2D, p_slot: HeroSlot) -> void:
	super.setup(p_player, p_slot)
	for hitbox: Hitbox in [claw_hitbox, strike_hitbox, bite_hit]:
		hitbox.source = p_player
		hitbox.source_id = p_slot.hero_id()
	_sync_stats()


func is_clawing() -> bool:
	return not claw.is_idle()


func is_holding() -> bool:
	return hold.is_charging()


## True during the dash-strike's lunge.
func is_lunging() -> bool:
	return lunge.is_dashing()


func step(delta: float, aim: Vector2, attack_held: bool, skill_held: bool) -> void:
	_sync_stats()
	# The lunge's last movement was polled in the physics frame after it;
	# switch the strike off once the lunge is over.
	if not lunge.is_dashing() and strike_hitbox.is_active():
		strike_hitbox.deactivate()

	var can_start: bool = slot.skill_cd.is_ready() and not lunge.is_dashing()
	var release: ChargeState.Release = hold.update(skill_held, delta, can_start)
	if release == ChargeState.Release.TAP:
		try_bite(aim)
	elif release == ChargeState.Release.CHARGED:
		start_strike(aim)

	var can_claw: bool = not hold.is_charging() and claw.is_idle() and not lunge.is_dashing()
	if trigger.update(attack_held, slot.attack_cd.remaining, Tuning.globals.attack_buffer, can_claw):
		start_claw(aim)
	claw.tick(delta)

	if _bite_flash > 0.0:
		_bite_flash = maxf(_bite_flash - delta, 0.0)
	queue_redraw()


func controls_motion() -> bool:
	return lunge.is_dashing()


func forced_motion(delta: float) -> Vector2:
	return lunge.advance(delta)


func is_invulnerable() -> bool:
	return lunge.is_invulnerable()


## Starts a claw toward [param aim] (bent by aim-assist) and starts the attack
## interval. Does not check readiness; [method step] does.
func start_claw(aim: Vector2) -> void:
	claw_dir = assisted(aim) if not aim.is_zero_approx() else claw_dir
	slot.attack_cd.duration = stats().attack_interval
	slot.attack_cd.start()
	claw.start()
	clawed.emit(claw_dir)


## The enemies the claw hits if it goes live now, in pick order.
func claw_targets() -> Array[TargetInfo]:
	var s: HeroStats = stats()
	return TargetPicker.pick(global_position, claw_dir, enemy_targets(),
		s.attack_arc_deg, s.attack_range, s.punch_max_targets)


## The enemy a bite now would land on, or null.
func bite_target(aim: Vector2) -> Enemy:
	var dir: Vector2 = aim if not aim.is_zero_approx() else claw_dir
	var info: TargetInfo = TargetPicker.nearest(global_position, dir, enemy_targets(),
		stats().bite_range)
	if info == null:
		return null
	return instance_from_id(info.id) as Enemy


## Bites the nearest enemy in range: damage, then heals the Vampire for
## [member HeroStats.bite_heal_fraction] of the damage dealt. Starts the
## signature cooldown only when it lands. Returns the HP healed, or -1 when
## nothing was in range.
func try_bite(aim: Vector2) -> float:
	var target: Enemy = bite_target(aim)
	if target == null:
		return -1.0
	var s: HeroStats = stats()
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	var to_target: Vector2 = target.global_position - global_position
	if not to_target.is_zero_approx():
		claw_dir = to_target.normalized()
	bite_hit.damage = s.bite_damage
	var dealt: Array[float] = [0.0]
	var on_damaged: Callable = func(result: DamageResult) -> void:
		dealt[0] += result.final_damage
	target.damaged.connect(on_damaged)
	target.receive_hit(bite_hit)
	target.damaged.disconnect(on_damaged)
	var healed: float = LifeSteal.apply(slot.health, dealt[0], s.bite_heal_fraction,
		garlic_lifesteal_mult())
	if player != null and player.has_method(&"refresh_hud"):
		player.call(&"refresh_hud")
	_bite_at = target.global_position - global_position
	_bite_flash = BITE_FLASH_TIME
	bit.emit(target, dealt[0], healed)
	return healed


## The life-steal multiplier where the Vampire stands now: 0 inside a
## garlic ring (Slice 3 section 4.5), else 1. The rig decides.
func garlic_lifesteal_mult() -> float:
	if player != null and player.has_method(&"garlic_lifesteal_mult"):
		return float(player.call(&"garlic_lifesteal_mult", slot.hero_id()))
	return 1.0


## Starts the dash-strike along [param aim] (bent by aim-assist) and the
## signature cooldown.
func start_strike(aim: Vector2) -> void:
	var s: HeroStats = stats()
	strike_dir = assisted(aim) if not aim.is_zero_approx() else claw_dir
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	lunge.distance = s.strike_distance
	lunge.duration = s.strike_duration
	lunge.try_start(strike_dir)
	strike_hitbox.damage = s.strike_damage
	strike_hitbox.bleed_stacks = s.strike_bleed_stacks
	strike_hitbox.bleed_stats = s
	strike_hitbox.finisher = true
	HeroKit.set_hitbox_radius(strike_hitbox, STRIKE_HIT_RADIUS)
	strike_hitbox.activate()
	strike_started.emit(strike_dir)


func cancel() -> void:
	trigger.clear()
	hold.cancel()
	claw.cancel()
	claw_hitbox.deactivate()
	lunge.cancel()
	strike_hitbox.deactivate()
	_bite_flash = 0.0
	queue_redraw()


## Timing values come from the live tuning resource every tick.
func _sync_stats() -> void:
	var s: HeroStats = stats()
	claw.windup_time = s.attack_windup
	claw.active_time = s.attack_active
	hold.charge_time = s.strike_hold_time


func _on_claw_strike_started() -> void:
	var s: HeroStats = stats()
	claw_hitbox.damage = s.attack_damage
	claw_hitbox.knockback = s.knockback
	claw_hitbox.arc_dir = claw_dir
	claw_hitbox.arc_deg = s.attack_arc_deg
	claw_hitbox.arc_radius = s.attack_range
	claw_hitbox.bleed_stacks = s.claw_bleed_stacks
	claw_hitbox.bleed_stats = s
	HeroKit.set_hitbox_radius(claw_hitbox, s.attack_range)
	claw_hitbox.filter_targets = true
	claw_hitbox.target_ids.clear()
	for info: TargetInfo in claw_targets():
		claw_hitbox.target_ids[info.id] = true
	claw_hitbox.activate()


func _on_claw_strike_ended() -> void:
	claw_hitbox.deactivate()


func _draw() -> void:
	if slot == null:
		return
	var s: HeroStats = stats()
	match claw.state:
		StrikeCycle.State.WINDUP:
			_draw_arc_fan(claw_dir, s.attack_arc_deg, s.attack_range, Color(1, 1, 1, 0.12))
		StrikeCycle.State.ACTIVE:
			_draw_arc_fan(claw_dir, s.attack_arc_deg, s.attack_range, Color(0.85, 0.2, 0.4, 0.5))
	if hold.is_charging():
		# A ring that closes as the hold nears the dash-strike, red when ready.
		var full: bool = hold.is_full()
		var color: Color = Color(0.9, 0.15, 0.3, 0.9) if full else Color(1, 1, 1, 0.4)
		draw_arc(Vector2.ZERO, 18.0, 0.0, TAU * hold.progress(), 24, color, 2.0)
	if lunge.is_dashing():
		draw_line(-strike_dir * 30.0, Vector2.ZERO, Color(0.6, 0.1, 0.3, 0.6), 8.0)
	if _bite_flash > 0.0:
		var a: float = _bite_flash / BITE_FLASH_TIME
		draw_line(Vector2.ZERO, _bite_at, Color(0.9, 0.1, 0.2, 0.8 * a), 3.0)
		draw_circle(_bite_at, 7.0, Color(0.9, 0.1, 0.2, 0.5 * a))


func _draw_arc_fan(dir: Vector2, arc_deg: float, radius: float, color: Color) -> void:
	var points := PackedVector2Array([Vector2.ZERO])
	var half: float = deg_to_rad(arc_deg) / 2.0
	var steps: int = 12
	for i: int in steps + 1:
		var a: float = dir.angle() - half + 2.0 * half * float(i) / float(steps)
		points.append(Vector2.from_angle(a) * radius)
	draw_colored_polygon(points, color)
