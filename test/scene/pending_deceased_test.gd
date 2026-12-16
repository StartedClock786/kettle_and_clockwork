extends GdUnitTestSuite
## Slice 4 chunk 7 (plan section 4.8 quest 2): *Pending Deceased*'s Hall of
## Windows in place, in the real Citadel interior with a real GameState and
## router. The hall holds the display, the six windows, the four read clues,
## Mrs. Higgle and Pendleworth on his bench; the windows hand the card in
## (stamps, rejections and their shredder, saved at once); the Stamp Card
## shows only inside the hall while stage 1 runs; Pendleworth walks to
## Window 1 for the last stage; the montage ends on the ticket held and the
## hall is empty after it. The Stamp Card leaving with the hall (a trip to
## the Citadel), and the whole quest through real talks with a quit and
## continue at every stage, are in test/slow/pending_deceased_slow_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = PendingDeceased.QUEST
const R := StampChain.Result
const ORDER: Array[int] = [3, 4, 6, 2, 5, 1]

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("pending_%d" % Time.get_ticks_usec())
	_dirs.append(_dir)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after() -> void:
	for dir: String in _dirs:
		SaveStoreTestHelper.remove_tree(dir)


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _stage() -> int:
	return _gs.quests.state.stage(QUEST)


func _hall() -> Region:
	_router.go_to(PendingDeceased.HALL, &"door")
	_controller().auto_step = false
	if _pendleworth() != null:
		_pendleworth().auto_step = false
	for w: HallWindow in _windows():
		w.auto_step = false
	return _region()


func _controller() -> PendingHall:
	return _region().get_node_or_null("PendingHall") as PendingHall


func _pendleworth() -> Pendleworth:
	return _region().get_node_or_null("Pendleworth") as Pendleworth


func _higgle() -> HallClue:
	return _region().get_node_or_null("MrsHiggle") as HallClue


func _window(n: int) -> HallWindow:
	return _region().get_node_or_null("Window%d" % n) as HallWindow


func _windows() -> Array[HallWindow]:
	var out: Array[HallWindow] = []
	for n: int in range(1, 7):
		out.append(_window(n))
	return out


## Hands the card in at window [param n] as player 1, standing in front.
func _hand_in(n: int) -> StampChain.Result:
	var w: HallWindow = _window(n)
	_p().global_position = w.global_position + Vector2(0, 34)
	return w.interact(_p())


## Starts the quest as Pendleworth's first talk does (its TALK event).
func _start() -> void:
	_gs.quest_event(QuestStageDef.Objective.TALK, PendingDeceased.PENDLEWORTH)
	assert_int(_stage()).is_equal(PendingDeceased.CHAIN_STAGE)


func _cards() -> Array:
	var out: Array = []
	for node: Node in get_tree().get_nodes_in_group(&"stamp_cards"):
		if not node.is_queued_for_deletion():
			out.append(node)
	return out


func _walk_pendleworth() -> void:
	for i: int in 100:
		_pendleworth().tick(0.1)
		if _pendleworth().state == Pendleworth.State.AT_WINDOW:
			break


func _run_montage() -> void:
	for i: int in 200:
		_controller().tick(0.1)
		_pendleworth().tick(0.1)
		if _pendleworth().is_gone():
			break


# --- placement ---

