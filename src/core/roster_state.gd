class_name RosterState
extends RefCounted
## The heroes a save has recruited and one player's party picked from them.
## Slice 3 plan section 4.1. Pure: no scenes, no HP (the caller says which
## heroes are down).
##
## The Campfire Party page edits a copy through [method press]:
## - a hero outside the party joins at the back (if there is room);
## - a hero in the party but not at the front moves to the front;
## - the hero at the front leaves the party, except when only two heroes are
##   recruited: then the page swaps order only and the press is refused.
## The page closes only when [method can_confirm] is true.

enum Press { ADDED, MOVED_TO_FRONT, REMOVED, REFUSED }

const PARTY_MAX: int = 2

## Recruited heroes, in recruit order (starters first).
var recruited: Array[StringName] = []
## The party, active hero first. 0 to [constant PARTY_MAX] heroes while
## editing; a confirmed party has 1 or 2.
var party: Array[StringName] = []


## [param p_party] is cleaned like a save: only recruited heroes, no
## repeats, at most [constant PARTY_MAX]; an empty result takes the first
## recruited heroes.
func _init(p_recruited: Array[StringName] = SaveData.STARTER_HEROES,
		p_party: Array[StringName] = SaveData.STARTER_HEROES) -> void:
	for id: StringName in p_recruited:
		if not recruited.has(id):
			recruited.append(id)
	for id: StringName in p_party:
		if recruited.has(id) and not party.has(id) and party.size() < PARTY_MAX:
			party.append(id)
	if party.is_empty():
		for id: StringName in recruited:
			if party.size() < PARTY_MAX:
				party.append(id)


func duplicate_state() -> RosterState:
	return RosterState.new(recruited, party)


func is_recruited(id: StringName) -> bool:
	return recruited.has(id)


func in_party(id: StringName) -> bool:
	return party.has(id)


## The hero that is active when the party leaves the Campfire, or &"".
func leader() -> StringName:
	return party[0] if not party.is_empty() else &""


## Adds a hero to the roster. False if already recruited.
func recruit(id: StringName) -> bool:
	if id == &"" or recruited.has(id):
		return false
	recruited.append(id)
	return true


## True when the page may only swap order (two or fewer heroes recruited).
func order_only() -> bool:
	return recruited.size() <= PARTY_MAX


## Interact on a hero on the Party page. See the class notes.
func press(id: StringName) -> Press:
	if not recruited.has(id):
		return Press.REFUSED
	var index: int = party.find(id)
	if index < 0:
		if party.size() >= PARTY_MAX:
			return Press.REFUSED
		party.append(id)
		return Press.ADDED
	if index > 0:
		party.remove_at(index)
		party.push_front(id)
		return Press.MOVED_TO_FRONT
	if order_only():
		return Press.REFUSED
	party.remove_at(0)
	return Press.REMOVED


## The page may close: the party has at least one hero who is not in
## [param down] (hero ids at 0 HP).
func can_confirm(down: Array[StringName] = []) -> bool:
	for id: StringName in party:
		if not down.has(id):
			return true
	return false
