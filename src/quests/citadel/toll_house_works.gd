class_name TollHouseWorks
extends Node2D
## Inside the Toll House (*Structurally Unsound* stage 2; Slice 4.5 plan
## chunk 6): four posts hold up the roof, and only the Crown's soldiers can
## break them ([HousePosts]).
##
## - The posts fall in order. The soldier the next one needs is awake; the
##   others wait. A burst, a bullet that ends in the wood, or a slam near the
##   post counts; a bullet a hero stopped does not.
## - A soldier beaten in here is replaced through one of the fourteen doors.
## - At the last post all three are awake and the roof comes down in pieces
##   ([HouseDebris]).
## - When it falls everybody runs: the soldiers for the door, and the party
##   has [member QuestMinigameTuning.collapse_time] seconds. Whoever is still
##   inside then is put outside, unharmed: there is no way to fail.
## - Heroes' own hits only earn a stamp ([VandalGuard]).

signal post_hit(post: int, result: HousePosts.Result)
signal collapse_started

const POST_SPOTS: Array[Vector2] = [Vector2(190, 170), Vector2(578, 170), Vector2(190, 340),
	Vector2(384, 230)]
const POST_RADIUS: float = 14.0
## A bullet that ends this close to the wood ended in it.
const BULLET_MARGIN: float = 8.0
## The fourteen doors (one of them is the way out).
const DOORS: Array[Vector2] = [Vector2(90, 64), Vector2(210, 64), Vector2(310, 64),
	Vector2(460, 64), Vector2(560, 64), Vector2(680, 64), Vector2(60, 130), Vector2(60, 220),
	Vector2(60, 300), Vector2(60, 390), Vector2(708, 130), Vector2(708, 220), Vector2(708, 340),
	Vector2(384, 464)]
## The door each soldier first comes in by; the next ones move along.
const FIRST_DOOR: Array[int] = [7, 11, 2]
const RUN: String = "RUN!"
## Golden angle, for where the pieces land (no RNG).
const SCATTER_ANGLE: float = 2.399963
const SCATTER: float = 110.0
const FLOOR: Rect2 = Rect2(48, 64, 672, 384)

@export var exit_gate_path: NodePath = ^"../ExitGate"

var posts: HousePosts = HousePosts.new()
var soldiers: Array[Enemy] = [null, null, null]
var debris: Array[HouseDebris] = []
var guard: VandalGuard
var auto_step: bool = true
## Seconds left to run; below 0 while the house is not coming down.
var collapse_left: float = -1.0
var last_stamp: WorldStamp = null

var _respawn: Array[float] = [0.0, 0.0, 0.0]
var _doors_used: int = 0
var _debris_wait: float = 0.0
var _debris_count: int = 0
var _bodies: Array[CollisionShape2D] = []
var _ran: bool = false
var _out: bool = false


func _ready() -> void:
	add_to_group(&"toll_house_works")
	posts = StructurallyUnsound.posts(_data())
	var body := StaticBody2D.new()
	body.name = "Posts"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	for i: int in HousePosts.COUNT:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = POST_RADIUS
		shape.shape = circle
		shape.position = POST_SPOTS[i]
		shape.disabled = not posts.is_standing(i)
		body.add_child(shape)
		_bodies.append(shape)
	add_child(body)
	guard = VandalGuard.new()
	guard.name = "VandalGuard"
	add_child(guard)
	_sync_posts()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


func is_collapsing() -> bool:
	return collapse_left >= 0.0


## One tick of [param delta] s.
func tick(delta: float) -> void:
	if is_collapsing():
		_tick_collapse(delta)
		return
	if not StructurallyUnsound.stage_runs(_data(), StructurallyUnsound.POSTS_STAGE):
		# The stage ended while the party was in here: the last post fell.
		if _ran and StructurallyUnsound.stage_runs(_data(), StructurallyUnsound.RETURN_STAGE):
			_start_collapse()
		return
	_ran = true
	for kind: int in ChaseRules.KIND_COUNT:
		_tick_soldier(kind, delta)
	if posts.current() == HousePosts.LAST:
		_tick_debris(delta)