func test_the_hall_holds_its_windows_clues_and_people() -> void:
	_hall()
	assert_object(_controller()).is_not_null()
	for n: int in range(1, 7):
		var w: HallWindow = _window(n)
		assert_object(w).override_failure_message("window %d" % n).is_not_null()
		assert_int(w.window).is_equal(n)
		assert_str(w.stamp_name()).is_equal(StampChain.STAMP_NAMES[n])
		assert_bool(w.is_in_group(&"interactables")).is_true()
		# In a row along the north wall, 1 at the west end.
		assert_float(w.global_position.y).is_equal(56.0)
		if n > 1:
			assert_float(w.global_position.x).is_greater(_window(n - 1).global_position.x)
	var p: Pendleworth = _pendleworth()
	assert_object(p).is_not_null()
	assert_str(String(p.npc_id)).is_equal("pendleworth")
	assert_str(p.speaker_name).is_equal("Pendleworth")
	assert_str(p.dialogue_file).is_equal(PendingDeceased.DIALOGUE)
	assert_vector(p.global_position).is_equal(p.bench_point)
	assert_int(p.state).is_equal(Pendleworth.State.ON_BENCH)
	var clues: Dictionary = {"Poster": ["hall_poster", "Read"], "Leaflet": ["hall_leaflet", "Read"],
		"Plaque": ["hall_plaque", "Read"], "Note": ["hall_note", "Read"],
		"MrsHiggle": ["mrs_higgle", "Talk"]}
	for node_name: String in clues:
		var c: HallClue = _region().get_node_or_null(node_name) as HallClue
		assert_object(c).override_failure_message(node_name).is_not_null()
		assert_str(String(c.npc_id)).is_equal(clues[node_name][0])
		assert_str(c.prompt_text()).is_equal(clues[node_name][1])
		assert_str(c.dialogue_file).is_equal(PendingDeceased.DIALOGUE)
	# The leaflet is at Window 4, the note at Window 5, the plaque at Window 6.
	for pair: Array in [["Leaflet", 4], ["Note", 5], ["Plaque", 6]]:
		var c: Node2D = _region().get_node(pair[0]) as Node2D
		var nearest: int = 0
		var best: float = INF
		for w: HallWindow in _windows():
			var d: float = w.global_position.distance_to(c.global_position)
			if d < best:
				best = d
				nearest = w.window
		assert_int(nearest).override_failure_message(pair[0]).is_equal(pair[1])
	assert_str(_controller().display_text()).is_equal("NOW SERVING: 1")
	# An interior: no phase swaps anyone.
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(p.visible).is_true()
	assert_bool(_higgle().visible).is_true()


# --- the windows ---

func test_before_the_quest_a_window_only_says_take_a_ticket() -> void:
	_hall()
	assert_int(_hand_in(3)).is_equal(R.UNKNOWN)
	assert_str(_window(3).last_stamp.text).is_equal(HallWindow.TAKE_A_TICKET)
	assert_int(_stage()).is_equal(-1)
	assert_dict(_gs.data.counters).is_empty()


