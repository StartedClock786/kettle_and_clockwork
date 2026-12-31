class_name AgnesLeaving
extends Node2D
## Agnes walking away from where the Toll House stood, once her quest is done
## (Slice 5 chunk 6). Only her picture: [Agnes] herself is gone at once, so there
## is nothing to talk to or to bump into, and without art nobody walks.

const SPEED: float = 70.0
const DISTANCE: float = 200.0
## She fades out over the last px of it.
const FADE: float = 48.0

var sprite: ActorSprite
var _gone: float = 0.0


static func from(agnes: Agnes) -> AgnesLeaving:
	var out := AgnesLeaving.new()
	out.name = "AgnesLeaving"
	out.position = agnes.position
	return out


func _ready() -> void:
	add_to_group(RiverArt.WALKERS)
	sprite = ActorSprite.new()
	add_child(sprite)
	sprite.set_art(Agnes.ART)


func _process(delta: float) -> void:
	step(delta)


## One tick (every frame; tests call it).
func step(delta: float) -> void:
	position.x -= SPEED * delta
	_gone += SPEED * delta
	sprite.update_pose(Vector2(-SPEED, 0.0))
	modulate.a = clampf((DISTANCE - _gone) / FADE, 0.0, 1.0)
	if _gone >= DISTANCE:
		queue_free()


func _draw() -> void:
	draw_colored_polygon(Talkable._ellipse(Vector2.ZERO, ArtCatalog.shadow(Agnes.ART)), Color(0, 0, 0, 0.3))
