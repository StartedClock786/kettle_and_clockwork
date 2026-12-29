class_name CitizenCatch
extends Node2D
## A [Citizen] who catches fish at one stop of its round (a [RoundStop] with
## [member RoundStop.catches]): the eel lady. It ties [FishCatch] to the round
## and draws what belongs to it: the basket on the ground, the fish in her
## hands or her flying net, and the fish in the basket on her head. Looks only:
## nothing here is solid, gives anything or is saved. Whether she has a net is
## [EelLady]'s business, read when the region is loaded ([NetRack]), so nothing
## about her changes while someone watches.
##
## She sets the basket down and picks it up in 6 pictures (plan section 13): the
## one in her hands is part of them, and the one on the ground, or on the barrel
## beside her rack, stands where the last of them leaves it. So there is always
## exactly one basket, and it never slides. Her net is a picture of its own while
## she takes it out or puts it back.

const EMPTY: StringName = &"eel_seller_empty"
const CATCH: StringName = &"eel_seller_catch"
const NET: StringName = &"eel_seller_net"
## The open net alone, as it flies.
const FLYING: StringName = &"eel_net"
const BASKET: StringName = &"eel_basket"
const RIM: StringName = &"eel_seller_rim"
## Setting the basket down, the front of the basket in her hands, and she
## without it.
const SET: StringName = &"eel_seller_basket"
const SET_RIM: StringName = &"eel_seller_set_rim"
const BARE: StringName = &"eel_seller_bare"
## Her net alone, folded and hanging.
const PARTS: StringName = &"eel_net_parts"
## Where the basket stands, from her feet, as the last picture leaves it: at the
## river on the dry bank behind her. She fishes to the right and turns left to it.
const BASKET_AT := Vector2(-37, -24)
## The barrel at the rack stands this much nearer than she does, so the basket on
## it is in front of it.
const BARREL_NEARER: float = 8.0
const SET_STEPS: int = 6

const POSES: Dictionary[FishCatch.Phase, StringName] = {
	FishCatch.Phase.PUT_DOWN: &"reach", FishCatch.Phase.TAKE_NET: &"reach",
	FishCatch.Phase.PUT_NET: &"reach", FishCatch.Phase.READY: &"idle",
	FishCatch.Phase.REACH: &"dip", FishCatch.Phase.GRAB: &"snatch",
	FishCatch.Phase.HOLD: &"rise", FishCatch.Phase.WRIGGLE: &"wriggle",
	FishCatch.Phase.SHOW: &"show", FishCatch.Phase.STOW: &"hold",
	FishCatch.Phase.PICK_UP: &"reach",
}
## With the net. The basket goes down and up as without it.
const NET_POSES: Dictionary[FishCatch.Phase, StringName] = {
	FishCatch.Phase.READY: &"idle", FishCatch.Phase.REACH: &"swing",
	FishCatch.Phase.GRAB: &"throw", FishCatch.Phase.HOLD: &"pull",
	FishCatch.Phase.WRIGGLE: &"haul", FishCatch.Phase.SHOW: &"full",
	FishCatch.Phase.STOW: &"full",
}
## At the river, turned to the basket.
const AT_BASKET: Array[FishCatch.Phase] = [FishCatch.Phase.PUT_DOWN, FishCatch.Phase.TAKE_NET,
	FishCatch.Phase.STOW, FishCatch.Phase.PUT_NET, FishCatch.Phase.PICK_UP]

## The only fish small enough for a cat to carry.
const FOR_A_CAT: StringName = FishCatch.ROACH

## Where her hands are in the water, from her feet.
const DIPS := Vector2(20, -9)
## Where the net lands, from her feet: at the end of her rope.
const LANDS := Vector2(56, -2)

