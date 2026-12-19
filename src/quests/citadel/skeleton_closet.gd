class_name SkeletonCloset
extends RefCounted
## *The Skeleton in the Closet* (Slice 4 plan section 4.8 quest 9; Side
## Quests doc, Side Quest 8). Necromancer-locked: it starts only once the
## Necromancer is recruited (or recruited as an F1 stand-in, [QuestGate]),
## and only by night (the Gala). The quest itself is data
## ([code]quest_skeleton_closet.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Great-Grandpa Mortimer Pompington in the old wardrobe
##   put out "for disposal" at Pompington Manor's back gate (Gilded Heights,
##   on Gala nights). Before the Necromancer joins, the wardrobe knocks and
##   he plays his "not now".
## - Stage 1, FLAG [constant AT_GALA]: getting him into the Gala past the
##   footmen. Three routes, same reward, each saved as a flag
##   ([method route_flag]) for the ending:
##   - **Makeover:** the powdered wig (knocked off a footman), the velvet
##     mask (the cloakroom window) and the lace cravat (the napping
##     dowager); talk to him with all three and he puts them on
##     ([constant DRESSED], saved) and follows to the front door, where the
##     footman finds him on the list;
##   - **Delivery** (the Brute active): the Brute carries the wardrobe, him
##     inside, to the front door at
##     [member QuestMinigameTuning.carry_speed_mult] of his speed; the
##     footmen bounce off;
##   - **Dance** (stand-in, tagged [code]hero_standin[/code]): the
##     Necromancer (or F1 Pretend active) strikes up the waltz at the music
##     stand by the wardrobe: 8 Interact presses on the beat ([WaltzBeat]);
##     he waltzes in through the back gate.
##   Getting him in takes the three makeover pieces, whichever are held
##   ([method arrive]: they are world pickups, so the stage's data cannot).
## - Stage 2, TALK Mortimer in the ballroom ([constant MORTIMER_GALA]): the
##   family reunion; the ending follows the route; the key item
##   [constant DINNER_BELL] (the Necromancer's, applied when his kit
##   exists). No Core (the bell is the prize). Mortimer visits camp at night
##   from then on (chunk 4's resident).
##
## Pure data and rules (no Node).

const QUEST: StringName = &"quest_skeleton_closet"
const DIALOGUE: String = "res://dialogue/citadel/skeleton_closet.dialogue"
## The city's Mortimer (in his wardrobe) and the ballroom's.
const MORTIMER: StringName = &"mortimer"
const MORTIMER_GALA: StringName = &"mortimer_gala"
const LORD: StringName = &"lord_pompington"
const DUCHESS: StringName = &"duchess_velveteen"
## The FLAG that ends the Gala stage (any route).
const AT_GALA: StringName = &"mortimer_at_gala"
## Saved once he has put the makeover on (he follows to the door).
const DRESSED: StringName = &"mortimer_dressed"
## The hero the quest waits for, and the one who carries.
const NECROMANCER: StringName = &"necromancer"
const BRUTE: StringName = &"brute"

## The makeover's pieces (key items).
const WIG: StringName = &"powdered_wig"
const MASK: StringName = &"velvet_mask"
const CRAVAT: StringName = &"lace_cravat"
const OUTFIT: Array[StringName] = [WIG, MASK, CRAVAT]
## The stage 2 prize (a key item).
const DINNER_BELL: StringName = &"dinner_bell"

## Stage indices.
const OFFER_STAGE: int = 0
const GALA_STAGE: int = 1
const REUNION_STAGE: int = 2
const STAGE_COUNT: int = 3

## The three ways in (same reward).
const MAKEOVER: StringName = &"makeover"
const DELIVERY: StringName = &"delivery"
const DANCE: StringName = &"dance"
const ROUTES: Array[StringName] = [MAKEOVER, DELIVERY, DANCE]
const ROUTE_PREFIX: String = "skeleton_closet_route_"

