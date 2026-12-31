class_name Digger
extends Enemy
## The Digger (plan section 4.4). Moves underground toward the nearest player
## as a mound, invulnerable and untargetable. Within the surface trigger
## distance (48 px) it stops and the mound flashes red for 0.5 s (the
## telegraph), then it surfaces with a pop-up strike (damage 14, once per
## surfacing) and stays up for 2.5 s, the only time it can be hit or picked by
## aim-assist and ricochets. Then it burrows again.
##
## The timing lives in the pure [BurrowCycle]; this node only moves, switches
## the hitbox and draws. It does not use the base class's MeleeCycle. Timing
## values are read from the live tuning every tick, so the F1 panel applies at
## once.

## How long the rich one shows his shock after a hit, and how long before he
## burrows he starts to sink. Pictures only: the timing in play is the same.
const HIT_SHOW: float = 0.35
const SINK_SHOW: float = 0.35

## The Rich Digger of Gilded Heights, in top hat and monocle: for looks only.
## Set by his patrol and by the Croquet Club's audition.
@export var rich: bool = false:
	set(value):
		rich = value
		if body_sprite != null:
			body_sprite.set_art(art_id())

var burrow: BurrowCycle

## Slice 4.5 (*Structurally Unsound*): true while he only follows and does not
## burst up, however near his target is.
var hold_burst: bool = false

var _anim: float = 0.0
var _hit_left: float = 0.0


func _init() -> void:
	enemy_id = &"digger"


func _ready() -> void:
	super._ready()
	burrow = BurrowCycle.new(stats.telegraph_time, stats.surfaced_time, stats.attack_active)
	burrow.telegraph_started.connect(_on_telegraph_started)
	burrow.surfaced.connect(_on_surfaced)
	burrow.strike_ended.connect(_on_strike_ended)
	burrow.burrowed.connect(_on_burrowed)


func step(delta: float) -> void:
	if not alive:
		return
	burrow.telegraph_time = stats.telegraph_time
	burrow.surfaced_time = stats.surfaced_time
	burrow.strike_time = stats.attack_active
	target = _pick_target()
	_to_target = Vector2.ZERO
	var in_reach: bool = false
	if target != null:
		_to_target = target.global_position - global_position
		in_reach = not hold_burst \
				and _to_target.length() <= stats.surface_trigger_distance
	_hit_left = maxf(_hit_left - delta, 0.0)
	burrow.tick(delta, in_reach)

	var motion := Vector2.ZERO
	if burrow.state == BurrowCycle.State.BURROWED and not in_reach and not _to_target.is_zero_approx():
		motion = _to_target.normalized() * stats.move_speed * delta
		facing = _to_target.normalized()
	if _knockback_remaining > 0.0:
		var push_time: float = minf(delta, _knockback_remaining)
		motion += _knockback_velocity * push_time
		_knockback_remaining -= push_time
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	_anim = fmod(_anim + delta, 1.0)
	queue_redraw()


## Only a surfaced Digger can be aimed at or picked by a ricochet.
func is_targetable() -> bool:
	return alive and not is_returning() and not is_pending() and burrow != null \
			and burrow.is_exposed()


## Burrowed or telegraphing: the hit does nothing at all (no damage, no
## knockback, no damage number). Surfaced: a normal hit.
func receive_hit(hitbox: Hitbox) -> void:
	if not is_targetable():
		return
	super.receive_hit(hitbox)
	_hit_left = HIT_SHOW


func _die() -> void:
	super._die()
	burrow.reset()


func _on_telegraph_started() -> void:
	if not _to_target.is_zero_approx():
		facing = _to_target.normalized()
	_hitbox.position = facing * stats.hitbox_reach


func _on_surfaced() -> void:
	_hitbox.damage = stats.damage
	_hitbox.position = facing * stats.hitbox_reach
	_hitbox.activate()


func _on_strike_ended() -> void:
	_hitbox.deactivate()