# Picture px from here on: 2 to a world px, from her feet, facing right.
const HANDS: Dictionary[StringName, Vector2] = {
	&"rise": Vector2(42, -70),
	&"hold": Vector2(40, -106), &"wriggle": Vector2(38, -119), &"show": Vector2(36, -140),
}
## How long each fish is as painted (FISH in eel_lady_art.py).
const LENGTH: Dictionary[StringName, float] = {
	FishCatch.EEL: 104.0, FishCatch.TROUT: 96.0, FishCatch.ROACH: 44.0,
}
## Held up, a small fish hangs lower, or her arm would hide it.
const SHOWN_LOWER: Dictionary[StringName, float] = {FishCatch.TROUT: 8.0, FishCatch.ROACH: 20.0}
## Where the net's knot is in her hands as she holds it up, and where she grips
## it in the basket, how small it still is there.
const NET_UP := Vector2(52, -131)
const NET_GRIPPED := Vector2(62, -92)
const NET_PACKED: float = 0.4
## At the rack the basket stands before her: the net comes no further out of it
## than this share, or it would hang down behind the barrel.
const NET_HALF_OUT: float = 0.5
## Where her two hands go under, the near one first, and how much water closes
## over each.
const UNDER: Dictionary[StringName, Array] = {
	&"dip": [Vector2(28, -24), Vector2(50, -30)],
	&"snatch": [Vector2(26, -28), Vector2(50, -33)],
}
const UNDER_HALF := Vector2(17, 11)
const WATER := Color(0.172, 0.232, 0.217)
## Rising, she pulls the fish out of the water: what is lower is still in it.
const WATER_LINE: float = -22.0
const SINK_ROWS: int = 8
## Where she grips a fish on its picture (GRIP_AT in eel_lady_art.py).
const GRIP := Vector2(64, 40)
## The share of STOW in which she still holds the fish, before it drops.
const STOW_HOLD: float = 0.45
## The net's way from her hands to the water (its middle), and how much of its
## size it has when it leaves them. The last share of the way it lies on the
## water and sinks.
const NET_FROM := Vector2(108, -122)
const NET_OVER := Vector2(150, -170)
const NET_SMALL: float = 0.55
const NET_SINKS: float = 0.75
## The bag of the full net she empties, facing right.
const NET_BAG := Vector2(47, -78)
## The share of STOW in which the net is still full, and the share of the rest
## that each fish takes to drop.
const NET_HOLD: float = 0.3
const NET_DROP: float = 0.55
## The middle of the opening of the basket on her head, per direction. From
## the side the basket is a little lower while she steps.
const HEAD_OPENING: Dictionary[StringName, Vector2] = {
	&"down": Vector2(0, -205), &"up": Vector2(0, -204),
	&"right": Vector2(-3.5, -207), &"left": Vector2(3.5, -207),
}
const SIDE_STEP_DOWN: float = 2.0
## The same while she sets it down, facing right (SET in eel_lady_art.py).
const SET_OPENING: Dictionary[StringName, Vector2] = {
	&"set_1": Vector2(3.4, -194.5), &"set_2": Vector2(64.4, -150.7), &"set_3": Vector2(69.6, -108.0),
	&"set_4": Vector2(67.5, -87.1), &"set_5": Vector2(74.8, -78.7),
}
## The basket's lowest point in them (SET_LOW in eel_lady_art.py).
const SET_LOW: Dictionary[StringName, float] = {
	&"set_1": -168.0, &"set_2": -124.0, &"set_3": -80.0, &"set_4": -57.0, &"set_5": -48.0,
}
## How long the hanging net is (HANGING in eel_lady_art.py).
const NET_LONG: float = 104.0
const GROUND_OPENING := Vector2(0, -36)
## How far down in the basket the fish lie, so its rim hides half of them: on
## the ground, where one looks deeper into it, and on her head.
const DEEP_ON_GROUND: float = 10.0
const DEEP_ON_HEAD: float = 2.0
## How far below the middle of the opening the folded net ends.
const NET_DEEP: float = 6.0
## How the fish lie, first to last: x, y, turned by so many degrees, flipped.
## After the last place they begin again, a little higher.
const PLACES: Array[Vector4] = [Vector4(-14, -3, 4, 1), Vector4(16, 0, -6, 0),
	Vector4(-4, 4, -3, 1), Vector4(18, 5, 8, 1), Vector4(-18, 6, -10, 0)]
## A long fish is nearly as long as the basket is wide: it lies nearer its middle,
## and bent, so none looks longer than this. Up to SHORT it lies anywhere.
const LONG_SPREAD: float = 0.35
const LONGEST: float = 83.0
const SHORT: float = 72.0

