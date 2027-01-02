extends GdUnitTestSuite
## Eel Lady Plan parts 2 and 3, the pure half: her points and stages ([EelLady]), the
## save that keeps them, her two shop rows, and the round with the net
## ([FishCatch]). Play is in test/slow/eel_lady_stages_test.gd.

const DT: float = 1.0 / 60.0
const C: StringName = &"citadel"
const P := FishCatch.Phase

var e: EconomyTuning


func before_test() -> void:
	e = EconomyTuning.new()


# --- points and stages ---

func _rests_to_stage_2(her: EelLady, buys: bool) -> int:
	for n: int in range(1, 20):
		if buys:
			her.buy_eels()
		if her.rest(e):
			assert_int(her.stage).is_equal(2)
			return n
	return -1


func test_three_rests_alone_and_two_with_eels_before_each() -> void:
	assert_int(_rests_to_stage_2(EelLady.new(), false)).is_equal(3)
	assert_int(_rests_to_stage_2(EelLady.new(), true)).is_equal(2)


func test_stage_3_after_six_rests_alone_and_four_with_eels() -> void:
	for buys: bool in [false, true]:
		var her := EelLady.new()
		var stages: Array[int] = []
		for n: int in 4 if buys else 6:
			assert_bool(her.is_known()).is_false()
			if buys:
				her.buy_eels()
			her.rest(e)
			stages.append(her.stage)
		assert_array(stages).is_equal(([1, 2, 2, 3] if buys else [1, 1, 2, 2, 2, 3]) as Array[int])
		assert_bool(her.is_known()).is_true()


## A save from before part 3: stage 2, six points saved up, any number of rests
## at the last stage there was. Not a rest earlier than two.
func test_a_save_waiting_at_stage_2_moves_up_at_the_next_rest() -> void:
	var data := SaveData.new()
	data.eel_lady.stage = 2
	data.eel_lady.points = 6
	data.eel_lady.rests = 4
	var text: String = SaveCodec.encode(data)
	var her: EelLady = SaveCodec.decode(text).data.eel_lady
	assert_bool(her.rest(e)).is_true()
	assert_array([her.stage, her.points, her.rests]).is_equal([3, 2, 0])
	her = SaveCodec.decode(text).data.eel_lady
	her.rests = 0
	assert_bool(her.rest(e)).is_false()
	assert_bool(her.rest(e)).is_true()


## She fishes and sells at stage 3 as at stage 2.
func test_stage_3_keeps_the_net() -> void:
	var her := EelLady.new()
	her.stage = 3
	assert_bool(her.has_net()).is_true()


func test_the_licence_saves_a_rest_and_counts_once() -> void:
	var her := EelLady.new()
	assert_bool(her.pay_licence(e)).is_true()
	assert_bool(her.pay_licence(e)).is_false()
	assert_int(her.points).is_equal(2)
	assert_int(_rests_to_stage_2(her, false)).is_equal(2)


func test_eels_count_once_per_rest() -> void:
	var her := EelLady.new()
	assert_bool(her.buy_eels()).is_true()
	assert_bool(her.buy_eels()).is_false()
	assert_int(her.purchases).is_equal(1)
	her.rest(e)
	assert_int(her.points).is_equal(3)
	assert_bool(her.buy_eels()).is_true()


## However much is banked, a stage takes two rests.
func test_never_a_stage_in_one_rest() -> void:
	var her := EelLady.new()
	her.points = 500
	her.buy_eels()
	her.pay_licence(e)
	assert_bool(her.rest(e)).is_false()
	assert_int(her.stage).is_equal(1)
	assert_bool(her.rest(e)).is_true()
	assert_int(her.stage).is_equal(2)
	assert_int(her.rests).is_equal(0)


func test_spare_points_carry_over() -> void:
	var her := EelLady.new()
	her.pay_licence(e)
	_rests_to_stage_2(her, true)
	assert_int(her.points).is_equal(2)


## At the last stage built she saves for one more stage and no further.
func test_at_the_last_stage_she_keeps_one_stages_worth() -> void:
	var her := EelLady.new()
	for i: int in 30:
		her.buy_eels()
		her.rest(e)
	her.pay_licence(e)
	assert_int(her.stage).is_equal(EelLady.LAST)
	assert_int(her.points).is_equal(e.eel_stage_points)
	assert_bool(her.raise_stage()).is_false()


