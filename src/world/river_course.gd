class_name RiverCourse
extends RefCounted
## Where the Wharf's rivers run: the same sums as [code]inside()[/code] in
## [code]river.gdshader[/code], for code that must know what is water. Change
## both together. Looks only; what can be walked on is the region's Ground.

const BEND := Vector2(3200, 6756)
const EAST := Vector2(10816, 11520)
const QUAY_END: float = 6440.0
## The pool under the great falls: its middle and its half axes.
const POOL := Vector2(3200, 6470)
const POOL_HALF := Vector2(185, 66)
const POOL_TOP: float = 6388.0
const HALF_WIDTH: float = 50.0
## The Stair Bridge, over the water.
const BRIDGE := Rect2(5600, 6688, 320, 128)


## How far [param p] is from the bank: more than 0 in the water.
static func inside(p: Vector2) -> float:
	var wild: float = smoothstep(QUAY_END - 4.0, QUAY_END + 70.0, p.y)
	var calm: float = smoothstep(150.0, 330.0, absf(p.x - BRIDGE.get_center().x))
	var rough: float = (_noise(p / 62.0) - 0.5) * 30.0 \
		+ (_noise(p / 23.0 + Vector2(9, 9)) - 0.5) * 5.0
	var channel: float = lerpf(32.0, HALF_WIDTH - 4.0, wild) \
		- absf(p.x - channel_x(p.y))
	channel = minf(channel, BEND.y - p.y) + rough * wild
	channel = _join(channel, pool(p) + rough * 0.7, 40.0)
	var river: float = lerpf(31.0, HALF_WIDTH, calm) + calm * 9.0 * sin(p.x / 231.0 + 2.0) \
		- Vector2(minf(p.x - BEND.x, 0.0), p.y - river_y(p.x)).length()
	river += rough * (0.35 + 0.65 * calm)
	var sea: float = minf(p.x - EAST.x - 10.0, EAST.y - 12.0 - p.x) + rough * 0.8
	return _join(_join(channel, river, 34.0), sea, 60.0)


## How far [param p] is from the pool's edge: more than 0 in the pool.
static func pool(p: Vector2) -> float:
	var v: Vector2 = p - POOL
	if v.y < 0.0:
		v.y *= 0.5  # it reaches in under the rock
	var k: float = (v / POOL_HALF).length()
	var far: float = k * (1.0 - k) / maxf((v / (POOL_HALF * POOL_HALF)).length(), 0.0001) if k > 0.01 \
		else minf(POOL_HALF.x, POOL_HALF.y)
	return minf(far, p.y - POOL_TOP)


## The middle of the channel from the falls at height [param y].
static func channel_x(y: float) -> float:
	return BEND.x + smoothstep(QUAY_END - 4.0, QUAY_END + 70.0, y) * 10.0 * sin(y / 47.0)


## The middle of the shallow river at [param x], before its banks get rough.
static func river_y(x: float) -> float:
	var calm: float = smoothstep(150.0, 330.0, absf(x - BRIDGE.get_center().x))
	return BEND.y + calm * smoothstep(BEND.x, BEND.x + 300.0, x) \
		* (17.0 * sin(x / 173.0) + 11.0 * sin(x / 71.0 + 1.0)) - (1.0 - calm) * 8.0


static func _hash(at: Vector2) -> float:
	var x: float = fposmod(at.x * 0.1031, 1.0)
	var y: float = fposmod(at.y * 0.1137, 1.0)
	var d: float = x * (y + 33.33) + y * (x + 33.33)
	return fposmod((x + d + y + d) * (x + d), 1.0)


static func _noise(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(_hash(i), _hash(i + Vector2(1, 0)), f.x),
		lerpf(_hash(i + Vector2(0, 1)), _hash(i + Vector2(1, 1)), f.x), f.y)


static func _join(a: float, b: float, k: float) -> float:
	var h: float = clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return lerpf(b, a, h) + k * h * (1.0 - h)