var citizen: Citizen
## The stop where the fish are.
var stop_index: int = -1
## The stops at her rack, on the way out and on the way home; none without a net.
var rack_stops: Array[int] = []
var rules := FishCatch.new()
## The basket on the ground. Not her child: it sorts by its own depth.
var ground: Node2D

## She was talked to while the net flew: it has landed meanwhile.
var _landed: bool = false
var _hands: Node2D
var _water: Node2D
var _net: Node2D
var _load: Node2D
var _back: Node2D


static func create(p_citizen: Citizen, p_stop: int, p_racks: Array[int] = []) -> CitizenCatch:
	var out := CitizenCatch.new()
	out.name = "Catch"
	out.citizen = p_citizen
	out.stop_index = p_stop
	out.rack_stops = p_racks
	out.rules.sell(out.has_rack())
	return out


## She has a net, and it has its place.
func has_rack() -> bool:
	return rack_stops.size() == 2


func _ready() -> void:
	# Children of her picture, so they share its px and its fading.
	_hands = _layer("Hands", _draw_hands)
	_hands.show_behind_parent = true  # her fingers close over the fish
	_water = _layer("Water", _draw_water)
	_net = _layer("Net", _draw_net)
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
	brain.busy = _at_work_stop() and not rules.done or _is_busy_at_rack()
	brain.errand = rack_stops[int(rules.done)] if has_rack() and rules.wants_rack() else -1


## After the brain's step: works, runs or sells.
func process_tick(delta: float) -> void:
	_look_into_the_river()
	var brain: CitizenBrain = citizen.brain
	if brain.is_scattering():
		rules.startle(Tuning.citizens)
	elif brain.is_sheltered():
		rules.sell(has_rack())
	elif _is_busy_at_rack():
		if not rules.is_working():
			rules.begin_at_rack(Tuning.citizens)
		else:
			rules.step(delta, Tuning.citizens)
	elif _at_work_stop() and not rules.done:
		if not rules.is_working():
			rules.begin(Tuning.citizens)
		else:
			var was: FishCatch.Phase = rules.phase
			rules.step(delta, Tuning.citizens)
			if rules.phase != was:
				_stir_water()
	elif brain.work_done:
		rules.done = true  # she could not get there and gave it up
	brain.work_done = rules.done


## Tells the rules which fish there are, and where she reaches for them.
func _look_into_the_river() -> void:
	if rules.river == null:
		var art: RiverArt = _river()
		rules.river = art.fish if art != null else null
	rules.bait = citizen.brain.waypoints[stop_index] + (LANDS if rules.net else DIPS)
	rules.heroes.clear()
	for p: Node2D in citizen._players():
		rules.heroes.append(p.global_position)


func _river() -> RiverArt:
	var region: Region = Region.of(citizen)
	for node: Node in get_tree().get_nodes_in_group(RiverArt.GROUP):
		if node is RiverArt and region != null and region.is_ancestor_of(node):
			return node as RiverArt
	return null


## At her rack, with something to do there.
func _is_busy_at_rack() -> bool:
	return citizen.brain.is_pausing() and rack_stops.has(citizen.brain.target_index) \
		and (rules.is_working() or rules.wants_rack())


## She was frightened between two ticks.
func startle() -> void:
	rules.startle(Tuning.citizens)


## A cat could take a fish now: the basket stands on the bank with a small one
## in it, and she is busy with the river.
func can_be_robbed() -> bool:
	return rules.on_ground and rules.is_working() and not AT_BASKET.has(rules.phase) \
		and rules.basket.has(FOR_A_CAT)


## Where the basket stands while it is not with her: on the bank, or on the barrel
## beside her rack.
func basket_spot() -> Vector2:
	if rules.at_rack:
		return citizen.brain.waypoints[citizen.brain.target_index] + BASKET_AT * Vector2(-1.0, 1.0)
	return citizen.brain.waypoints[stop_index] + BASKET_AT


## Takes that fish out of her basket. Returns how big it is for its kind, or 0.
func rob() -> float:
	return rules.lose(FOR_A_CAT) if can_be_robbed() else 0.0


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
	rules.leave_river()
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
	if has_rack() == (trip.rules.net_at == FishCatch.Net.NOWHERE):
		return  # she has moved up meanwhile: her round is another one now
	rules = trip.rules
	_tell_rack()
	citizen.global_position = trip.at
	citizen.brain.resume(trip.target, trip.pausing, trip.pause_left)
	citizen.body_sprite.look_along(ActorSprite.DIRECTIONS[trip.facing])


