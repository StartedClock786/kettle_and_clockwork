class_name CounterBell
extends Node2D
## The bell on the Eel-Monger's counter (user, 28 Dec 2026). When the player
## saw her out in the city ([CatchTrip]), nobody stands behind the counter:
## Interact rings, and about 3 seconds later she has come in by the door and
## walked behind it, the basket with her real catch on her head. She sets it down
## on the barrel there, and then she can be talked to. So the shop is never
## closed, and she is never in two places.
##
## Once she has come in she is home: her trip is over, and outside her day
## begins anew. If nobody rings, she goes on out there where she was.
## A child of her [ShopKeeper]. Time is fed through [method tick].

enum State { OUT, CALLED, COMING, SETTING, HERE }

## Seconds from the ring until she is in the door.
const ANSWER_TIME: float = 0.9
## Her way from the door, from the counter's own spot (px), and her speed on it.
const WAY: Array[Vector2] = [Vector2(-96, 100), Vector2(-96, -1), Vector2(0, -1)]
const SPEED: float = 94.0
const FADE_TIME: float = 0.3
const RING_TIME: float = 0.8
const RING_TEXT: String = "DING!"
## Said in the door. A draft by Claude, open to veto.
const COMING_LINE: String = "Coming, coming!"
## The bell on the counter, from the keeper's spot.
const BELL_AT := Vector2(24, 6)
const BRASS := Color(0.85, 0.66, 0.25)
const BRASS_DARK := Color(0.45, 0.31, 0.1)

var keeper: ShopKeeper
var trip: CatchTrip = null
var state: State = State.HERE
## She, on her way from the door to the counter; null otherwise.
var walker: Node2D = null

var _wait: float = 0.0
var _ringing: float = 0.0
var _leg: int = 0
var _sprite: ActorSprite
var _load: Node2D


static func create(p_keeper: ShopKeeper, p_trip: CatchTrip) -> CounterBell:
	var out := CounterBell.new()
	out.name = "CounterBell"
	out.keeper = p_keeper
	out.trip = p_trip
	out.state = State.OUT if p_trip != null else State.HERE
	return out


## Nobody is behind the counter.
func is_out() -> bool:
	return state != State.HERE


## Only the first ring counts.
func ring() -> void:
	if state != State.OUT:
		return
	state = State.CALLED
	_wait = ANSWER_TIME
	_ringing = RING_TIME
	keeper.get_parent().add_child(WorldStamp.create(RING_TEXT,
		keeper.position + Vector2(0, -keeper.mark_height(40.0, 8.0)), RING_TIME, BRASS))


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _ringing > 0.0:
		_ringing -= delta
		queue_redraw()
	match state:
		State.CALLED:
			_wait -= delta
			if _wait <= 0.0:
				_come_in()
		State.COMING:
			_walk(delta)
		State.SETTING:
			_set_down(delta)


func _come_in() -> void:
	state = State.COMING
	keeper.came_home()
	walker = Node2D.new()
	walker.name = "EelLady"
	walker.position = keeper.position + WAY[0]
	walker.modulate.a = 0.0
	_sprite = ActorSprite.new()
	walker.add_child(_sprite)
	_sprite.set_art(art())
	_load = add_load(_sprite, trip.rules.basket, trip.rules.basket_sizes)
	walker.draw.connect(_draw_shadow.bind(walker))
	keeper.get_parent().add_child(walker)
	var bubble := SpeechBubble.new()
	walker.add_child(bubble)
	bubble.position = Vector2(0, -ArtCatalog.mark_height(_sprite.art_id, 38.0, 16.0))
	bubble.say(COMING_LINE, 1.6)
	_leg = 1


