class_name ChaseRules
extends RefCounted
## How one of the Crown's soldiers follows a hero in *Structurally Unsound*
## (Slice 4.5 plan chunk 6; Side Quests doc, Citadel Side Quest 11, stage 2).
## Each type has its own rule, on top of how it already moves:
##
## - the Digger follows footsteps: his mound keeps coming while the hero
##   moves, and he bursts up only once the hero has stood still;
## - the Shooter keeps his distance, so he counts as arrived from there;
## - the Heavy is slow and gives up soonest.
##
## Every one gives up when the hero is farther than his limit. Pure logic;
## the distances are in [QuestMinigameTuning].

const DIGGER: int = 0
const SHOOTER: int = 1
const HEAVY: int = 2
const KIND_COUNT: int = 3

## Slower than this (px/s) makes no footsteps.
const FOOTSTEP_SPEED: float = 20.0
## The Shooter arrives this far beyond the distance he keeps, so a hero on
## or near the doorstep always brings him in.
const KEEP_SLACK: float = 100.0

## How long the hero followed has stood still, in seconds.
var still_for: float = 0.0


## True when a hero [param dist] px away is too far ahead: exactly at
## [param limit] he still follows.
static func gives_up(dist: float, limit: float) -> bool:
	return dist > limit


## True when a soldier [param dist] px from the house is there.
## [param keep_max] is the distance he keeps from heroes (0 for most).
static func arrives(dist: float, radius: float, keep_max: float = 0.0) -> bool:
	var reach: float = radius
	if keep_max > 0.0:
		reach = maxf(reach, keep_max + KEEP_SLACK)
	return dist <= reach


## One tick of listening: the hero followed moved [param moved] px.
func listen(moved: float, delta: float) -> void:
	if delta <= 0.0:
		return
	if moved / delta >= FOOTSTEP_SPEED:
		still_for = 0.0
	else:
		still_for += delta


## True while the Digger only follows: the hero has not stood still for
## [param still_time] seconds yet.
func holds_burst(still_time: float) -> bool:
	return still_for + 0.000001 < still_time