## The sheet she is drawn from now. Without the new sheets she carries the old
## basket of eels, as before.
func art(plain: StringName) -> StringName:
	if rules.on_ground and ArtCatalog.shown(CATCH):
		if _turns_freely():
			return BARE
		if rules.phase in [FishCatch.Phase.PUT_DOWN, FishCatch.Phase.PICK_UP]:
			return SET if ArtCatalog.shown(SET) else CATCH
		if rules.phase in [FishCatch.Phase.TAKE_NET, FishCatch.Phase.PUT_NET]:
			return BARE if ArtCatalog.shown(BARE) else CATCH
		return NET if _nets() else CATCH
	return EMPTY if ArtCatalog.shown(EMPTY) else plain


## True while she is drawn from the sheet with the net. Without that sheet she
## goes through the motions with her hands.
func _nets() -> bool:
	return rules.net and NET_POSES.has(rules.phase) and ArtCatalog.shown(NET)


## True when she is drawn without a basket on her head.
func is_bareheaded() -> bool:
	return citizen.body_sprite.art_id in [CATCH, NET, SET, BARE]


## Which of the 6 pictures of setting the basket down she shows, 0 to 5;
## backwards when she picks it up. -1 at any other time.
func set_step() -> int:
	var i: int = mini(int(rules.progress() * SET_STEPS), SET_STEPS - 1)
	match rules.phase:
		FishCatch.Phase.PUT_DOWN:
			return i
		FishCatch.Phase.PICK_UP:
			return SET_STEPS - 1 - i
	return -1


## The basket is in her hands: neither on her head nor on the ground. Without
## the pictures for it, it is on the ground already.
func is_basket_in_hands() -> bool:
	var i: int = set_step()
	return i >= 0 and i < SET_STEPS - 1 and ArtCatalog.shown(CATCH) and ArtCatalog.shown(SET)


## In a talk she can turn all four ways while her hands are empty and the basket
## stands.
func _turns_freely() -> bool:
	return citizen.is_talking() and ArtCatalog.shown(BARE) and not is_basket_in_hands() \
		and rules.in_hand == &"" and rules.net_at != FishCatch.Net.HANDS


## How many baskets can be seen: on her head, in her hands and on the ground.
## Always one.
## A placeholder has none drawn on its head: it counts while it is carried.
func baskets_shown() -> int:
	var on_head: bool = not is_bareheaded() \
		and (citizen.body_sprite.is_shown() or not rules.on_ground)
	var in_hands: bool = citizen.body_sprite.is_shown() and is_basket_in_hands()
	return int(on_head) + int(in_hands) + int(ground.visible)


## How many nets can be seen or are in the basket: on the rack, folded, and in
## her hands. One, once she has it.
func nets_shown() -> int:
	var rack: NetRack = _rack()
	return int(rack != null and rack.net_hangs) + int(rules.net_at == FishCatch.Net.BASKET) \
		+ int(rules.net_at == FishCatch.Net.HANDS)


## Where she looks at her work. At the river the basket is on her left, at the
## rack on her right, and the rack behind her on the left.
func _work_side() -> Vector2:
	if rules.at_rack:
		return Vector2.LEFT if rules.is_net_on_rack_side() else Vector2.RIGHT
	return Vector2.LEFT if AT_BASKET.has(rules.phase) else Vector2.RIGHT


## Her pose while she works. In a talk she turns to [param partner]: all four
## ways with empty hands, to the nearer side with something in them, and not at
## all with the basket.
func update_pose(partner: Node2D) -> void:
	if partner != null and citizen.body_sprite.art_id == BARE and _turns_freely():
		_landed = false
		citizen.body_sprite.look_along(partner.global_position - citizen.global_position)
		return
	var look: Vector2 = _work_side()
	if partner != null and not is_basket_in_hands():
		var dx: float = partner.global_position.x - citizen.global_position.x
		if absf(dx) > 1.0:
			look = Vector2(signf(dx), 0.0)
	if rules.phase != FishCatch.Phase.GRAB:
		_landed = false
	elif partner != null:
		_landed = true
	citizen.body_sprite.update_pose(Vector2.ZERO, pose(), look)