func test_every_number_is_tunable() -> void:
	e.eel_stage_points = 10
	e.eel_rest_points = 3
	assert_int(_rests_to_stage_2(EelLady.new(), false)).is_equal(4)
	e.eel_min_rests = 6
	assert_int(_rests_to_stage_2(EelLady.new(), false)).is_equal(6)


# --- the save ---

func test_the_save_keeps_everything_about_her() -> void:
	var data := SaveData.new()
	data.eel_lady.stage = 3
	data.eel_lady.points = 4
	data.eel_lady.rests = 1
	data.eel_lady.buy_eels()
	data.eel_lady.licence = true
	data.set_flag(EelLady.NET_TOLD, true)
	data.set_flag(EelLady.HOUSE_TOLD, true)
	var r: SaveDecodeResult = SaveCodec.decode(SaveCodec.encode(data))
	assert_int(r.file_version).is_equal(6)
	var her: EelLady = r.data.eel_lady
	assert_array([her.stage, her.points, her.rests, her.bought, her.purchases, her.licence]) \
		.is_equal([3, 4, 1, true, 1, true])
	assert_bool(r.data.flag(EelLady.NET_TOLD)).is_true()
	assert_bool(r.data.flag(EelLady.HOUSE_TOLD)).is_true()
	assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(data))


func test_old_saves_load_and_start_at_stage_1() -> void:
	var v4: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	v4.erase("eel_lady")
	v4.erase("mud_kid")
	v4["version"] = 4
	var texts: Array[String] = [JSON.stringify(v4)]
	for path: String in ["res://test/fixtures/slice2_save_v1.json",
			"res://test/fixtures/slice3_save_v2.json", "res://test/fixtures/slice4_save_v3.json"]:
		texts.append(FileAccess.get_file_as_string(path))
	for i: int in texts.size():
		var r: SaveDecodeResult = SaveCodec.decode(texts[i])
		assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
		assert_int(r.file_version).is_equal([4, 1, 2, 3][i])
		var her: EelLady = r.data.eel_lady
		assert_array([her.stage, her.points, her.rests, her.bought, her.purchases, her.licence]) \
			.is_equal([1, 0, 0, false, 0, false])
	# Nothing else of a version 4 save changes.
	var back: Dictionary = SaveCodec.to_dict(SaveCodec.decode(texts[0]).data)
	back.erase("eel_lady")
	back.erase("mud_kid")
	back["version"] = 4
	assert_dict(back).is_equal(v4)


func test_bad_values_are_clamped() -> void:
	var her: EelLady = SaveCodec.decode(JSON.stringify({"version": 5,
		"eel_lady": {"stage": 9, "points": -3, "rests": "x", "licence": 1}})).data.eel_lady
	assert_array([her.stage, her.points, her.rests, her.licence]).is_equal([5, 0, 0, false])
	assert_int(SaveCodec.decode("{\"version\": 5, \"eel_lady\": 7}").data.eel_lady.stage).is_equal(1)


# --- the shop rows ---

func test_her_rows_their_prices_and_when_they_are_sold_out() -> void:
	var data := SaveData.new()
	assert_array(BrassGoods.for_shop(&"eel_mongers_shack")).is_equal(
		[GagItems.EEL, BrassGoods.EELS, BrassGoods.EEL_LICENCE])
	assert_int(e.good_price(BrassGoods.EELS)).is_equal(2)
	assert_int(e.good_price(BrassGoods.EEL_LICENCE)).is_equal(3)
	assert_str(e.good_effect(BrassGoods.EELS)).contains("10%")
	for id: StringName in [BrassGoods.EELS, BrassGoods.EEL_LICENCE]:
		assert_bool(BrassGoods.give(data, id, C, 3)).is_true()
		assert_bool(BrassGoods.give(data, id, C, 3)).is_false()
	assert_array(data.gags_owned).is_empty()
	data.eel_lady.rest(e)
	assert_bool(BrassGoods.give(data, BrassGoods.EELS, C, 3)).is_true()
	assert_bool(BrassGoods.give(data, BrassGoods.EEL_LICENCE, C, 3)).is_false()


