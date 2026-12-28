extends GdUnitTestSuite
## Slice 3 chunk 9 (plan section 4.9): [Citizen] nodes in a district. They
## wander inside it, scatter from awake enemies and landed player attacks
## within 200 px and wander again after 3 s of calm, are never hurt or
## targeted, say one ambient line per 20 s to a player within 60 px, and sleep
## beyond the sim radius. Citizens and enemies are driven by hand with
## [code]process_tick[/code]; nothing waits for a real frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHOOTER: String = "res://scenes/shooter.tscn"
const STREET := Rect2(0, 0, 800, 400)


func after_test() -> void:
	Tuning.load_all()


func _district(rect: Rect2 = STREET, id: StringName = &"street") -> District:
	var d: District = auto_free(District.new())
	d.district_id = id
	d.display_name = "Street"
	d.rect = rect
	add_child(d)
	return d


## A citizen at [param at] in the district [param district_id], with one
## waypoint marker per point (world space).
func _citizen(at: Vector2, points: Array[Vector2] = [],
		lines: PackedStringArray = PackedStringArray(), district_id: StringName = &"street") -> Citizen:
	var c: Citizen = auto_free(Citizen.new())
	c.district_id = district_id
	c.lines = lines
	c.position = at
	for p: Vector2 in points:
		var m := Marker2D.new()
		m.position = p - at
		c.add_child(m)
	add_child(c)
	c.set_physics_process(false)
	return c


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(p)
	p.global_position = at
	p.set_physics_process(false)
	return p


func _enemy(at: Vector2, scene: String = WALKER) -> Enemy:
	var e: Enemy = auto_free((load(scene) as PackedScene).instantiate() as Enemy)
	add_child(e)
	e.global_position = at
	e.set_physics_process(false)
	return e


func _hit(damage: float = 1.0) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = &"brute"
	return hb


func _tick(c: Citizen, n: int) -> void:
	for i: int in n:
		c.process_tick(DT)


# --- wander ---

func test_a_citizen_is_an_npc_in_the_citizens_and_poi_groups() -> void:
	_district()
	var c: Citizen = _citizen(Vector2(100, 100), [Vector2(300, 100)])
	assert_int(c.collision_layer).is_equal(CollisionLayers.NPCS)
	assert_int(c.collision_mask).is_equal(CollisionLayers.WORLD | CollisionLayers.LOW_RAIL | CollisionLayers.PLAYERS)
	assert_bool(c.is_in_group(&"citizens")).is_true()
	assert_bool(c.is_in_group(&"poi")).is_true()
	assert_object(c.district).is_not_null()
	assert_str(String(c.district.district_id)).is_equal("street")


func test_waypoint_markers_stay_put_and_are_points_of_interest() -> void:
	_district()
	_player(Vector2(100, 300))
	var c: Citizen = _citizen(Vector2(100, 100), [Vector2(300, 100), Vector2(300, 300)])
	_tick(c, 60)
	var markers: Array[Marker2D] = []
	for child: Node in c.get_children():
		if child is Marker2D:
			markers.append(child as Marker2D)
	assert_int(markers.size()).is_equal(2)
	assert_vector(markers[0].global_position).is_equal(Vector2(300, 100))
	assert_bool(markers[0].is_in_group(&"poi")).is_true()
	assert_vector(c.brain.waypoints[1]).is_equal(Vector2(300, 300))


func test_it_wanders_toward_its_waypoint_at_wander_speed() -> void:
	_district()
	_player(Vector2(100, 380))  # far from its path, inside the sim radius
	var c: Citizen = _citizen(Vector2(100, 100), [Vector2(400, 100)])
	_tick(c, 60)
	assert_float(c.global_position.x).is_equal_approx(150.0, 0.5)


func test_wander_stays_inside_the_district() -> void:
	_district()
	_player(Vector2(400, 200))
	# Two markers outside the district: it walks only to the edge.
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(-300, 200), Vector2(1200, 600)])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i: int in 60 * 60:
		c.process_tick(DT)
		assert_bool(STREET.grow(0.01).has_point(c.global_position)).is_true()
		lo = lo.min(c.global_position)
		hi = hi.max(c.global_position)
	# It walked to both clamped waypoints, the district's corners.
	assert_float(lo.x).is_less(0.1)
	assert_float(hi.x).is_greater(799.9)
	assert_float(hi.y).is_greater(399.9)