func pose() -> StringName:
	match citizen.body_sprite.art_id:
		SET:
			return StringName("set_%d" % (set_step() + 1))
		BARE:
			return &"lift" if rules.is_net_on_rack_side() or rules.net_at == FishCatch.Net.HANDS else &"grip"
	if not _nets():
		return POSES[rules.phase]
	if _landed:
		return &"pull"
	if rules.phase == FishCatch.Phase.STOW and rules.progress() > NET_HOLD:
		return &"idle"  # empty again, over the basket
	return NET_POSES[rules.phase]


## The basket on the ground, and everything drawn again.
func update_view() -> void:
	citizen.body_sprite.set_art(citizen.art())
	ground.visible = rules.on_ground and (ArtCatalog.shown(CATCH) or not citizen.body_sprite.is_shown()) \
		and not is_basket_in_hands()
	if ground.visible:
		ground.global_position = basket_spot()
		_back.position.y = 0.0
		if rules.at_rack:
			# On the barrel: sorted just before it, as high as it is.
			ground.position.y += BARREL_NEARER + 1.0 - BASKET_AT.y
			_back.position.y = BASKET_AT.y - BARREL_NEARER - 1.0
		ground.queue_redraw()
		_back.queue_redraw()
	_tell_rack()
	_hands.queue_redraw()
	_water.queue_redraw()
	_net.queue_redraw()
	_load.queue_redraw()


func _tell_rack() -> void:
	var rack: NetRack = _rack()
	if rack != null:
		rack.net_hangs = rules.net_at == FishCatch.Net.RACK


func _rack() -> NetRack:
	if not has_rack() or not is_inside_tree():
		return null
	var region: Region = Region.of(citizen)
	for node: Node in get_tree().get_nodes_in_group(NetRack.GROUP):
		if region != null and region.is_ancestor_of(node):
			return node as NetRack
	return null


func _at_work_stop() -> bool:
	return citizen.brain.is_pausing() and citizen.brain.target_index == stop_index


## Rings in the water, as [member FishCatch.phase] begins.
func _stir_water() -> void:
	var at: Vector2 = DIPS
	var size: float = 0.7
	var drops: int = 0
	if rules.net:
		match rules.phase:
			FishCatch.Phase.HOLD:
				at = LANDS
				size = 1.0
			FishCatch.Phase.WRIGGLE:
				at = LANDS
			_:
				return
	else:
		match rules.phase:
			FishCatch.Phase.REACH:
				size = 0.45
			FishCatch.Phase.GRAB:
				size = 1.0
				drops = 9
			FishCatch.Phase.HOLD:
				drops = 6
			_:
				return
	var river: RiverArt = _river()
	if river == null:
		return
	if rules.net or rules.phase == FishCatch.Phase.GRAB:
		river.fish.scare(citizen.global_position + at, 80.0)
	if river.visible:
		river.wakes.add_ring(citizen.global_position + at, size)
		if drops > 0:
			river.wakes.splash_at(citizen.get_instance_id(), citizen.global_position + at, drops)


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
static func _draw_fish_in(on: Node2D, fish: Array[StringName], sizes: Array[float], middle: Vector2,
		deep: float) -> void:
	for i: int in fish.size():
		_draw_fish(on, fish[i], &"swim_right", 1 + i % 2, middle + _place(i, fish[i], sizes[i], deep),
			deg_to_rad(PLACES[i % PLACES.size()].z), _lying(i, fish[i], sizes[i]))


static func _place(i: int, kind: StringName, size: float, deep: float) -> Vector2:
	var p: Vector4 = PLACES[i % PLACES.size()]
	var long: float = clampf(inverse_lerp(SHORT, LONGEST, LENGTH[kind] * size), 0.0, 1.0)
	return Vector2(p.x * lerpf(1.0, LONG_SPREAD, long), p.y * deep - 3.0 * float(i / PLACES.size()))


static func _lying(i: int, kind: StringName, size: float) -> Vector2:
	var share: float = minf(size, LONGEST / LENGTH[kind])
	return Vector2(-share if PLACES[i % PLACES.size()].w > 0.0 else share, share)


