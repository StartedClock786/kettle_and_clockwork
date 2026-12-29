class_name FallsArt
extends Node2D
## The Great Falls' pictures (Slice 5 chunk 5): the dry rock with the gaol's bars,
## the water over it, its foam, and the thin trickles while it is dry. A child of
## the [FallsCurtain], which holds the state; this only shows it. No collision.
##
## Each layer sorts by the ground it stands on, so a hero in the dry alcove is in
## front of the rock face and behind the bars, and behind the water when he comes
## along the ledge. What hides a hero goes see-through (plan section 2 row 11):
## the water in front of him, or the part of it all that reaches up on the next
## tier.

const ROCK: StringName = &"great_falls_rock"
const BARS: StringName = &"great_falls_bars"
const BARS_LEFT: StringName = &"great_falls_bars_left"
const TILES: String = "res://assets/tiles/falls_%s.png"
const WATER_SHADER: Shader = preload("res://src/world/falls.gdshader")
const ROCK_SHADER: Shader = preload("res://src/world/falls_rock.gdshader")
const TRICKLE_SHADER: Shader = preload("res://src/world/trickle.gdshader")

## The ground lines the layers sort by, down from the top of the alcove.
const BARS_LINE: float = 92.0
const BARS_LEFT_LINE: float = 54.0
## Whoever sits in the cell: just behind the bars.
const FIGURE_LINE: float = 88.0
## The ground around it lies under everyone: its upper edge over the top of the
## alcove, and the stream's, which feeds it.
const GROUND_UP: float = 204.0
const POND_UP: float = 174.0
const TRICKLE_LINE: float = 136.0
## How far the rock reaches up over the top of the alcove, and the water.
const ROCK_UP: float = 72.0
const WATER_UP: float = 74.0
## How far over the alcove's lower edge the falling water ends, under the foam.
const WATER_SHORT: float = 14.0
## How far over that edge the foam ends: it stays inside the basin.
const FOAM_SHORT: float = 5.0
## Where the trickles fall, from the middle, beside the door.
const TRICKLES: Array[float] = [-56.0, 56.0, 76.0]
## The boulder on the brink over the cell (user, 29 Dec 2026). The mill's water runs
## over it; without that water it stands out and parts the river. Its foot is behind
## the stones over the cell, where the floor of the next tier is solid already.
const BOULDER: StringName = &"cliff_peak_3"
const BOULDER_LINE: float = -129.0
const BOULDER_SIZE: float = 1.45
## It begins to show, and stands dry, with this little water running.
const BOULDER_FLOW := Vector2(0.75, 0.15)
## The river parts above the cell: two arms fall beside it and always run, so the
## pool and the river have water while the middle is dry. How far they reach from
## the middle, how wide they are, and the ground they sort by (they fall over
## solid rock).
const ARM_REACH: float = 170.0
const ARM_WIDE: float = 86.0
const ARM_LINE: float = 58.0
## How far the rock over the cell pushes them aside, with the middle dry and running.
const ARM_PUSH: float = 25.0
const ARM_PUSH_WET: float = 8.0
## Their share of the painted foam.
const ARM_FOAM: float = 0.38
## The trickles come once this little water is left.
const TRICKLE_FLOW: float = 0.35
const DETAIL: float = 2.0
## How much darker the water is over someone behind it.
const SHAPE_DARK: float = 0.5
const HERO := Vector2(40.0, 90.0)

var falls: FallsCurtain
var rock: ActorSprite
var bars: Array[ActorSprite] = []
var ground: Sprite2D
var pond: Sprite2D
var water: Sprite2D
var foam: Sprite2D
var trickles: Array[Sprite2D] = []
## Holds the boulder's picture.
var boulder: Node2D
var arms: Array[Sprite2D] = []
var arm_foams: Array[Sprite2D] = []
## For the one behind the bars ([FallsVoice]).
var figure: Node2D
## False once the cell is empty.
var occupied: bool = false

