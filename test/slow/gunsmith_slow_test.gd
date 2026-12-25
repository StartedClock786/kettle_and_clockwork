extends GdUnitTestSuite
## Slice 2 chunk 9 (plan section 4.6): the Gunsmith stall and shop in the
## Camp Hub, the purchase flow, and the Gunslinger kit and Projectile reading
## max bounces, shot damage, volley count and volley fan through the
## StatResolver.
##
## Shop tests run the Camp Hub through their own SceneRouter and GameState on
## a temporary save directory (as world_test does). Kit tests use a bare rig,
## as gunslinger_kit_test does, with an injected UpgradeState.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/gunsmith_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const R2: StringName = &"gs_ricochet_2"
const HEAVY: StringName = &"gs_heavy_rounds"
const WIDE: StringName = &"gs_wide_volley"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("gunsmith_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Input.action_release("p1_interact")
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- kit: upgrades in the field (bare rig, injected upgrades) ---

func _rig(owned: Array[StringName]) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	var u := UpgradeState.new(Tuning.upgrades.to_specs())
	u.owned.append_array(owned)
	(p.kits[1] as GunslingerKit).upgrades = u
	return p


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, attack, skill)
		await get_tree().physics_frame


func _shots(p: Player) -> Array:
	var got: Array = []
	(p.kits[1] as GunslingerKit).shot_fired.connect(func(b: Projectile) -> void: got.append(b))
	return got


## Fires one shot down a column of five Walkers 100 px apart; returns the
## bounce count.
func _bounces_down_a_column(p: Player) -> int:
	for i: int in 5:
		_walker(Vector2(120, 100 * i))
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	var got: Array = []
	(shots[0] as Projectile).bounced.connect(func(t: Node2D, _d: float) -> void: got.append(t))
	await _drive(p, 70)
	return got.size()
const WALKER_HP: float = 40.0
const R3: StringName = &"gs_ricochet_3"


# --- helpers ---

func _camp() -> Region:
	_gs.new_game()
	return _router.start_game()


func _p1() -> Player:
	return _router.current_region().player(1)


func _stall() -> GunsmithStall:
	return _router.current_region().gunsmith_stall()


func _shop() -> GunsmithShop:
	return _stall().interact(_p1())


## Cores, Gear Scrap and Wax Seals, with coins to spare: each move's coin
## price has its own tests in stall_level_test.gd.
func _give(cores: int, brass: int, wax: int, coins: int = 100) -> void:
	_gs.add_coins(coins)
	_gs.add_cores(cores)
	_gs.add_material(Wallet.BRASS_SCRAP, brass)
	_gs.add_material(Wallet.WAX_SEAL, wax)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


@warning_ignore("unused_parameter")
func test_bullet_bounces_by_ricochet_level(owned: Array, expected: int, test_parameters := [
		[[], 1], [["gs_ricochet_2"], 2], [["gs_ricochet_2", "gs_ricochet_3"], 3]]) -> void:
	var ids: Array[StringName] = []
	for id: Variant in owned:
		ids.append(StringName(id))
	var p: Player = _rig(ids)
	assert_int(await _bounces_down_a_column(p)).is_equal(expected)


func test_heavier_rounds_does_not_change_the_volley_damage() -> void:
	var p: Player = _rig([HEAVY])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	for b: Variant in shots:
		assert_float((b as Projectile).damage).is_equal(8.0)
	await _drive(p, 70)


func test_wide_volley_fires_7_bullets_across_80_degrees() -> void:
	var p: Player = _rig([WIDE])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	assert_int(shots.size()).is_equal(7)
	var first: float = rad_to_deg((shots[0] as Projectile).flight.direction.angle())
	var last: float = rad_to_deg((shots[6] as Projectile).flight.direction.angle())
	assert_float(first).is_equal_approx(-40.0, 0.001)
	assert_float(last).is_equal_approx(40.0, 0.001)
	await _drive(p, 70)


func test_volley_bullets_also_use_the_upgraded_bounces() -> void:
	var p: Player = _rig([R2])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	for b: Variant in shots:
		assert_int((b as Projectile).chain.max_bounces).is_equal(2)
	await _drive(p, 70)


func test_f1_base_edits_still_apply_under_owned_upgrades() -> void:
	var p: Player = _rig([R2, HEAVY, WIDE])
	Tuning.globals.max_bounces = 2
	Tuning.hero(&"gunslinger").attack_damage = 20.0
	Tuning.hero(&"gunslinger").fan_count = 3
	Tuning.hero(&"gunslinger").fan_spread_deg = 40.0
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	var shot: Projectile = shots[0] as Projectile
	assert_float(shot.damage).is_equal_approx(24.0, 0.0001)
	assert_int(shot.chain.max_bounces).is_equal(3)
	await _drive(p, 1, false, true)
	assert_int(shots.size()).is_equal(1 + 5)
	assert_float(rad_to_deg((shots[1] as Projectile).flight.direction.angle())) \
		.is_equal_approx(-30.0, 0.001)
	await _drive(p, 70)


func test_without_upgrades_the_slice1_values_hold() -> void:
	var p: Player = _rig([])
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	assert_float((shots[0] as Projectile).damage).is_equal(10.0)
	assert_int((shots[0] as Projectile).chain.max_bounces).is_equal(1)
	await _drive(p, 70)


# --- stall and shop ---

func test_the_camp_hub_has_a_gunsmith_stall_and_the_field_has_none() -> void:
	_camp()
	assert_object(_stall()).is_not_null()
	assert_bool(_stall().is_in_group(&"interactables")).is_true()
	_router.go_to(&"test_field", &"field_fire")
	assert_object(_router.current_region().gunsmith_stall()).is_null()


func test_heavier_rounds_shot_deals_12() -> void:
	var p: Player = _rig([HEAVY])
	var w: Walker = _walker(Vector2(120, 0))
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	assert_float((shots[0] as Projectile).damage).is_equal_approx(12.0, 0.0001)
	await _drive(p, 40)
	assert_float(w.health.current).is_equal_approx(WALKER_HP - 12.0, 0.0001)
