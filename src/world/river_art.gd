class_name RiverArt
extends Node2D
## The Wharf's rivers, drawn in one piece by [code]river.gdshader[/code] over
## the painted ground (Slice 5 chunk 4), with lilies and weed on them, moving
## where someone wades ([RiverWakes]), and wood that drifts down them and
## breaks when a hero's attack hits it ([RiverDrift]). Under all of it swim the
## fish the eel lady catches ([RiverFish]). Looks only: no
## collision, no say in what is floor, and a blow at wood changes nothing else.
## Without its pictures, or with the F1 Placeholders switch on, it is hidden
## and the greybox water shows.

const SHADER: Shader = preload("res://src/world/river.gdshader")
const BED: String = "res://assets/tiles/river_bed.png"
const DEEP: String = "res://assets/tiles/river_deep.png"
const BANK: String = "res://assets/tiles/river_bank.png"
const THINGS: String = "res://assets/tiles/river_things.png"
## One floating thing on the sheet, in picture px (2 to a world px).
const THING_PX: Vector2 = Vector2(192, 112)
const BOB: float = 1.5
## The things that drift: driftwood and flotsam. Lilies and weed have roots.
const DRIFTING: Array[int] = [0, 2]
const WOOD_SHADER: Shader = preload("res://src/world/river_wood.gdshader")
## [FlareBurst] looks for this group.
const GROUP: StringName = &"river_wood"
## Everyone who can stir the water, by group.
const WADERS: Array[StringName] = [&"players", &"enemies", &"citizens", WALKERS]
## Named people who walk somewhere for a quest, and so may come through the river.
const WALKERS: StringName = &"river_walkers"
## Only figures this close to a player do (world px, more than a screen away).
const WAKE_REACH: float = 620.0
## The water's edge as in the shader, plus a little: feet on the bank stay dry.
const WET: float = 9.0

## The parts of the world it may draw on, in px. They must not overlap.
@export var areas: Array[Rect2] = []
## Where things float, and which one (same length). Wood starts there.
@export var thing_places: PackedVector2Array = PackedVector2Array()
@export var thing_kinds: PackedInt32Array = PackedInt32Array()

var _seen: int = -1
var _things: Node2D
var _sheet: Texture2D
## The rings and drops, and one [RiverSplash] per wading figure.
var wakes := RiverWakes.new()
var _splashes: Node2D
var _splash_of: Dictionary[int, RiverSplash] = {}
var _fresh: bool = true
var drift := RiverDrift.new()
## They swim, and are caught, also while the river is not painted.
var fish := RiverFish.new()
var _shoal: RiverShoal
var _woods: Node2D
var _blow: PhysicsShapeQueryParameters2D


## True when the painted rivers replace the greybox water.
static func painted() -> bool:
	return not ArtCatalog.placeholders and not ArtCatalog.tiles.is_empty() \
		and ResourceLoader.exists(BED, "Texture2D") and ResourceLoader.exists(DEEP, "Texture2D") \
		and ResourceLoader.exists(BANK, "Texture2D")


func _ready() -> void:
	z_index = -1
	_shoal = RiverShoal.new()
	_shoal.name = "Fish"
	_shoal.fish = fish
	add_child(_shoal)
	_things = Node2D.new()
	_things.name = "Things"
	_things.draw.connect(_draw_things)
	add_child(_things)
	add_to_group(GROUP)
	_woods = Node2D.new()
	_woods.name = "Wood"
	add_child(_woods)
	for i: int in mini(thing_places.size(), thing_kinds.size()):
		if DRIFTING.has(thing_kinds[i]):
			drift.add(thing_places[i], thing_kinds[i])
	# Beside the figures, not under the river: it sorts by depth with them.
	_splashes = Node2D.new()
	_splashes.name = "RiverSplashes"
	_splashes.y_sort_enabled = true
	get_parent().add_child.call_deferred(_splashes)
	_refresh()


## How much the great falls pour into their pool: 1 running, 0 dry. The river
## itself keeps its water: springs feed it too ([FallsArt]).
func set_falls_flow(flow: float) -> void:
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"falls_flow", flow)


