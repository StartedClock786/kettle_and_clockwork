extends GdUnitTestSuite
## Mud Kid Plan parts 2 and 3: the pure rules of [MudKid], his key in the save (version 6),
## his IOU among the goods, and his news in the dialogue.

const C: StringName = &"citadel"
const G := MudKid.Glint

var e := EconomyTuning.new()


## One rest, with a glint dug up and given before it when [param helps].
func _rest(him: MudKid, helps: bool) -> void:
	if helps:
		if him.glint == G.SHINES:
			assert_bool(him.dig_up()).is_true()
		assert_bool(him.give_glint()).is_true()
	him.rest(e)


## The rests after which he reached stages 2 and 3.
func _reached(helps: bool) -> Array[int]:
	var him := MudKid.new()
	var out: Array[int] = []
	for n: int in range(1, 7 if not helps else 5):
		var was: int = him.stage
		_rest(him, helps)
		if him.stage != was:
			assert_int(him.stage).is_equal(was + 1)
			out.append(n)
	return out


## 3 and 2 rests per stage. The rest of section 4's table: mud_kid_job_test.
func test_three_rests_a_stage_alone_and_two_with_glints() -> void:
	assert_array(_reached(false)).is_equal([3, 6])
	assert_array(_reached(true)).is_equal([2, 4])


func test_never_a_stage_in_one_rest() -> void:
	var him := MudKid.new()
	him.points = 100
	assert_bool(him.rest(e)).is_false()
	assert_bool(him.rest(e)).is_true()
	assert_bool(him.rest(e)).is_false()
	assert_bool(him.rest(e)).is_true()
	assert_int(him.stage).is_equal(3)
	for next: int in [4, 5]:  # nor with the job
		assert_bool(him.rest(e, true)).is_false()
		assert_bool(him.rest(e, true)).is_true()
		assert_int(him.stage).is_equal(next)
	assert_bool(him.rest(e, true)).is_false()


func test_a_glint_counts_once_a_rest() -> void:
	var him := MudKid.new()
	assert_bool(him.give_glint()).is_false()
	assert_bool(him.dig_up()).is_true()
	assert_bool(him.dig_up()).is_false()
	assert_bool(him.give_glint()).is_true()
	assert_bool(him.give_glint()).is_false()
	assert_bool(him.dig_up()).is_false()
	him.rest(e)
	assert_int(him.points).is_equal(3)
	him.rest(e)
	assert_int(him.points).is_equal(5)  # the first one does not count again
	assert_int(him.glints_given).is_equal(1)


func test_a_new_one_shines_after_every_rest_somewhere_else() -> void:
	var him := MudKid.new()
	assert_int(him.glint).is_equal(G.SHINES)
	for given: bool in [false, true, false]:
		var was: int = him.glint_spot
		_rest(him, given)
		assert_int(him.glint).is_equal(G.SHINES)
		assert_int(him.glint_spot).is_equal(was + 1)


func test_one_still_carried_in_a_rest_is_kept_and_no_second_one_shines() -> void:
	var him := MudKid.new()
	him.dig_up()
	var spot: int = him.glint_spot
	him.rest(e)
	assert_int(him.points).is_equal(2)
	assert_int(him.glint).is_equal(G.CARRIED)
	assert_int(him.glint_spot).is_equal(spot)
	assert_bool(him.give_glint()).is_true()
	him.rest(e)
	assert_int(him.points).is_equal(5)
	assert_int(him.glint).is_equal(G.SHINES)


func test_the_iou_is_there_from_stage_3_and_paid_once() -> void:
	var him := MudKid.new()
	for i: int in 2:
		assert_bool(him.pay_iou(e)).is_false()
		assert_bool(him.owes()).is_false()
		him.raise_stage()
	assert_bool(him.owes()).is_true()
	assert_bool(him.was_helped()).is_false()
	assert_bool(him.pay_iou(e)).is_true()
	assert_int(him.points).is_equal(2)
	assert_bool(him.pay_iou(e)).is_false()
	assert_int(him.points).is_equal(2)
	assert_bool(him.owes()).is_false()
	assert_bool(him.was_helped()).is_true()


