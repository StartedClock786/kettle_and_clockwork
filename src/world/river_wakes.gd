class_name RiverWakes
extends RefCounted
## What the shallow river does when someone wades through it (28 Dec 2026):
## each step leaves a ring that widens, drifts with the current and fades, and
## throws up a few drops; going in and dashing splash more; standing still
## makes a faint ring now and then. Looks only: it reads where the figures are
## and never moves them, and it never touches the game's random numbers.
##
## Pure: figures, water and time are passed in. [RiverArt] feeds it, and
## [code]river.gdshader[/code] and [RiverSplash] draw it.

## One widening ring on the water.
class Ring:
	extends RefCounted
	var at: Vector2
	var age: float = 0.0
	var strength: float = 1.0

	func _init(p_at: Vector2, p_strength: float) -> void:
		at = p_at
		strength = p_strength


## One drop in the air: where over the water, and how high.
class Drop:
	extends RefCounted
	var at: Vector2
	var drift: Vector2
	var height: float = 2.0
	var rise: float
	var size: float

	func _init(p_at: Vector2, p_drift: Vector2, p_rise: float, p_size: float) -> void:
		at = p_at
		drift = p_drift
		rise = p_rise
		size = p_size


## One figure standing in the water.
class Wader:
	extends RefCounted
	var at: Vector2
	var speed: float = 0.0
	var walked: float = 0.0
	var still: float = 0.0
	var steps: int = 0
	var drops: Array[Drop] = []


## As many rings as the shader takes; the oldest makes room.
const MAX_RINGS: int = 32
const RING_TIME: float = 1.5
## World px between two steps: half of a walk's round.
const STEP_GAP: float = 28.0
## A foot is this far to the side of the figure's middle.
const FOOT_SIDE: float = 5.0
## Faster than this (px/s) is a dash.
const RUSH: float = 420.0
## Farther than this in one tick is a jump to another place, not a walk.
const JUMP: float = 90.0
const STILL_GAP: float = 1.7
const CURRENT := Vector2(13.0, 0.0)
const GRAVITY: float = 300.0

var rings: Array[Ring] = []
## By the figure's instance id.
var waders: Dictionary[int, Wader] = {}

var _count: int = 0


## One tick. [param figures] are the feet of everyone who is in the water now,
## by instance id; [param jumped_in] is false for the first tick in a scene,
## when whoever is there already makes no splash.
func step(delta: float, figures: Dictionary[int, Vector2], jumped_in: bool = true) -> void:
	for ring: Ring in rings:
		ring.age += delta
		ring.at += CURRENT * delta
	rings = rings.filter(func(r: Ring) -> bool: return r.age < RING_TIME)
	for id: int in waders.keys():
		if not figures.has(id):
			waders.erase(id)
	for id: int in figures:
		var at: Vector2 = figures[id]
		var w: Wader = waders.get(id)
		if w == null:
			w = Wader.new()
			w.at = at
			waders[id] = w
			if jumped_in:
				add_ring(at, 1.0)
				_splash(w, Vector2.ZERO, 6, w.at)
		_wade(w, at, delta)


func _wade(w: Wader, to: Vector2, delta: float) -> void:
	for d: Drop in w.drops:
		d.rise -= GRAVITY * delta
		d.height += d.rise * delta
		d.at += d.drift * delta
	w.drops = w.drops.filter(func(d: Drop) -> bool: return d.height > 0.0)
	var moved: Vector2 = to - w.at
	w.at = to
	if moved.length() > JUMP or delta <= 0.0:
		w.speed = 0.0
		return
	w.speed = moved.length() / delta
	if w.speed < 5.0:
		w.walked = 0.0
		w.still += delta
		if w.still >= STILL_GAP:
			w.still = 0.0
			add_ring(to, 0.4)
		return
	w.still = 0.0
	w.walked += moved.length()
	if w.walked < STEP_GAP:
		return
	w.walked = fmod(w.walked, STEP_GAP)
	w.steps += 1
	var dir: Vector2 = moved.normalized()
	var side: float = FOOT_SIDE if w.steps % 2 == 0 else -FOOT_SIDE
	var rush: bool = w.speed > RUSH
	add_ring(to + dir.orthogonal() * side, 1.0 if rush else 0.75)
	_splash(w, dir, 7 if rush else 3, w.at)


## A new ring at [param at]; a full one has strength 1.
func add_ring(at: Vector2, strength: float) -> void:
	if rings.size() >= MAX_RINGS:
		rings.remove_at(0)
	rings.append(Ring.new(at, strength))


## Drops fly up at [param at], from what the figure [param id] does there.
func splash_at(id: int, at: Vector2, count: int) -> void:
	var w: Wader = waders.get(id)
	if w != null:
		_splash(w, Vector2.ZERO, count, at)


## Drops fly up and out, more of them the way the figure goes.
func _splash(w: Wader, dir: Vector2, count: int, at: Vector2) -> void:
	for i: int in count:
		var out: Vector2 = Vector2.from_angle(TAU * _spread(0.618034))
		out.y *= 0.6
		var push: float = 18.0 + 26.0 * _spread(0.754878)
		w.drops.append(Drop.new(at + out * 7.0, out * push + dir * 30.0,
			55.0 + 45.0 * _spread(0.569840), 1.0 + 1.1 * _spread(0.324718)))
		_count += 1


## Evenly spread values in 0 to 1 without a random generator.
func _spread(stride: float) -> float:
	return fposmod(_count * stride + stride, 1.0)


## For the shader: x, y, age (0 to 1) and strength of each ring.
func packed() -> PackedVector4Array:
	var out := PackedVector4Array()
	for r: Ring in rings:
		out.append(Vector4(r.at.x, r.at.y, r.age / RING_TIME, r.strength))
	return out
