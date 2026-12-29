class_name StreetCat
extends CharacterBody2D
## A cat of the Floodgate Wharf (user, 29 Dec 2026; Missing Art doc, "Street
## animals"). For looks only: it cannot be hurt, targeted or talked to, blocks
## nobody, and gives nothing. All it does is in [CatBrain]; this node moves it,
## draws it with its fish, its mouse and its ball of wool, and takes the fish out
## of the eel lady's basket. Without art there is no cat.
##
## Its round is its [CatStop] children. Beyond [member GlobalTuning.sim_radius]
## from every player it does not process, like a citizen.

const GROUP: StringName = &"street_cats"
const SHADOW := Color(0, 0, 0, 0.28)
## A hero this close is looked at while it sits.
const NOTICES: float = 130.0
const FADE_TIME: float = 0.25

# Picture px from its feet, facing right: its mouth when it walks, when it
# walks toward us or away, and where the fish it eats lies.
const MOUTH_SIDE := Vector2(42, -37)
const MOUTH_DOWN := Vector2(1, -40)
const MOUTH_UP := Vector2(0, -48)
const MEAL := Vector2(46, -5)
## How the fish hangs in its mouth: from the side its tail points down and forward.
const HANG_SIDE: float = -0.9
## On the picture of a hanging fish: its middle, and its length ([constant
## CitizenCatch.GRIP]).
const FISH_MIDDLE := Vector2(64, 53)
const FISH_LONG: float = 46.0

@export var art_id: StringName = &"cat_grey"

var brain: CatBrain
var sleeping: bool = false
var body_sprite: ActorSprite
## Not its children: they sort by their own depth.
var mouse_sprite: ActorSprite = null
var ball: WoolBall = null

## How big the fish in its mouth is for its kind ([member RiverFish.Fish.size]).
var fish_size: float = 1.0

var _fish: Node2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = CollisionLayers.WORLD
	add_to_group(GROUP)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	body_sprite = ActorSprite.new()
	body_sprite.name = "BodySprite"
	add_child(body_sprite)
	body_sprite.set_art(art_id)
	body_sprite.art_changed.connect(queue_redraw)
	_fish = Node2D.new()
	_fish.name = "Fish"
	_fish.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fish.draw.connect(_draw_fish)
	body_sprite.add_child(_fish)
	setup()


## Builds the brain from the [CatStop]s. Call it again after moving them.
func setup() -> void:
	var stops: Array[CatBrain.Stop] = []
	for child: Node in get_children():
		var stop: CatStop = child as CatStop
		if stop == null:
			continue
		var at: Vector2 = stop.global_position
		stop.top_level = true
		stop.global_position = at
		stops.append(CatBrain.Stop.new(at, stop.does, stop.look, at + stop.hole))
		if stop.does == &"hunt" and mouse_sprite == null:
			mouse_sprite = _thing("Mouse", &"mouse")
	brain = CatBrain.new(stops)
	for s: CatBrain.Stop in stops:
		if s.does == &"play" and ball == null:
			ball = WoolBall.new()
			ball.name = "%sWoolBall" % name
			ball.home = brain.toy
			ball.look = s.look
			get_parent().add_child.call_deferred(ball)
	brain.can_stand = is_dry


## Its own picture on the ground beside it, in the same container.
func _thing(p_name: String, id: StringName) -> ActorSprite:
	var out := ActorSprite.new()
	out.name = "%s%s" % [name, p_name]
	out.set_art(id)
	out.modulate.a = 0.0
	get_parent().add_child.call_deferred(out)
	return out


## Dry ground, or the bridge.
static func is_dry(at: Vector2) -> bool:
	return RiverCourse.BRIDGE.has_point(at) or RiverCourse.inside(at) < 0.0


func _physics_process(delta: float) -> void:
	process_tick(delta)


func process_tick(delta: float) -> void:
	var heroes: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if node is Node2D:
			heroes.append((node as Node2D).global_position)
	sleeping = not SimRadius.awake(global_position, heroes, Tuning.globals.sim_radius)
	if sleeping:
		return
	var her: CitizenCatch = _basket_to_rob()
	brain.fish_there = her != null
	if her != null:
		brain.basket = her.basket_spot()
	var from: Vector2 = global_position
	BodyMotion.move(self, brain.step(from, delta, Citizen.awake_enemies(get_tree()), heroes,
		Tuning.citizens.scatter_radius, Tuning.citizens.calm_time))
	velocity = (global_position - from) / delta if delta > 0.0 else Vector2.ZERO
	if brain.at_basket:
		fish_size = her.rob() if her != null else 0.0
		brain.take_fish(CitizenCatch.FOR_A_CAT if fish_size > 0.0 else &"")
	_show(heroes)


