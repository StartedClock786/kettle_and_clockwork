class_name Citizen
extends CharacterBody2D
## A citizen of a region (Slice 3 plan section 4.9), on layer 8 [code]npcs[/code].
## It wanders between its waypoints inside its [District], scatters from
## awake enemies and landed player attacks, and says an ambient line in a
## speech bubble when a player comes close. It has no hurtbox: no attack can
## hurt it, and enemies only ever chase the [code]players[/code] group, so
## nothing targets it. It and a hero cannot walk through each other. Beyond [member GlobalTuning.sim_radius] from every
## player it sleeps (no movement, no timers).
##
## With a [member speaker_name] a player can talk to it ([CitizenTalk]): it
## stands still and turns to them until the talk is over.
##
## Its waypoints are its daily round, walked in order and from the last back to
## the first. They are its [Marker2D] children (a [RoundStop] says more about
## its stop), read once in [method _ready] and
## pinned where they were placed (they stay in the [code]poi[/code] group for
## the one-reason-per-screen test). All logic is in [CitizenBrain]; one frame
## is [method process_tick], so tests drive it with an injected delta.

## A line was said (its text).
signal line_said(text: String)
## It started running from a threat.
signal scattered(citizen: Citizen)
## It went back to wandering after the calm time.
signal calmed(citizen: Citizen)

const BODY_RADIUS: float = PersonBody.RADIUS
const BUBBLE_OFFSET := Vector2(0, -38)
## Seconds to fade out of sight in a doorway, and back.
const DOOR_TIME: float = 0.3
## This close to the stop of its visit it is there.
const VISIT_REACH: float = 48.0
## Marks the stops at the eel lady's stall ([member RoundStop.only]): her customers
## stop there too, by day, once the mud kid runs it.
const QUEUE: StringName = &"queue"
## The mud kid without his sieve: at work, and at home.
const BARE: StringName = &"mudlark_bare"
const ALARM_COLOR: Color = Color(1.0, 0.85, 0.2)

@export var citizen_id: StringName = &""
## Its name in the dialogue box. Empty: it cannot be talked to.
@export var speaker_name: String = ""
## Its [ArtCatalog] entry (Slice 5 chunk 6). Empty: the one named like
## [member citizen_id], if there is one.
@export var art_id: StringName = &""
## The [District] it lives in (by id). Without one it is not kept to an area.
@export var district_id: StringName = &""
## The district its visit leads to ([member RoundStop.visit]), the only other
## one it ever sets foot in; empty for everyone who stays at home.
@export var visit_district: StringName = &""
## What it says there: in passing, and in a talk (its title with
## [constant CitizenTalk.VISIT]).
@export var visit_line: String = ""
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
## The talk with it, or null.
var talk: CitizenTalk = null
## Its work at the river, or null (only the eel lady has any).
var catching: CitizenCatch = null
## Its work in the mud, or null (only the mud kid has any).
var digging: CitizenDig = null

## The eel lady was known when the region was loaded: read once, so that nothing
## changes while somebody is watching.
var _known: bool = false
## What its stops may be marked with now ([member RoundStop.only]): whether she had a
## net then ([NetRack]), where the mud kid spends the day, and [constant QUEUE].
var _marks: Array[StringName] = []
## Where the mud kid spends the day ([method MudKid.place]); empty for the others.
var _place: StringName = &""
## Where its visit leads to; [constant Vector2.INF] while it makes none.
var _visit_spot: Vector2 = Vector2.INF
## Where it looks at each stop of its round.
var _looks: Array[StringName] = []
var _drawn_scatter: bool = false
## Where it looked before it turned to the player it talks to; empty when it
## has not turned.
var _looked: StringName = &""


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = CollisionLayers.NPCS
	collision_mask = CollisionLayers.WORLD | CollisionLayers.LOW_RAIL | CollisionLayers.PLAYERS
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
	if speaker_name != "":
		talk = CitizenTalk.create(self)
		add_child(talk)
		talk.talk_started.connect(func(_player: Player) -> void: bubble.clear())
	body_sprite.art_changed.connect(_place_marks)
	body_sprite.set_art(art())
	_place_marks()
	_watch_the_day()
	_read_marks()
	setup()


