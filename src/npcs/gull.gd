class_name Gull
extends Node2D
## A seagull of the Floodgate Wharf (Missing Art doc, "Street animals"). For
## looks only: it cannot be hurt, targeted or talked to, is in nobody's way, and
## gives nothing. All it does is in [GullBrain]; this node tells it who is near,
## and draws it. Without art there is no gull.
##
## Its places are its [GullPerch] children. This node is its spot on the ground,
## which is what it sorts by; its picture is as high over that as it is. Beyond
## [member GlobalTuning.sim_radius] from every player it does not process, like
## a citizen.

const GROUP: StringName = &"gulls"
const SHADOW := Color(0, 0, 0, 0.28)
const SHADOW_SIZE := Vector2(12.0, 4.0)
## The higher it is, the smaller its shadow; at this height it is half as big.
const SHADOW_HALF: float = 110.0
const ART: StringName = &"gull"
## How high its belly is over its feet when it stands, in world px. The flying
## pictures stand on the belly, so without this it would drop as it takes off.
const LEGS: float = 10.0
## How much faster it flaps while it climbs.
const CLIMB_FLAP: float = 1.6

var brain: GullBrain
var sleeping: bool = false
var body_sprite: ActorSprite

## Perch by perch: the boat under it, or null.
var _boats: Array[MooredBoat] = []


func _ready() -> void:
	add_to_group(GROUP)
	body_sprite = ActorSprite.new()
	body_sprite.name = "BodySprite"
	add_child(body_sprite)
	body_sprite.set_art(ART)
	body_sprite.art_changed.connect(queue_redraw)
	setup()


## Builds the brain from the [GullPerch]es. Call it again after moving them.
func setup() -> void:
	var perches: Array[GullBrain.Perch] = []
	_boats.clear()
	for child: Node in get_children():
		var perch: GullPerch = child as GullPerch
		if perch == null:
			continue
		var at: Vector2 = perch.global_position
		perch.top_level = true
		perch.global_position = at
		perches.append(GullBrain.Perch.new(at, perch.height, perch.look))
		_boats.append(perch.get_node_or_null(perch.boat) as MooredBoat if perch.boat != ^"" else null)
	brain = GullBrain.new(perches)
	_show()


func _physics_process(delta: float) -> void:
	process_tick(delta)


func process_tick(delta: float) -> void:
	var shy_of: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if node is Node2D:
			shy_of.append((node as Node2D).global_position)
	sleeping = not SimRadius.awake(global_position, shy_of, Tuning.globals.sim_radius)
	if sleeping:
		return
	shy_of.append_array(Citizen.awake_enemies(get_tree()))
	brain.step(delta, shy_of, _walkers())
	if not brain.perches.is_empty():
		global_position = brain.pos
	_show()


## A player attack landed at [param at] (every [Enemy] calls this).
func notice_hit(at: Vector2) -> void:
	if not sleeping and brain != null and global_position.distance_to(at) <= Tuning.citizens.scatter_radius:
		brain.frighten(at, Tuning.citizens.scatter_radius, Tuning.citizens.calm_time)


## The citizens and cats that are out and about.
func _walkers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for group: StringName in [&"citizens", StreetCat.GROUP]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var n: Node2D = node as Node2D
			if n != null and n.is_visible_in_tree():
				out.append(n.global_position)
	return out


# --- drawing ---

func _show() -> void:
	var pose: StringName = brain.pose()
	body_sprite.update_pose(Vector2.ZERO, pose, Vector2(brain.look, 0.0))
	if pose == &"":
		body_sprite.look_along(Vector2(brain.look, 0.0))
	elif brain.is_climbing():
		body_sprite.speed_scale = CLIMB_FLAP
	var legs: float = LEGS if brain.state == GullBrain.State.FLY else 0.0
	body_sprite.position.y = -brain.height - legs + _bob()
	queue_redraw()


## How far the boat it sits on has sunk now.
func _bob() -> float:
	if brain.state != GullBrain.State.SIT or brain.target >= _boats.size():
		return 0.0
	var boat: MooredBoat = _boats[brain.target]
	return boat.picture.position.y if boat != null and boat.picture != null else 0.0


func _draw() -> void:
	# On a post or a crate it has no shadow on the ground.
	if not body_sprite.is_shown() or (brain.state == GullBrain.State.SIT and brain.height > 0.0):
		return
	draw_set_transform(Vector2.ZERO, 0.0, SHADOW_SIZE / (1.0 + brain.height / SHADOW_HALF))
	draw_circle(Vector2.ZERO, 1.0, SHADOW)
	draw_set_transform(Vector2.ZERO)