# --- scatter ---

func test_an_awake_enemy_within_200_px_scatters_it() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	var scattered: Array = [0]
	c.scattered.connect(func(_c: Citizen) -> void: scattered[0] += 1)
	_enemy(Vector2(250, 200))
	_tick(c, 10)
	assert_bool(c.is_scattering()).is_true()
	assert_int(scattered[0]).is_equal(1)
	# Running away (east), at 140 px/s ...
	assert_float(c.global_position.x).is_equal_approx(400.0 + 140.0 / 6.0, 0.5)
	# ... until it is 200 px from the enemy.
	_tick(c, 30)
	assert_float(c.global_position.x).is_equal_approx(450.0, 0.5)
	assert_bool(c.is_scattering()).is_true()


func test_a_dormant_or_dead_enemy_does_not_scatter_it() -> void:
	_district()
	_player(Vector2(700, 380))
	var dormant: Enemy = _enemy(Vector2(350, 200))
	dormant.dormant = true
	var dead: Enemy = _enemy(Vector2(450, 200))
	dead.receive_hit(_hit(999.0))  # before the citizen arrives
	assert_bool(dead.alive).is_false()
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	_tick(c, 30)
	assert_bool(c.is_scattering()).is_false()


func test_a_leashed_or_sleeping_enemy_does_not_scatter_it() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	var returning: Enemy = _enemy(Vector2(350, 200))
	returning.set_home(Vector2(5000, 200))
	returning.start_leash()
	var asleep: Enemy = _enemy(Vector2(450, 200))
	asleep.sleeping = true
	_tick(c, 30)
	assert_bool(c.is_scattering()).is_false()


func test_a_landed_player_attack_within_200_px_scatters_it() -> void:
	_district()
	_player(Vector2(700, 380))
	var near: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	var far: Citizen = _citizen(Vector2(700, 200), [Vector2(700, 200)])
	var e: Enemy = _enemy(Vector2(250, 200))
	e.dormant = true  # not a threat by itself
	e.receive_hit(_hit(1.0))
	assert_bool(near.is_scattering()).is_true()
	assert_bool(far.is_scattering()).is_false()


func test_a_bleed_tick_is_not_an_attack() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	var e: Enemy = _enemy(Vector2(300, 200))
	e.dormant = true
	e.add_bleed(1, Tuning.hero(&"vampire"), null, &"vampire")
	for i: int in 60:
		e.tick_bleed(DT)
	assert_float(e.health.current).is_less(e.health.max_hp)
	_tick(c, 1)
	assert_bool(c.is_scattering()).is_false()


func test_back_to_wandering_after_3_seconds_of_calm() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(100, 100)])
	var calmed: Array = [0]
	c.calmed.connect(func(_c: Citizen) -> void: calmed[0] += 1)
	var e: Enemy = _enemy(Vector2(400, 300))
	e.dormant = true
	e.receive_hit(_hit(1.0))
	_tick(c, int(2.9 / DT))
	assert_bool(c.is_scattering()).is_true()
	_tick(c, int(0.2 / DT))
	assert_bool(c.is_scattering()).is_false()
	assert_int(calmed[0]).is_equal(1)
	var at: Vector2 = c.global_position
	_tick(c, 30)
	# Walking to its waypoint again.
	assert_float(c.global_position.distance_to(Vector2(100, 100))) \
		.is_less(at.distance_to(Vector2(100, 100)))


func test_scatter_speed_and_radius_follow_live_tuning() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	_enemy(Vector2(150, 200))
	_tick(c, 1)
	assert_bool(c.is_scattering()).is_false()
	Tuning.citizens.scatter_radius = 300.0
	Tuning.citizens.scatter_speed = 60.0
	_tick(c, 30)
	assert_bool(c.is_scattering()).is_true()
	assert_float(c.global_position.x).is_equal_approx(430.0, 1.5)


# --- never hurt, never targeted ---

