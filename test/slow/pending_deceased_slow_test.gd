extends GdUnitTestSuite
## Slice 4 chunk 7, the slow half of pending_deceased_test.gd (test/scene):
## the Stamp Card leaves with the hall (a trip out to the Citadel and back),
## and the whole of *Pending Deceased* through real talks and real windows
## in the real Hall of Windows, with a quit and continue at every stage (the
## identical state comes back each time): one flawless run ("NOW SERVING:
## 9,812") and one with two rejections ("NOW SERVING: 9,814").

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


## Talks to [param npc] as player 1 to the end, taking choice [param pick].
func _talk(npc: Talkable, pick: int = 0) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return []
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## Quits and continues: the live save must equal the file, and stays equal
## after the reload.
func _quit_and_continue() -> void:
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(before)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(before)


# --- the Stamp Card leaves with the hall ---

func test_the_stamp_card_shows_only_inside_the_hall_while_the_chain_runs() -> void:
	_hall()
	_controller().tick(0.1)
	assert_array(_cards()).is_empty()
	_start()
	_controller().tick(0.1)
	assert_array(_cards()).has_size(1)
	var card: StampCard = _controller().cards()[0]
	assert_object(card.get_parent()).is_same(_p().get_node("HUD"))
	assert_str(card.ticket_text()).is_equal("Ticket #9,812")
	_hand_in(3)
	assert_array(card.chain().stamped_windows()).is_equal([3])
	_hand_in(2)
	assert_str(card.ticket_text()).is_equal("Ticket #9,813")
	assert_array(card.chain().stamped_windows()).is_empty()
	# Out of the hall: no card (outdoors, the chain still runs).
	_router.go_to(WorldMap.CITADEL, &"hall_of_windows_door")
	await get_tree().process_frame
	assert_array(_cards()).is_empty()
	assert_object(_p().get_node("HUD").get_node_or_null("StampCard")).is_null()
	# Back in: the card again, as saved.
	_hall()
	_controller().tick(0.1)
	assert_array(_cards()).has_size(1)
	assert_str(_controller().cards()[0].ticket_text()).is_equal("Ticket #9,813")
	# The sixth box: the stage moves on and the card goes.
	for w: int in ORDER:
		_hand_in(w)
	assert_int(_stage()).is_equal(PendingDeceased.FINAL_STAGE)
	_controller().tick(0.1)
	await get_tree().process_frame
	assert_array(_cards()).is_empty()


# --- the whole quest, quit and continue at every stage ---

## [param rejections]: windows handed in too early, one after another, before
## the run (each takes the next ticket).
func _run_whole_quest(rejections: Array[int]) -> void:
	# Stage 0: Pendleworth on his bench, ticket #9,812.
	_hall()
	var lines: Array[String] = await _talk(_pendleworth())
	assert_bool(lines.has("I'm next. I've been next for forty years. I'm sure it's any minute now.")).is_true()
	assert_int(_stage()).is_equal(PendingDeceased.CHAIN_STAGE)
	assert_int(_gs.data.wallet.cores).is_equal(0)
	_quit_and_continue()
	# Stage 1: the windows. Rejections first, a reload in the middle.
	_hall()
	for w: int in rejections:
		assert_int(_hand_in(w)).is_equal(R.REJECTED)
	var ticket: int = 9812 + rejections.size()
	assert_int(PendingDeceased.ticket(_gs.data)).is_equal(ticket)
	for w: int in [3, 4, 6]:
		assert_int(_hand_in(w)).is_equal(R.STAMPED)
	# Asking him about Final Processing moves nothing.
	lines = await _talk(_pendleworth())
	assert_bool(lines.has("Final Processing requires Medical Confirmation and proof of payment. No exceptions.")).is_true()
	assert_int(_stage()).is_equal(PendingDeceased.CHAIN_STAGE)
	_quit_and_continue()
	_hall()
	_controller().tick(0.1)
	var card: StampCard = _controller().cards()[0]
	assert_array(card.chain().stamped_windows()).is_equal([3, 4, 6])
	assert_str(card.ticket_text()).is_equal("Ticket #%s" % StampChain.format_number(ticket))
	for w: int in [2, 5, 1]:
		assert_int(_hand_in(w)).is_equal(R.STAMPED)
	assert_int(_stage()).is_equal(PendingDeceased.FINAL_STAGE)
	_quit_and_continue()
	# Stage 2: he is at Window 1 after a reload.
	_hall()
	assert_int(_pendleworth().state).is_equal(Pendleworth.State.AT_WINDOW)
	lines = await _talk(_pendleworth())
	assert_bool(lines.has("...Oh. *Oh.* It was me. I was Final Processing.")).is_true()
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)
	assert_array(_gs.data.stamps).is_equal([&"pending_deceased"] as Array[StringName])
	assert_array(_gs.data.key_items).contains([StampBook.SLIP])
	_run_montage()
	assert_str(_controller().display_text()).is_equal(
		"NOW SERVING: %s" % StampChain.format_number(ticket))
	_quit_and_continue()
	_hall()
	assert_bool(_pendleworth().is_gone()).is_true()
	assert_str(_controller().display_text()).is_equal(
		"NOW SERVING: %s" % StampChain.format_number(ticket))
	assert_int(_gs.data.wallet.cores).is_equal(1)
	assert_array(_gs.data.stamps).has_size(1)


func test_a_flawless_run() -> void:
	await _run_whole_quest([] as Array[int])


func test_a_run_with_two_rejections() -> void:
	await _run_whole_quest([1, 4] as Array[int])


## Slice 4 chunk 8 (found by the Slice 3 main path's bot): a player who
## stays beside Window 1, where the card went in last, can talk to
## Pendleworth through the sensor once he arrives there.
func test_a_player_waiting_at_window_one_can_talk_to_him_when_he_arrives() -> void:
	_hall()
	_start()
	for w: int in ORDER:
		assert_int(_hand_in(w)).is_equal(R.STAMPED)
	assert_int(_stage()).is_equal(PendingDeceased.FINAL_STAGE)
	# Waiting where the card went in, below Window 1 (his spot).
	_p().global_position = _window(1).global_position + Vector2(0, 72)
	var pw: Pendleworth = _pendleworth()
	pw.auto_step = true
	for i: int in 240:
		await get_tree().physics_frame
		if pw.state == Pendleworth.State.AT_WINDOW:
			break
	assert_int(pw.state).is_equal(Pendleworth.State.AT_WINDOW)
	for i: int in 3:
		await get_tree().physics_frame
		await get_tree().process_frame
	assert_bool(_p().try_interact()).is_true()
	assert_object(_p().modal).is_not_null()
	assert_object((_p().modal as DialogueBox).talkable).is_same(pw)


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
