class_name HeritageTour
extends RefCounted
## *The Glorious Heritage Tour* (Slice 4 plan section 4.8 quest 6; Side
## Quests doc, Side Quest 5). The quest itself is data
## ([code]quest_heritage_tour.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Dossie (Docent-7) on the Bureau Terrace landing, by day:
##   nobody has taken her tour in sixty years.
## - Stage 1, COUNT [constant PLAQUES] = 4: the tour. Dossie walks to each
##   stop in turn ([TourRoute], waiting for the party); at each stop the
##   exhibit is inspected (the truth shows), then its plaque is chalked
##   ([TourProp]). Every chalked plaque brings three Brass Shield-Guards
##   ([BrassShieldGuard], quest enemies) from the next street.
## - Stage 2, TALK Dossie at the last stop: the honest tour, her freeze,
##   the flavour choice (keep the truth / restore the lies, set by
##   dialogue), 1 Core either way. Kept truth: she runs the "Citadel
##   Atrocities Walk" by the camp gate; restored lies: she is back at her
##   post, winking.
##
## Positions are the Citadel's (the outdoor scene's pixels); the interior
## stops' people stand in their interiors. Pure data and rules (no Node).

const QUEST: StringName = &"quest_heritage_tour"
const DIALOGUE: String = "res://dialogue/citadel/heritage_tour.dialogue"
const DOSSIE: StringName = &"dossie"
## The stage's COUNT counter: plaques chalked.
const PLAQUES: StringName = &"plaques_chalked"
## Exhibits inspected (saved beside it; an exhibit comes before its plaque).
const EXHIBITS: StringName = &"tour_exhibits_seen"

## Stage indices.
const WELCOME_STAGE: int = 0
const TOUR_STAGE: int = 1
const HONEST_STAGE: int = 2
const STAGE_COUNT: int = 3

## The return's flavour choice.
const TRUTH: StringName = &"truth"
const LIES: StringName = &"lies"
const OPTIONS: Array[StringName] = [TRUTH, LIES]

## The stops, in tour order (index = stop).
const FOUNTAIN: int = 0
const HALL_OF_SMILES: int = 1
const GUEST_WING: int = 2
const FIRST_COIN: int = 3
const STOP_IDS: Array[StringName] = [&"fountain", &"hall_of_smiles", &"guest_wing", &"first_coin"]
## The interior each stop is in, or empty for an outdoor stop.
const STOP_INTERIORS: Array[StringName] = [&"", &"hall_of_smiles", &"guest_wing", &""]

## Three Brass Shield-Guards per chalked plaque.
const AMBUSH_SIZE: int = 3

## Her post on the Bureau Terrace landing (plan: (5900, 3700)); she gives
## the quest here and, after restored lies, the old tour.
const START: Vector2 = Vector2(5900, 3700)
## After the kept truth: the "Citadel Atrocities Walk" by the camp gate,
## west of the camp road (plan: (5760, 8050), moved 200 px clear of the
## gate itself and its signpost).
const GATE_WALK: Vector2 = Vector2(5560, 7860)
## Her walk, one leg per stop: leg [i] runs from where the tour left her to
## where she waits at stop [i] (beside an outdoor exhibit, or outside an
## interior's door). Every segment is on the Citadel's floor, up the Grand
## Stair (x 5632 to 5888) through each retaining wall (the generator,
## tools/citadel/make_citadel.py, keeps the same points as DOSSIE_LEGS and
## checks them).
const LEG_POINTS: Array = [
	# The landing to Founders' Fountain.
	[Vector2(5900, 3700), Vector2(6030, 3540)],
	# The fountain, up the stair to Gilded Heights, east to the Hall of
	# Smiles' door (6700, 1880).
	[Vector2(6030, 3540), Vector2(5800, 3400), Vector2(5800, 2560), Vector2(6620, 2560),
		Vector2(6620, 1940)],
	# The Hall of Smiles' door, back to the stair, up to the Outer Ward,
	# east to the Guest Wing's door (6800, 800).
	[Vector2(6620, 1940), Vector2(5800, 1940), Vector2(5800, 1500), Vector2(6720, 1500),
		Vector2(6720, 880)],
	# The Guest Wing's door to the First Coin's glass case on the Outer
	# Ward landing.
	[Vector2(6720, 880), Vector2(6720, 1500), Vector2(5900, 1520)],
]


## Leg [param i] of her walk (from where stop [code]i - 1[/code] left her
## to where she waits at stop [param i]).
static func leg(i: int) -> PackedVector2Array:
	return PackedVector2Array(LEG_POINTS[i] as Array)


## Where she waits at stop [param i].
static func leg_end(i: int) -> Vector2:
	var points: Array = LEG_POINTS[i] as Array
	return points[points.size() - 1] as Vector2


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


## True while the tour runs (stage 1): exhibits and plaques are live.
static func tour_runs(data: SaveData) -> bool:
	return stage_runs(data, TOUR_STAGE)


static func plaques(data: SaveData) -> int:
	return data.counter(PLAQUES) if data != null else 0


static func exhibits(data: SaveData) -> int:
	return data.counter(EXHIBITS) if data != null else 0


## The stop the tour is at, or -1 when it is not running.
static func current_stop(data: SaveData) -> int:
	if not tour_runs(data):
		return -1
	return TourRoute.current_stop(plaques(data))


## True once the plaque of [param stop] is chalked (and not scrubbed: the
## restored lies wash the chalk off).
static func chalk_shows(data: SaveData, stop: int) -> bool:
	if choice(data) == LIES:
		return false
	return TourRoute.is_chalked(stop, plaques(data))


## The return's saved choice, or empty.
static func choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for o: StringName in OPTIONS:
		if data.flag(QuestRules.choice_flag(QUEST, o)):
			return o
	return &""


## Where the city's Dossie stands when she is not walking a leg: her post
## before the tour (and after the lies), at the last stop for the honest
## tour, by the camp gate after the truth. While the tour runs: the end of
## the current stop's leg.
static func resting_spot(data: SaveData) -> Vector2:
	if is_done(data):
		return GATE_WALK if choice(data) == TRUTH else START
	if stage_runs(data, HONEST_STAGE):
		return leg_end(TourRoute.STOP_COUNT - 1)
	var s: int = current_stop(data)
	return leg_end(s) if s >= 0 else START


## Inspects the exhibit of [param stop] through [param rules] (saved in the
## counters). Returns true when the truth showed now (the stop is current
## and its exhibit was not inspected yet).
static func inspect(rules: QuestRules, stop: int) -> bool:
	if rules == null:
		return false
	var data: SaveData = rules.data
	if not TourRoute.can_inspect(stop, exhibits(data), plaques(data), tour_runs(data)):
		return false
	data.set_counter(EXHIBITS, plaques(data) + 1)
	return true


## Interact on the plaque of [param stop] through [param rules]: chalks it
## when it can be (the stage's COUNT goes up; the fourth completes the
## stage). Returns what it did.
static func chalk(rules: QuestRules, stop: int) -> TourRoute.Plaque:
	if rules == null:
		return TourRoute.Plaque.SHUT
	var data: SaveData = rules.data
	var result: TourRoute.Plaque = TourRoute.plaque(stop, exhibits(data), plaques(data),
		tour_runs(data))
	if result == TourRoute.Plaque.CHALK:
		rules.add_count(PLAQUES)
	return result