var _seen: int = -1
var _painted: bool = false
var _shape_of: ActorSprite


func _init(p_falls: FallsCurtain) -> void:
	falls = p_falls
	name = "FallsArt"
	y_sort_enabled = true


func _ready() -> void:
	var top: float = -falls.size.y / 2.0
	ground = _sheet("ground", Vector2.ZERO, Vector2.ZERO, 0.0, null)
	pond = _sheet("pond", Vector2.ZERO, Vector2.ZERO, 0.0, TRICKLE_SHADER)
	for flat: Sprite2D in [ground, pond]:
		flat.z_index = -1
		if flat.texture != null:
			flat.offset = Vector2(0, flat.texture.get_height() / 2.0)
	ground.position.y = top - GROUND_UP
	pond.position.y = top - POND_UP
	rock = _picture(ROCK, top)
	bars = [_picture(BARS_LEFT, top + BARS_LEFT_LINE), _picture(BARS, top + BARS_LINE)]
	boulder = Node2D.new()
	boulder.name = "Boulder"
	boulder.position.y = BOULDER_LINE
	boulder.scale = Vector2.ONE * BOULDER_SIZE
	var stone := ActorSprite.new()
	stone.set_art(BOULDER)
	stone.flip_h = true
	boulder.add_child(stone)
	add_child(boulder)
	figure = Node2D.new()
	figure.name = "Figure"
	figure.position.y = top + FIGURE_LINE
	add_child(figure)
	var foot: float = falls.size.y / 2.0
	water = _sheet("sheet", Vector2(falls.size.x, falls.size.y + WATER_UP - WATER_SHORT),
		Vector2(0, foot - WATER_SHORT), foot - 2.0, WATER_SHADER)
	foam = _sheet("foam", Vector2.ZERO, Vector2(0, foot - FOAM_SHORT), foot - 1.0, WATER_SHADER)
	for i: int in TRICKLES.size():
		var one: Sprite2D = _sheet("trickles", Vector2.ZERO,
			Vector2(TRICKLES[i], top + TRICKLE_LINE), top + TRICKLE_LINE, TRICKLE_SHADER, i)
		trickles.append(one)
	for right: bool in [false, true]:
		_add_arm(right, foot)
	refresh()


func _process(_delta: float) -> void:
	refresh()


func _add_arm(right: bool, foot: float) -> void:
	var side: float = 1.0 if right else -1.0
	var at := Vector2(side * (ARM_REACH - ARM_WIDE / 2.0), foot - WATER_SHORT)
	var arm: Sprite2D = _sheet("sheet", Vector2(ARM_WIDE, falls.size.y + WATER_UP - WATER_SHORT),
		at, ARM_LINE, WATER_SHADER)
	arm.name = "ArmRight" if right else "ArmLeft"
	arms.append(arm)
	var wide: float = foam.texture.get_width() / DETAIL if foam.texture != null else 0.0
	var spray: Sprite2D = _sheet("foam", Vector2(wide * ARM_FOAM, foam.texture.get_height() / DETAIL if foam.texture != null else 1.0),
		Vector2(side * (wide / 2.0 + 58.0 - wide * ARM_FOAM / 2.0), foot - FOAM_SHORT), ARM_LINE + 0.5, WATER_SHADER)
	spray.name = "FoamRight" if right else "FoamLeft"
	arm_foams.append(spray)
	for part: Sprite2D in [arm, spray]:
		var mat: ShaderMaterial = part.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"arm", side)
			mat.set_shader_parameter(&"sheet", Vector2(falls.size.x, float(part.texture.get_height()) / DETAIL))
			mat.set_shader_parameter(&"share", ARM_FOAM)


## True while the pictures replace the placeholder.
func is_painted() -> bool:
	return _painted


static func available() -> bool:
	if not ArtCatalog.shown(ROCK) or ArtCatalog.tiles.is_empty():
		return false
	for part: String in ["sheet", "lip", "foam", "trickles", "ground", "pond"]:
		if not ResourceLoader.exists(TILES % part, "Texture2D"):
			return false
	return true