# --- the soldiers ---

func _tick_soldier(kind: int, delta: float) -> void:
	var e: Enemy = soldiers[kind]
	if not CrownSoldier.is_standing(e):
		soldiers[kind] = null
		_respawn[kind] = maxf(_respawn[kind] - delta, 0.0)
		if _respawn[kind] <= 0.0:
			_place(kind)
		return
	e.dormant = not posts.needs(kind)


func _place(kind: int) -> void:
	# The last door is the way out: nobody comes in by it.
	var door: int = (FIRST_DOOR[kind] + _doors_used * 3) % (DOORS.size() - 1)
	var e: Enemy = CrownSoldier.place(get_parent(), kind, to_global(DOORS[door]),
		StructurallyUnsound.POSTS_STAGE, not posts.needs(kind))
	soldiers[kind] = e
	e.died.connect(_on_died.bind(kind))
	match kind:
		ChaseRules.DIGGER:
			var d: Digger = e as Digger
			d.burrow.surfaced.connect(func() -> void:
				strike(ChaseRules.DIGGER, d.global_position + d.facing * d.stats.hitbox_reach,
					d.stats.hitbox_radius, Tuning.quest_minigames.post_margin))
		ChaseRules.SHOOTER:
			(e as Shooter).shot.connect(_on_shot)
		ChaseRules.HEAVY:
			var h: Heavy = e as Heavy
			h.slammed.connect(func(point: Vector2) -> void:
				strike(ChaseRules.HEAVY, point, h.stats.slam_radius,
					Tuning.quest_minigames.post_margin))


func _on_died(_e: Enemy, kind: int) -> void:
	_doors_used += 1
	_respawn[kind] = Tuning.quest_minigames.house_respawn_time


func _on_shot(bullet: EnemyBullet) -> void:
	bullet.hit.connect(func(_h: Hurtbox) -> void: bullet.set_meta(&"stopped", true))
	bullet.expired.connect(func(b: EnemyBullet) -> void:
		if not b.has_meta(&"stopped"):
			strike(ChaseRules.SHOOTER, b.global_position, EnemyBullet.RADIUS, BULLET_MARGIN))


## Soldier [param kind]'s attack landed at [param point] (global). Hits the
## post it reaches, if that is his to break.
func strike(kind: int, point: Vector2, radius: float, margin: float) -> HousePosts.Result:
	var post: int = posts.current()
	if post < 0 or not StructurallyUnsound.stage_runs(_data(), StructurallyUnsound.POSTS_STAGE) \
			or not HousePosts.reaches(to_local(point), radius, POST_SPOTS[post], POST_RADIUS, margin):
		return HousePosts.Result.IGNORED
	var needed: int = Tuning.quest_minigames.post_bullets if kind == ChaseRules.SHOOTER else 1
	var result: HousePosts.Result = posts.take(post, kind, needed)
	if result == HousePosts.Result.IGNORED:
		return result
	var gs: Node = _game_state()
	StructurallyUnsound.record_posts(gs.get(&"quests") as QuestRules, posts)
	gs.call(&"save")
	_sync_posts()
	post_hit.emit(post, result)
	return result


func _sync_posts() -> void:
	guard.areas.clear()
	for i: int in HousePosts.COUNT:
		_bodies[i].set_deferred(&"disabled", not posts.is_standing(i))
		if posts.is_standing(i):
			guard.areas.append(Rect2(POST_SPOTS[i], Vector2.ZERO).grow(POST_RADIUS + 2.0))
	queue_redraw()


# --- the roof and the way out ---

func _tick_debris(delta: float) -> void:
	for d: HouseDebris in debris.duplicate():
		if d.step(delta):
			debris.erase(d)
			d.queue_free()
	_debris_wait -= delta
	if _debris_wait > 0.0:
		return
	_debris_wait = Tuning.quest_minigames.debris_interval
	var region: Region = Region.of(self)
	for p: Player in region.players():
		# Every other piece comes down where the hero stands, so nobody can
		# wait it out.
		var at: Vector2 = p.global_position
		if _debris_count % 2 == 1:
			at += Vector2.from_angle(_debris_count * SCATTER_ANGLE) * SCATTER
		_debris_count += 1
		var d := HouseDebris.create(to_local(at).clamp(FLOOR.position, FLOOR.end),
			Tuning.quest_minigames)
		debris.append(d)
		add_child(d)


