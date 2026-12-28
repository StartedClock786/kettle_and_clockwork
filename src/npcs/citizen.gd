class_name Citizen
extends CharacterBody2D
## A citizen of a region (Slice 3 plan section 4.9), on layer 8 [code]npcs[/code].
## It wanders between its waypoints inside its [District], scatters from
## awake enemies and landed player attacks, and says an ambient line in a
## speech bubble when a player comes close. It has no hurtbox: no attack can
## hurt it, and enemies only ever chase the [code]players[/code] group, so
## nothing targets it. Beyond [member GlobalTuning.sim_radius] from every
## player it sleeps (no movement, no timers).
##
## Waypoints are its [Marker2D] children, read once in [method _ready] and
## pinned where they were placed (they stay in the [code]poi[/code] group for
## the one-reason-per-screen test). All logic is in [CitizenBrain]; one frame
## is [method process_tick], so tests drive it with an injected delta.

## A line was said (its text).
signal line_said(text: String)
## It started running from a threat.
signal scattered(citizen: Citizen)
## It went back to wandering after the calm time.
signal calmed(citizen: Citizen)

const BODY_RADIUS: float = 8.0
const BUBBLE_OFFSET := Vector2(0, -38)
const ALARM_COLOR: Color = Color(1.0, 0.85, 0.2)

@export var citizen_id: StringName = &""
## Its [ArtCatalog] entry (Slice 5 chunk 6). Empty: the one named like
## [member citizen_id], if there is one.
@export var art_id: StringName = &""
## The [District] it lives in (by id). Without one it is not kept to an area.
@export var district_id: StringName = &""
## Its ambient lines, said in order.
@export var lines: PackedStringArray = PackedStringArray()
## Slice 4 (plan section 4.4): its line once the Tax Collector is beaten,
## said before the others from then on.
@export var after_boss_lines: PackedStringArray = PackedStringArray()
## Shifts its pause sequence, so neighbours do not move in step.
@export var spread_seed: int = 0
@export var body_color: Color = Color(0.85, 0.72, 0.55)

var brain: CitizenBrain
var district: District = null
var sleeping: bool = false
var bubble: SpeechBubble
## Its art ([method art]); hidden while it has none.
var body_sprite: ActorSprite

var _drawn_scatter: bool = false
## Where it looked before it turned to the player it talks to; empty when it
## has not turned.
var _looked: StringName = &""


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = CollisionLayers.NPCS
	collision_mask = CollisionLayers.WORLD | CollisionLayers.LOW_RAIL
	add_to_group(&"citizens")
	add_to_group(&"poi")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	add_child(shape)
	body_sprite = ActorSprite.new()
	body_sprite.name = "BodySprite"
	add_child(body_sprite)
	bubble = SpeechBubble.new()
	add_child(bubble)
	body_sprite.art_changed.connect(_place_marks)
	body_sprite.set_art(art())
	_place_marks()
	setup()


## Builds the brain from the district and the waypoint markers. Called by
## [method _ready]; call again after moving the citizen or its markers in a
## test.
func setup() -> void:
	district = District.find(get_tree(), district_id) if is_inside_tree() else null
	var area: Rect2 = district.world_rect() if district != null else Rect2()
	var points: Array[Vector2] = []
	for child: Node in get_children():
		var marker: Marker2D = child as Marker2D
		if marker == null:
			continue
		var at: Vector2 = marker.global_position
		marker.top_level = true
		marker.global_position = at
		marker.add_to_group(&"poi")
		points.append(at)
	brain = CitizenBrain.new(area, points, spread_seed)
	brain.configure(Tuning.citizens)


func art() -> StringName:
	return art_id if art_id != &"" else citizen_id


func _process(_delta: float) -> void:
	if not sleeping:
		update_sprite()


## Walks or stands. While it stands and its line shows, it looks at the
## nearest player, and afterwards where it looked before (plan section 2
## row 29).
func update_sprite() -> void:
	body_sprite.update_pose(velocity)
	if not body_sprite.is_shown():
		return
	var talks_to: Node2D = null
	if velocity.length() <= ActorSprite.MOVING_SPEED and bubble.is_showing():
		talks_to = _nearest_player()
	if talks_to != null:
		if _looked == &"":
			_looked = body_sprite.facing
		body_sprite.look_along(talks_to.global_position - global_position)
	elif _looked != &"":
		if velocity.length() <= ActorSprite.MOVING_SPEED:
			body_sprite.look_along(ActorSprite.DIRECTIONS[_looked])
		_looked = &""