## At the last stage he keeps no more than one stage's worth.
func test_at_the_last_stage_points_are_held() -> void:
	var him := MudKid.new()
	for i: int in 20:
		_rest(him, true)
	assert_int(him.stage).is_equal(MudKid.LAST)
	assert_int(him.points).is_equal(e.mud_stage_points)


# --- the save ---

func test_the_save_keeps_all_of_it() -> void:
	var data := SaveData.new()
	var him: MudKid = data.mud_kid
	him.stage = 3
	him.points = 4
	him.rests = 1
	him.glint = G.CARRIED
	him.glint_spot = 7
	him.glints_given = 5
	him.iou_paid = true
	var r: SaveDecodeResult = SaveCodec.decode(SaveCodec.encode(data))
	assert_int(r.file_version).is_equal(6)
	assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(data))
	var back: MudKid = r.data.mud_kid
	assert_array([back.stage, back.points, back.rests, back.glint, back.glint_spot, back.glints_given,
		back.iou_paid]).is_equal([3, 4, 1, G.CARRIED, 7, 5, true])


func test_a_version_5_save_starts_him_at_the_beginning_and_loses_nothing() -> void:
	var data := SaveData.new()
	data.eel_lady.stage = 3
	data.eel_lady.licence = true
	data.wallet.add_coins(77)
	var v5: Dictionary = JSON.parse_string(SaveCodec.encode(data))
	v5.erase("mud_kid")
	v5["version"] = 5
	var r: SaveDecodeResult = SaveCodec.decode(JSON.stringify(v5))
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	assert_int(r.file_version).is_equal(5)
	assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(data))
	assert_array([r.data.mud_kid.stage, r.data.mud_kid.points, r.data.mud_kid.glint]).is_equal([1, 0, G.SHINES])


func test_bad_values_are_clamped() -> void:
	var him: MudKid = SaveCodec.decode(JSON.stringify({"version": 6, "mud_kid": {"stage": 9,
		"points": -3, "rests": "x", "glint": 12, "iou_paid": 1}})).data.mud_kid
	assert_array([him.stage, him.points, him.rests, him.glint, him.iou_paid]).is_equal([5, 0, 0, G.GIVEN, false])
	assert_int(SaveCodec.decode("{\"version\": 6, \"mud_kid\": 7}").data.mud_kid.stage).is_equal(1)
	# Nobody can have paid what was never signed.
	assert_bool(SaveCodec.decode("{\"version\": 6, \"mud_kid\": {\"stage\": 2, \"iou_paid\": true}}") \
		.data.mud_kid.iou_paid).is_false()


# --- the shop and the dialogue ---

func test_the_iou_among_the_goods() -> void:
	var data := SaveData.new()
	data.wallet.coins = 3
	assert_array(BrassGoods.for_shop(&"teeth_pulled")).is_equal([BrassGoods.MUD_IOU])
	assert_int(BrassGoods.row_state(data, BrassGoods.MUD_IOU, C, 3, 3)).is_equal(ShopRules.RowState.LOCKED)
	data.mud_kid.stage = 3
	assert_int(BrassGoods.row_state(data, BrassGoods.MUD_IOU, C, 3, 3)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_bool(BrassGoods.give(data, BrassGoods.MUD_IOU, C, 3)).is_true()
	assert_bool(data.mud_kid.iou_paid).is_true()
	assert_int(BrassGoods.row_state(data, BrassGoods.MUD_IOU, C, 3, 3)).is_equal(ShopRules.RowState.OWNED)
	assert_array(data.gags_owned).is_empty()


func test_his_news_is_told_once_and_only_the_newest() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	var news := func() -> Array:
		return ["tonic", "medicine", "iou"].filter(func(w: String) -> bool: return ctx.mud_news(w))
	assert_array(news.call()).is_empty()
	data.mud_kid.stage = 2
	assert_array(news.call()).is_equal(["tonic"])
	data.mud_kid.stage = 3
	assert_array(news.call()).is_equal(["medicine"])
	assert_bool(ctx.mud_owes()).is_true()
	ctx.set_flag("mud_medicine_told")
	assert_array(news.call()).is_empty()
	data.mud_kid.pay_iou(e)
	assert_array(news.call()).is_equal(["iou"])
	ctx.set_flag("mud_iou_told")
	assert_array(news.call()).is_empty()
	assert_bool(ctx.mud_owes()).is_false()
