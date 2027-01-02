class_name FunicularArt
extends ShortcutArt
## The Grand Funicular's pictures (Slice 5 plan section 4.6), made by its
## [TravelShortcut]: the red car, the track high on its trestles from station to
## station, a stop block at both ends of it, and the barrier of the closed lower
## station. Looks only: the ride,
## its path and its time are the shortcut's, and nothing here is solid.
##
## The path is a line on the ground. The track lies [method lift_at] over it:
## on the ground at both ends, [constant HEIGHT] on the trestles. Where it is
## high it is drawn over everyone who walks below, and goes see-through there
## while a hero or an awake enemy does.
##
## A car waits at every end that can be used, because no screen shows both;
## each ride takes a car of its own. The rider sits inside, so the hero is
## hidden and the camera looks up at the car. Without the pictures, or with the
## F1 Placeholders switch on, the shortcut's plain drawing shows as before.

const CAR: StringName = &"funicular_car"
const TRESTLE: StringName = &"funicular_trestle"
const BARRIER: StringName = &"funicular_barrier"
const STOP: StringName = &"funicular_stop"
const TRACK: String = "res://assets/tiles/funicular_track.png"
## The trestle's upper edge over its ground line, in world px.
const HEIGHT: float = 155.0
## The painted piece of track that repeats, in world px.
const TRACK_SIZE := Vector2(107.0, 145.0)
## The track lies flat this far from each end, then climbs this far.
const FLAT: float = 40.0
const TOP_CLIMB: float = 380.0
const BOTTOM_CLIMB: float = 250.0
## The rails begin this far behind the top end, so that their end shows over the
## waiting car, and stop this far before the
## bottom one.
const TRACK_BEHIND: float = 205.0
const TRACK_SHORT: float = 14.0
## The car stops this far behind an end, so that a hero stands in front of it.
const CAR_BEHIND: float = 30.0
## The barrier stands behind the lower stop block, its board clear over it.
const BARRIER_BEHIND: float = 50.0
## The stop blocks stand this far behind the ends: the lower one before the car
## and behind a hero at the end, the upper one behind the car.
const BOTTOM_STOP_BEHIND: float = 5.0
const TOP_STOP_BEHIND: float = 200.0
const STOP_SHADE := Color(0.03, 0.03, 0.05, 0.3)
## Track higher than this passes over people.
const OVER_PEOPLE: float = 48.0
## A car higher than this is drawn over the high track.
const CAR_OVER: float = 24.0
const STEP: float = 16.0
const HIGH_Z: int = 4
const CAR_Z: int = 5
const SHADE := Color(0.03, 0.03, 0.05, 0.16)
## This near the track's middle, someone is under it.
const UNDER: float = 76.0
const FIGURE_HEIGHT: float = 90.0
const LABEL_HEIGHT: float = 184.0
## The upper station's label hangs over the stop block, not the car.
const TOP_LABEL_HEIGHT: float = 216.0
const LABEL_COLOR := Color(0.95, 0.85, 0.6)
const CLOSED_COLOR := Color(0.95, 0.85, 0.7)

var top_car: ArtProp
var bottom_car: ArtProp
var barrier: ArtProp
var top_stop: ArtProp
var bottom_stop: ArtProp
var trestles: Array[ArtProp] = []
## The stretches of high track, from top to bottom, and the ground (y from, y to)
## under each.
var spans: Array[Node2D] = []
var span_ground: PackedVector2Array = PackedVector2Array()
## Ride -> its car.
var ride_cars: Dictionary[ShortcutRide, ArtProp] = {}

var _seen: int = -1
var _track: Texture2D
var _points: PackedVector2Array = PackedVector2Array()
var _flat: Array[Node2D] = []


func _ready() -> void:
	y_sort_enabled = true
	global_position = Vector2.ZERO
	_points = shortcut.path.points
	_make_track()
	for y: float in shortcut.trestles:
		var trestle: ArtProp = _prop(TRESTLE, Vector2(x_at(y), y))
		trestle.fades = true
		trestles.append(trestle)
	top_car = _prop(CAR, shortcut.top_position() - Vector2(0, CAR_BEHIND))
	bottom_car = _prop(CAR, shortcut.bottom_position() - Vector2(0, CAR_BEHIND))
	barrier = _prop(BARRIER, shortcut.bottom_position() - Vector2(0, BARRIER_BEHIND))
	var behind: float = shortcut.top_position().y - TOP_STOP_BEHIND
	top_stop = _stop(Vector2(x_at(behind), behind), &"front")
	bottom_stop = _stop(shortcut.bottom_position() - Vector2(0, BOTTOM_STOP_BEHIND), &"idle")
	refresh()


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		refresh()
	_show_waiting_cars()
	update_fade()