func test_a_window_stamps_its_box_and_saves_it_at_once() -> void:
	_start()
	_hall()
	assert_int(_hand_in(3)).is_equal(R.STAMPED)
	assert_str(_window(3).last_stamp.text).is_equal("PROOF OF EXISTENCE")
	assert_bool(_window(3).is_stamped()).is_true()
	assert_int(_on_disk().counter(PendingDeceased.CARD)).is_equal(StampChain.bit(3))
	assert_int(_on_disk().counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(1)
	assert_int(_hand_in(3)).is_equal(R.ALREADY)
	assert_str(_window(3).last_stamp.text).is_equal(HallWindow.ALREADY)


func test_a_too_early_window_rejects_shreds_the_card_and_takes_the_next_ticket() -> void:
	_start()
	_hall()
	_hand_in(3)
	_hand_in(4)
	assert_int(_hand_in(1)).is_equal(R.REJECTED)
	assert_str(_window(1).last_stamp.text).is_equal(HallWindow.REJECTED)
	assert_float(_window(1).shredding).is_greater(0.0)
	_window(1).tick(HallWindow.SHRED_TIME)
	assert_float(_window(1).shredding).is_equal(0.0)
	assert_str(_pendleworth().bubble.text).is_equal(Pendleworth.CHEERFUL)
	var disk: SaveData = _on_disk()
	assert_int(disk.counter(PendingDeceased.CARD)).is_equal(0)
	assert_int(disk.counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(0)
	assert_int(disk.counter(PendingDeceased.TICKET)).is_equal(9813)
	assert_bool(_window(3).is_stamped()).is_false()
	# One rejection, one ticket.
	assert_int(_hand_in(6)).is_equal(R.REJECTED)
	assert_int(_on_disk().counter(PendingDeceased.TICKET)).is_equal(9814)


# --- the Stamp Card ---

func test_both_players_inside_see_the_same_card() -> void:
	_gs.player_count = 2
	_gs.new_game()
	_router.start_game()
	_start()
	_hall()
	assert_object(_p(2)).is_not_null()
	_controller().tick(0.1)
	var cards: Array[StampCard] = _controller().cards()
	assert_array(cards).has_size(2)
	assert_object(cards[1].get_parent()).is_same(_p(2).get_node("HUD"))
	# Player 2 hands one in: both cards read it.
	_window(3).interact(_p(2))
	for c: StampCard in cards:
		assert_array(c.chain().stamped_windows()).is_equal([3])


# --- Window 1, the last talk and the montage ---

func test_the_sixth_box_sends_pendleworth_to_window_one_and_closes_the_windows() -> void:
	_start()
	_hall()
	for w: int in ORDER:
		assert_int(_hand_in(w)).is_equal(R.STAMPED)
	assert_str(_window(1).last_stamp.text).is_equal(HallWindow.NOBODY)
	for w: HallWindow in _windows():
		w.tick(0.1)
		assert_bool(w.is_in_group(&"interactables")).is_false()
	_pendleworth().tick(0.1)
	assert_int(_pendleworth().state).is_equal(Pendleworth.State.WALKING)
	assert_bool(_pendleworth().is_in_group(&"interactables")).is_false()
	_walk_pendleworth()
	assert_vector(_pendleworth().global_position).is_equal(_pendleworth().window_point)
	assert_bool(_pendleworth().is_in_group(&"interactables")).is_true()
	# He stands in front of Window 1.
	assert_float(_pendleworth().global_position.distance_to(_window(1).global_position)).is_less(48.0)
	# A hall loaded at this stage has him there at once.
	_hall()
	assert_int(_pendleworth().state).is_equal(Pendleworth.State.AT_WINDOW)
	assert_vector(_pendleworth().global_position).is_equal(_pendleworth().window_point)


func test_the_montage_ends_on_the_ticket_held_and_empties_the_hall() -> void:
	_start()
	_hall()
	_hand_in(5)
	_hand_in(2)
	for w: int in ORDER:
		_hand_in(w)
	_walk_pendleworth()
	assert_str(_controller().display_text()).is_equal("NOW SERVING: 1")
	# The talk at Window 1 ends (its TALK event): stamp, Core, done.
	_gs.quest_event(QuestStageDef.Objective.TALK, PendingDeceased.PENDLEWORTH)
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_array(_gs.data.stamps).is_equal([&"pending_deceased"] as Array[StringName])
	assert_int(_gs.data.wallet.cores).is_equal(1)
	_controller().tick(0.05)
	assert_bool(_controller().is_montage_running()).is_true()
	assert_int(_controller().ghosts_left).is_equal(PendingHall.GHOSTS)
	var seen: Array[int] = []
	var thunks: int = 0
	var last: WorldStamp = null
	for i: int in 200:
		_controller().tick(0.1)
		_pendleworth().tick(0.1)
		seen.append(_controller().display_number())
		if _controller().last_stamp != last:
			last = _controller().last_stamp
			thunks += 1
			assert_str(last.text).is_equal(PendingHall.THUNK)
		if _pendleworth().is_gone():
			break
	assert_int(thunks).is_equal(PendingHall.GHOSTS)
	assert_int(_controller().ghosts_left).is_equal(0)
	assert_bool(_controller().is_montage_running()).is_false()
	# The display flips up, never down, and stops at the ticket held.
	for i: int in range(1, seen.size()):
		assert_int(seen[i]).is_greater_equal(seen[i - 1])
	assert_int(seen[-1]).is_equal(9814)
	assert_str(_controller().display_text()).is_equal("NOW SERVING: 9,814")
	assert_bool(_pendleworth().is_gone()).is_true()
	assert_bool(_pendleworth().is_in_group(&"interactables")).is_false()
	assert_object(_pendleworth().interact(_p())).is_null()
	assert_bool(_higgle().is_gone()).is_true()
	assert_bool(_higgle().is_in_group(&"interactables")).is_false()
	# Reloaded: empty at once, the ticket on the display, the windows shut.
	_hall()
	assert_bool(_pendleworth().is_gone()).is_true()
	assert_bool(_higgle().is_gone()).is_true()
	assert_int(_controller().ghosts_left).is_equal(0)
	assert_bool(_controller().is_montage_running()).is_false()
	assert_str(_controller().display_text()).is_equal("NOW SERVING: 9,814")
	for w: HallWindow in _windows():
		assert_bool(w.is_in_group(&"interactables")).is_false()
		assert_int(w.interact(_p())).is_equal(R.UNKNOWN)
	assert_int(_gs.data.wallet.cores).is_equal(1)


func test_a_flawless_run_reads_now_serving_9812() -> void:
	_start()
	_hall()
	for w: int in ORDER:
		_hand_in(w)
	_walk_pendleworth()
	_gs.quest_event(QuestStageDef.Objective.TALK, PendingDeceased.PENDLEWORTH)
	_run_montage()
	assert_str(_controller().display_text()).is_equal("NOW SERVING: 9,812")
