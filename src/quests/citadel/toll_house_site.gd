class_name TollHouseSite
extends Node2D
## The Bridge-Keeper's Toll House seen from Floodgate Wharf, and the chase to
## it (*Structurally Unsound* stage 1; Slice 4.5 plan chunk 6). Placed at the
## house's door.
##
## - **The house** is solid and can't be damaged ([VandalGuard]). Once the
##   last post inside has fallen its door is shut for good; the first time the
##   party sees that, the front folds up one wall at a time. One door stays
##   standing until Agnes takes it to camp.
## - **The chase:** the Digger, the Shooter and the Heavy stand at their posts
##   ([constant StructurallyUnsound.SOLDIER_SPOTS]) until a hero comes near or
##   hits them. Then each follows by his own rule ([ChaseRules]). At the door
##   he goes in, which is saved. One who is lost walks back to his post, one
##   who is beaten is replaced there; the others stay as they are.
## - **Its picture** stands on the lower edge of the solid front: one whole
##   picture while the house stands (see-through for a hero behind it), and one
##   per storey and the roof while it folds. Art changes only the drawing.
## - Agnes's timber is the cover against the Shooter, only while this runs.

signal soldier_delivered(kind: int)
signal soldier_lost(kind: int)

## The house's front, from the door (local).
const FRONT: Rect2 = Rect2(-140, -170, 280, 150)
## Its walls either side of the door go on down to the foot of the picture, so
## nobody walks onto it.
const GROUND: Rect2 = Rect2(-140, -170, 280, 182)
const DOORWAY: Vector2 = Vector2(64, 32)
const WALLS: int = 4
## Seconds each wall takes to fold.
const FOLD_TIME: float = 0.6
## Its pictures ([ArtCatalog]): the whole house, its storeys from the ground up,
## the roof.
const HOUSE_ART: StringName = &"toll_house_front"
const WALL_ART: Array[StringName] = [&"toll_house_wall_1", &"toll_house_wall_2",
	&"toll_house_wall_3", &"toll_house_wall_4"]
const ROOF_ART: StringName = &"toll_house_roof"
## The eaves hang this far over the top storey (world px).
const ROOF_OVERHANG: float = 5.0
const TIMBER_RADIUS: float = 20.0
const BARK_TIME: float = 3.0
## Where a soldier walks in: the doorstep.
const STEP: Vector2 = Vector2(0, 24)
const COUNTED_IN: Array[String] = [
	"One. Mind the step. There's a step.",
	"Two. There's a second step, that was Tuesday's inspector.",
	"Three. In you go, love. Mind the steps.",
]
const NEVER_MIND: String = "Never mind. The Crown always sends another."

## What the Guide calls the three soldiers, by kind.
const GUIDE_IDS: Array[StringName] = [&"crown_digger", &"crown_shooter", &"crown_heavy"]

@export var door_path: NodePath = ^"../Doors/TollHouseDoor"
@export var agnes_path: NodePath = ^"../Agnes"

## Soldier kind -> the one at his post or on the way (null when none).
var soldiers: Array[Enemy] = [null, null, null]
var footsteps: ChaseRules = ChaseRules.new()
var guard: VandalGuard
var auto_step: bool = true
## Walls still up (drawn): 4 while the house stands, folding to 0.
var fold_time_left: float = 0.0

## The house while it stands, and its pieces while it folds.
var house: ArtProp
var pieces: Node2D
var wall_pieces: Array[ActorSprite] = []
var roof_piece: ActorSprite

var _respawn: Array[float] = [0.0, 0.0, 0.0]
var _heard_at: Vector2 = Vector2.INF
var _heard: Player = null
var _front_shapes: Array[CollisionShape2D] = []
var _timber_shapes: Array[CollisionShape2D] = []
var _timber_shown: bool = false
var _standing: bool = true