func _process(delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_refresh()
	_stir(delta)
	if visible:
		_shoal.follow(_heroes())
	if visible and _sheet != null:
		_things.position.y = BOB * sin(Time.get_ticks_msec() / 900.0)
		drift.step(delta)
		for node: Node in _woods.get_children():
			(node as RiverWood).follow(BOB)


func _physics_process(delta: float) -> void:
	var heroes: Array[Vector2] = _heroes()
	fish.step(delta, heroes, _frightening(heroes))
	if not visible:
		return
	for f: RiverFish.Fish in fish.fish:
		if f.is_alive() and not f.called and ArtCatalog.shown(f.kind) \
				and RiverFish._near(f.at, heroes, WAKE_REACH) \
				and _is_struck(f.at, f.angle, _fish_half(f)):
			strike_fish(f)
	if _sheet == null:
		return
	for w: RiverDrift.Wood in drift.woods:
		if w.is_whole() and heroes.any(func(h: Vector2) -> bool: return h.distance_to(w.at) < WAKE_REACH) \
				and _is_struck(w.at, w.angle, Vector2(RiverDrift.HALF_LENGTH, RiverDrift.HALF_WIDTH)):
			break_wood(w)


## Breaks [param w] with a splash.
func break_wood(w: RiverDrift.Wood) -> void:
	if not drift.break_up(w):
		return
	var along: Vector2 = Vector2.from_angle(w.angle) * RiverDrift.HALF_LENGTH * 0.6
	for at: Vector2 in [w.at, w.at - along, w.at + along]:
		wakes.add_ring(at, 1.0)


## A blow kills [param f], with a splash.
func strike_fish(f: RiverFish.Fish) -> void:
	if fish.strike(f):
		wakes.add_ring(f.at, 0.8)


## Half the length and half the width of [param f], for blows, in world px.
static func _fish_half(f: RiverFish.Fish) -> Vector2:
	var half: float = CitizenCatch.LENGTH[f.kind] * ArtCatalog.draw_scale(f.kind) * f.size / 2.0
	return Vector2(half, maxf(half * 0.3, 6.0))


## A flare burst breaks the wood it reaches, and kills the fish.
func blast(center: Vector2, radius: float) -> void:
	if not visible:
		return
	for w: RiverDrift.Wood in drift.woods:
		if w.is_whole() and is_wet(w.at) and FlareRules.in_burst(center, w.at, radius):
			break_wood(w)
	for f: RiverFish.Fish in fish.fish:
		if ArtCatalog.shown(f.kind) and is_wet(f.at) and FlareRules.in_burst(center, f.at, radius):
			strike_fish(f)


## True when a hero's attack reaches what floats or swims at [param at] now,
## turned by [param angle] and [param half] as long and wide. The thing asks, so
## the attack itself never knows: no hit, no heal, no stopped bullet.
func _is_struck(at: Vector2, angle: float, half: Vector2) -> bool:
	if not is_wet(at):
		return false
	if _blow == null:
		_blow = PhysicsShapeQueryParameters2D.new()
		_blow.shape = RectangleShape2D.new()
		_blow.collision_mask = CollisionLayers.PLAYER_ATTACKS
		_blow.collide_with_areas = true
		_blow.collide_with_bodies = false
	(_blow.shape as RectangleShape2D).size = 2.0 * half
	_blow.transform = Transform2D(angle, at)
	var along: Vector2 = Vector2.from_angle(angle) * half.x
	for found: Dictionary in get_world_2d().direct_space_state.intersect_shape(_blow, 16):
		var hitbox: Hitbox = found["collider"] as Hitbox
		if hitbox == null or not hitbox.is_active():
			continue
		for share: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if ArcUtil.contains(hitbox.global_position, hitbox.arc_dir, at + along * share,
					hitbox.arc_deg, hitbox.arc_radius):
				return true
	return false


func _heroes() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if get_parent().is_ancestor_of(node):
			out.append((node as Node2D).global_position)
	return out


func _stir(delta: float) -> void:
	var had: int = wakes.rings.size()
	var figures: Dictionary[int, Vector2] = {}
	if visible:
		figures = _wading()
	wakes.step(delta, figures, not _fresh)
	_fresh = false
	for id: int in _splash_of.keys():
		if not wakes.waders.has(id):
			_splash_of[id].queue_free()
			_splash_of.erase(id)
	for id: int in wakes.waders:
		if not _splash_of.has(id):
			_splash_of[id] = RiverSplash.new()
			_splashes.add_child(_splash_of[id])
		# Every frame: a Quick-Swap changes who stands there.
		_splash_of[id].half_width = _girth(instance_from_id(id) as Node2D)
		_splash_of[id].follow(wakes.waders[id], delta)
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null and (had > 0 or not wakes.rings.is_empty()):
		var packed: PackedVector4Array = wakes.packed()
		mat.set_shader_parameter(&"ring_count", packed.size())
		packed.resize(RiverWakes.MAX_RINGS)
		mat.set_shader_parameter(&"rings", packed)


## The feet of everyone near a player who stands in the river now.
func _wading() -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	var region: Node = get_parent()
	var heroes: Array[Vector2] = _heroes()
	for group: StringName in WADERS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var figure: Node2D = node as Node2D
			if figure == null or not region.is_ancestor_of(figure) or not _wades(figure):
				continue
			var at: Vector2 = figure.global_position
			if heroes.any(func(h: Vector2) -> bool: return h.distance_to(at) < WAKE_REACH) and is_wet(at):
				out[figure.get_instance_id()] = at
	return out


## Heroes and enemies in the water. The citizens are the fish's neighbours.
func _frightening(heroes: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for h: Vector2 in heroes:
		if is_wet(h):
			out.append(h)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy: Node2D = node as Node2D
		if enemy == null or not get_parent().is_ancestor_of(enemy) or not _wades(enemy):
			continue
		var at: Vector2 = enemy.global_position
		if heroes.any(func(h: Vector2) -> bool: return h.distance_to(at) < WAKE_REACH) and is_wet(at):
			out.append(at)
	return out


static func _wades(figure: Node2D) -> bool:
	if not figure.is_visible_in_tree() or figure is Flyer:
		return false
	var enemy: Enemy = figure as Enemy
	return enemy == null or enemy.alive


## How wide the water closes round [param figure]'s feet.
static func _girth(figure: Node2D) -> float:
	var hero: Player = figure as Player
	var her: Citizen = figure as Citizen  # catching fish, she stands with her feet apart
	var broad: bool = figure is Heavy or (hero != null and hero.hero_sprite.art_id == &"brute") \
		or (her != null and her.catching != null and her.catching.is_working())
	return RiverSplash.BROAD if broad else RiverSplash.SLIM


## True where feet at [param at] stand in water (not on the bank or a bridge).
func is_wet(at: Vector2) -> bool:
	return areas.any(func(r: Rect2) -> bool: return r.has_point(at)) \
		and not RiverCourse.BRIDGE.has_point(at) and RiverCourse.inside(at) > WET \
		and not get_tree().get_nodes_in_group(&"drawbridges").any(func(b: Drawbridge) -> bool:
			return b.carries(at))


func _refresh() -> void:
	_seen = ArtCatalog.revision
	visible = painted()
	if not visible:
		return
	if material == null:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter(&"bed", load(BED))
		mat.set_shader_parameter(&"deep", load(DEEP))
		mat.set_shader_parameter(&"bank", load(BANK))
		material = mat
		if ResourceLoader.exists(THINGS, "Texture2D"):
			_sheet = load(THINGS) as Texture2D
			_float_wood()
	queue_redraw()
	_things.queue_redraw()


func _float_wood() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = WOOD_SHADER
	for w: RiverDrift.Wood in drift.woods:
		var node := RiverWood.new()
		node.wood = w
		node.drift = drift
		node.sheet = _sheet
		node.material = mat
		_woods.add_child(node)


func _draw() -> void:
	for area: Rect2 in areas:
		draw_rect(area, Color.WHITE)


func _draw_things() -> void:
	if _sheet == null:
		return
	for i: int in mini(thing_places.size(), thing_kinds.size()):
		if DRIFTING.has(thing_kinds[i]):
			continue
		_things.draw_texture_rect_region(_sheet,
			Rect2(thing_places[i] - THING_PX / 4.0, THING_PX / 2.0),
			Rect2(Vector2(THING_PX.x * thing_kinds[i], 0), THING_PX), Color(0.86, 0.9, 0.9))