func _start_collapse() -> void:
	posts = HousePosts.new(HousePosts.COUNT, HousePosts.ALL_KINDS)
	_sync_posts()
	guard.active = false
	collapse_left = Tuning.quest_minigames.collapse_time
	for kind: int in ChaseRules.KIND_COUNT:
		var e: Enemy = soldiers[kind]
		soldiers[kind] = null
		if CrownSoldier.is_standing(e):
			e.returned_home.connect(func(who: Enemy) -> void: who.queue_free())
			CrownSoldier.send(e, to_global(DOORS[DOORS.size() - 1]))
	last_stamp = WorldStamp.create(RUN, to_global(Vector2(384, 280)), 2.0, WorldStamp.COLOR_RED)
	get_parent().add_child(last_stamp)
	collapse_started.emit()


func _tick_collapse(delta: float) -> void:
	_tick_debris(delta)
	collapse_left = maxf(collapse_left - delta, 0.0)
	queue_redraw()
	if collapse_left > 0.0 or _out:
		return
	_out = true
	var gate: RegionGate = get_node_or_null(exit_gate_path) as RegionGate
	var region: Region = Region.of(self)
	if gate != null and region != null and not region.players().is_empty():
		gate.entered_by.emit(region.players()[0])


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: fourteen doors, a staircase that runs into a wall, a window
	# that looks at another window, and four numbered posts.
	var wood := Color(0.55, 0.42, 0.27)
	for i: int in DOORS.size() - 1:
		draw_rect(Rect2(DOORS[i] + Vector2(-11, -30), Vector2(22, 34)), Color(0.35, 0.22, 0.14))
		draw_circle(DOORS[i] + Vector2(6, -12), 1.5, Color(0.85, 0.7, 0.3))
	for i: int in 5:
		draw_rect(Rect2(610 + i * 16, 420 - i * 9, 16, 9 + i * 9), wood.darkened(0.1 * i))
	for x: float in [250.0, 290.0]:
		draw_rect(Rect2(x, 440, 28, 20), Color(0.55, 0.7, 0.8))
		draw_rect(Rect2(x, 440, 28, 20), wood.darkened(0.4), false, 2.0)
	for i: int in HousePosts.COUNT:
		var at: Vector2 = POST_SPOTS[i]
		if not posts.is_standing(i):
			draw_rect(Rect2(at + Vector2(-22, 2), Vector2(44, 7)), wood.darkened(0.3))
			continue
		var now: bool = i == posts.current()
		draw_rect(Rect2(at + Vector2(-10, -64), Vector2(20, 70)), wood.lightened(0.25 if now else 0.0))
		draw_rect(Rect2(at + Vector2(-10, -64), Vector2(20, 70)), wood.darkened(0.5), false, 2.0)
		draw_string(ThemeDB.fallback_font, at + Vector2(-10, -44), str(i + 1),
			HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Color(0.15, 0.1, 0.05))
		var cracks: int = posts.hits
		if i == HousePosts.LAST:
			for k: int in ChaseRules.KIND_COUNT:
				cracks += (posts.last_mask >> k) & 1
		for c: int in cracks if now else 0:
			var y: float = -34.0 + c * 12.0
			draw_line(at + Vector2(-9, y), at + Vector2(8, y + 8), Color(0.1, 0.06, 0.03), 2.0)
	if is_collapsing():
		var gone: float = 1.0 - collapse_left / maxf(Tuning.quest_minigames.collapse_time, 0.01)
		for i: int in 4:
			if gone * 4.0 > i:
				var w: float = 14.0 * minf(gone * 4.0 - i, 1.0)
				var sides: Array[Rect2] = [Rect2(32, 32, 704, w), Rect2(32, 32, w, 448),
					Rect2(736 - w, 32, w, 448), Rect2(32, 480 - w, 704, w)]
				draw_rect(sides[i], wood.darkened(0.3))