## Builds the brain from the district and the waypoint markers. Called by
## [method _ready]; call again after moving the citizen or its markers in a
## test.
func setup() -> void:
	district = District.find(get_tree(), district_id) if is_inside_tree() else null
	var area: Rect2 = district.world_rect() if district != null else Rect2()
	var points: Array[Vector2] = []
	var pauses: Array[float] = []
	var shelters: Array[bool] = []
	_looks = []
	var catch_stop: int = -1
	var rack_stops: Array[int] = []
	var dig_stops: Array[int] = []
	var sieve_stops: Array[int] = []
	var visits: bool = makes_visits()
	var visit_stop: int = -1
	_visit_spot = Vector2.INF
	var first: int = -1
	for child: Node in get_children():
		var marker: Marker2D = child as Marker2D
		if marker == null:
			continue
		var at: Vector2 = marker.global_position
		marker.top_level = true
		marker.global_position = at
		var stop: RoundStop = marker as RoundStop
		if stop != null and stop.only != &"" and not _marks.has(stop.only):
			continue
		if stop != null and stop.visit:
			if not visits:
				continue
			if stop.pause != 0.0:
				visit_stop = points.size()
				_visit_spot = at
		else:
			marker.add_to_group(&"poi")
		points.append(at)
		pauses.append(stop.pause if stop != null else -1.0)
		shelters.append(stop != null and stop.indoors)
		_looks.append(stop.look if stop != null else &"")
		if stop != null and stop.starts:
			first = points.size() - 1
		if stop != null and stop.catches:
			catch_stop = points.size() - 1
		if stop != null and stop.rack:
			rack_stops.append(points.size() - 1)
		if stop != null and stop.digs:
			dig_stops.append(points.size() - 1)
		if stop != null and stop.sieve:
			sieve_stops.append(points.size() - 1)
	if catch_stop >= 0 and catching == null:
		catching = CitizenCatch.create(self, catch_stop, rack_stops)
		add_child(catching)
	if dig_stops.is_empty() and digging != null:
		digging.put_away()
		digging = null
	if not dig_stops.is_empty() and digging == null:
		digging = CitizenDig.create(self, dig_stops, sieve_stops)
		add_child(digging)
	var beyond: District = District.find(get_tree(), visit_district) if visits else null
	brain = CitizenBrain.new(area, points, spread_seed,
		beyond.world_rect() if beyond != null else Rect2())
	brain.visit_stop = visit_stop
	brain.pauses = pauses
	brain.shelters = shelters
	brain.configure(Tuning.citizens)
	# A round that starts behind a door starts out of sight. Every load of the
	# region begins here, also when a hero has just left that house.
	if first >= 0:
		global_position = points[first]
		brain.resume(first, true, pauses[first])
	else:
		brain.start_at(global_position)
	if catching != null:
		catching.resume()
		catching.tell(brain)
	body_sprite.set_art(art())  # the mud kid leaves his sieve at home on some days
	modulate.a = 0.0 if is_indoors() else 1.0
	_update_solid()
	if talk != null:
		talk.set_available(not is_indoors())


## Whether its round leads to the eel lady's shack now: by day, once she is
## known. The mud kid's leads to her stall, on the days he works there.
func makes_visits() -> bool:
	if _place != &"":
		return _place == MudKid.STALL
	if not _known or visit_district == &"":
		return false
	return Region.of(self).phase() == DayPhase.DAY


## Beside the eel lady's door, waiting; the mud kid: behind the counter.
func is_visiting() -> bool:
	return _visit_spot.is_finite() and not is_scattering() \
		and global_position.distance_to(_visit_spot) <= VISIT_REACH


func _read_marks() -> void:
	var region: Region = Region.of(self)
	var data: SaveData = region.game_state.get(&"data") as SaveData \
		if region != null and region.game_state != null else null
	_marks = [&"net" if data != null and data.eel_lady.has_net() else &"no_net"]
	_place = &""
	var night: bool = region != null and DayPhase.is_night(region.phase())
	if citizen_id == MudlarkBoat.BROTHER:
		_place = MudKid.MUD if data == null else data.mud_kid.place(data.eel_lady.has_market(), night)
		_marks.append(_place)
	if data != null and not night and data.eel_lady.has_market() and data.mud_kid.stage >= MudKid.CHIEF:
		_marks.append(QUEUE)


## Where the mud kid spends the day; empty for everybody else.
func place() -> StringName:
	return _place


func _watch_the_day() -> void:
	if visit_district == &"":
		return
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return
	_known = (region.game_state.get(&"data") as SaveData).eel_lady.is_known()
	if region.game_state.has_signal(&"phase_changed"):
		region.game_state.connect(&"phase_changed", _on_phase_changed)


## The phase changes in a rest, unseen: its day begins again at home, so nobody
## is left on the Wharf at night.
func _on_phase_changed(_phase: StringName) -> void:
	global_position = brain.waypoints[0]
	_read_marks()
	setup()


## Nobody bumps into someone who went in through a door.
func _update_solid() -> void:
	collision_layer = 0 if is_indoors() else CollisionLayers.NPCS


func art() -> StringName:
	var plain: StringName = art_id if art_id != &"" else citizen_id
	if digging != null:
		return digging.art(plain)
	if _place != &"" and _place != MudKid.MUD and ArtCatalog.shown(BARE):
		return BARE
	return catching.art(plain) if catching != null else plain


