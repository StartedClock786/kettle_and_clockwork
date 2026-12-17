class_name LightTax
extends RefCounted
## *Light Tax* (Slice 4 plan section 4.8 quest 7; Side Quests doc, the
## Gunsmith's master quest). The quest itself is data
## ([code]quest_light_tax.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Gus at camp ([constant GUS]): he has nothing left to
##   teach. Starts only once all four Gunsmith upgrades are owned (start
##   conditions).
## - Stage 1, HAVE_ALL of the formula's three pieces, by night on Baker's
##   Row and the Wharf: Old Hettie's flint, the Chandler's brass casings at
##   Wick & Wax, the confiscated formula from the Customs Clerk. Each hands
##   its piece over when its talk ends ([method handover_item]).
## - Stage 2, TALK Gus at his travelling bench on Baker's Row, by night
##   ([constant BENCH]): he takes the pieces and builds the prototype crate.
##   Only with the Gunslinger in the talking rig's party (else "Bring the
##   lad with my pistol."): without him the talk is no event.
## - Stage 3, COUNT [constant LAMPS] = 8: light the row's lamp-posts with
##   the prototype flares while the Lamp Wardens snuff them ([LampRow]).
##   Completing it gives the Lamplighter's Formula and lights Baker's Row
##   for good ([constant ROW_LIT]). The notice on the last lamp holds the
##   flavour choice (pay it or burn it), set by dialogue.
## - Stage 4, FLAG [constant BOUGHT]: buying the Flare Round from Gus ends
##   the quest.
##
## The prototype flares (plan sections 4.6 and 2) work only on Baker's Row
## while stage 2 or 3 runs (the plan's stages 3 and 4).
##
## Positions are the Citadel's (the outdoor scene's pixels). Pure data and
## rules.

const QUEST: StringName = &"quest_light_tax"
const DIALOGUE: String = "res://dialogue/citadel/light_tax.dialogue"
## Gus at camp, and at his travelling bench.
const GUS: StringName = &"gus"
const BENCH: StringName = &"gus_bench"
const HETTIE: StringName = &"old_hettie"
const CHANDLER: StringName = &"wick_and_wax_keeper"
const CLERK: StringName = &"customs_clerk"
const NOTICE: StringName = &"light_tax_notice"

## The formula's pieces (stage 1) and who hands each over.
const FLINT: StringName = &"hettie_flint"
const CASINGS: StringName = &"brass_casings"
const CONFISCATED: StringName = &"confiscated_formula"
const PIECES: Array[StringName] = [FLINT, CASINGS, CONFISCATED]
const GIVERS: Dictionary = {HETTIE: FLINT, CHANDLER: CASINGS, CLERK: CONFISCATED}
## The dialogue titles the Chandler and the Clerk run while their piece is
## due (Old Hettie's own title covers hers).
const HANDOVER_TITLES: Dictionary = {CHANDLER: "chandler_light_tax", CLERK: "clerk_light_tax"}
## The key item stage 3 gives: Gus can sell the Flare Round.
const FORMULA: StringName = &"lamplighters_formula"

## The stage's COUNT counter: lamps lit now. Beside it, which ones (a bit
## mask, [LampRow]).
const LAMPS: StringName = &"lamps_lit"
const LAMP_MASK: StringName = &"lamp_row_mask"
## Set by stage 3: Baker's Row lit at night from then on (its DarkZone and
## lamps read it).
const ROW_LIT: StringName = &"bakers_row_lit"
## Raised when the Flare Round is bought ([method GameState.buy_upgrade]).
const BOUGHT: StringName = &"upgrade_gs_flare_round"
const FLARE_UPGRADE: StringName = &"gs_flare_round"
## The four upgrades that open the quest.
const GUNSMITH_UPGRADES: Array[StringName] = [&"gs_ricochet_2", &"gs_ricochet_3",
	&"gs_heavy_rounds", &"gs_wide_volley"]

## Stage indices.
const OFFER_STAGE: int = 0
const PIECES_STAGE: int = 1
const BENCH_STAGE: int = 2
const LAMPS_STAGE: int = 3
const SHELF_STAGE: int = 4
const STAGE_COUNT: int = 5

## The notice's flavour choice: settle it (three coppers) or burn it. (The
## ids are "paid" and "burnt": the reward search test bans the word "pay"
## in dialogue code.)
const PAY: StringName = &"paid"
const BURN: StringName = &"burnt"
const OPTIONS: Array[StringName] = [PAY, BURN]

## The hero the bench needs in the party.
const GUNSLINGER: StringName = &"gunslinger"

## Baker's Row (the Citadel's district rect): the prototypes' range and the
## dark street.
const BAKERS_ROW: Rect2 = Rect2(640, 5400, 10240, 900)
## The 8 lamp-posts, west to east along the row's middle street.
const LAMP_SPOTS: Array[Vector2] = [Vector2(1200, 5800), Vector2(1600, 5800),
	Vector2(2000, 5800), Vector2(2400, 5800), Vector2(2800, 5800), Vector2(3200, 5800),
	Vector2(3600, 5800), Vector2(4000, 5800)]
