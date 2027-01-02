extends GdUnitTestSuite
## Mud Kid Plan part 3 with Eel Lady Plan part 4, the rules: stages 4 and 5 of both,
## every row of the table in the Mud Kid Plan's section 4, the early job, where he
## spends the day, and who pays the IOU. The rests go through [GameState], which is
## what brings the two stories together.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const G := MudKid.Glint
const FIRE: StringName = WorldMap.CAMP_CAMPFIRE

var _dir: String
var _gs: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("mud_job_%d" % Time.get_ticks_usec())
	_new_game()


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _new_game() -> void:
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func _him() -> MudKid:
	return _gs.data.mud_kid


func _her() -> EelLady:
	return _gs.data.eel_lady


## One rest; before it eels are bought when [param her_too], and a glint is given when
## [param him_too].
func _rest(her_too: bool, him_too: bool) -> void:
	if her_too:
		_her().buy_eels()
	if him_too:
		if _him().glint == G.SHINES:
			_him().dig_up()
		_him().give_glint()
	_gs.rest_at(FIRE, WorldMap.CAMP)


## The rests at which: her stall opened, he was at stage 4, he was at stage 5; and his
## stage on the day it opened.
func _story(her_too: bool, him_too: bool) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0]
	for n: int in range(1, 16):
		_rest(her_too, him_too)
		if _her().has_market() and out[0] == 0:
			out[0] = n
			out[3] = _him().stage
		if _him().stage >= MudKid.JOB and out[1] == 0:
			out[1] = n
		if _him().stage >= MudKid.CHIEF and out[2] == 0:
			out[2] = n
	return out


func test_the_table_the_player_helps_both() -> void:
	assert_array(_story(true, true)).is_equal([6, 6, 8, 4])


func test_the_table_the_player_helps_only_the_eel_lady() -> void:
	assert_array(_story(true, false)).is_equal([6, 8, 10, 3])


func test_the_table_the_player_helps_only_the_kid() -> void:
	assert_array(_story(false, true)).is_equal([9, 6, 8, 5])


func test_the_table_the_player_helps_nobody() -> void:
	assert_array(_story(false, false)).is_equal([9, 9, 11, 4])


## The numbers in the table's brackets: without the job he would need 9 and 12.
func test_the_table_without_the_job() -> void:
	_gs.economy().mud_job_points = 0
	assert_array(_story(true, false)).is_equal([6, 9, 12, 3])
	_new_game()
	assert_array(_story(false, false)).is_equal([9, 9, 12, 4])


## Her own two rows (Eel Lady Plan, section 3).
func test_she_reaches_stage_5_after_12_rests_or_8() -> void:
	for buys: bool in [false, true]:
		_new_game()
		var n: int = 0
		while _her().stage < EelLady.BOSS and n < 20:
			_rest(buys, false)
			n += 1
		assert_int(n).is_equal(8 if buys else 12)
		_rest(buys, false)
		assert_int(_her().stage).is_equal(EelLady.LAST)


func test_the_early_job_starts_only_when_her_stall_opens() -> void:
	_her().stage = 3
	_her().points = 4
	_her().rests = 1
	_him().stage = 3
	assert_bool(_him().works(_her().has_market())).is_false()
	_rest(false, false)
	assert_bool(_her().has_market()).is_true()
	assert_int(_him().points).is_equal(2)  # not yet for the day it opened
	assert_bool(_him().works(_her().has_market())).is_true()
	_rest(false, false)
	assert_int(_him().points).is_equal(5)


func test_a_wipe_gives_no_points_for_the_job() -> void:
	_her().stage = 4
	_him().stage = 4
	_gs.rest_at(FIRE, WorldMap.CAMP, true)
	assert_array([_him().points, _him().rests, _her().points, _her().rests]).is_equal([0, 0, 0, 0])


func test_a_glint_cannot_make_him_faster_than_the_job() -> void:
	for helps: bool in [false, true]:
		_new_game()
		_him().stage = 4
		_rest(false, helps)
		assert_int(_him().stage).is_equal(4)
		_rest(false, helps)
		assert_int(_him().stage).is_equal(5)


