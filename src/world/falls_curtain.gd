class_name FallsCurtain
extends StaticBody2D
## The great falls in front of the Vampire's water gaol at Floodgate Wharf
## (area doc section 6; Vampire Rescue Quest doc 4.6 and section 5). While
## the water runs it is a wall on the [code]world[/code] layer over the
## alcove behind the falls ([member size], centred on its position), and the
## gaol's door ([member door_path]) does not take anyone: a vampire cannot
## cross running water, and nobody else gets past it either.
##
## It follows two saved flags and never sets them (quest data does, section
## 3 rule 2):
## - [constant STOPPED_FLAG] ([code]mill_wheel_stopped[/code]): the Miller
##   pulled his brake. The falls thin over [constant CHANGE_TIME] s, still
##   blocking, then stand dry: the alcove and the door are open
##   ([signal dried]).
## - [constant LEDGE_FLAG] ([code]falls_ledge_open[/code]): after the quay
##   scene the wheel turns again on the Miller's own terms and the falls come
##   back ([signal refilled]), but the ledge revealed while they were dry
##   stays open beside the water, so the empty gaol and the cache behind the
##   falls stay reachable.
##
## The Vampire is held back for as long as water falls, ledge or not
## ([RunningWater], which stops that hero at the alcove), and the door takes nobody while a player has the Vampire out, because a door takes
## the whole party along.
##
## A scene loaded with the flags already set shows the end state at once,
## with no animation. The pictures are a [FallsArt]; without them the shapes in
## [method _draw] show.

## The falls finished drying during play (not on a load already dry).
signal dried
## The falls finished coming back during play.
signal refilled

const STOPPED_FLAG: StringName = &"mill_wheel_stopped"
const LEDGE_FLAG: StringName = &"falls_ledge_open"
## How long the falls take to dry up or come back, in s (not an F1 value).
const CHANGE_TIME: float = 3.0
const TIME_EPSILON: float = 0.0001
const WATER := Color(0.45, 0.65, 0.9, 0.9)
const ROCK := Color(0.22, 0.22, 0.25)
const LEDGE := Color(0.55, 0.5, 0.42)
## Width of the ledge strip along the west side of the alcove, in px.
const LEDGE_WIDTH: float = 40.0

## The alcove the water covers, in px.
@export var size: Vector2 = Vector2(224, 156)
## The gaol's door (a [RegionGate]); it takes players only while passable.
@export var door_path: NodePath = NodePath("")

## The rock left and right of the alcove, around this node: solid whatever the
## water does (make_citadel.py keeps the citizens off it: FALLS_FLANKS there).
const FLANKS: Array[Rect2] = [Rect2(-202, -78, 90, 136), Rect2(112, -78, 102, 136)]

var shape: CollisionShape2D
var flanks: StaticBody2D
var art: FallsArt
var door: RegionGate
## How much water falls: 1 running, 0 dry.
var flow: float = 1.0
## Without a GameState (falls on their own): the flags set by
## [method set_local_flags].
var _local: Dictionary = {}
var _loading: bool = true
var _told: bool = false


func _enter_tree() -> void:
	add_to_group(&"falls_curtains")