## Eels stay the weakest healing, by what is healed at once.
func test_eels_heal_least() -> void:
	assert_float(e.eels_heal).is_less(e.tonic_heal)
	assert_float(e.eels_heal).is_less(e.soup_share)
	assert_float(e.eels_heal).is_less(e.embers_heal)
	assert_float(e.eels_heal).is_less(e.salts_heal)


# --- the net ---

func _tuning(count: int = 5) -> CitizenTuning:
	var t := CitizenTuning.new()
	t.catch_count = count
	return t


func _with_net() -> FishCatch:
	var c := FishCatch.new()
	c.river = RiverFish.new()
	c.bait = Vector2(7080, 6732)
	c.sell(true)
	c.net_at = FishCatch.Net.BASKET  # taken from the rack on the way
	return c


func _run_until(c: FishCatch, t: CitizenTuning, phase: P) -> void:
	for i: int in 6000:
		if c.phase == phase:
			return
		c.step(DT, t)
	fail("never came to phase %d" % phase)


## Two or three fish a throw, both of them often; every fish in the net comes
## into the basket, in that order, and she throws until she has enough.
func test_several_fish_a_throw_and_all_of_them_into_the_basket() -> void:
	var t: CitizenTuning = _tuning()
	var sizes: Dictionary = {}
	for trip: int in 60:
		var c: FishCatch = _with_net()
		c.dice.seed = trip
		c.begin(t)
		var landed: Array[StringName] = []
		while c.is_working():
			var held: Array[StringName] = c.in_net.duplicate()
			var was: P = c.phase
			assert_bool(c.on_ground).is_true()
			assert_str(c.in_hand).is_empty()
			c.step(DT, t)
			if was == P.GRAB and c.phase == P.HOLD:
				sizes[c.in_net.size()] = int(sizes.get(c.in_net.size(), 0)) + 1
			if was == P.STOW and c.phase != P.STOW:
				assert_int(landed.size()).is_less(5)  # no throw too many
				landed.append_array(held)
				assert_array(c.in_net).is_empty()
				assert_array(c.basket).is_equal(landed)
		assert_bool(c.done).is_true()
		assert_int(c.basket.size()).is_between(5, 7)
	assert_array(sizes.keys()).contains_exactly_in_any_order([2, 3])
	for n: int in sizes.values():
		assert_int(n).is_greater(30)


func test_the_size_of_a_throw_is_tunable_and_the_shares_are_the_same() -> void:
	var t: CitizenTuning = _tuning(1)
	var on_disk: CitizenTuning = load("res://src/data/citizen_tuning.tres") as CitizenTuning
	assert_array([on_disk.net_min, on_disk.net_max]).is_equal([2, 3])
	t.net_min = 4
	t.net_max = 4
	t.catch_eel = 0.0
	t.catch_roach = 0.0
	var c: FishCatch = _with_net()
	c.begin(t)
	_run_until(c, t, P.NONE)
	assert_array(c.basket).is_equal([FishCatch.TROUT, FishCatch.TROUT, FishCatch.TROUT, FishCatch.TROUT])


func test_a_fright_at_every_step_of_the_throw_loses_only_what_is_in_the_net() -> void:
	var t: CitizenTuning = _tuning()
	for phase: P in P.values():
		if phase == P.NONE:
			continue
		var c: FishCatch = _with_net()
		c.begin(t)
		if phase not in [P.PUT_DOWN, P.TAKE_NET, P.PUT_NET, P.PICK_UP]:
			_run_until(c, t, P.STOW)
			_run_until(c, t, P.READY)
		_run_until(c, t, phase)
		var had: Array[StringName] = c.basket.duplicate()
		c.startle(t)
		assert_array(c.basket).is_equal(had)
		assert_array(c.in_net).is_empty()
		assert_bool(c.on_ground).is_false()
		c.begin(t)
		_run_until(c, t, P.NONE)
		assert_bool(c.done).is_true()
		assert_bool(c.net).is_true()
		assert_array(c.basket.slice(0, had.size())).is_equal(had)
		assert_int(c.basket.size()).is_greater_equal(5)


