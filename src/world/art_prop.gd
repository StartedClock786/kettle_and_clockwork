class_name ArtProp
extends Node2D
## A building front or a prop (Slice 5 plan section 3 item 8): a picture that
## stands on this node's position (its ground line, for Y-sorting), an optional
## solid footprint, and an optional see-through rule. It holds no game logic:
## something that changes state sets [member state].
##
## The footprint is there with or without art, so art never changes play.
## Without art the solid ground is drawn as a plain block.

## Its [ArtCatalog] id (a side view, drawn as it is).
@export var art_id: StringName = &""
## The animation shown (&"idle", &"open", &"dry" ...).
@export var state: StringName = &"idle":
	set(value):
		state = value
		_show_state()
## Solid ground it stands on, in world px around this node; no area for none.
@export var footprint: Rect2 = Rect2()
## An opening this wide and deep in the middle of the footprint's lower edge,
## where a house has its door; zero for none.
@export var doorway: Vector2 = Vector2.ZERO
## Without art the solid ground is drawn as a plain block; off where the owner
## draws a placeholder itself.
@export var draws_block: bool = true
## Free-standing or tall: goes see-through while a hero is behind it.
@export var fades: bool = false

## Half the width of a hero, for "behind it" (world px).
const HERO_HALF_WIDTH: float = 20.0
const HERO_HEIGHT: float = 90.0
const BLOCK_COLOR: Color = Color(0.24, 0.20, 0.17)
const BLOCK_EDGE: Color = Color(0.45, 0.36, 0.24)

var picture: ActorSprite
var body: StaticBody2D = null


func _ready() -> void:
	picture = ActorSprite.new()
	picture.name = "Picture"
	add_child(picture)
	picture.art_changed.connect(_show_state)
	picture.set_art(art_id)
	if footprint.has_area():
		_make_solid()


func _process(_delta: float) -> void:
	update_fade()


func _draw() -> void:
	if draws_block and footprint.has_area() and not picture.is_shown():
		for r: Rect2 in solid_rects(footprint, doorway):
			draw_rect(r, BLOCK_COLOR)
			draw_rect(r, BLOCK_EDGE, false, 2.0)


## [param ground] without its [param opening] (see [member doorway]): what is
## behind the opening, and what is left and right of it.
static func solid_rects(ground: Rect2, opening: Vector2) -> Array[Rect2]:
	if opening.x <= 0.0 or opening.y <= 0.0:
		return [ground]
	var side := Vector2((ground.size.x - opening.x) / 2.0, opening.y)
	var top: float = ground.end.y - opening.y
	return [Rect2(ground.position, Vector2(ground.size.x, ground.size.y - opening.y)),
		Rect2(Vector2(ground.position.x, top), side),
		Rect2(Vector2(ground.end.x - side.x, top), side)]


## The picture of [param owner_node], a sign or the like: it stands on the same
## spot, behind what its owner draws, and goes see-through for a hero behind it.
## The owner draws its placeholder while there is no art, and is redrawn when that
## changes.
static func standing(owner_node: Node2D, id: StringName, p_state: StringName = &"idle") -> ArtProp:
	var prop := ArtProp.new()
	prop.name = "Art"
	prop.art_id = id
	prop.state = p_state
	prop.draws_block = false
	prop.fades = true
	prop.show_behind_parent = true
	owner_node.add_child(prop)
	prop.picture.art_changed.connect(owner_node.queue_redraw)
	return prop


## True while a hero of any player stands behind the picture.
func hides_a_hero() -> bool:
	if not picture.is_shown() or not is_inside_tree():
		return false
	var area: Rect2 = picture_rect()
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		# A hero inside the funicular's car is not drawn.
		if p == null or not p.visible or p.global_position.y >= global_position.y:
			continue
		var hero := Rect2(p.global_position + Vector2(-HERO_HALF_WIDTH, -HERO_HEIGHT),
			Vector2(HERO_HALF_WIDTH * 2.0, HERO_HEIGHT))
		if hero.intersects(area):
			return true
	return false


## Re-checks the see-through rule (every frame; tests call it).
func update_fade() -> void:
	if picture != null:
		picture.modulate.a = Tuning.art.behind_alpha if fades and hides_a_hero() else 1.0


## Where the picture is in the world.
func picture_rect() -> Rect2:
	var tex: Texture2D = picture.sprite_frames.get_frame_texture(picture.animation, 0)
	var size: Vector2 = tex.get_size() * ArtCatalog.draw_scale(art_id)
	return Rect2(global_position + Vector2(-size.x / 2.0, -ArtCatalog.feet(art_id)
		* ArtCatalog.ART_SCALE), size)


func _show_state() -> void:
	queue_redraw()
	if picture != null and picture.is_shown():
		picture.show_pose(state, Vector2.ZERO)


func _make_solid() -> void:
	body = StaticBody2D.new()
	body.name = "Footprint"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	for r: Rect2 in solid_rects(footprint, doorway):
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		shape.shape = rect
		shape.position = r.get_center()
		body.add_child(shape)
	add_child(body)