## The city (Gilded Heights, around Pompington Manor), global px. The
## manor's front door is its interior's door (3600, 2620).
const WARDROBE_AT: Vector2 = Vector2(3200, 2500)
const FRONT_DOOR: Vector2 = Vector2(3600, 2620)
## Where the dressed Mortimer stops for the footman (beside the steps,
## clear of the door's gate and its spawn).
const DOOR_SPOT: Vector2 = Vector2(3520, 2690)
## His walk from the wardrobe to the door (every point on the floor; the
## generator checks the segments).
const LEG: Array[Vector2] = [Vector2(3200, 2500), Vector2(3340, 2600), Vector2(3520, 2690)]
## The two footmen either side of the door: the one with the wig, the one
## with the list.
const WIG_FOOTMAN: Vector2 = Vector2(3552, 2650)
const LIST_FOOTMAN: Vector2 = Vector2(3648, 2650)
const CLOAKROOM: Vector2 = Vector2(3720, 2600)
const DOWAGER: Vector2 = Vector2(3360, 2430)
## The Dance stand-in's music stand, beside the wardrobe.
const WALTZ_AT: Vector2 = Vector2(3264, 2464)
## The carried wardrobe is in once it is this close to the front door
## (before the Brute reaches the door's gate, about 40 px from it).
const DOOR_REACH: float = 60.0


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


static func has_started(data: SaveData) -> bool:
	return data != null and (is_done(data) or QuestState.new(data.quests).is_active(QUEST))


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


## True while the Gala stage runs (getting him in).
static func gala_runs(data: SaveData) -> bool:
	return stage_runs(data, GALA_STAGE)


## True once he is in the Gala (the reunion stage, or the quest done).
static func at_gala(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= REUNION_STAGE


## True when every makeover piece is held.
static func has_outfit(data: SaveData) -> bool:
	if data == null:
		return false
	for item: StringName in OUTFIT:
		if not data.key_items.has(item):
			return false
	return true


## True once he has put the makeover on (saved).
static func dressed(data: SaveData) -> bool:
	return data != null and data.flag(DRESSED)


## True when a talk with him now dresses him: the Gala stage runs, every
## piece is held and he is not dressed yet.
static func can_dress(data: SaveData) -> bool:
	return gala_runs(data) and has_outfit(data) and not dressed(data)


## True when a rig whose body is [param body_hero] would pick the wardrobe
## up: the Gala stage runs, it is the Brute, and the makeover is neither on
## nor ready to put on (then a talk dresses him instead).
static func can_carry(data: SaveData, body_hero: StringName) -> bool:
	return gala_runs(data) and body_hero == BRUTE and not dressed(data) \
		and not has_outfit(data)


## True when a rig whose hero reads [param hero] (F1 Pretend active counts)
## may strike up the waltz: the Gala stage runs, it is the Necromancer, and
## he is not dressed (then he is already on his way to the door).
static func can_dance(data: SaveData, hero: StringName) -> bool:
	return gala_runs(data) and hero == NECROMANCER and not dressed(data)


## The saved flag that records [param route].
static func route_flag(p_route: StringName) -> StringName:
	return StringName(ROUTE_PREFIX + String(p_route))


## The route he came in by, or empty before it.
static func route(data: SaveData) -> StringName:
	if data == null:
		return &""
	for r: StringName in ROUTES:
		if data.flag(route_flag(r)):
			return r
	return &""


## He is in by [param p_route]: the makeover pieces held are taken (he wears
## them, or they are no longer needed), its flag, then [constant AT_GALA]
## (the FLAG event that ends the Gala stage). Once only, and only while the
## Gala stage runs. Returns true when he got in now.
static func arrive(rules: QuestRules, p_route: StringName) -> bool:
	if rules == null or not ROUTES.has(p_route) or not gala_runs(rules.data):
		return false
	for item: StringName in OUTFIT:
		rules.data.key_items.erase(item)
	rules.data.set_flag(route_flag(p_route), true)
	rules.data.set_flag(AT_GALA, true)
	rules.notify(QuestStageDef.Objective.FLAG, AT_GALA)
	return true


## His walk from [param from] to the door: [constant LEG], starting where he
## stands.
static func leg(from: Vector2 = WARDROBE_AT) -> PackedVector2Array:
	var out := PackedVector2Array(LEG)
	out[0] = from
	return out