func _walk(delta: float) -> void:
	var from: Vector2 = walker.position
	var left: float = SPEED * delta
	while left > 0.0 and _leg < WAY.size():
		var goal: Vector2 = keeper.position + WAY[_leg]
		var step: float = minf(left, walker.position.distance_to(goal))
		walker.position = walker.position.move_toward(goal, step)
		left -= step
		if walker.position.is_equal_approx(goal):
			_leg += 1
	walker.modulate.a = move_toward(walker.modulate.a, 1.0, delta / FADE_TIME)
	if delta > 0.0:
		_sprite.update_pose((walker.position - from) / delta)
	if _leg >= WAY.size() - 1:
		# Behind the counter she stands a little lower, as keepers do.
		var gone: float = 1.0 - (keeper.position.x - walker.position.x) / -WAY[1].x
		_sprite.position.y = ShopKeeper.BEHIND_COUNTER * clampf(gone, 0.0, 1.0)
	if _leg < WAY.size():
		return
	if keeper.basket == null:
		_arrive(art())
		return
	state = State.SETTING
	_wait = FishCatch.TIMES[FishCatch.Phase.PUT_DOWN]
	_sprite.set_art(CitizenCatch.SET)
	_set_down(0.0)


## The same 6 pictures as at the river; after the fifth the basket stands on the
## barrel.
func _set_down(delta: float) -> void:
	_wait -= delta
	var gone: float = 1.0 - _wait / FishCatch.TIMES[FishCatch.Phase.PUT_DOWN]
	var i: int = clampi(int(gone * CitizenCatch.SET_STEPS), 0, CitizenCatch.SET_STEPS - 1)
	_sprite.update_pose(Vector2.ZERO, StringName("set_%d" % (i + 1)), Vector2.LEFT)
	if i == CitizenCatch.SET_STEPS - 1 and not keeper.basket.visible:
		keeper.show_basket(trip.rules.basket, trip.rules.basket_sizes)
	if _wait <= 0.0:
		_arrive(CitizenCatch.BARE)


func _arrive(as_art: StringName) -> void:
	state = State.HERE
	walker.queue_free()
	walker = null
	keeper.arrive(as_art, trip.rules.basket, trip.rules.basket_sizes)


## Her sheet with the empty basket, for the real catch to lie in; without it
## the old one, full of eels.
func art() -> StringName:
	return CitizenCatch.EMPTY if ArtCatalog.shown(CitizenCatch.EMPTY) else keeper.painted_as


## Draws [param fish] in the basket on the head of [param sprite], from now on.
static func add_load(sprite: ActorSprite, fish: Array[StringName], sizes: Array[float]) -> Node2D:
	var node := Node2D.new()
	node.name = "Load"
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.draw.connect(func() -> void: CitizenCatch.draw_load(node, sprite, fish, sizes))
	sprite.frame_changed.connect(node.queue_redraw)
	sprite.animation_changed.connect(node.queue_redraw)
	sprite.add_child(node)
	return node


static func _draw_shadow(on: Node2D) -> void:
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.33))
	on.draw_circle(Vector2.ZERO, 18.0, Color(0, 0, 0, 0.3))
	on.draw_set_transform(Vector2.ZERO)


## A small brass counter bell; it shakes while it rings.
func _draw() -> void:
	var shake: float = sin(_ringing * 70.0) * 1.2 * clampf(_ringing / RING_TIME, 0.0, 1.0)
	var at: Vector2 = BELL_AT + Vector2(shake, 0)
	draw_rect(Rect2(BELL_AT + Vector2(-7, -2), Vector2(14, 3)), BRASS_DARK)
	var dome := PackedVector2Array()
	for i: int in 13:
		dome.append(at + Vector2(-cos(PI * i / 12.0) * 6.0, -sin(PI * i / 12.0) * 7.0 - 2.0))
	draw_colored_polygon(dome, BRASS)
	draw_polyline(dome, BRASS_DARK, 1.0, true)
	draw_line(at + Vector2(-3, -6.5), at + Vector2(-1, -8), Color(1.0, 0.92, 0.65), 1.2, true)
	draw_circle(at + Vector2(0, -10), 1.6, BRASS_DARK)