## A player attack landed at [param at] (every [Enemy] calls this).
func notice_hit(at: Vector2) -> void:
	if not sleeping and brain != null and global_position.distance_to(at) <= Tuning.citizens.scatter_radius:
		brain.frighten(at, Tuning.citizens.calm_time)


## The eel lady's catch while her basket stands on the bank with something in it
## for a cat, and she has her back to it.
func _basket_to_rob() -> CitizenCatch:
	if not brain.is_waiting_for_fish() and brain.state != CatBrain.State.SNATCH:
		return null
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var c: Citizen = node as Citizen
		if c != null and c.catching != null and c.get_parent().get_parent() == get_parent().get_parent() \
				and c.catching.can_be_robbed():
			return c.catching
	return null


# --- drawing ---

func _show(heroes: Array[Vector2]) -> void:
	var pose: StringName = brain.pose()
	if pose == &"":
		body_sprite.update_pose(velocity)
	else:
		body_sprite.update_pose(Vector2.ZERO, pose, Vector2(_look(pose, heroes), 0.0))
	body_sprite.position.y = -brain.height()
	_fish.show_behind_parent = pose == &"eat" or body_sprite.facing == &"up"
	_fish.queue_redraw()
	queue_redraw()
	if mouse_sprite != null:
		var m: CatBrain.Mouse = brain.mouse
		mouse_sprite.global_position = m.at
		mouse_sprite.update_pose((m.goal - m.at).normalized() * CatBrain.MOUSE_SPEED if m.is_running() else Vector2.ZERO)
		if m.out and not m.is_running():
			mouse_sprite.look_along(Vector2(global_position.x - m.at.x, 0.0))
		# It slips out of its hole, and into it.
		var shown: float = clampf(m.at.distance_to(m.home) / (CatBrain.MOUSE_SPEED * FADE_TIME), 0.0, 1.0)
		mouse_sprite.modulate.a = shown if m.out else 0.0
	if ball != null and ball.is_node_ready():
		ball.roll_to(brain.toy)


## While it just sits, a hero who comes close is worth a look.
func _look(pose: StringName, heroes: Array[Vector2]) -> float:
	if pose == &"sit" and not brain.is_waiting_for_fish() and brain.stops[brain.target].does != &"play":
		var best: float = NOTICES
		var dx: float = 0.0
		for h: Vector2 in heroes:
			if global_position.distance_to(h) < best:
				best = global_position.distance_to(h)
				dx = h.x - global_position.x
		if absf(dx) > 8.0:
			return signf(dx)
	return brain.look


func _draw() -> void:
	if not body_sprite.is_shown():
		return
	var side: bool = brain.pose() != &"" or body_sprite.facing in [&"left", &"right"]
	var share: float = 1.0 - brain.height() / 40.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(17.0 if side else 10.0, 4.5) * share)
	draw_circle(Vector2.ZERO, 1.0, SHADOW)
	draw_set_transform(Vector2.ZERO)


func _draw_fish() -> void:
	if brain.carrying == &"" or not body_sprite.is_shown() or not ArtCatalog.shown(brain.carrying):
		return
	var tex: Texture2D = ArtCatalog.frames_for(brain.carrying).get_frame_texture(&"held", 0)
	var side: float = -1.0 if body_sprite.facing == &"left" else 1.0
	var whole := Rect2(Vector2.ZERO, tex.get_size())
	if brain.pose() == &"eat":
		# It lies before the cat, head first; from there it gets less.
		var gone: float = FISH_MIDDLE.y - FISH_LONG / 2.0 + FISH_LONG * brain.eaten()
		var rest := Rect2(0.0, gone, whole.size.x, whole.size.y - gone)
		_fish.draw_set_transform(Vector2(MEAL.x * side, MEAL.y), -PI / 2.0 * side, Vector2(side, 1.0) * fish_size)
		_fish.draw_texture_rect_region(tex, Rect2(rest.position - FISH_MIDDLE - Vector2(0.0, FISH_LONG * brain.eaten()),
			rest.size), rest)
	else:
		var at: Vector2 = MOUTH_SIDE
		var turn: float = HANG_SIDE
		if body_sprite.facing == &"down" or body_sprite.facing == &"up":
			at = MOUTH_DOWN if body_sprite.facing == &"down" else MOUTH_UP
			turn = -PI / 2.0
		_fish.draw_set_transform(Vector2(at.x * side, at.y), turn * side, Vector2(side, 1.0) * fish_size)
		_fish.draw_texture(tex, -FISH_MIDDLE)
	_fish.draw_set_transform(Vector2.ZERO)