func test_where_he_spends_the_day() -> void:
	var him := MudKid.new()
	for stage: int in range(1, 6):
		him.stage = stage
		var house: bool = stage >= 4
		assert_str(him.place(false, false)).is_equal("shack" if house else "mud")
		assert_str(him.place(true, false)).is_equal("stall")
		for market: bool in [false, true]:
			assert_str(him.place(market, true)).is_equal("home" if house else "mud")


# --- the IOU ---

func test_the_iou_can_be_paid_during_the_early_job() -> void:
	_her().stage = 4
	_him().stage = 3
	_gs.add_coins(10)
	assert_bool(_him().owes()).is_true()
	assert_bool(_gs.buy_good(BrassGoods.MUD_IOU, WorldMap.CITADEL)).is_true()
	assert_array([_him().iou_paid, _him().points, _gs.wallet().coins]).is_equal([true, 2, 7])
	_rest(false, false)
	_rest(false, false)
	assert_int(_him().stage).is_equal(4)
	assert_bool(_him().paid_himself()).is_false()


func test_nobody_paid_it_so_he_does_at_stage_4() -> void:
	_him().stage = 3
	_him().points = 4
	_him().rests = 1
	_gs.add_coins(10)
	assert_bool(_him().paid_himself()).is_false()
	_rest(false, false)
	assert_int(_him().stage).is_equal(4)
	assert_bool(_him().owes()).is_false()
	assert_bool(_him().paid_himself()).is_true()
	assert_bool(_him().was_helped()).is_false()
	# There is nothing left to pay, and nothing is taken for it.
	assert_bool(_gs.buy_good(BrassGoods.MUD_IOU, WorldMap.CITADEL)).is_false()
	assert_int(_gs.wallet().coins).is_equal(10)
	assert_int(_him().points).is_equal(0)


# --- the save ---

func test_quit_and_continue_keeps_stages_4_and_5() -> void:
	_her().stage = 5
	_him().stage = 4
	_him().points = 3
	_him().rests = 1
	_him().glint = G.CARRIED
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	assert_dict(SaveCodec.to_dict(_gs.data)).is_equal(before)
	assert_bool(_him().paid_himself()).is_true()


## A save from before this part: both were held at stage 3 with a full stage's points.
func test_an_older_save_goes_on_from_stage_3_and_loses_nothing() -> void:
	for version: int in [5, 6]:
		var data := SaveData.new()
		data.eel_lady.stage = 3
		data.eel_lady.points = 6
		data.eel_lady.rests = 30
		data.eel_lady.licence = true
		data.wallet.add_coins(77)
		data.set_flag(EelLady.HOUSE_TOLD, true)
		if version == 6:
			data.mud_kid.stage = 3
			data.mud_kid.points = 6
			data.mud_kid.rests = 30
			data.mud_kid.iou_paid = true
		var old: Dictionary = JSON.parse_string(SaveCodec.encode(data))
		old["version"] = version
		if version == 5:
			old.erase("mud_kid")
		var r: SaveDecodeResult = SaveCodec.decode(JSON.stringify(old))
		assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
		assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(data))
		_gs.data = r.data
		_rest(false, false)
		assert_int(_her().stage).is_equal(4)
		assert_int(_him().stage).is_equal(4 if version == 6 else 1)
		_rest(false, false)
		assert_int(_her().stage).is_equal(4)  # one after the other, never a race
		assert_int(_gs.wallet().coins).is_equal(77)


# --- what they tell ---

func test_news_of_stages_4_and_5_is_told_once_and_only_the_newest() -> void:
	var ctx := DialogueContext.make("brute", _gs.data)
	var his := func() -> Array:
		return ["tonic", "medicine", "iou", "early", "job"].filter(func(w: String) -> bool: return ctx.mud_news(w))
	var hers := func() -> Array:
		return ["net", "house", "market", "boss"].filter(func(w: String) -> bool: return ctx.eel_news(w))
	_him().stage = 3
	_her().stage = 4
	assert_array(his.call()).is_equal(["medicine", "early"])
	assert_array(hers.call()).is_equal(["market"])
	_him().stage = 4
	_her().stage = 5
	assert_array(his.call()).is_equal(["job"])
	assert_array(hers.call()).is_equal(["boss"])
	ctx.set_flag("mud_job_told")
	ctx.set_flag("eel_boss_told")
	assert_array(his.call()).is_empty()
	assert_array(hers.call()).is_empty()
