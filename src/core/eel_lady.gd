class_name EelLady
extends RefCounted
## How far the eel lady has come (Eel Lady Plan, sections 3 and 4). Pure rules
## on the save's own values; the numbers are in [EconomyTuning]. One of her per
## save, so both players share her progress.
##
## She earns points and moves up a stage only in a rest ([method rest]), never
## sooner than a set number of rests after the last time, whatever was bought.
## What is left over carries on. At the last stage that is built she keeps at
## most one stage's worth of points: when the next stage comes into the game,
## she reaches it with the next rest, and does not race through the ones after.
##
## A wipe is no rest for her: nothing here is called then, so eels bought
## before it still count, and stay sold out, until the next real rest.

const FIRST: int = 1
const LAST: int = 5
## The stage at which she fishes with a net.
const NET: int = 2
## The stage at which her house is mended and customers come down from Baker's
## Row.
const KNOWN: int = 3
## The stage at which the mud kid sells her fish at a stall on Baker's Row, by day.
const MARKET: int = 4
## The stage at which her house is properly nice.
const BOSS: int = 5

## Flags, raised by her dialogue: this news has been told.
const NET_TOLD: StringName = &"eel_net_told"
const HOUSE_TOLD: StringName = &"eel_house_told"
const MARKET_TOLD: StringName = &"eel_market_told"
const BOSS_TOLD: StringName = &"eel_boss_told"
const LICENCE_TOLD: StringName = &"eel_licence_told"

var stage: int = FIRST
var points: int = 0
## Rests since she last moved up.
var rests: int = 0
## Eels were bought since the last rest.
var bought: bool = false
## How often eels were bought in this game.
var purchases: int = 0
## Her licence is paid, for good.
var licence: bool = false


func has_net() -> bool:
	return stage >= NET


## Her roof is mended and her eels are known up on Baker's Row.
func is_known() -> bool:
	return stage >= KNOWN


## Her stall on Baker's Row is there.
func has_market() -> bool:
	return stage >= MARKET


func is_boss() -> bool:
	return stage >= BOSS


## The player had a hand in it.
func was_helped() -> bool:
	return purchases > 0 or licence


## False, changing nothing, when eels were bought since the last rest.
func buy_eels() -> bool:
	if bought:
		return false
	bought = true
	purchases += 1
	return true


## False, changing nothing, when it is paid already.
func pay_licence(e: EconomyTuning) -> bool:
	if licence:
		return false
	licence = true
	points += e.eel_licence_points
	_hold(e)
	return true


## The party rested. True when she moved up a stage.
func rest(e: EconomyTuning) -> bool:
	points += e.eel_rest_points + (e.eel_bought_points if bought else 0)
	bought = false
	rests += 1
	if stage >= LAST or points < e.eel_stage_points or rests < e.eel_min_rests:
		_hold(e)
		return false
	points -= e.eel_stage_points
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
		points = mini(points, e.eel_stage_points)