## The net folded, in the basket whose opening is at [param middle].
static func _draw_folded(on: Node2D, middle: Vector2) -> void:
	var tex: Texture2D = _picture(PARTS, &"folded", 0)
	if tex != null:
		on.draw_texture(tex, middle + Vector2(-tex.get_width() / 2.0, NET_DEEP - tex.get_height()))


## The net hanging from its knot at [param at]; [param open] is how much of its
## length it has, below 1 while it comes out of the basket.
static func draw_hanging(on: Node2D, at: Vector2, side: float, open: float) -> void:
	var tex: Texture2D = _picture(PARTS, &"hanging", 0)
	if tex == null:
		return
	on.draw_set_transform(at, 0.0, Vector2(side, open))
	on.draw_texture(tex, Vector2(-tex.get_width() / 2.0, NET_LONG - tex.get_height()))
	on.draw_set_transform(Vector2.ZERO)


## In her hands, on its way between them and the rack or the basket.
func _draw_net_in_hands() -> void:
	var sprite: ActorSprite = citizen.body_sprite
	if sprite.art_id != BARE or rules.net_at != FishCatch.Net.HANDS:
		return
	var up: float = smoothstep(FishCatch.GRIPPED, FishCatch.LET_GO, rules.progress())
	if rules.phase == FishCatch.Phase.PUT_NET:
		up = 1.0 - up
	var side: float = -1.0 if sprite.facing == &"left" else 1.0
	var from: Vector2 = NET_GRIPPED
	var rack: NetRack = _rack()
	if rules.is_net_on_rack_side() and rack != null:
		from = (rack.global_position + NetRack.HOOK - citizen.global_position) \
			/ ArtCatalog.draw_scale(PARTS) * Vector2(side, 1.0)
	var at: Vector2 = from.lerp(NET_UP, up)
	draw_hanging(_hands, Vector2(at.x * side, at.y), side,
		1.0 if rules.is_net_on_rack_side() else lerpf(NET_PACKED, NET_HALF_OUT if rules.at_rack else 1.0, up))


func _draw_hands() -> void:
	_draw_net_in_hands()
	var sprite: ActorSprite = citizen.body_sprite
	if rules.in_hand == &"" or sprite.art_id != CATCH or _is_dropping():
		return
	var pose: StringName = POSES[rules.phase]
	if not HANDS.has(pose):
		return
	var tex: Texture2D = _picture(rules.in_hand, &"held", _struggle(pose))
	if tex == null:
		return
	var side: float = -1.0 if sprite.facing == &"left" else 1.0
	var hands: Vector2 = HANDS[pose]
	if pose == &"show":
		hands.y += SHOWN_LOWER.get(rules.in_hand, 0.0)
	var size: Vector2 = tex.get_size()
	if pose == &"rise":
		size.y = clampf((WATER_LINE - hands.y) / rules.hand_size + GRIP.y, 0.0, size.y)
	# It swings about her grip.
	_hands.draw_set_transform(Vector2(hands.x * side, hands.y), _swing(pose) * side,
		Vector2(side, 1.0) * rules.hand_size)
	_hands.draw_texture_rect_region(tex, Rect2(-GRIP, size), Rect2(Vector2.ZERO, size))
	# Under the surface it fades from sight.
	for i: int in SINK_ROWS if pose == &"rise" else 0:
		var row := Rect2(0.0, size.y + 2.0 * i, size.x, 2.0)
		_hands.draw_texture_rect_region(tex, Rect2(row.position - GRIP, row.size), row,
			Color(0.6, 0.8, 0.78, 0.75 * (1.0 - float(i) / SINK_ROWS)))
	_hands.draw_set_transform(Vector2.ZERO)


## The fish fights while she pulls it out and holds on; then it hangs still.
func _struggle(pose: StringName) -> int:
	if citizen.is_talking() or not pose in [&"rise", &"wriggle"]:
		return 0
	return 1 + int(rules.progress() * rules.length * 6.0) % 2


func _swing(pose: StringName) -> float:
	if citizen.is_talking() or pose == &"rise":
		return 0.0
	var time: float = rules.progress() * rules.length
	if pose == &"wriggle":
		return deg_to_rad(9.0) * sin(time * 6.0 * PI)
	# Held up, it swings out.
	return deg_to_rad(6.0) * sin(time * 5.0) * exp(-time * 2.5) if pose == &"show" else 0.0