func _on_burrowed() -> void:
	_hit_left = 0.0
	_hitbox.deactivate()


func art_id() -> StringName:
	return _own_art(Digger, &"digger_rich" if rich else &"digger")


func _body_color() -> Color:
	return Color(0.62, 0.45, 0.28)


## The mound until he is up; the strike while it lasts. The rich one also tips
## his hat before he bursts out, is shocked by a hit and sinks back offended.
func _sprite_pose() -> StringName:
	if burrow == null or not burrow.is_exposed():
		if rich and burrow != null and burrow.state == BurrowCycle.State.TELEGRAPH:
			return &"telegraph"
		return &"mound"
	if rich and _hit_left > 0.0:
		return &"hit"
	if rich and burrow.remaining() <= SINK_SHOW:
		return &"sink"
	return &"strike" if burrow.is_striking() else &"surfaced"


## He sits in his hole, and the hole cannot tip over.
func _slumps_over() -> bool:
	return false


func _windup_share() -> float:
	if burrow == null or burrow.state != BurrowCycle.State.TELEGRAPH:
		return 0.0
	var flash: float = 0.5 + 0.5 * sin(_anim * TAU * 6.0)
	return 0.4 + 0.6 * burrow.telegraph_progress() * flash


func _draw() -> void:
	if burrow == null or not alive:
		return
	if shows_art():
		# The warning is drawn over the wide mound, which would hide it.
		if burrow.state != BurrowCycle.State.TELEGRAPH:
			_draw_zones(self)
		return
	match burrow.state:
		BurrowCycle.State.BURROWED:
			_draw_mound(Color(0.42, 0.3, 0.18), 1.0 + 0.08 * sin(_anim * TAU * 2.0))
		BurrowCycle.State.TELEGRAPH:
			# The red wind-up flash, on the mound, plus the danger zone.
			_draw_mound(Color(0.42, 0.3, 0.18).lerp(WINDUP_COLOR, _windup_share()), 1.15)
			_draw_zones(self)
		BurrowCycle.State.SURFACED:
			_draw_mound(Color(0.35, 0.25, 0.15), 1.25)
			_draw_zones(self)
			draw_circle(Vector2(0, -4), 10.0, _body_color())
			draw_line(Vector2(0, -4), Vector2(0, -4) + facing * 14.0, Color.WHITE, 2.0)


## Where the pop-up strike lands: a warning, then the strike.
func _draw_zones(on: CanvasItem) -> void:
	var reach: Vector2 = facing * stats.hitbox_reach
	if burrow.state == BurrowCycle.State.TELEGRAPH:
		on.draw_circle(reach, stats.hitbox_radius,
			Color(1.0, 0.1, 0.1, 0.2 + 0.25 * burrow.telegraph_progress()))
	elif burrow.is_striking():
		on.draw_circle(reach, stats.hitbox_radius, Color(1.0, 0.9, 0.2, 0.6))


## The placeholder never had marks over it; a sprite has them while he is up.
func _draw_overhead(on: CanvasItem) -> void:
	if shows_art() and burrow != null and burrow.state == BurrowCycle.State.TELEGRAPH:
		_draw_zones(on)
		# A pale rim: the mound under it is red as well.
		on.draw_arc(facing * stats.hitbox_reach, stats.hitbox_radius, 0.0, TAU, 32,
			Color(1.0, 0.85, 0.75, 0.9), 2.0)
	if shows_art() and burrow != null and (burrow.is_exposed() or is_pending()):
		super._draw_overhead(on)


## A flat dirt mound, scaled by [param size].
func _draw_mound(color: Color, size: float) -> void:
	var mound := PackedVector2Array()
	for i: int in 20:
		var a: float = PI + PI * float(i) / 19.0
		mound.append(Vector2(cos(a) * 14.0 * size, sin(a) * 7.0 * size + 6.0))
	draw_colored_polygon(mound, color)