## Shows the falls as they are now (every frame; tests call it).
func refresh() -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		_painted = available()
		visible = _painted
		falls.art_switched()
	if not _painted:
		return
	var flow: float = falls.flow
	var region: Region = Region.of(falls)
	var river: RiverArt = region.get_node_or_null(^"Rivers") as RiverArt if region != null else null
	if river != null:
		river.set_falls_flow(flow)
	(pond.material as ShaderMaterial).set_shader_parameter(&"middle_dry", 1.0 - flow)
	water.visible = flow > 0.0
	foam.visible = flow > 0.0
	var dry: float = FallsCurtain.LEDGE_WIDTH if falls.ledge_open() else 0.0
	for part: Sprite2D in [water, foam]:
		var mat: ShaderMaterial = part.material as ShaderMaterial
		mat.set_shader_parameter(&"flow", flow)
		mat.set_shader_parameter(&"left", dry + (_size_of(part).x - falls.size.x) / 2.0 if dry > 0.0 else 0.0)
	var thin: float = clampf(1.0 - flow / TRICKLE_FLOW, 0.0, 1.0)
	for one: Sprite2D in trickles:
		one.visible = thin > 0.0
		one.modulate.a = thin
	_fade()


## Lets [param who]'s picture show as a dark shape through the water, or no one
## with null. He stands where [member figure] is.
func show_shape(who: ActorSprite) -> void:
	occupied = who != null
	var mat: ShaderMaterial = water.material as ShaderMaterial
	if mat == null:
		return
	if who == null or not who.is_shown():
		mat.set_shader_parameter(&"someone_dark", 0.0)
		return
	if _shape_of != who:
		_shape_of = who
		var image: Image = who.sprite_frames.get_frame_texture(who.animation, 0).get_image()
		var size: Vector2 = Vector2(image.get_size()) * who.scale
		var middle: Vector2 = figure.position + who.offset * who.scale
		var corner: Vector2 = water.position + (water.offset - water.texture.get_size() / 2.0) * water.scale
		var at: Vector2 = middle - size / 2.0 - corner
		mat.set_shader_parameter(&"someone", ImageTexture.create_from_image(image))
		mat.set_shader_parameter(&"someone_at", Vector4(at.x, at.y, size.x, size.y))
	mat.set_shader_parameter(&"someone_dark", SHAPE_DARK)


## True while a hero of any player stands behind the whole of it, up on the
## next tier.
func hides_a_hero() -> bool:
	var top: float = falls.global_position.y - falls.size.y / 2.0
	var area := Rect2(global_position.x - _rock_width() / 2.0, top - ROCK_UP, _rock_width(), ROCK_UP)
	return _heroes().any(func(p: Vector2) -> bool: return p.y < top and _hero_rect(p).intersects(area))


## True while a hero of any player stands behind the boulder.
func boulder_hides_a_hero() -> bool:
	var size := Vector2(150.0, 92.0)
	var area := Rect2(boulder.global_position - Vector2(size.x / 2.0, size.y), size)
	return _heroes().any(func(p: Vector2) -> bool:
		return p.y < boulder.global_position.y and _hero_rect(p).intersects(area))


## True while a hero of any player is in the alcove, behind the water.
func water_hides_a_hero() -> bool:
	var area := Rect2(falls.global_position - falls.size / 2.0, falls.size)
	return falls.flow > 0.0 and _heroes().any(func(p: Vector2) -> bool: return area.has_point(p))


