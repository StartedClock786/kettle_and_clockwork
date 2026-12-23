class_name PickupRules
extends RefCounted
## Pickup behaviour: the hop out of a kill, the magnet, collecting, despawn
## timers and the Health heal. Slice 2 plan section 4.3.
##
## Pure: every value is a plain field ([LootTuning] copies its values in with
## [method LootTuning.apply_pickups_to]) and every call takes positions and
## times as arguments, so tests never wait for real time.

enum Kind { SHARD, CORE, BRASS_SCRAP, HEALTH, POOP, COIN }

const KIND_NAMES: Dictionary = {
	Kind.SHARD: "Shard",
	Kind.CORE: "Core",
	Kind.BRASS_SCRAP: "Gear Scrap",
	Kind.HEALTH: "Health",
	Kind.POOP: "Poop",
	Kind.COIN: "Brass",
}

## A player this close (px) pulls a pickup toward them.
var magnet_radius: float = 72.0
## How fast (px/s) a pulled pickup flies to its player.
var magnet_speed: float = 360.0
## A player this close (px) collects the pickup.
var collect_radius: float = 16.0
## A Health pickup heals this fraction of the active hero's max HP.
var health_heal_percent: float = 0.15
## Seconds a Health pickup stays on the ground.
var health_lifetime: float = 15.0
## Health blinks for this many seconds before it despawns.
var health_blink: float = 3.0
## Seconds a poop stays on the ground.
var poop_lifetime: float = 4.0
## Length (s) of the hop out of the death position.
var hop_time: float = 0.2
## How far (px) from the death position a drop lands, at most.
var hop_distance: float = 24.0
## Peak height (px, drawing only) of the hop arc.
var hop_height: float = 10.0
## Period (s) of one blink on and off.
var blink_period: float = 0.2


static func kind_name(kind: Kind) -> String:
	return KIND_NAMES[kind]


## True for the kinds that go into the wallet (and are swept, never lost).
static func is_valuable(kind: Kind) -> bool:
	return kind == Kind.SHARD or kind == Kind.CORE or kind == Kind.BRASS_SCRAP \
			or kind == Kind.COIN


## Seconds this kind stays on the ground; INF for never.
func lifetime(kind: Kind) -> float:
	match kind:
		Kind.HEALTH:
			return health_lifetime
		Kind.POOP:
			return poop_lifetime
		_:
			return INF


## True once a pickup of [param kind] aged [param age] seconds should go.
func is_expired(kind: Kind, age: float) -> bool:
	return age >= lifetime(kind)


## True while a Health pickup is in its last [member health_blink] seconds.
func is_blinking(kind: Kind, age: float) -> bool:
	if kind != Kind.HEALTH or is_expired(kind, age):
		return false
	return age >= health_lifetime - health_blink


## True when a blinking pickup is drawn this moment (it starts visible).
func blink_visible(kind: Kind, age: float) -> bool:
	if not is_blinking(kind, age):
		return true
	var into: float = age - (health_lifetime - health_blink)
	return fmod(into, blink_period) < blink_period * 0.5


## True while the pickup is still hopping out (no magnet, no collecting).
func is_hopping(age: float) -> bool:
	return age < hop_time


## Ground position during and after the hop: from [param origin] to
## [param origin] + [param landing] (clamped to [member hop_distance]).
func hop_position(origin: Vector2, landing: Vector2, age: float) -> Vector2:
	var t: float = 1.0 if hop_time <= 0.0 else clampf(age / hop_time, 0.0, 1.0)
	return origin + landing.limit_length(hop_distance) * t


## Height above the ground (drawing only) during the hop: a parabola, 0 at
## both ends.
func hop_lift(age: float) -> float:
	if hop_time <= 0.0 or age >= hop_time or age <= 0.0:
		return 0.0
	var t: float = age / hop_time
	return 4.0 * hop_height * t * (1.0 - t)


## True if this kind flies to a nearby player. Poop never does: you walk
## onto it.
static func is_magnetic(kind: Kind) -> bool:
	return kind != Kind.POOP


## Index of the nearest player in [param players] that may take the pickup
## ([param eligible], same length) and is within [param radius] of
## [param at], or -1. Ties go to the lower index.
static func nearest_within(at: Vector2, players: Array[Vector2],
		eligible: Array[bool], radius: float) -> int:
	var best: int = -1
	var best_dist: float = INF
	for i: int in players.size():
		if i < eligible.size() and not eligible[i]:
			continue
		var d: float = at.distance_to(players[i])
		if d <= radius and d < best_dist:
			best = i
			best_dist = d
	return best


## The player pulling a pickup at [param at], or -1.
func magnet_target(kind: Kind, at: Vector2, players: Array[Vector2],
		eligible: Array[bool]) -> int:
	if not is_magnetic(kind):
		return -1
	return nearest_within(at, players, eligible, magnet_radius)


## The player collecting a pickup at [param at] now, or -1.
func collector(at: Vector2, players: Array[Vector2], eligible: Array[bool]) -> int:
	return nearest_within(at, players, eligible, collect_radius)


## Moves [param at] toward [param target] at [member magnet_speed] for
## [param delta] seconds, never past it.
func pull(at: Vector2, target: Vector2, delta: float) -> Vector2:
	return at.move_toward(target, magnet_speed * maxf(delta, 0.0))


## HP a Health pickup gives a hero with [param max_hp].
func heal_amount(max_hp: float) -> float:
	return max_hp * health_heal_percent


## Whether a hero at [param current] of [param max_hp] (alive) may take a
## Health pickup: never at full HP, so it stays on the ground for later.
static func can_take_health(current: float, max_hp: float) -> bool:
	return current > 0.0 and current < max_hp