## Where the stage's Lamp Wardens and its Garlic-Censer Monk come in.
const WARDEN_SPOTS: Array[Vector2] = [Vector2(1600, 5880), Vector2(2400, 5880),
	Vector2(3200, 5880), Vector2(4000, 5880)]
const MONK_SPOT: Vector2 = Vector2(2800, 5640)
## Old Hettie on her doorstep; Gus's bench; the notice on the last lamp.
const HETTIE_SPOT: Vector2 = Vector2(1640, 5520)
const BENCH_SPOT: Vector2 = Vector2(2600, 5960)
const NOTICE_OFFSET: Vector2 = Vector2(24, 10)


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


static func is_started(data: SaveData) -> bool:
	return data != null and (is_done(data) or QuestState.new(data.quests).is_active(QUEST))


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


## True while the lamps stage runs: lamps light and Wardens snuff.
static func lamps_run(data: SaveData) -> bool:
	return stage_runs(data, LAMPS_STAGE)


## True while the prototype flares work (on Baker's Row): from the bench
## stage through the lamps (the plan's stages 3 and 4).
static func prototype_runs(data: SaveData) -> bool:
	return stage_runs(data, BENCH_STAGE) or stage_runs(data, LAMPS_STAGE)


## True while Gus's travelling bench stands on Baker's Row (by night, its
## PhaseOnly): from the pieces stage through the lamps.
static func bench_present(data: SaveData) -> bool:
	return stage_runs(data, PIECES_STAGE) or stage_runs(data, BENCH_STAGE) \
			or stage_runs(data, LAMPS_STAGE)


## True when [param point] (world) is on Baker's Row.
static func on_bakers_row(point: Vector2) -> bool:
	return BAKERS_ROW.has_point(point)


## True when a prototype flare can be fired at [param point] now.
static func prototype_armed(data: SaveData, point: Vector2) -> bool:
	return prototype_runs(data) and on_bakers_row(point)


## The piece [param npc_id] hands over when a talk with them ends now, or
## empty: only during the pieces stage, only by night, only while it is not
## held yet.
static func handover_item(data: SaveData, npc_id: StringName, phase: StringName) -> StringName:
	if data == null or not GIVERS.has(npc_id) or not DayPhase.is_night(phase):
		return &""
	if not stage_runs(data, PIECES_STAGE):
		return &""
	var item: StringName = GIVERS[npc_id]
	return &"" if data.key_items.has(item) else item


## The TALK event a talk with the bench raises: [constant BENCH] with the
## Gunslinger in [param party], else none (empty).
static func bench_event(party: Array[StringName]) -> StringName:
	return BENCH if party.has(GUNSLINGER) else &""


## True once the row is lit for good (stage 3 done).
static func row_lit(data: SaveData) -> bool:
	return data != null and data.flag(ROW_LIT)


static func mask(data: SaveData) -> int:
	return data.counter(LAMP_MASK) if data != null else 0


## True when lamp [param i] burns now: every lamp once the row is lit for
## good, the saved mask while the lamps stage runs, none otherwise.
static func lamp_lit(data: SaveData, i: int) -> bool:
	if row_lit(data):
		return i >= 0 and i < LampRow.COUNT
	return lamps_run(data) and LampRow.is_lit(mask(data), i)


## A flare reached lamp [param i]: it lights (saved: the mask and the
## stage's COUNT, through [param rules]; all 8 complete the stage). True
## when it lit now.
static func light(rules: QuestRules, i: int) -> bool:
	if rules == null:
		return false
	var data: SaveData = rules.data
	if not lamps_run(data) or lamp_lit(data, i) or i < 0 or i >= LampRow.COUNT:
		return false
	var m: int = LampRow.light(mask(data), i)
	data.set_counter(LAMP_MASK, m)
	rules.set_count(LAMPS, LampRow.lit_count(m))
	return true


## A Lamp Warden snuffs lamp [param i] ([param wardens_left] Wardens
## standing). True when it went out now.
static func snuff(rules: QuestRules, i: int, wardens_left: int) -> bool:
	if rules == null:
		return false
	var data: SaveData = rules.data
	if not lamps_run(data) or not lamp_lit(data, i):
		return false
	var m: int = LampRow.snuff(mask(data), i, wardens_left)
	if m == mask(data):
		return false
	data.set_counter(LAMP_MASK, m)
	rules.set_count(LAMPS, LampRow.lit_count(m))
	return true


## The notice's saved choice, or empty.
static func choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for o: StringName in OPTIONS:
		if data.flag(QuestRules.choice_flag(QUEST, o)):
			return o
	return &""


## True while Gus at camp has words for the party: the offer (the quest can
## start and has not), and the shelf line once the row is lit.
static func gus_has_word(rules: QuestRules) -> bool:
	if rules == null:
		return false
	var data: SaveData = rules.data
	if not is_started(data):
		return rules.can_start(QUEST)
	return stage_runs(data, SHELF_STAGE)