## The river closes over her hands while she feels for the fish.
func _draw_water() -> void:
	var sprite: ActorSprite = citizen.body_sprite
	if sprite.art_id != CATCH:
		return
	var side: float = -1.0 if sprite.facing == &"left" else 1.0
	if sprite.animation == &"rise" and rules.in_hand == FishCatch.EEL:
		_draw_light(Vector2((HANDS[&"rise"].x + 6.0) * side, WATER_LINE))  # it is not out yet
	if not UNDER.has(sprite.animation):
		return
	for hand: Vector2 in UNDER[sprite.animation]:
		var at := Vector2(hand.x * side, hand.y)
		_draw_pool(at)
		_draw_light(at + Vector2(0, -5))


## The line of light where something comes out of the water, in front of it.
func _draw_light(at: Vector2) -> void:
	var line := PackedVector2Array()
	var light := PackedColorArray()
	for i: int in 13:
		line.append(at + Vector2.from_angle(PI * i / 12.0) * Vector2(15.0, 5.0))
		light.append(Color(RiverSplash.FOAM, 0.38 * sin(PI * i / 12.0)))
	_water.draw_polyline_colors(line, light, 1.4, true)


## Water that is thick in the middle and gone at its rim.
func _draw_pool(at: Vector2) -> void:
	const N: int = 20
	for i: int in N:
		var a: Vector2 = Vector2.from_angle(TAU * i / N) * UNDER_HALF
		var b: Vector2 = Vector2.from_angle(TAU * (i + 1) / N) * UNDER_HALF
		var full := Color(WATER, 0.92)
		var none := Color(WATER, 0.0)
		_water.draw_primitive(PackedVector2Array([at, at + a * 0.55, at + b * 0.55]),
			PackedColorArray([full, full, full]), PackedVector2Array())
		_water.draw_primitive(PackedVector2Array([at + a * 0.55, at + a, at + b]),
			PackedColorArray([full, none, none]), PackedVector2Array())
		_water.draw_primitive(PackedVector2Array([at + a * 0.55, at + b, at + b * 0.55]),
			PackedColorArray([full, none, full]), PackedVector2Array())


## The net in the air: it opens as it flies in a bow, then lies on the water and
## sinks.
func _draw_net() -> void:
	if not _nets() or rules.phase != FishCatch.Phase.GRAB or _landed:
		return
	var tex: Texture2D = _picture(FLYING, &"idle", 0)
	if tex == null:
		return
	var side: float = -1.0 if citizen.body_sprite.facing == &"left" else 1.0
	var way: float = minf(rules.progress() / NET_SINKS, 1.0)
	var sunk: float = maxf(rules.progress() - NET_SINKS, 0.0) / (1.0 - NET_SINKS)
	var to: Vector2 = LANDS / ArtCatalog.draw_scale(FLYING)
	var at: Vector2 = NET_FROM.lerp(NET_OVER, way).lerp(NET_OVER.lerp(to, way), way)
	var grown: float = lerpf(NET_SMALL, 1.0, minf(way * 1.6, 1.0))
	var flat: float = lerpf(1.0, 0.4, smoothstep(0.55, 1.0, way))
	_net.draw_set_transform(Vector2(at.x * side, at.y), deg_to_rad(40.0) * way * side,
		Vector2(grown * side, grown * flat))
	_net.draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, 1.0 - sunk))
	_net.draw_set_transform(Vector2.ZERO)


func _is_dropping() -> bool:
	return rules.phase == FishCatch.Phase.STOW and rules.progress() > STOW_HOLD


func _draw_load() -> void:
	draw_load(_load, citizen.body_sprite, rules.basket, rules.basket_sizes,
		rules.net_at == FishCatch.Net.BASKET)


