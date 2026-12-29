class_name MillWheel
extends Node2D
## The mill's great wheel over the Great Falls (Slice 5; kit_mill.png, put together
## by tools/sprites/cave_art.py). It turns as fast as the falls' middle water runs,
## because it is what throws that water over the boulder; the brake closes on it when
## the Miller stops it. Looks only: no collision. A child of its [CitadelLandmark],
## its origin on the ground below the hub.

const PARTS: String = "res://assets/tiles/mill_%s.png"
const DETAIL: float = 2.0
## The hub over the ground, in world px.
const HUB_UP: float = 62.0
const RADIUS: float = 82.0
## Rad per second at full water.
const SPEED: float = 0.55
const STAND_FOOT: float = 24.0
## The brake on its post, right of the wheel: where its bolt is from the hub, and how
## far the shoe stands off while the wheel turns. Its lever ends at the Miller's hand
## (MILLER in make_citadel.py); he pulls it down to stop the wheel.
const BRAKE_AT := Vector2(104, 2)
const BRAKE_OFF := Vector2(6, 0)
const LEVER_UP: float = -0.42
const LEVER_DOWN: float = 0.34
## Turns the shoe to lie along the wheel.
const SHOE_TURN: float = 0.24
const PULL_TIME: float = 0.4
const POST_FOOT: float = 12.0
## A hero behind it: how wide and how high it hides one.
const HERO := Vector2(40.0, 90.0)

var wheel: Sprite2D
var brake: Sprite2D
var lever: Sprite2D
## How far the brake is pulled: 0 off, 1 on; less than 0 before the first look.
var pulled: float = -1.0


static func available() -> bool:
	if ArtCatalog.placeholders or ArtCatalog.tiles.is_empty():
		return false
	return ["wheel", "hub", "stand", "shoe", "lever", "post"].all(func(part: String) -> bool:
		return ResourceLoader.exists(PARTS % part, "Texture2D"))


func _ready() -> void:
	wheel = _part("wheel", Vector2(0, -HUB_UP))
	var stand: Sprite2D = _part("stand", Vector2(6, 0))
	stand.position.y = STAND_FOOT - stand.texture.get_height() / DETAIL / 2.0
	_part("hub", Vector2(0, -HUB_UP))
	var post: Sprite2D = _part("post", Vector2(BRAKE_AT.x + 1.0, 0))
	post.position.y = POST_FOOT - post.texture.get_height() / DETAIL / 2.0
	lever = _part("lever", Vector2(0, -HUB_UP) + BRAKE_AT)
	brake = _part("shoe", Vector2(0, -HUB_UP) + BRAKE_AT)
	brake.rotation = SHOE_TURN
	step(0.0)


func _process(delta: float) -> void:
	step(delta)


## Turns the wheel by [param delta] s (every frame; tests call it).
func step(delta: float) -> void:
	var falls: FallsCurtain = _falls()
	var flow: float = falls.flow if falls != null else 1.0
	var on: float = 1.0 if falls != null and falls.stopped() else 0.0
	pulled = on if pulled < 0.0 else move_toward(pulled, on, delta / PULL_TIME)
	wheel.rotation = fposmod(wheel.rotation + SPEED * flow * delta, TAU)
	brake.position = Vector2(0, -HUB_UP) + BRAKE_AT + BRAKE_OFF * (1.0 - pulled)
	lever.rotation = lerpf(LEVER_UP, LEVER_DOWN, pulled)
	modulate.a = Tuning.art.behind_alpha if hides_a_hero() else 1.0


func hides_a_hero() -> bool:
	var area := Rect2(global_position + Vector2(-RADIUS, -HUB_UP - RADIUS), Vector2(RADIUS * 2.0, RADIUS * 2.0))
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null and p.global_position.y < global_position.y \
				and Rect2(p.global_position - Vector2(HERO.x / 2.0, HERO.y), HERO).intersects(area):
			return true
	return false


func _falls() -> FallsCurtain:
	var region: Region = Region.of(self)
	return region.get_node_or_null(^"FallsCurtain") as FallsCurtain if region != null else null


func _part(part: String, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = part.to_pascal_case()
	sprite.texture = load(PARTS % part) as Texture2D
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE / DETAIL
	sprite.position = at
	add_child(sprite)
	return sprite