func _ready() -> void:
	add_to_group(&"toll_house_sites")
	add_to_group(Guide.PLACES)
	var front := StaticBody2D.new()
	front.name = "Front"
	front.collision_layer = CollisionLayers.WORLD
	front.collision_mask = 0
	for r: Rect2 in ArtProp.solid_rects(GROUND, DOORWAY):
		var wall := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = r.size
		wall.shape = box
		wall.position = r.get_center()
		front.add_child(wall)
		_front_shapes.append(wall)
	add_child(front)
	var timber := StaticBody2D.new()
	timber.name = "Timber"
	timber.collision_layer = CollisionLayers.WORLD
	timber.collision_mask = 0
	for at: Vector2 in StructurallyUnsound.TIMBER_SPOTS:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = TIMBER_RADIUS
		shape.shape = circle
		shape.position = at - StructurallyUnsound.DOOR
		shape.disabled = true
		timber.add_child(shape)
		_timber_shapes.append(shape)
	add_child(timber)
	guard = VandalGuard.new()
	guard.name = "VandalGuard"
	# As far as its walls go: a hero can hit it from where they stop him.
	guard.areas = ArtProp.solid_rects(GROUND, DOORWAY)
	add_child(guard)
	_build_pictures()
	refresh()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## One tick of [param delta] s.
func tick(delta: float) -> void:
	refresh()
	if fold_time_left > 0.0:
		fold_time_left = maxf(fold_time_left - delta, 0.0)
		_show_house()
	if not StructurallyUnsound.stage_runs(_data(), StructurallyUnsound.FETCH_STAGE):
		_dismiss()
		return
	_listen(delta)
	for kind: int in ChaseRules.KIND_COUNT:
		_tick_soldier(kind, delta)


## True while soldier [param kind] is after a hero.
func is_following(kind: int) -> bool:
	var e: Enemy = soldiers[kind]
	return CrownSoldier.is_standing(e) and not e.dormant and not e.is_returning()


## The Guide leads to a soldier who is not in the house yet; while one is after
## a hero, to the house's door.
func guide_place(id: StringName) -> Node2D:
	var kind: int = GUIDE_IDS.find(id)
	if kind < 0 or StructurallyUnsound.is_delivered(_data(), kind):
		return null
	for k: int in ChaseRules.KIND_COUNT:
		if is_following(k):
			return self
	return soldiers[kind] if CrownSoldier.is_standing(soldiers[kind]) else null


## Walls still standing in the picture.
func walls_up() -> int:
	if _standing:
		return WALLS
	return ceili(fold_time_left / FOLD_TIME)


# --- the house ---

## Shows what the save says: the house, its door, the timber.
func refresh() -> void:
	var data: SaveData = _data()
	var stands: bool = data == null or StructurallyUnsound.house_stands(data)
	if stands != _standing:
		_standing = stands
		for wall: CollisionShape2D in _front_shapes:
			wall.set_deferred(&"disabled", not stands)
		guard.active = stands
		if not stands and not data.flag(StructurallyUnsound.FOLDED_FLAG):
			fold_time_left = FOLD_TIME * WALLS
			_game_state().call(&"set_flag", StructurallyUnsound.FOLDED_FLAG)
		_show_house()
	var door: RegionGate = get_node_or_null(door_path) as RegionGate
	if door != null and door.visible != stands:
		door.visible = stands
		door.set_deferred(&"monitoring", stands)
	var timber: bool = StructurallyUnsound.stage_runs(data, StructurallyUnsound.FETCH_STAGE)
	if timber != _timber_shown:
		_timber_shown = timber
		for shape: CollisionShape2D in _timber_shapes:
			shape.set_deferred(&"disabled", not timber)
		queue_redraw()


func _build_pictures() -> void:
	# A hero is in front of the house below its solid front, not below its door.
	y_sort_enabled = true
	house = ArtProp.new()
	house.name = "House"
	house.art_id = HOUSE_ART
	house.fades = true
	house.position = Vector2(0.0, FRONT.end.y)
	add_child(house)
	pieces = Node2D.new()
	pieces.name = "Pieces"
	pieces.position = house.position
	add_child(pieces)
	for id: StringName in WALL_ART + [ROOF_ART]:
		var piece := ActorSprite.new()
		piece.name = String(id).to_pascal_case()
		pieces.add_child(piece)
		piece.set_art(id)
		piece.art_changed.connect(_show_house)
		if id == ROOF_ART:
			roof_piece = piece
		else:
			wall_pieces.append(piece)
	house.picture.art_changed.connect(_show_house)
	_show_house()