func _fade() -> void:
	var behind: bool = hides_a_hero()
	var alpha: float = Tuning.art.behind_alpha
	# Rock and water lie over each other: together they let through as much as
	# one house does. The stone over the bars is on the rock's picture too.
	var each: float = 1.0 - sqrt(1.0 - alpha) if falls.flow > 0.0 else alpha
	var bare: float = smoothstep(BOULDER_FLOW.x, BOULDER_FLOW.y, falls.flow)
	boulder.visible = bare > 0.0
	boulder.modulate.a = bare * (alpha if boulder_hides_a_hero() else 1.0)
	_above(rock, each if behind else 1.0)
	_above(water, each if behind else 1.0)
	for arm: Sprite2D in arms:
		# Beside the running middle they close up with it.
		(arm.material as ShaderMaterial).set_shader_parameter(&"push",
			ARM_PUSH if arm == arms[0] and falls.ledge_open() else lerpf(ARM_PUSH, ARM_PUSH_WET, falls.flow))
		_above(arm, each if behind else 1.0)
	figure.visible = occupied and not behind
	for piece: ActorSprite in bars:
		_above(piece, 0.0 if behind else 1.0)
	var wet: float = alpha if water_hides_a_hero() else 1.0
	water.modulate.a = wet
	foam.modulate.a = wet


static func _above(layer: Node2D, alpha: float) -> void:
	(layer.material as ShaderMaterial).set_shader_parameter(&"above", alpha)


func _heroes() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			if node is Node2D:
				out.append((node as Node2D).global_position)
	return out


static func _hero_rect(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(HERO.x / 2.0, HERO.y), HERO)


func _rock_width() -> float:
	return float(ArtCatalog.entry(ROCK)["anims"][&"idle"][1]) * ArtCatalog.ART_SCALE


func _picture(id: StringName, line: float) -> ActorSprite:
	var sprite := ActorSprite.new()
	sprite.name = String(id).to_pascal_case()
	sprite.position.y = line
	sprite.set_art(id)
	var mat := ShaderMaterial.new()
	mat.shader = ROCK_SHADER
	mat.set_shader_parameter(&"brim", ROCK_UP / (ArtCatalog.frame_height(id) * ArtCatalog.ART_SCALE))
	sprite.material = mat
	add_child(sprite)
	return sprite


## One moving layer with its foot at [param foot_at], sorting at [param line].
## [param size] in world px; zero for the picture's own.
func _sheet(part: String, size: Vector2, foot_at: Vector2, line: float, shader: Shader,
		column: int = -1) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = part.to_pascal_case() + (str(column + 1) if column >= 0 else "")
	add_child(sprite)
	if not ResourceLoader.exists(TILES % part, "Texture2D"):
		return sprite
	var tex: Texture2D = load(TILES % part) as Texture2D
	if column >= 0:
		# A picture of its own, so that the shader's UV runs over this one only.
		var image: Image = tex.get_image()
		var wide: int = tex.get_width() / TRICKLES.size()
		tex = ImageTexture.create_from_image(
			image.get_region(Rect2i(wide * column, 0, wide, tex.get_height())))
	var own: Vector2 = tex.get_size()
	if size == Vector2.ZERO:
		size = own / DETAIL
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = size / own
	sprite.position = Vector2(foot_at.x, line)
	sprite.offset = Vector2(0, -own.y / 2.0 + (foot_at.y - line) / sprite.scale.y)
	if shader == null:
		return sprite
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter(&"size", size)
	if part == "pond":
		mat.set_shader_parameter(&"splash", -10.0)
		mat.set_shader_parameter(&"rush", 0.0)
	if shader == WATER_SHADER:
		mat.set_shader_parameter(&"foam", part == "foam")
		mat.set_shader_parameter(&"sheet", Vector2(size.x, own.y / DETAIL))
		if part == "sheet":
			var lip: Texture2D = load(TILES % "lip") as Texture2D
			mat.set_shader_parameter(&"lip", lip)
			mat.set_shader_parameter(&"brim", WATER_UP)
			mat.set_shader_parameter(&"lip_height", lip.get_height() / DETAIL)
	sprite.material = mat
	return sprite


func _size_of(sprite: Sprite2D) -> Vector2:
	return sprite.texture.get_size() * sprite.scale
