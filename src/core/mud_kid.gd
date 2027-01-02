class_name MudKid
extends RefCounted
## How far the mud kid and his sister Minnow have come (Mud Kid Plan, sections 3
## to 5). Pure rules on the save's own values, like [EelLady]'s; the numbers are in
## [EconomyTuning]. One of him per save, so both players share his progress.
##
## He earns points and moves up a stage only in a rest ([method rest]), never
## sooner than a set number of rests after the last time. What is left over carries
## on; at the last stage that is built he keeps at most one stage's worth.
##
## After every rest one spot in the mud shines ([member glint_spot]). Dug up it is
## carried, and given to him it counts in the next rest, once. One that is still
## carried in a rest is not lost: it stays with the player, and no new one shines
## until he has it.
##
## A wipe is no rest for him: nothing here is called then.
##
## He works for the eel lady from stage 4 on, or, before that, as soon as her market
## stall is open (the early job): every rest then counts for more. Where he spends
## the day follows from both ([method place]). An IOU the player never paid he pays
## himself at stage 4 ([method paid_himself]).

enum Glint { SHINES, CARRIED, GIVEN }

const FIRST: int = 1
const LAST: int = 5
## The stage at which he buys the Leaky Ledger's tonic and Minnow is seen.
const TONIC: int = 2
## The stage at which she has real medicine, and he has signed for it.
const MEDICINE: int = 3
## The stage at which he works for the eel lady for good, has paid his IOU, and the
## boat has become a house; Minnow is well.
const JOB: int = 4
## The stage at which he runs the stall.
const CHIEF: int = 5

## Where he is ([method place]), which is also what his round's stops are marked
## with ([member RoundStop.only]): in the mud; behind the eel lady's stall on Baker's
## Row; beside her shack, while she has no stall yet; at home.
const MUD: StringName = &"mud"
const STALL: StringName = &"stall"
const SHACK: StringName = &"shack"
const HOME: StringName = &"home"

## Flags, raised by his dialogue: this news has been told.
const TONIC_TOLD: StringName = &"mud_tonic_told"
const MEDICINE_TOLD: StringName = &"mud_medicine_told"
const IOU_TOLD: StringName = &"mud_iou_told"
const EARLY_TOLD: StringName = &"mud_early_told"
const JOB_TOLD: StringName = &"mud_job_told"

var stage: int = FIRST
var points: int = 0
## Rests since he last moved up.
var rests: int = 0
var glint: Glint = Glint.SHINES
## Which spot shines, or shone last: counts up with every new one.
var glint_spot: int = 0
## How many he was ever given.
var glints_given: int = 0
## The player paid his IOU, for good.
var iou_paid: bool = false


## Minnow sits outside, where she can be seen.
func has_tonic() -> bool:
	return stage >= TONIC


func has_medicine() -> bool:
	return stage >= MEDICINE


func has_house() -> bool:
	return stage >= JOB


## His IOU is in the barber-dentist's drawer, unpaid.
func owes() -> bool:
	return has_medicine() and stage < JOB and not iou_paid


## Nobody paid it for him, so he did, from his wages.
func paid_himself() -> bool:
	return stage >= JOB and not iou_paid


## He works for the eel lady; [param market]: her stall is open.
func works(market: bool) -> bool:
	return market or stage >= JOB


## Where he spends the day, or the [param night], when the stall is shut.
func place(market: bool, night: bool) -> StringName:
	if night:
		return HOME if stage >= JOB else MUD
	if market:
		return STALL
	return SHACK if stage >= JOB else MUD


## The player had a hand in it.
func was_helped() -> bool:
	return glints_given > 0 or iou_paid


## False, changing nothing, when none shines.
func dig_up() -> bool:
	if glint != Glint.SHINES:
		return false
	glint = Glint.CARRIED
	return true


## False, changing nothing, when none is carried.
func give_glint() -> bool:
	if glint != Glint.CARRIED:
		return false
	glint = Glint.GIVEN
	glints_given += 1
	return true


## False, changing nothing, when he owes nothing.
func pay_iou(e: EconomyTuning) -> bool:
	if not owes():
		return false
	iou_paid = true
	points += e.mud_iou_points
	_hold(e)
	return true


## The party rested. True when he moved up a stage. [param market]: the eel lady's
## stall was open before this rest, so he worked there.
func rest(e: EconomyTuning, market: bool = false) -> bool:
	points += e.mud_rest_points + (e.mud_glint_points if glint == Glint.GIVEN else 0) \
		+ (e.mud_job_points if works(market) else 0)
	if glint != Glint.CARRIED:
		glint = Glint.SHINES
		glint_spot += 1
	rests += 1
	if stage >= LAST or points < e.mud_stage_points or rests < e.mud_min_rests:
		_hold(e)
		return false
	points -= e.mud_stage_points
	_step_up()
	_hold(e)
	return true


## Debug (F1): the next stage at once. False at the last one.
func raise_stage() -> bool:
	if stage >= LAST:
		return false
	_step_up()
	return true


func _step_up() -> void:
	stage += 1
	rests = 0


func _hold(e: EconomyTuning) -> void:
	if stage >= LAST:
		points = mini(points, e.mud_stage_points)
