class_name CitizenCatch
extends Node2D
## A [Citizen] who catches fish at one stop of its round (a [RoundStop] with
## [member RoundStop.catches]): the eel lady. It ties [FishCatch] to the round
## and draws what belongs to it: the basket on the ground, the fish in her
## hands, and the fish in the basket on her head. Looks only: nothing here is
## solid, gives anything or is saved.

const EMPTY: StringName = &"eel_seller_empty"
const CATCH: StringName = &"eel_seller_catch"
const BASKET: StringName = &"eel_basket"
const RIM: StringName = &"eel_seller_rim"
## Where the basket stands, from her feet: on the dry bank behind her. She
## fishes to the right and turns left to it.
const BASKET_AT := Vector2(-44, -35)
## World px the basket is lifted when it comes from her head or goes there.
const LIFT: float = 88.0
const LIFT_TIME: float = 0.4

const POSES: Dictionary[FishCatch.Phase, StringName] = {
	FishCatch.Phase.PUT_DOWN: &"reach", FishCatch.Phase.READY: &"idle",
	FishCatch.Phase.REACH: &"reach", FishCatch.Phase.GRAB: &"grab",
	FishCatch.Phase.HOLD: &"hold", FishCatch.Phase.WRIGGLE: &"wriggle",
	FishCatch.Phase.SHOW: &"show", FishCatch.Phase.STOW: &"hold",
	FishCatch.Phase.PICK_UP: &"reach",
}
const AT_BASKET: Array[FishCatch.Phase] = [FishCatch.Phase.PUT_DOWN, FishCatch.Phase.STOW,
	FishCatch.Phase.PICK_UP]

# Picture px from here on: 2 to a world px, from her feet, facing right.
const HANDS: Dictionary[StringName, Vector2] = {
	&"hold": Vector2(40, -106), &"wriggle": Vector2(38, -119), &"show": Vector2(36, -140),
}
## How long each fish is, and how far down its body she grips it, held and
## shown (shares of its length).
const FISH: Dictionary[StringName, Array] = {
	FishCatch.EEL: [104.0, 0.35, 0.14], FishCatch.TROUT: [72.0, 0.3, 0.12],
	FishCatch.ROACH: [44.0, 0.3, 0.1],
}
## The share of STOW in which she still holds the fish, before it drops.
const STOW_HOLD: float = 0.45
## The middle of the opening of the basket on her head, per direction. From
## the side the basket is a little lower while she steps.
const HEAD_OPENING: Dictionary[StringName, Vector2] = {
	&"down": Vector2(0, -205), &"up": Vector2(0, -204),
	&"right": Vector2(-3.5, -207), &"left": Vector2(3.5, -207),
}
const SIDE_STEP_DOWN: float = 2.0
const GROUND_OPENING := Vector2(0, -36)
## How far down in the basket the fish lie, so its rim hides half of them: on
## the ground, where one looks deeper into it, and on her head.
const DEEP_ON_GROUND: float = 10.0
const DEEP_ON_HEAD: float = 2.0
## How the fish lie, first to last: x, y, turned by so many degrees, flipped.
## After the last place they begin again, a little higher.
const PLACES: Array[Vector4] = [Vector4(-14, -3, 4, 1), Vector4(16, 0, -6, 0),
	Vector4(-4, 4, -3, 1), Vector4(18, 5, 8, 1), Vector4(-18, 6, -10, 0)]
## An eel is nearly as long as the basket is wide: it lies nearer its middle,
## and bent, so it looks shorter.
const EEL_SPREAD: float = 0.35
const EEL_SHARE: float = 0.8

var citizen: Citizen
## The stop where the fish are.
var stop_index: int = -1
var rules := FishCatch.new()
## The basket on the ground. Not her child: it sorts by its own depth.
var ground: Node2D

var _hands: Node2D
var _load: Node2D
var _back: Node2D


static func create(p_citizen: Citizen, p_stop: int) -> CitizenCatch:
	var out := CitizenCatch.new()
	out.name = "Catch"
	out.citizen = p_citizen
	out.stop_index = p_stop
	return out


