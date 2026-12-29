class_name RiverShoal
extends Node2D
## Draws the fish of [RiverFish] as seen through the water: a little dark and
## green, with a soft shadow on the river bed. Looks only. Without its picture a
## fish is not drawn.

const UNDER_WATER := Color(0.84, 1.0, 0.97, 0.86)
const SHADOW := Color(0.0, 0.04, 0.05, 0.28)
const SHADOW_AT := Vector2(4, 7)
## Fish this far from every hero are not drawn.
const SEEN: float = 700.0
## It is gone under the Stair Bridge before its nose would lie on the planks.
const BRIDGE_NEAR: float = 28.0
const BRIDGE_FAR: float = 52.0
## Straight, one side, straight, other side.
const TAIL: Array[int] = [0, 1, 0, 2]
## The four rows of the sheet, by quarter turns from the right.
const WAYS: Array[StringName] = [&"swim_right", &"swim_down", &"swim_left", &"swim_up"]

## Dead, it floats up on its side: brighter, for it lies at the surface.
const AFLOAT := Color(0.95, 1.0, 0.98, 0.95)
## Seconds it takes to roll over.
const ROLL: float = 0.35
## How near the diagonal the next painted row begins to show.
const FADE: float = 0.3

var fish: RiverFish

var _heroes: Array[Vector2] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func follow(heroes: Array[Vector2]) -> void:
	_heroes = heroes
	queue_redraw()


func _draw() -> void:
	if fish == null:
		return
	for f: RiverFish.Fish in fish.fish:
		var bridge: Rect2 = RiverCourse.BRIDGE
		var shown: float = 1.0 if f.lane != 0.0 else smoothstep(BRIDGE_NEAR, BRIDGE_FAR,
			absf(f.at.x - bridge.get_center().x) - bridge.size.x / 2.0)
		if shown <= 0.0 or not RiverFish._near(f.at, _heroes, SEEN) \
				or not ArtCatalog.shown(f.kind):
			continue
		if not f.is_alive():
			_draw_dead(f, shown * RiverFish.shown(f))
			continue
		var quarter: int = posmod(roundi(f.angle / (PI / 2.0)), 4)
		_draw_row(f, quarter, f.at + SHADOW_AT * f.size, Color(SHADOW, SHADOW.a * shown))
		# Between two painted rows one fades into the other, so a fish that
		# turns round does not flicker.
		var side: int = quarter if quarter % 2 == 0 else _next_row(f.angle, quarter)
		var tall: int = quarter if quarter % 2 == 1 else _next_row(f.angle, quarter)
		var blend: float = smoothstep(-FADE, FADE, absf(sin(f.angle)) - absf(cos(f.angle)))
		for row: Vector2 in [Vector2(side, 2.0 - 2.0 * blend), Vector2(tall, 2.0 * blend)]:
			if row.y > 0.0:
				_draw_row(f, int(row.x), f.at, Color(UNDER_WATER, UNDER_WATER.a * shown * minf(row.y, 1.0)))
	draw_set_transform(Vector2.ZERO)


## The painted row on the other side of [param angle] than [param quarter].
static func _next_row(angle: float, quarter: int) -> int:
	return posmod(quarter + (1 if angle_difference(quarter * PI / 2.0, angle) >= 0.0 else -1), 4)


## On its side, as seen from above: the picture of the fish hanging from the eel
## lady's hand, lying down. It rolls over from the swimming one.
func _draw_dead(f: RiverFish.Fish, shown: float) -> void:
	var rolled: float = smoothstep(0.0, ROLL, f.struck)
	if rolled < 1.0:
		_draw_row(f, posmod(roundi(f.angle / (PI / 2.0)), 4), f.at, Color(UNDER_WATER, UNDER_WATER.a * shown))
	var frames: SpriteFrames = ArtCatalog.frames_for(f.kind)
	if not frames.has_animation(&"held"):
		return
	var tex: Texture2D = frames.get_frame_texture(&"held", 0)
	# It is painted head up, gripped at CitizenCatch.GRIP, a fifth down its body.
	var middle: Vector2 = CitizenCatch.GRIP + Vector2(0.0, 0.3 * CitizenCatch.LENGTH[f.kind])
	var size: Vector2 = Vector2(lerpf(0.4, 1.0, rolled), 1.0) * ArtCatalog.draw_scale(f.kind) * f.size
	var turn: float = f.angle + PI / 2.0 + 0.06 * sin(f.struck * 2.2)
	draw_set_transform(f.at + SHADOW_AT * f.size, turn, size)
	draw_texture(tex, -middle, Color(SHADOW, SHADOW.a * shown * rolled))
	draw_set_transform(f.at, turn, size)
	draw_texture(tex, -middle, Color(AFLOAT, AFLOAT.a * shown * rolled))


## The fish from one painted row, turned by the rest.
func _draw_row(f: RiverFish.Fish, row: int, at: Vector2, color: Color) -> void:
	var tex: Texture2D = ArtCatalog.frames_for(f.kind).get_frame_texture(WAYS[row],
		TAIL[int(f.beat) % TAIL.size()])
	draw_set_transform(at, angle_difference(row * PI / 2.0, f.angle),
		Vector2.ONE * ArtCatalog.draw_scale(f.kind) * f.size)
	draw_texture(tex, -tex.get_size() / 2.0, color)
