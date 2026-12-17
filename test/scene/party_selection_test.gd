extends GdUnitTestSuite
## Slice 3 chunk 1, plan section 4.1: roster and party selection at a
## Campfire (in the Lab), Rest healing the whole roster, Travel gone from
## the Campfire menu, per-player parties, and the F1 Recruit Vampire button.
##
## Every test uses its own GameState on a temporary save directory and its
## own SceneRouter, as in world_test.gd.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/party_selection_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("party_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _lab(recruit_vampire: bool = true) -> Region:
	_gs.new_game()
	if recruit_vampire:
		_gs.recruit_hero(&"vampire")
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _menu(index: int = 1) -> CampfireMenu:
	var p: Player = _p(index)
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(p)
	return p.modal as CampfireMenu


func _party_page(index: int = 1) -> CampfireMenu:
	var menu: CampfireMenu = _menu(index)
	assert_bool(menu.select_item("Party")).is_true()
	menu.choose()
	assert_int(menu.page).is_equal(CampfireMenu.Page.PARTY)
	return menu


## Presses the hero's row on the Party page.
func _press(menu: CampfireMenu, id: StringName) -> void:
	menu.select(menu.pending.recruited.find(id))
	menu.choose()


## From the default party (Brute, Gunslinger) to Vampire, Brute.
func _pick_vampire_brute(menu: CampfireMenu) -> void:
	_press(menu, &"gunslinger")  # to the front
	_press(menu, &"gunslinger")  # out
	_press(menu, &"vampire")  # in, second
	_press(menu, &"vampire")  # to the front


func _ids(a: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in a:
		out.append(StringName(id))
	return out


func _hp(p: Player, id: StringName) -> float:
	return p.slot_for(id).health.current


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


# --- the menu ---

func test_the_campfire_menu_has_rest_party_map_and_ledger_and_no_travel() -> void:
	_lab()
	var menu: CampfireMenu = _menu()
	assert_array(menu.items()).is_equal(["Rest", "Party", "Map", "Ledger"])
	assert_bool(menu.items().has("Travel")).is_false()
	assert_bool(_region().has_method(&"travel_to")).is_false()


func test_the_party_page_lists_the_roster_with_party_places() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	assert_array(menu.items()).is_equal(["[1] Brute", "[2] Gunslinger", "[ ] Vampire"])
	assert_array(menu.info_lines()).is_equal([CampfireMenu.PARTY_HINT])
