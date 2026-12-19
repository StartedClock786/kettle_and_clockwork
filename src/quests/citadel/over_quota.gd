class_name OverQuota
extends RefCounted
## *Over Quota* (Slice 4 plan section 4.8 quest 12; Side Quests doc,
## Cross-Region Quests). Horace Trufflebottom, Municipal Deposits' Licensed
## Supplier #1, is the drop table: every poop is his. The quest itself is
## data ([code]quest_over_quota.tres[/code], run by QuestRules):
##
## - **Arrival** (not a stage): every poop of the save adds 1 to
##   [member SaveData.poops_dropped] ([method record_poop]); the first one
##   marks its region ([method due_flag]). At the next Campfire rest in that
##   region ([method arrive]) Horace is waiting beside that Campfire
##   ([method at_flag]), invoice in hand. It works in any region.
## - Stage 0, TALK Horace: the invoice (the real [member
##   SaveData.poops_dropped]). He wants an assistant.
## - Stage 1, COUNT [constant AUDITIONS] = 3: three candidates in the
##   Citadel, each behind a short quest fight ([method release]):
##   Woolsworth the Sheep (three Walkers, the Wharf's west warehouses), the
##   Clockwork Mule (inside a Clockwork Sentry, Garrison Steps' west yard)
##   and the Croquet Club's "mole", the Rich Digger in his top hat (Gilded
##   Heights' lawn). Talking to a freed candidate is its audition
##   ([method audition]); it trots off to Horace. All fail (script).
## - Stage 2, TALK Horace: the piglets, the sign ([constant CHOICES],
##   flavour only), 1 Core in a paper bag. Horace retires to camp (chunk 4's
##   resident).
##
## Freed and auditioned candidates are flags ([method freed_flag],
## [method auditioned_flag]), so dialogue can read them.
##
## Pure data and rules (no scene objects).

const QUEST: StringName = &"quest_over_quota"
const DIALOGUE: String = "res://dialogue/citadel/over_quota.dialogue"
const HORACE: StringName = &"horace"

## The COUNT stage's counter.
const AUDITIONS: StringName = &"auditions"

## Stage indices.
const OFFER_STAGE: int = 0
const AUDITIONS_STAGE: int = 1
const RETURN_STAGE: int = 2
const STAGE_COUNT: int = 3

## The candidates (index = kind).
const SHEEP: int = 0
const MULE: int = 1
const MOLE: int = 2
const CANDIDATE_COUNT: int = 3
const CANDIDATE_IDS: Array[StringName] = [&"woolsworth", &"clockwork_mule", &"croquet_mole"]
const CANDIDATE_NAMES: Array[String] = ["Woolsworth", "Clockwork Mule", "Croquet Mole"]
## What each leaves behind at its audition (a world stamp).
const AUDITION_STAMPS: Array[String] = ["RAISINS", "BRASS BOLTS", "BURIED"]

## The sign (flavour only).
const SONS: StringName = &"sons"
const DAUGHTERS: StringName = &"daughters"
const UNLIMITED: StringName = &"unlimited"
const CHOICES: Array[StringName] = [SONS, DAUGHTERS, UNLIMITED]

## Flag prefixes: the first poop's region (Horace is due at its next
## rest) and the Campfire where he waits.
const DUE_PREFIX: String = "over_quota_due_"
const AT_PREFIX: String = "over_quota_at_"

## Where the auditions are, in the Citadel. make_citadel.py keeps the same
## points and checks they are on the floor.
const PEN_SPOTS: Array[Vector2] = [Vector2(2000, 6750), Vector2(1600, 4700), Vector2(3600, 2925)]


static func due_flag(region_id: StringName) -> StringName:
	return StringName(DUE_PREFIX + String(region_id))


static func at_flag(campfire_id: StringName) -> StringName:
	return StringName(AT_PREFIX + String(campfire_id))


static func freed_flag(kind: int) -> StringName:
	return StringName("over_quota_%s_freed" % CANDIDATE_IDS[kind])


static func auditioned_flag(kind: int) -> StringName:
	return StringName("over_quota_%s_auditioned" % CANDIDATE_IDS[kind])


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


static func has_started(data: SaveData) -> bool:
	return data != null and (is_done(data) or QuestState.new(data.quests).is_active(QUEST))