func _ready() -> void:
	# Children of her picture, so they share its px and its fading.
	_hands = _layer("Hands", _draw_hands)
	_hands.show_behind_parent = true  # her fingers close over the fish
	_load = _layer("Load", _draw_load)
	citizen.body_sprite.frame_changed.connect(_load.queue_redraw)
	citizen.body_sprite.animation_changed.connect(_load.queue_redraw)
	ground = Node2D.new()
	ground.name = "EelBasket"
	ground.visible = false
	_back = Node2D.new()
	_back.name = "Picture"
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_back.draw.connect(_draw_ground)
	ground.add_child(_back)
	ground.draw.connect(_draw_shadow)
	var region: Region = Region.of(citizen)
	(region if region != null else citizen.get_parent()).add_child.call_deferred(ground)


func _exit_tree() -> void:
	if is_instance_valid(ground):
		ground.queue_free()


func _layer(p_name: String, draws: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = p_name
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.draw.connect(draws)
	citizen.body_sprite.add_child(node)
	return node


## Tells [param brain] about the work, before its step.
func tell(brain: CitizenBrain) -> void:
	brain.work_stop = stop_index
	brain.work_done = rules.done
	brain.busy = _at_work_stop() and not rules.done


## After the brain's step: works, runs or sells.
func process_tick(delta: float) -> void:
	var brain: CitizenBrain = citizen.brain
	if brain.is_scattering():
		rules.startle(Tuning.citizens)
	elif brain.is_sheltered():
		rules.sell()
	elif _at_work_stop() and not rules.done:
		if not rules.is_working():
			rules.begin(Tuning.citizens)
		else:
			var was: FishCatch.Phase = rules.phase
			rules.step(delta, Tuning.citizens)
			if rules.phase == FishCatch.Phase.GRAB and was != FishCatch.Phase.GRAB:
				_stir_water()
	elif brain.work_done:
		rules.done = true  # she could not get there and gave it up
	brain.work_done = rules.done


## She was frightened between two ticks.
func startle() -> void:
	rules.startle(Tuning.citizens)


func is_working() -> bool:
	return rules.is_working()


## The party leaves the region: keeps her trip in [param gs] for as long as they
## are away. Indoors she is on none.
func remember(gs: Node) -> void:
	if gs == null:
		return
	var trips: Dictionary = gs.get(&"trips")
	var brain: CitizenBrain = citizen.brain
	if brain.is_sheltered():
		trips.erase(citizen.citizen_id)
		return
	if brain.is_scattering():
		rules.startle(Tuning.citizens)
	var trip := CatchTrip.new()
	trip.at = citizen.global_position
	trip.facing = citizen.body_sprite.facing
	trip.rules = rules
	trip.target = brain.rejoin_target(citizen.global_position)
	trip.pausing = brain.is_pausing()
	trip.pause_left = brain.pause_left
	trips[citizen.citizen_id] = trip


## The party is back: she goes on where she was, if she was out.
func resume() -> void:
	var region: Region = Region.of(citizen)
	if region == null or region.game_state == null:
		return
	var trips: Dictionary = region.game_state.get(&"trips")
	var trip: CatchTrip = trips.get(citizen.citizen_id) as CatchTrip
	if trip == null:
		return
	trips.erase(citizen.citizen_id)
	rules = trip.rules
	citizen.global_position = trip.at
	citizen.brain.resume(trip.target, trip.pausing, trip.pause_left)
	citizen.body_sprite.look_along(ActorSprite.DIRECTIONS[trip.facing])


## The sheet she is drawn from now. Without the new sheets she carries the old
## basket of eels, as before.
func art(plain: StringName) -> StringName:
	if rules.on_ground and ArtCatalog.shown(CATCH):
		return CATCH
	return EMPTY if ArtCatalog.shown(EMPTY) else plain


## How many baskets can be seen: on her head and on the ground. Always one.
## A placeholder has none drawn on its head: it counts while it is carried.
func baskets_shown() -> int:
	var on_head: bool = citizen.body_sprite.art_id != CATCH \
		and (citizen.body_sprite.is_shown() or not rules.on_ground)
	return int(on_head) + int(ground.visible)


## Her pose while she works. In a talk she turns to [param partner]; there is
## no picture of her front or back without the basket, so to the nearer side.
func update_pose(partner: Node2D) -> void:
	var look := Vector2.LEFT if AT_BASKET.has(rules.phase) else Vector2.RIGHT
	if partner != null:
		var dx: float = partner.global_position.x - citizen.global_position.x
		if absf(dx) > 1.0:
			look = Vector2(signf(dx), 0.0)
	citizen.body_sprite.update_pose(Vector2.ZERO, POSES[rules.phase], look)


## The basket on the ground, and everything drawn again.
func update_view() -> void:
	citizen.body_sprite.set_art(citizen.art())
	ground.visible = rules.on_ground and (ArtCatalog.shown(CATCH) or not citizen.body_sprite.is_shown())
	if ground.visible:
		ground.global_position = citizen.brain.waypoints[stop_index] + BASKET_AT
		_back.position.y = -LIFT * _lifted()
		_back.queue_redraw()
	_hands.queue_redraw()
	_load.queue_redraw()


## 1 at her head, 0 on the ground.
func _lifted() -> float:
	var gone: float = rules.progress() * rules.length
	match rules.phase:
		FishCatch.Phase.PUT_DOWN:
			return 1.0 - smoothstep(0.0, LIFT_TIME, gone)
		FishCatch.Phase.PICK_UP:
			return smoothstep(rules.length - LIFT_TIME, rules.length, gone)
	return 0.0


func _at_work_stop() -> bool:
	return citizen.brain.is_pausing() and citizen.brain.target_index == stop_index


func _stir_water() -> void:
	for node: Node in get_tree().get_nodes_in_group(RiverArt.GROUP):
		var river: RiverArt = node as RiverArt
		if river != null and river.visible:
			river.wakes.add_ring(citizen.global_position + Vector2(20, 2), 0.7)


# --- drawing ---

static func _picture(id: StringName, anim: StringName, index: int) -> Texture2D:
	if not ArtCatalog.shown(id):
		return null
	var frames: SpriteFrames = ArtCatalog.frames_for(id)
	return frames.get_frame_texture(anim, index) if frames.has_animation(anim) else null


static func _draw_fish(on: Node2D, kind: StringName, way: StringName, index: int, at: Vector2,
		turn: float, size: Vector2) -> void:
	var tex: Texture2D = _picture(kind, way, index)
	if tex == null:
		return
	on.draw_set_transform(at, turn, size)
	on.draw_texture(tex, -tex.get_size() / 2.0)
	on.draw_set_transform(Vector2.ZERO)


## The fish in the basket whose opening is at [param middle]. [param deep] is
## how much further apart they lie from front to back.
static func _draw_fish_in(on: Node2D, fish: Array[StringName], middle: Vector2, deep: float) -> void:
	for i: int in fish.size():
		_draw_fish(on, fish[i], &"swim_right", 1 + i % 2, middle + _place(i, fish[i], deep),
			deg_to_rad(PLACES[i % PLACES.size()].z), _lying(i, fish[i]))


static func _place(i: int, kind: StringName, deep: float) -> Vector2:
	var p: Vector4 = PLACES[i % PLACES.size()]
	return Vector2(p.x * (EEL_SPREAD if kind == FishCatch.EEL else 1.0),
		p.y * deep - 3.0 * float(i / PLACES.size()))


static func _lying(i: int, kind: StringName) -> Vector2:
	var share: float = EEL_SHARE if kind == FishCatch.EEL else 1.0
	return Vector2(-share if PLACES[i % PLACES.size()].w > 0.0 else share, share)


func _draw_hands() -> void:
	var sprite: ActorSprite = citizen.body_sprite
	if rules.in_hand == &"" or sprite.art_id != CATCH or _is_dropping():
		return
	var pose: StringName = POSES[rules.phase]
	if not HANDS.has(pose):
		return
	var side: float = -1.0 if sprite.facing == &"left" else 1.0
	var length: float = FISH[rules.in_hand][0]
	var grip: float = FISH[rules.in_hand][2 if pose == &"show" else 1]
	var turn: float = deg_to_rad(8.0)
	var index: int = 0
	if pose == &"wriggle" and not citizen.is_talking():
		var beat: float = rules.progress() * rules.length * 7.0
		index = 1 + int(beat) % 2
		turn = deg_to_rad(14.0) * sin(beat * PI)
	elif pose == &"show":
		turn = 0.0
	var hands: Vector2 = HANDS[pose]
	# It swings about her grip.
	var middle: Vector2 = hands + Vector2(0.0, (0.5 - grip) * length).rotated(turn)
	_draw_fish(_hands, rules.in_hand, &"swim_up", index, Vector2(middle.x * side, middle.y),
		turn * side, Vector2(side, 1.0))


func _is_dropping() -> bool:
	return rules.phase == FishCatch.Phase.STOW and rules.progress() > STOW_HOLD


func _draw_load() -> void:
	draw_load(_load, citizen.body_sprite, rules.basket)


## Draws [param fish] on [param on], a child of [param sprite], into the empty
## basket on its head: half of them behind the basket's front.
static func draw_load(on: Node2D, sprite: ActorSprite, fish: Array[StringName]) -> void:
	if fish.is_empty() or sprite.art_id != EMPTY or not sprite.is_shown():
		return
	var rim: Texture2D = _picture(RIM, sprite.animation, sprite.frame)
	if rim == null:
		return
	var opening: Vector2 = HEAD_OPENING[sprite.facing]
	if opening.x != 0.0 and sprite.frame % 2 == 1:
		opening.y += SIDE_STEP_DOWN
	_draw_fish_in(on, fish, opening + Vector2(0, DEEP_ON_HEAD), 1.0)
	on.draw_texture(rim, Vector2(-rim.get_width() / 2.0,
		-ArtCatalog.FEET * ArtCatalog.DETAIL))


func _draw_shadow() -> void:
	if not ArtCatalog.shown(BASKET):
		return
	ground.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.28))
	ground.draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.3))
	ground.draw_set_transform(Vector2.ZERO)