## True while the pictures replace the placeholder.
func is_painted() -> bool:
	return _track != null and ArtCatalog.shown(CAR)


func refresh() -> void:
	_seen = ArtCatalog.revision
	_track = null
	if not ArtCatalog.placeholders and ResourceLoader.exists(TRACK, "Texture2D"):
		_track = load(TRACK) as Texture2D
	visible = is_painted()
	for piece: Node2D in _flat + spans:
		piece.queue_redraw()
	shortcut.queue_redraw()
	shortcut.top_end.queue_redraw()
	shortcut.bottom_end.queue_redraw()
	_show_waiting_cars()


# --- where things are ---

## The track's middle over the ground at [param y].
func x_at(y: float) -> float:
	for i: int in range(1, _points.size()):
		if y <= _points[i].y:
			# Also behind the top end, in the same line.
			var share: float = inverse_lerp(_points[i - 1].y, _points[i].y, y)
			return lerpf(_points[i - 1].x, _points[i].x, share)
	return _points[_points.size() - 1].x


## How high the track is over the ground at [param y].
func lift_at(y: float) -> float:
	var top: float = _points[0].y + FLAT
	var bottom: float = _points[_points.size() - 1].y - FLAT
	return HEIGHT * minf(smoothstep(top, top + TOP_CLIMB, y),
		1.0 - smoothstep(bottom - BOTTOM_CLIMB, bottom, y))


# --- rides ---

## Puts the car of [param ride] where its rider is, hides the rider and points
## the camera at the car. Called whenever the ride moves the rig.
func show_ride(ride: ShortcutRide) -> void:
	if not ride_cars.has(ride):
		ride_cars[ride] = _prop(CAR, Vector2.ZERO)
		ride.tree_exiting.connect(end_ride.bind(ride))
		_show_waiting_cars()
	var car: ArtProp = ride_cars[ride]
	var y: float = ride.player.global_position.y - CAR_BEHIND
	car.position = Vector2(x_at(y), y)
	var lift: float = lift_at(car.position.y)
	car.picture.position.y = -lift
	car.z_index = CAR_Z if lift > CAR_OVER else 0
	ride.player.visible = not is_painted()
	_look_up(ride.player, lift if is_painted() else 0.0)


## The rider gets out and the ride's car is taken away: the waiting one stands
## in the same place.
func end_ride(ride: ShortcutRide) -> void:
	if not ride_cars.has(ride):
		return
	ride_cars[ride].queue_free()
	ride_cars.erase(ride)
	if is_instance_valid(ride.player):
		ride.player.visible = true
		_look_up(ride.player, 0.0)
	_show_waiting_cars(ride)


func _look_up(player: Player, lift: float) -> void:
	var camera: Camera2D = player.get_node_or_null(^"Camera2D") as Camera2D
	if camera != null:
		camera.offset.y = -lift


## A car waits at both ends of an open funicular, at the top one of a closed
## one, and at neither while somebody rides ([param ended] not counted).
func _show_waiting_cars(ended: ShortcutRide = null) -> void:
	var riding: bool = false
	for ride: ShortcutRide in ride_cars:
		riding = riding or ride != ended
	var closed: bool = shortcut.bottom_end.is_closed_gate()
	if top_car.visible == riding or bottom_car.visible == (riding or closed):
		# The label hangs over a waiting car.
		shortcut.top_end.queue_redraw()
		shortcut.bottom_end.queue_redraw()
	top_car.visible = not riding
	bottom_car.visible = not riding and not closed
	barrier.visible = closed


# --- who is under the track ---

## Re-checks the see-through rule (every frame; tests call it).
func update_fade() -> void:
	var under: Array[bool] = []
	under.resize(spans.size())
	if is_painted() and is_inside_tree():
		for group: StringName in [&"players", &"enemies"]:
			for node: Node in get_tree().get_nodes_in_group(group):
				var figure: Node2D = node as Node2D
				if figure == null or not figure.visible or figure.get(&"sleeping") == true:
					continue
				_mark_under(figure.global_position, under)
	for i: int in spans.size():
		spans[i].modulate.a = Tuning.art.behind_alpha if under[i] else 1.0


func _mark_under(at: Vector2, under: Array[bool]) -> void:
	if at.y < _points[0].y or at.y > _points[_points.size() - 1].y or absf(at.x - x_at(at.y)) > UNDER:
		return
	for i: int in spans.size():
		var ground: Vector2 = span_ground[i]
		if at.y > ground.x - lift_at(ground.x) and at.y - FIGURE_HEIGHT < ground.y - lift_at(ground.y):
			under[i] = true