func test_no_attack_can_reach_a_citizen() -> void:
	_district()
	var c: Citizen = _citizen(Vector2(400, 200))
	# No hurtbox at all.
	for child: Node in c.get_children():
		assert_bool(child is Hurtbox).is_false()
	assert_bool(c.has_method(&"receive_hit")).is_false()
	# Every attack masks something other than npcs.
	var p: Player = _player(Vector2(100, 100))
	var masks: Array[int] = []
	for node: Node in p.find_children("*", "Hitbox", true, false):
		masks.append((node as Hitbox).collision_mask)
	var e: Enemy = _enemy(Vector2(100, 300))
	for node: Node in e.find_children("*", "Hitbox", true, false):
		masks.append((node as Hitbox).collision_mask)
	masks.append((auto_free(Projectile.new()) as Projectile).collision_mask)
	masks.append((auto_free(EnemyBullet.new()) as EnemyBullet).collision_mask)
	assert_int(masks.size()).is_greater(3)
	for m: int in masks:
		assert_int(m & CollisionLayers.NPCS).is_equal(0)


func test_a_player_attack_on_top_of_a_citizen_leaves_it_untouched() -> void:
	_district()
	_player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)])
	var hb: Hitbox = HeroKit.make_hitbox("Test")
	add_child(hb)
	hb.global_position = c.global_position
	(hb.get_child(0) as CollisionShape2D).shape.radius = 40.0
	hb.monitoring = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_array(hb.get_overlapping_bodies()).not_contains([c])
	assert_bool(is_instance_valid(c) and c.is_inside_tree()).is_true()
	hb.queue_free()


func test_enemies_chase_the_player_and_never_a_citizen() -> void:
	_district()
	var p: Player = _player(Vector2(700, 380))
	_citizen(Vector2(130, 100), [Vector2(130, 100)])
	var e: Enemy = _enemy(Vector2(100, 100))
	e.step(DT)
	assert_object(e.target).is_same(p)
	for t: Node in get_tree().get_nodes_in_group(&"enemies"):
		assert_bool((t as Node) is Citizen).is_false()
	for info: Node in get_tree().get_nodes_in_group(&"players"):
		assert_bool((info as Node) is Citizen).is_false()


# --- ambient lines ---

func test_a_player_within_60_px_hears_one_line_per_20_seconds() -> void:
	_district()
	var p: Player = _player(Vector2(700, 380))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(400, 200)],
		PackedStringArray(["Morning.", "Taxes again."]))
	var said: Array[String] = []
	c.line_said.connect(func(t: String) -> void: said.append(t))
	_tick(c, 10)
	assert_array(said).is_empty()
	p.global_position = Vector2(440, 200)
	_tick(c, 1)
	assert_array(said).is_equal(["Morning."])
	assert_bool(c.bubble.is_showing()).is_true()
	assert_str(c.bubble.text).is_equal("Morning.")
	_tick(c, int(19.5 / DT))
	assert_int(said.size()).is_equal(1)
	_tick(c, int(0.6 / DT))
	assert_array(said).is_equal(["Morning.", "Taxes again."])


func test_lines_use_speech_bubbles_never_the_dialogue_box() -> void:
	_district()
	var c: Citizen = _citizen(Vector2(400, 200))
	assert_object(c.bubble).is_instanceof(SpeechBubble)
	assert_bool((c as Node) is Talkable).is_false()
	assert_bool(c.is_in_group(&"interactables")).is_false()


# --- sleep ---

func test_it_sleeps_beyond_the_sim_radius() -> void:
	_district(Rect2(0, 0, 4000, 400))
	var p: Player = _player(Vector2(2100, 200))
	var c: Citizen = _citizen(Vector2(400, 200), [Vector2(800, 200)],
		PackedStringArray(["Zzz."]))
	_tick(c, 60)
	assert_bool(c.sleeping).is_true()
	assert_vector(c.global_position).is_equal(Vector2(400, 200))
	# A sleeping citizen ignores landed attacks too.
	c.notice_hit(Vector2(420, 200))
	assert_bool(c.is_scattering()).is_false()
	p.global_position = Vector2(1900, 200)
	_tick(c, 60)
	assert_bool(c.sleeping).is_false()
	assert_float(c.global_position.x).is_greater(440.0)


func test_without_a_district_it_is_not_kept_to_an_area() -> void:
	_player(Vector2(100, 380))
	var c: Citizen = _citizen(Vector2(100, 100), [Vector2(400, 100)], PackedStringArray(),
		&"nowhere")
	assert_object(c.district).is_null()
	_tick(c, 60)
	assert_float(c.global_position.x).is_equal_approx(150.0, 0.5)
