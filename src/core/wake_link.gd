class_name WakeLink
extends RefCounted
## Linked wake for the sub-groups of one encounter cluster (Slice 3 plan
## section 2 "Linked wake", section 4.6). Pure: no nodes.
##
## A cluster may be split into sub-groups. A sub-group with a link wakes when
## its linked sub-group has lost at least [code]fraction[/code] of its members
## (the global [member GlobalTuning.link_wake_fraction], 0.5), or normally by
## aggro, whichever comes first. The Outer Ward's gatehouse siege: B is linked
## to A, C to B, so B wakes when A is half down and C when B is.
##
## - Losses are counted for the life of the arming: a sub-group that was
##   already half down when the cluster went dormant (a full leash) wakes its
##   linked sub-group again the moment the cluster wakes.
## - Nothing wakes by a link while every sub-group is dormant.
## - [method sleep] (every living member leashed home) puts every sub-group
##   back to dormant; [method reset] (a rest) also forgets the losses.

## id -> members placed in that sub-group.
var _count: Dictionary = {}
## id -> members of it that died since the last reset.
var _lost: Dictionary = {}
## id -> true while awake.
var _awake: Dictionary = {}
## id -> the id it is linked to, or &"".
var _link: Dictionary = {}
## Sub-group ids in the order they were added.
var ids: Array[StringName] = []


## Adds a sub-group of [param count] members, linked to [param link] (empty:
## none). A link to itself or to an id never added is ignored.
func add_group(id: StringName, count: int, link: StringName = &"") -> void:
	if not ids.has(id):
		ids.append(id)
	_count[id] = maxi(count, 0)
	_lost[id] = 0
	_awake[id] = false
	_link[id] = link if link != id else &""


func has_group(id: StringName) -> bool:
	return _count.has(id)


func count(id: StringName) -> int:
	return int(_count.get(id, 0))


func lost(id: StringName) -> int:
	return int(_lost.get(id, 0))


## The sub-group [param id] is linked to, or &"" (none, or not a known id).
func link_of(id: StringName) -> StringName:
	var l: StringName = _link.get(id, &"")
	return l if _count.has(l) else &""


func is_awake(id: StringName) -> bool:
	return bool(_awake.get(id, false))


func any_awake() -> bool:
	for id: StringName in ids:
		if is_awake(id):
			return true
	return false


func awake_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ids:
		if is_awake(id):
			out.append(id)
	return out


## The sub-groups with no link (the ones a whole-cluster aggro wakes).
func lead_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ids:
		if link_of(id) == &"":
			out.append(id)
	return out


## True when [param id]'s linked sub-group has lost at least [param fraction]
## of its members. False without a link.
func link_met(id: StringName, fraction: float) -> bool:
	var l: StringName = link_of(id)
	if l == &"":
		return false
	return float(lost(l)) >= fraction * float(count(l)) - 1e-6


## Wakes [param id] (aggro or a hit on one of its members), then every
## dormant sub-group whose link is met, in a chain. Returns every sub-group
## woken by this call, [param id] first; empty if [param id] is unknown or
## already awake and nothing else woke.
func wake(id: StringName, fraction: float) -> Array[StringName]:
	var out: Array[StringName] = []
	if _count.has(id) and not is_awake(id):
		_awake[id] = true
		out.append(id)
	out.append_array(settle(fraction))
	return out


## A member of [param id] died. Returns the sub-groups this woke (none while
## the whole cluster is dormant).
func on_member_died(id: StringName, fraction: float) -> Array[StringName]:
	if not _count.has(id):
		return []
	_lost[id] = mini(lost(id) + 1, count(id))
	return settle(fraction)


## Wakes every dormant sub-group whose link is met, as long as some sub-group
## is awake, repeating until nothing more wakes. Returns those woken.
func settle(fraction: float) -> Array[StringName]:
	var out: Array[StringName] = []
	if not any_awake():
		return out
	var changed: bool = true
	while changed:
		changed = false
		for id: StringName in ids:
			if not is_awake(id) and link_met(id, fraction):
				_awake[id] = true
				out.append(id)
				changed = true
	return out


## Every sub-group dormant again; losses are kept.
func sleep() -> void:
	for id: StringName in ids:
		_awake[id] = false


## Every sub-group dormant and whole again (a rest re-spawns the cluster).
func reset() -> void:
	for id: StringName in ids:
		_awake[id] = false
		_lost[id] = 0