# --- drawing ---

## The mark at one of the shortcut's ends, drawn by the end itself.
func draw_end(end: ShortcutEnd, font: Font) -> void:
	if end.is_closed_gate():
		end.draw_string(font, Vector2(-60, -25 - BARRIER_BEHIND), "CLOSED", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, CLOSED_COLOR)
		return
	if not (top_car if end.is_top else bottom_car).visible:
		return
	var high: float = TOP_LABEL_HEIGHT if end.is_top else LABEL_HEIGHT
	end.draw_string(font, Vector2(-80, -high - CAR_BEHIND), shortcut.label,
		HORIZONTAL_ALIGNMENT_CENTER, 160, 10, LABEL_COLOR)


func _prop(id: StringName, at: Vector2) -> ArtProp:
	var prop := ArtProp.new()
	prop.art_id = id
	prop.draws_block = false
	prop.position = at
	add_child(prop)
	return prop


## A stop block across the track, with a soft shadow on the ground.
func _stop(at: Vector2, state: StringName) -> ArtProp:
	var shade := Node2D.new()
	shade.position = at
	shade.z_index = -1
	shade.draw.connect(func() -> void:
		for wide: float in [54.0, 60.0]:
			shade.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.1))
			shade.draw_circle(Vector2.ZERO, wide, STOP_SHADE))
	add_child(shade)
	var stop: ArtProp = _prop(STOP, at)
	stop.state = state
	return stop


## The ground pieces lie under everyone; the high track is cut at the trestles, so
## that only the stretch over somebody goes see-through.
func _make_track() -> void:
	var first: float = _points[0].y
	var last: float = _points[_points.size() - 1].y
	var up: float = first
	while lift_at(up) < OVER_PEOPLE:
		up += 1.0
	# At the bottom the whole slope lies on the cliff, where nobody can walk
	# behind it.
	var down: float = last - FLAT - BOTTOM_CLIMB
	_add_piece(first - TRACK_BEHIND, up, false)
	_add_piece(down, last - TRACK_SHORT, false)
	var cuts: PackedFloat32Array = PackedFloat32Array([up])
	for y: float in shortcut.trestles:
		if y > up + STEP and y < down - STEP:
			cuts.append(y)
	cuts.append(down)
	for i: int in range(1, cuts.size()):
		_add_piece(cuts[i - 1], cuts[i], true)
		span_ground.append(Vector2(cuts[i - 1], cuts[i]))
		_add_shade(cuts[i - 1], cuts[i])


func _add_piece(from: float, to: float, high: bool) -> void:
	var piece := Node2D.new()
	piece.name = "%s%d" % ["Span" if high else "Flat", spans.size() if high else _flat.size()]
	# Sorted at its lower end, over the ground and the cliff.
	piece.position = Vector2(0, to)
	piece.z_index = HIGH_Z if high else -1
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	piece.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	piece.draw.connect(_draw_track.bind(piece, from, to))
	add_child(piece)
	(spans if high else _flat).append(piece)


## The sleepers stay level while the track leans a little. The picture repeats by
## its height on the screen, so the pieces meet.
func _draw_track(piece: Node2D, from: float, to: float) -> void:
	if _track == null:
		return
	var half := Vector2(TRACK_SIZE.x / 2.0, 0.0)
	var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	var y: float = from
	while y < to:
		var next: float = minf(y + STEP, to)
		var a := Vector2(x_at(y), y - lift_at(y))
		var b := Vector2(x_at(next), next - lift_at(next))
		var v: float = a.y / TRACK_SIZE.y
		var w: float = b.y / TRACK_SIZE.y
		piece.draw_primitive(
			PackedVector2Array([a - half - piece.position, a + half - piece.position,
				b + half - piece.position, b - half - piece.position]),
			white, PackedVector2Array([Vector2(0, v), Vector2(1, v), Vector2(1, w), Vector2(0, w)]), _track)
		y = next


## The high track's shadow on the ground below it.
func _add_shade(from: float, to: float) -> void:
	var shade := Node2D.new()
	shade.position = Vector2(0, to)
	shade.z_index = -1
	shade.draw.connect(func() -> void:
		for wide: float in [30.0, 40.0]:
			shade.draw_colored_polygon(PackedVector2Array([
				Vector2(x_at(from) - wide, from - to), Vector2(x_at(from) + wide, from - to),
				Vector2(x_at(to) + wide, 0.0), Vector2(x_at(to) - wide, 0.0)]), SHADE))
	add_child(shade)