static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


static func auditions_run(data: SaveData) -> bool:
	return stage_runs(data, AUDITIONS_STAGE)


# --- arrival ---

## A poop dropped in [param region_id]: one more on
## [member SaveData.poops_dropped]. [param first] (the save's first poop)
## also marks the region, so Horace is due at its next rest, unless the
## quest has started. Returns the new count.
static func record_poop(data: SaveData, region_id: StringName, first: bool) -> int:
	if data == null:
		return 0
	data.poops_dropped += 1
	if first and region_id != &"" and not has_started(data):
		data.set_flag(due_flag(region_id), true)
	return data.poops_dropped


## The Campfire where Horace waits, or empty.
static func waiting_campfire(data: SaveData) -> StringName:
	if data == null:
		return &""
	for key: Variant in data.flags:
		var k: String = str(key)
		if k.begins_with(AT_PREFIX) and bool(data.flags[key]):
			return StringName(k.trim_prefix(AT_PREFIX))
	return &""


## A rest at [param campfire_id] in [param region_id]: when Horace is due
## in that region (and not waiting anywhere yet, and the quest has not
## started), he is now waiting at that Campfire. True when he arrived now.
static func arrive(data: SaveData, region_id: StringName, campfire_id: StringName) -> bool:
	if data == null or campfire_id == &"" or has_started(data):
		return false
	if not data.flag(due_flag(region_id)) or waiting_campfire(data) != &"":
		return false
	data.set_flag(due_flag(region_id), false)
	data.set_flag(at_flag(campfire_id), true)
	return true


## True while Horace stands by Campfire [param campfire_id]: he arrived
## there and the quest is not done (then he is at camp).
static func horace_at(data: SaveData, campfire_id: StringName) -> bool:
	return data != null and campfire_id != &"" and data.flag(at_flag(campfire_id)) \
			and not is_done(data)


# --- auditions ---

static func is_freed(data: SaveData, kind: int) -> bool:
	return data != null and kind >= 0 and kind < CANDIDATE_COUNT and data.flag(freed_flag(kind))


static func is_auditioned(data: SaveData, kind: int) -> bool:
	if data == null or kind < 0 or kind >= CANDIDATE_COUNT:
		return false
	return data.flag(auditioned_flag(kind)) or stage(data) >= RETURN_STAGE or is_done(data)


## True while candidate [param kind]'s guards stand: its stage runs and it
## is not freed.
static func guarded(data: SaveData, kind: int) -> bool:
	return auditions_run(data) and not is_freed(data, kind)


## True while the candidate is in the world: its stage runs and it has not
## auditioned yet.
static func candidate_shows(data: SaveData, kind: int) -> bool:
	return auditions_run(data) and not is_auditioned(data, kind)


## Its guards are down: the candidate is free (only while its stage runs).
## True when it was freed now.
static func release(rules: QuestRules, kind: int) -> bool:
	if rules == null or kind < 0 or kind >= CANDIDATE_COUNT:
		return false
	var data: SaveData = rules.data
	if not auditions_run(data) or is_freed(data, kind):
		return false
	data.set_flag(freed_flag(kind), true)
	return true


## A freed candidate's audition: once each, only while the stage runs. Sets
## its flag and the stage's COUNT to the number auditioned (the third
## completes the stage). True when it auditioned now.
static func audition(rules: QuestRules, kind: int) -> bool:
	if rules == null or kind < 0 or kind >= CANDIDATE_COUNT:
		return false
	var data: SaveData = rules.data
	if not auditions_run(data) or not is_freed(data, kind) or data.flag(auditioned_flag(kind)):
		return false
	data.set_flag(auditioned_flag(kind), true)
	rules.set_count(AUDITIONS, auditioned_count(data))
	return true


static func auditioned_count(data: SaveData) -> int:
	var n: int = 0
	for k: int in CANDIDATE_COUNT:
		if data != null and data.flag(auditioned_flag(k)):
			n += 1
	return n


## The sign chosen ([constant CHOICES]), or empty before the choice.
static func sign_choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for c: StringName in CHOICES:
		if data.flag(QuestRules.choice_flag(QUEST, c)):
			return c
	return &""
