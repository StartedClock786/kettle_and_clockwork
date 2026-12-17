class_name DueTag
extends RefCounted
## AME-1's DUE tag (Slice 4 plan section 4.9; Side Quests doc, Side Quest
## 4, stage 3). AME-1 stamps DUE on one hero and hunts whoever holds it.
##
## - **Stamp:** at the start, and whenever nobody holds it (a reaped or
##   killed guard, paperwork filed), AME-1 stamps the active hero of the
##   nearest player ([method stamp]).
## - **Quick-swap:** when the holder's player swaps, the tag stays on the
##   benched hero and AME-1 stands "re-filing" for
##   [member refile_time] seconds ([method notice_active]); then it stamps
##   that player's new active hero (the tick returns
##   [constant Event.REFILED]).
## - **Dash through a guard:** a dash of the holder's player through one of
##   AME-1's guards moves the tag to that guard ([method dash_through]),
##   also while AME-1 re-files.
## - **Reap:** AME-1 sweeps the tagged guard dead in one stroke, then files
##   paperwork: [member file_time] seconds standing still, taking more
##   damage ([method reap]; the tick returns [constant Event.FILED] at the
##   end). A tagged guard that dies some other way just drops the tag
##   ([method guard_gone]).
##
## Pure logic (src/core): players are their indices, guards their instance
## ids.

enum Holder { NONE, HERO, GUARD }
## What a tick reports.
enum Event { NONE, REFILED, FILED }

## Tick drift allowed when a timer ends.
const EPSILON: float = 0.0001

var holder: Holder = Holder.NONE
## The holder's player (HERO), or the player whose dash put it on the guard
## (GUARD); -1 for none.
var player: int = -1
## The hero holding it (HERO).
var hero: StringName = &""
## The guard holding it (GUARD): its instance id.
var guard: int = 0
var refile_time: float = 2.0
var file_time: float = 3.0
## Seconds left of re-filing after a quick-swap (0 when not).
var refile_left: float = 0.0
## Seconds left of filing paperwork after a reap (0 when not).
var file_left: float = 0.0


func _init(p_refile_time: float = 2.0, p_file_time: float = 3.0) -> void:
	configure(p_refile_time, p_file_time)


## The live times (F1 sliders); a timer already running keeps its length.
func configure(p_refile_time: float, p_file_time: float) -> void:
	refile_time = maxf(p_refile_time, 0.0)
	file_time = maxf(p_file_time, 0.0)


## Back to before the fight: nobody holds it, no timer runs.
func reset() -> void:
	_clear()
	refile_left = 0.0
	file_left = 0.0


## DUE on [param hero_id], the active hero of player [param player_index].
## Ends any re-filing. Refused (false) while AME-1 files paperwork.
func stamp(player_index: int, hero_id: StringName) -> bool:
	if is_filing() or hero_id == &"":
		return false
	holder = Holder.HERO
	player = player_index
	hero = hero_id
	guard = 0
	refile_left = 0.0
	return true


func is_on_hero(player_index: int, hero_id: StringName) -> bool:
	return holder == Holder.HERO and player == player_index and hero == hero_id


func is_on_guard(guard_id: int) -> bool:
	return holder == Holder.GUARD and guard == guard_id


func is_held() -> bool:
	return holder != Holder.NONE


## True while AME-1 stands re-filing after a quick-swap.
func is_refiling() -> bool:
	return refile_left > 0.0


## True while AME-1 files paperwork after a reap (it takes more damage).
func is_filing() -> bool:
	return file_left > 0.0


## True while AME-1 stands still (re-filing or filing).
func is_still() -> bool:
	return is_refiling() or is_filing()


## True when AME-1 should stamp somebody now: nobody holds it and it is not
## standing still.
func needs_stamp() -> bool:
	return holder == Holder.NONE and not is_still()


## Player [param player_index]'s active hero is [param active_hero] this
## tick. When that player holds the tag on another hero (a quick-swap),
## re-filing starts (once). Returns true when it started now.
func notice_active(player_index: int, active_hero: StringName) -> bool:
	if holder != Holder.HERO or player != player_index or hero == active_hero:
		return false
	if is_refiling():
		return false
	refile_left = maxf(refile_time, EPSILON * 2.0)
	return true


## Player [param player_index] dashed through the guard [param guard_id]:
## when that player holds the tag (on the active hero, or the benched one
## while AME-1 re-files) it moves to the guard. Returns true when it moved.
func dash_through(player_index: int, guard_id: int) -> bool:
	if holder != Holder.HERO or player != player_index or guard_id == 0:
		return false
	holder = Holder.GUARD
	guard = guard_id
	hero = &""
	refile_left = 0.0
	return true


## AME-1's sweep killed the tagged guard [param guard_id]: the tag is spent
## and the paperwork starts. False (nothing) when that guard does not hold it.
func reap(guard_id: int) -> bool:
	if not is_on_guard(guard_id):
		return false
	_clear()
	file_left = maxf(file_time, EPSILON * 2.0)
	return true


## The guard [param guard_id] died some other way: when it held the tag,
## nobody holds it now (no paperwork). Returns true when it held it.
func guard_gone(guard_id: int) -> bool:
	if not is_on_guard(guard_id):
		return false
	_clear()
	return true


## Damage multiplier on AME-1: [param filing_mult] while it files, else 1.
func damage_mult(filing_mult: float) -> float:
	return filing_mult if is_filing() else 1.0


## One tick of the timers. Returns [constant Event.REFILED] on the tick
## re-filing ends (stamp the holder's player's new active hero) and
## [constant Event.FILED] on the tick the paperwork is done.
func tick(delta: float) -> Event:
	if is_refiling():
		refile_left -= delta
		if refile_left <= EPSILON:
			refile_left = 0.0
			return Event.REFILED
	if is_filing():
		file_left -= delta
		if file_left <= EPSILON:
			file_left = 0.0
			return Event.FILED
	return Event.NONE


## A short text for the F2 overlay: who holds it, or what AME-1 is doing.
func describe() -> String:
	if is_filing():
		return "filing"
	match holder:
		Holder.HERO:
			return "P%d %s%s" % [player, hero, " (re-filing)" if is_refiling() else ""]
		Holder.GUARD:
			return "a guard"
	return "nobody"


func _clear() -> void:
	holder = Holder.NONE
	player = -1
	hero = &""
	guard = 0