func _draw_ground() -> void:
	var whole: Texture2D = _picture(BASKET, &"idle", 0)
	if whole == null:
		# Placeholder: a brown bowl.
		_back.scale = Vector2.ONE
		_back.draw_rect(Rect2(-14, -10, 28, 10), Color(0.45, 0.31, 0.16))
		return
	_back.scale = Vector2.ONE * ArtCatalog.draw_scale(BASKET)
	var at := Vector2(-whole.get_width() / 2.0, -whole.get_height())
	_back.draw_texture(whole, at)
	var inside: Vector2 = GROUND_OPENING + Vector2(0, DEEP_ON_GROUND)
	_draw_fish_in(_back, rules.basket, inside, 1.5)
	if _is_dropping():
		var i: int = rules.basket.size()
		var share: float = inverse_lerp(STOW_HOLD, 1.0, rules.progress())
		var px: float = ArtCatalog.draw_scale(BASKET)
		var from: Vector2 = Vector2(-HANDS[&"hold"].x, HANDS[&"hold"].y) - BASKET_AT / px
		var to: Vector2 = inside + _place(i, rules.in_hand, 1.5)
		_draw_fish(_back, rules.in_hand, &"swim_right", 1 + i % 2,
			from.lerp(to, share) - Vector2(0, 8.0 * sin(share * PI)),
			lerp_angle(deg_to_rad(70.0), deg_to_rad(PLACES[i % PLACES.size()].z), share),
			_lying(i, rules.in_hand))
	_back.draw_texture(_picture(BASKET, &"front", 0), at)