## She gets the net only at home, and there it hangs on its rack.
func test_the_net_comes_only_at_home_and_onto_the_rack() -> void:
	var t: CitizenTuning = _tuning(1)
	var c := FishCatch.new()
	c.river = RiverFish.new()
	c.bait = Vector2(7080, 6732)
	assert_bool(c.net).is_false()
	c.begin(t)
	_run_until(c, t, P.NONE)
	assert_int(c.basket.size()).is_equal(1)
	assert_bool(c.net).is_false()
	c.sell(true)
	assert_int(c.net_at).is_equal(FishCatch.Net.RACK)
	assert_bool(c.net).is_false()
	assert_array(c.basket).is_empty()


## Out: from the rack into the basket. At the river: out of it once and into it
## once, whatever number of throws. Home: from the basket onto the rack.
func test_the_net_is_in_one_place_all_day() -> void:
	const N := FishCatch.Net
	var t: CitizenTuning = _tuning(9)
	var c := FishCatch.new()
	c.river = RiverFish.new()
	c.bait = Vector2(7080, 6732)
	for day: int in 2:
		c.sell(true)
		var places: Array[int] = [c.net_at]
		var phases: Array[int] = []
		assert_bool(c.wants_rack()).is_true()
		for where: String in ["rack", "river", "rack"]:
			if where == "rack":
				c.begin_at_rack(t)
			else:
				c.begin(t)
			assert_bool(c.is_working()).is_true()
			while c.is_working():
				if phases.is_empty() or phases[-1] != c.phase:
					phases.append(c.phase)
				c.step(DT, t)
				if places[-1] != c.net_at:
					places.append(c.net_at)
			assert_bool(c.wants_rack()).is_equal(where == "river")
			assert_bool(c.on_ground).is_false()
		assert_array(places).is_equal([N.RACK, N.HANDS, N.BASKET, N.HANDS, N.BASKET, N.HANDS, N.RACK])
		assert_int(phases.count(P.TAKE_NET)).is_equal(3)
		assert_int(phases.count(P.PUT_NET)).is_equal(3)
		assert_int(phases.count(P.GRAB)).is_greater(2)
		assert_int(c.basket.size()).is_greater_equal(9)


## Frightened at the rack: the net is still on it, or she has it with her.
func test_a_fright_at_the_rack_leaves_the_net_on_it_or_with_her() -> void:
	const N := FishCatch.Net
	var t: CitizenTuning = _tuning(2)
	for home: bool in [false, true]:
		for phase: P in [P.PUT_DOWN, P.TAKE_NET, P.PUT_NET, P.PICK_UP]:
			for share: float in [0.1, 0.9]:
				var c: FishCatch = _with_net()
				if home:
					c.begin(t)
					_run_until(c, t, P.NONE)
				else:
					c.net_at = N.RACK
				var had: Array[StringName] = c.basket.duplicate()
				c.begin_at_rack(t)
				_run_until(c, t, phase)
				while c.progress() < share:
					c.step(DT, t)
				var was: FishCatch.Net = c.net_at
				c.startle(t)
				assert_int(c.net_at).is_equal(N.BASKET if was == N.HANDS else was)
				assert_bool(c.done).is_equal(home)
				assert_array(c.basket).is_equal(had)
				# Back at the rack she does only what is still to be done.
				c.begin_at_rack(t)
				if c.is_working():
					_run_until(c, t, P.NONE)
				assert_int(c.net_at).is_equal(N.RACK if home else N.BASKET)


## Without a net there is nothing to do at the rack, and no step is about one.
func test_by_hand_there_is_no_net_anywhere() -> void:
	var t: CitizenTuning = _tuning(2)
	var c := FishCatch.new()
	c.river = RiverFish.new()
	c.bait = Vector2(7080, 6732)
	c.sell(false)
	c.begin_at_rack(t)
	assert_bool(c.is_working()).is_false()
	c.begin(t)
	while c.is_working():
		assert_bool(c.phase in [P.TAKE_NET, P.PUT_NET]).is_false()
		assert_int(c.net_at).is_equal(FishCatch.Net.NOWHERE)
		c.step(DT, t)
	assert_bool(c.wants_rack()).is_false()