func _ready() -> void:
	collision_layer = CollisionLayers.WORLD
	collision_mask = 0
	shape = get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if shape == null:
		shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		add_child(shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	if not door_path.is_empty():
		door = get_node_or_null(door_path) as RegionGate
	step(0.0)
	_make_flanks()
	art = FallsArt.new(self)
	add_child(art)
	_loading = false


func stopped() -> bool:
	return _flag(STOPPED_FLAG)


func ledge_open() -> bool:
	return _flag(LEDGE_FLAG)


## True while no water falls at all.
func is_dry() -> bool:
	return flow <= 0.0


## True while the water falls in full.
func is_running() -> bool:
	return flow >= 1.0


## The alcove behind the water, in the world.
func alcove() -> Rect2:
	return Rect2(global_position - size / 2.0, size)


## The gaol can be reached: the falls stand dry, or the ledge is open.
func is_passable() -> bool:
	return ledge_open() or (stopped() and is_dry())


## True while the alcove is a wall.
func is_blocking() -> bool:
	return shape != null and not shape.disabled


## Moves the falls toward what the flags say by [param delta] s (every
## physics tick; tests call it).
func step(delta: float) -> void:
	var target: float = 0.0 if stopped() else 1.0
	var before: float = flow
	if _loading:
		flow = target
	elif flow != target:
		var rate: float = delta / CHANGE_TIME
		flow = move_toward(flow, target, rate)
		if absf(flow - target) <= TIME_EPSILON / CHANGE_TIME:
			flow = target
	_tell_door()
	_apply_passable()
	if flow != before:
		queue_redraw()
		if not _loading:
			if flow <= 0.0 and before > 0.0:
				dried.emit()
			elif flow >= 1.0 and before < 1.0:
				refilled.emit()


## A door takes the whole party along: the Vampire says why it does not.
func _tell_door() -> void:
	var asked: bool = not is_dry() and ledge_open() and _someone_at_door()
	if asked and not _told:
		for p: Player in RunningWater.vampires(Region.of(self)):
			p.say(RunningWater.STOPPED_LINE, RunningWater.LINE_TIME)
	_told = asked


## A player stands in the gaol's door (the other one, in 2P).
func _someone_at_door() -> bool:
	return door != null and is_instance_valid(door) and RunningWater.someone_at(door)


## Without a game: sets the flags these falls read.
func set_local_flags(p_stopped: bool, p_ledge: bool) -> void:
	_local[STOPPED_FLAG] = p_stopped
	_local[LEDGE_FLAG] = p_ledge


func _make_flanks() -> void:
	flanks = StaticBody2D.new()
	flanks.name = "Flanks"
	flanks.collision_layer = CollisionLayers.WORLD
	flanks.collision_mask = 0
	for r: Rect2 in FLANKS:
		var side := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		side.shape = rect
		side.position = r.get_center()
		flanks.add_child(side)
	add_child(flanks)


## The pictures came or went (also the F1 Placeholders switch): they sort by
## depth with the figures, the plain shapes lie over everything.
func art_switched() -> void:
	y_sort_enabled = art.is_painted()
	z_index = 0 if art.is_painted() else 1
	_show_door_name()
	queue_redraw()


## The painted gaol keeps its name to itself while the water hides it, as the
## plain shapes do by lying over it.
func _show_door_name() -> void:
	if door != null and is_instance_valid(door):
		door.self_modulate.a = 1.0 if is_passable() or art == null or not art.is_painted() else 0.0


func _physics_process(delta: float) -> void:
	step(delta)


func _apply_passable() -> void:
	var open: bool = is_passable()
	if shape != null and shape.disabled != open:
		if _loading:
			shape.disabled = open
		else:
			shape.set_deferred(&"disabled", open)
		queue_redraw()
	var takes: bool = open and (is_dry() or RunningWater.vampires(Region.of(self)).is_empty())
	if door != null and is_instance_valid(door) and door.monitoring != takes:
		door.set_deferred(&"monitoring", takes)
	_show_door_name()


func _flag(id: StringName) -> bool:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return (region.game_state.get(&"data") as SaveData).flag(id)
	return bool(_local.get(id, false))


func _draw() -> void:
	if art != null and art.is_painted():
		return
	for r: Rect2 in FLANKS:
		draw_rect(r, ROCK.lightened(0.1))
	var half: Vector2 = size / 2.0
	# The alcove behind the water: dark rock and the gaol's bars.
	draw_rect(Rect2(-half, size), ROCK)
	for i: int in 7:
		var x: float = -half.x + 40.0 + 24.0 * i
		draw_line(Vector2(x, -half.y + 20), Vector2(x, half.y - 50), Color(0.35, 0.35, 0.38), 3.0)
	if ledge_open():
		draw_rect(Rect2(Vector2(-half.x, -half.y), Vector2(LEDGE_WIDTH, size.y)), LEDGE)
	if flow <= 0.0:
		return
	# The sheet of water, thinning as it dries (curtain, trickle, drips).
	var water := WATER
	water.a = WATER.a * clampf(0.25 + 0.75 * flow, 0.0, 1.0)
	var left: float = -half.x + (LEDGE_WIDTH if ledge_open() else 0.0)
	var width: float = half.x - left
	var strands: int = maxi(1, int(round(10.0 * flow)))
	for i: int in strands:
		var x: float = left + width * (float(i) + 0.5) / float(strands)
		draw_line(Vector2(x, -half.y), Vector2(x + 4, half.y), water, 4.0 + 14.0 * flow)
	draw_rect(Rect2(Vector2(left, half.y - 10), Vector2(width, 10)), water)