## True while the painted house (or what is left of it) is shown.
func is_painted() -> bool:
	return ArtCatalog.shown(HOUSE_ART)


## The whole picture, or the pieces: the top storey is pressed flat, the roof
## rides down on it, then the next.
func _show_house() -> void:
	queue_redraw()
	house.visible = _standing
	pieces.visible = not _standing and walls_up() > 0
	if not pieces.visible or not is_painted():
		return
	# Where the picture of the whole house ends below its ground line.
	var foot: float = (ArtCatalog.frame_height(HOUSE_ART) - ArtCatalog.feet(HOUSE_ART)) \
		* ArtCatalog.ART_SCALE
	for i: int in WALLS:
		var piece: ActorSprite = wall_pieces[i]
		var left: float = clampf(fold_time_left / FOLD_TIME - i, 0.0, 1.0)
		piece.visible = left > 0.0 and ArtCatalog.shown(WALL_ART[i])
		piece.position.y = foot
		piece.scale.y = ArtCatalog.draw_scale(WALL_ART[i]) * left
		foot -= ArtCatalog.frame_height(WALL_ART[i]) * ArtCatalog.ART_SCALE * left
	roof_piece.position.y = foot + ROOF_OVERHANG


# --- the chase ---

func _tick_soldier(kind: int, delta: float) -> void:
	var e: Enemy = soldiers[kind]
	if StructurallyUnsound.is_delivered(_data(), kind):
		return
	var t: QuestMinigameTuning = Tuning.quest_minigames
	var post: Vector2 = StructurallyUnsound.SOLDIER_SPOTS[kind]
	if not CrownSoldier.is_standing(e):
		soldiers[kind] = null
		_respawn[kind] = maxf(_respawn[kind] - delta, 0.0)
		if _respawn[kind] <= 0.0:
			_place(kind, post)
		return
	var near: Player = nearest_player(e.global_position)
	if near == null or e.is_returning():
		return
	var dist: float = near.global_position.distance_to(e.global_position)
	if e.dormant:
		e.dormant = dist > t.crown_wake_radius
		return
	if ChaseRules.gives_up(dist, StructurallyUnsound.lose_distance(kind, t)):
		if dist > Tuning.globals.sim_radius:
			e.global_position = post  # nobody is there to see him walk
			e.dormant = true
		else:
			CrownSoldier.send(e, post)
		_say_never_mind(kind)
		return
	if kind == ChaseRules.DIGGER:
		(e as Digger).hold_burst = footsteps.holds_burst(t.footstep_still_time)
	_bark(near)
	if ChaseRules.arrives(e.global_position.distance_to(global_position), t.crown_arrive_radius,
			e.stats.keep_max):
		_deliver(kind)


func _place(kind: int, at: Vector2) -> void:
	var e: Enemy = CrownSoldier.place(get_parent(), kind, at, StructurallyUnsound.FETCH_STAGE, true)
	e.damaged.connect(func(_r: DamageResult) -> void: e.dormant = false)
	e.died.connect(_on_died.bind(kind))
	soldiers[kind] = e


func _deliver(kind: int) -> void:
	var e: Enemy = soldiers[kind]
	var gs: Node = _game_state()
	if not StructurallyUnsound.deliver(gs.get(&"quests") as QuestRules, kind):
		return
	gs.call(&"save")
	soldiers[kind] = null
	e.returned_home.connect(func(who: Enemy) -> void: who.queue_free())
	CrownSoldier.send(e, global_position + STEP)
	var count: int = _data().counter(StructurallyUnsound.DELIVERED)
	_agnes_says(COUNTED_IN[clampi(count - 1, 0, COUNTED_IN.size() - 1)])
	soldier_delivered.emit(kind)