func _place_marks() -> void:
	bubble.position = Vector2(0.0, -ArtCatalog.mark_height(art(), -BUBBLE_OFFSET.y, 16.0))
	queue_redraw()


func _physics_process(delta: float) -> void:
	process_tick(delta)


## One frame: asleep beyond the sim radius; else the brain's step (scatter
## from awake enemies, wander), the move, and an ambient line for a player
## close by.
func process_tick(delta: float) -> void:
	var players: Array[Node2D] = _players()
	var positions: Array[Vector2] = []
	for p: Node2D in players:
		positions.append(p.global_position)
	sleeping = not SimRadius.awake(global_position, positions, Tuning.globals.sim_radius)
	if sleeping:
		return
	brain.configure(Tuning.citizens)
	var was_scattering: bool = brain.is_scattering()
	var motion: Vector2 = brain.step(global_position, delta, _awake_enemy_positions())
	_report(was_scattering)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	_try_line(positions)
	if brain.is_scattering() != _drawn_scatter:
		queue_redraw()


## A player attack landed at [param at] (the hit enemy's position; every
## [Enemy] calls this on the [code]citizens[/code] group). Within the scatter
## radius it runs.
func notice_hit(at: Vector2) -> void:
	if sleeping or brain == null:
		return
	brain.configure(Tuning.citizens)
	var was_scattering: bool = brain.is_scattering()
	brain.hear_hit(global_position, at)
	_report(was_scattering)


func is_scattering() -> bool:
	return brain != null and brain.is_scattering()


func _report(was_scattering: bool) -> void:
	var now: bool = brain.is_scattering()
	if now and not was_scattering:
		scattered.emit(self)
		queue_redraw()
	elif was_scattering and not now:
		calmed.emit(self)
		queue_redraw()


## The lines it says now: after the boss, [member after_boss_lines] first,
## then [member lines]; before it, [member lines] only.
func current_lines() -> PackedStringArray:
	if after_boss_lines.is_empty() or not _boss_beaten():
		return lines
	var out := PackedStringArray(after_boss_lines)
	out.append_array(lines)
	return out


func _boss_beaten() -> bool:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return false
	return ResidentRules.boss_beaten(region.game_state.get(&"data") as SaveData)


func _try_line(player_positions: Array[Vector2]) -> void:
	var pool: PackedStringArray = current_lines()
	if pool.is_empty() or player_positions.is_empty():
		return
	var nearest: float = INF
	for p: Vector2 in player_positions:
		nearest = minf(nearest, global_position.distance_to(p))
	var t: CitizenTuning = Tuning.citizens
	var index: int = brain.try_line(nearest, t.ambient_radius, pool.size())
	if index < 0:
		return
	bubble.say(pool[index], t.ambient_line_time)
	line_said.emit(pool[index])


func _nearest_player() -> Node2D:
	var best: Node2D = null
	for p: Node2D in _players():
		if best == null or global_position.distance_squared_to(p.global_position) \
				< global_position.distance_squared_to(best.global_position):
			best = p
	return best


func _players() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null:
			out.append(p)
	return out


## Enemies that are awake: alive, not dormant, not walking home after a
## leash and not asleep beyond the sim radius.
func _awake_enemy_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e != null and e.alive and not e.dormant and not e.sleeping \
				and not e.is_returning():
			out.append(e.global_position)
	return out


func _draw() -> void:
	_drawn_scatter = is_scattering()
	var has_art: bool = body_sprite.is_shown()
	var radii: Vector2 = ArtCatalog.shadow(art()) if has_art else Vector2(10.0, 4.5)
	var ground: float = 0.0 if has_art else 7.0
	var shadow := PackedVector2Array()
	for i: int in 20:
		var a: float = TAU * float(i) / 20.0
		shadow.append(Vector2(cos(a) * radii.x, sin(a) * radii.y + ground))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	if not has_art:
		draw_circle(Vector2(0, -4), BODY_RADIUS, body_color)
		# A flat cap (placeholder).
		draw_rect(Rect2(-7, -15, 14, 4), body_color.darkened(0.4))
	if _drawn_scatter:
		var at := Vector2(0.0, -ArtCatalog.mark_height(art(), 20.0, 8.0))
		draw_line(at + Vector2(0, -12), at + Vector2(0, -4), ALARM_COLOR, 3.0)
		draw_circle(at, 1.8, ALARM_COLOR)