## Draws [param fish] on [param on], a child of [param sprite], into the empty
## basket on its head or in its hands: half of them behind the basket's front,
## and behind them the net, folded, if it is in there ([param net_too]).
static func draw_load(on: Node2D, sprite: ActorSprite, fish: Array[StringName],
		sizes: Array[float], net_too: bool = false) -> void:
	if fish.is_empty() and not net_too or not sprite.is_shown():
		return
	var rim: Texture2D
	var opening: Vector2
	var side: float = 1.0
	var foot: float = 0.0  # where the strip with the front ends
	var low: float = 0.0  # 0 on her head, 1 on the ground
	if sprite.art_id == EMPTY:
		rim = _picture(RIM, sprite.animation, sprite.frame)
		foot = ArtCatalog.DETAIL * (ArtCatalog.FRAME_HEIGHT - ArtCatalog.FEET)
		opening = HEAD_OPENING[sprite.facing]
		if opening.x != 0.0 and sprite.frame % 2 == 1:
			opening.y += SIDE_STEP_DOWN
	elif sprite.art_id == SET and SET_OPENING.has(sprite.animation):
		rim = _picture(SET_RIM, sprite.animation, 0)
		side = -1.0 if sprite.flip_h else 1.0
		opening = SET_OPENING[sprite.animation] * Vector2(side, 1.0)
		foot = SET_LOW[sprite.animation]
		low = SET_OPENING.keys().find(sprite.animation) / float(SET_STEPS - 1)
	if rim == null:
		return
	opening.y += lerpf(DEEP_ON_HEAD, DEEP_ON_GROUND, low)
	if net_too:
		_draw_folded(on, opening)
	_draw_fish_in(on, fish, sizes, opening, lerpf(1.0, 1.5, low))
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2(side, 1.0))
	on.draw_texture(rim, Vector2(-rim.get_width() / 2.0, foot - rim.get_height()))
	on.draw_set_transform(Vector2.ZERO)


func _draw_shadow() -> void:
	if not ArtCatalog.shown(BASKET) or rules.at_rack:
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
	if rules.net_at == FishCatch.Net.BASKET:
		_draw_folded(_back, inside)
	_draw_fish_in(_back, rules.basket, rules.basket_sizes, inside, 1.5)
	if rules.in_hand != &"" and _is_dropping():
		_draw_dropping(rules.basket.size(), rules.in_hand, rules.hand_size, HANDS[&"hold"], inside,
			inverse_lerp(STOW_HOLD, 1.0, rules.progress()))
	elif rules.phase == FishCatch.Phase.STOW and rules.progress() > NET_HOLD:
		# Out of the net one after the other.
		var gone: float = inverse_lerp(NET_HOLD, 1.0, rules.progress())
		var apart: float = (1.0 - NET_DROP) / maxi(rules.in_net.size() - 1, 1)
		for i: int in rules.in_net.size():
			var share: float = (gone - apart * i) / NET_DROP
			if share > 0.0:
				_draw_dropping(rules.basket.size() + i, rules.in_net[i], rules.net_sizes[i], NET_BAG,
					inside, minf(share, 1.0))
	_back.draw_texture(_picture(BASKET, &"front", 0), at)


## The basket with [param fish] in it, standing at the origin of [param on]
## (picture px), as in her shop.
static func draw_basket(on: Node2D, fish: Array[StringName], sizes: Array[float]) -> void:
	var whole: Texture2D = _picture(BASKET, &"idle", 0)
	if whole == null:
		return
	var at := Vector2(-whole.get_width() / 2.0, -whole.get_height())
	on.draw_texture(whole, at)
	_draw_fish_in(on, fish, sizes, GROUND_OPENING + Vector2(0, DEEP_ON_GROUND), 1.5)
	on.draw_texture(_picture(BASKET, &"front", 0), at)


## The fish that will lie [param i]-th in the basket, [param share] of its way
## from [param held] (from her feet, as if she faced right) into it.
func _draw_dropping(i: int, kind: StringName, size: float, held: Vector2, inside: Vector2,
		share: float) -> void:
	var from: Vector2 = Vector2(-held.x, held.y) - BASKET_AT / ArtCatalog.draw_scale(BASKET)
	_draw_fish(_back, kind, &"swim_right", 1 + i % 2,
		from.lerp(inside + _place(i, kind, size, 1.5), share) - Vector2(0, 8.0 * sin(share * PI)),
		lerp_angle(deg_to_rad(80.0 * -signf(_lying(i, kind, size).x)),
			deg_to_rad(PLACES[i % PLACES.size()].z), share),
		_lying(i, kind, size))