func _on_died(_e: Enemy, kind: int) -> void:
	_respawn[kind] = Tuning.quest_minigames.crown_respawn_time
	_say_never_mind(kind)


func _say_never_mind(kind: int) -> void:
	_agnes_says(NEVER_MIND)
	soldier_lost.emit(kind)


## The stage is over: whoever is still at a post leaves.
func _dismiss() -> void:
	for kind: int in ChaseRules.KIND_COUNT:
		if CrownSoldier.is_standing(soldiers[kind]):
			soldiers[kind].queue_free()
		soldiers[kind] = null


## Hears the footsteps of the hero the Digger follows.
func _listen(delta: float) -> void:
	var e: Enemy = soldiers[ChaseRules.DIGGER]
	var p: Player = nearest_player(e.global_position) if CrownSoldier.is_standing(e) else null
	if p == null:
		return
	if p != _heard:
		_heard = p
		footsteps.still_for = 0.0
	else:
		footsteps.listen(p.global_position.distance_to(_heard_at), delta)
	_heard_at = p.global_position


## Each hero has one line for being chased, once.
func _bark(p: Player) -> void:
	var hero: StringName = p.active_hero_id()
	var flag: StringName = StructurallyUnsound.bark_flag(hero)
	if not StructurallyUnsound.BARKS.has(hero) or _data().flag(flag):
		return
	_data().set_flag(flag, true)
	p.say(StructurallyUnsound.BARKS[hero], BARK_TIME)


func nearest_player(to: Vector2) -> Player:
	var best: Player = null
	var region: Region = Region.of(self)
	if region == null:
		return null
	for p: Player in region.players():
		if best == null or p.global_position.distance_squared_to(to) \
				< best.global_position.distance_squared_to(to):
			best = p
	return best


func _agnes_says(line: String) -> void:
	var agnes: Agnes = get_node_or_null(agnes_path) as Agnes
	if agnes != null:
		agnes.say(line)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: four stacked storeys of planks with too many doors, folding
	# from the top (only without art); the one straight door afterwards.
	var wood := Color(0.55, 0.42, 0.27)
	var h: float = FRONT.size.y / WALLS
	for i: int in 0 if is_painted() else walls_up():
		var r := Rect2(FRONT.position.x, FRONT.end.y - h * (i + 1), FRONT.size.x, h)
		draw_rect(r, wood.darkened(0.08 * i))
		draw_rect(r, wood.darkened(0.5), false, 2.0)
		for d: int in 4 if i > 0 else 2:
			var x: float = r.position.x + 24.0 + d * (66.0 if i > 0 else 212.0)
			draw_rect(Rect2(x, r.end.y - 28, 18, 28), Color(0.35, 0.22, 0.14))
			draw_circle(Vector2(x + 14, r.end.y - 14), 1.5, Color(0.85, 0.7, 0.3))
	if not _standing and not (is_painted() and walls_up() > 0):
		for i: int in 5:
			draw_rect(Rect2(-120 + i * 50, -14 + (i % 2) * 6, 42, 5), wood.darkened(0.2))
		if not StructurallyUnsound.is_done(_data()):
			draw_rect(Rect2(-16, -52, 32, 52), wood.darkened(0.45), false, 4.0)
			draw_rect(Rect2(-13, -49, 26, 49), Color(0.62, 0.34, 0.2))
			draw_circle(Vector2(8, -24), 2.0, Color(0.85, 0.7, 0.3))
	if _timber_shown:
		for at: Vector2 in StructurallyUnsound.TIMBER_SPOTS:
			var c: Vector2 = at - StructurallyUnsound.DOOR
			for i: int in 3:
				draw_rect(Rect2(c + Vector2(-22, -12 + i * 8), Vector2(44, 6)), wood.lightened(0.15))
				draw_rect(Rect2(c + Vector2(-22, -12 + i * 8), Vector2(44, 6)), wood.darkened(0.4), false, 1.0)