func _process(_delta: float) -> void:
	if not sleeping:
		update_sprite()


## Walks or stands. In a talk it looks at that player; while it stands and its
## line shows, at the nearest one; and afterwards where it looked before (plan
## section 2 row 29). At a stop of its round it looks where that stop says.
func update_sprite() -> void:
	if catching != null:
		catching.update_view()
		if catching.is_working() and catching.is_bareheaded():
			catching.update_pose(talk.partner() if is_talking() else null)
			_looked = &""
			return
	if digging != null:
		digging.update_view()
		if digging.is_shown():
			digging.update_pose(talk.partner() if is_talking() else null)
			_looked = &""
			return
	body_sprite.update_pose(velocity)
	if not body_sprite.is_shown():
		return
	var talks_to: Node2D = null
	if is_talking():
		talks_to = talk.partner()
	elif velocity.length() <= ActorSprite.MOVING_SPEED and bubble.is_showing():
		talks_to = _nearest_player()
	if talks_to != null:
		if _looked == &"":
			_looked = body_sprite.facing
		body_sprite.look_along(talks_to.global_position - global_position)
	elif _looked != &"":
		if velocity.length() <= ActorSprite.MOVING_SPEED:
			body_sprite.look_along(ActorSprite.DIRECTIONS[_looked])
		_looked = &""
	elif brain.is_pausing() and _look_here() != &"":
		body_sprite.look_along(ActorSprite.DIRECTIONS[_look_here()])


func _look_here() -> StringName:
	return _looks[brain.target_index] if brain.target_index < _looks.size() else &""


func _place_marks() -> void:
	bubble.position = Vector2(0.0, -ArtCatalog.mark_height(art(), -BUBBLE_OFFSET.y, 16.0))
	if talk != null:
		talk.place_marks()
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
	if sleeping and _visit_spot.is_finite():
		# Who waits at the shack sees them come, all the way from the Row.
		sleeping = not SimRadius.awake(_visit_spot, positions, Tuning.globals.sim_radius)
	if sleeping:
		return
	PersonBody.let_out(self)
	if is_talking():
		velocity = Vector2.ZERO
		_fade(delta)  # talked to in the doorway, it still comes fully into sight
		return
	brain.configure(Tuning.citizens)
	var was_scattering: bool = brain.is_scattering()
	if catching != null:
		catching.tell(brain)
	if digging != null:
		digging.tell(brain)
	var motion: Vector2 = brain.step(global_position, delta, awake_enemies(get_tree()))
	if catching != null:
		catching.process_tick(delta)
	if digging != null:
		digging.process_tick(delta)
	_report(was_scattering)
	var from: Vector2 = global_position
	BodyMotion.move(self, motion)
	# How far it really came: held up by a hero, it stands.
	velocity = (global_position - from) / delta if delta > 0.0 else Vector2.ZERO
	_update_solid()
	_fade(delta)
	if is_indoors():
		bubble.clear()
	else:
		_try_line(positions)
	if talk != null:
		talk.set_available(not is_indoors() and not is_scattering())
	if brain.is_scattering() != _drawn_scatter:
		queue_redraw()


## Out of sight in a doorway, or back, over [constant DOOR_TIME].
func _fade(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 0.0 if is_indoors() else 1.0, delta / DOOR_TIME)


## A player attack landed at [param at] (the hit enemy's position; every
## [Enemy] calls this on the [code]citizens[/code] group). Within the scatter
## radius it runs.
func notice_hit(at: Vector2) -> void:
	if sleeping or brain == null or is_talking():
		return
	brain.configure(Tuning.citizens)
	var was_scattering: bool = brain.is_scattering()
	if brain.hear_hit(global_position, at):
		if catching != null:
			catching.startle()
		if digging != null:
			digging.startle()
	_report(was_scattering)


func is_talking() -> bool:
	return talk != null and talk.is_talking()


## Inside the house whose door its round goes through.
func is_indoors() -> bool:
	return brain != null and brain.is_sheltered()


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
## Beside the eel lady's door, only [member visit_line].
func current_lines() -> PackedStringArray:
	if visit_line != "" and is_visiting():
		return PackedStringArray([visit_line])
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
	if pool.is_empty() or player_positions.is_empty() or _somebody_beside_speaks():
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


## In the queue at the eel lady's door they stand close: one bubble at a time.
func _somebody_beside_speaks() -> bool:
	if not is_visiting():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var c: Citizen = node as Citizen
		if c != self and c.is_visiting() and c.bubble.is_showing():
			return true
	return false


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
static func awake_enemies(tree: SceneTree) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node: Node in tree.get_nodes_in_group(&"enemies"):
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
