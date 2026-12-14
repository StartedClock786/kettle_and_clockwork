class_name CacheRules
extends RefCounted
## Hidden caches (Slice 4 plan section 4.2). Pure rules: whether a cache can
## be opened now and what opening it gives. Opened caches are recorded on
## [member opened], which is the save's own [member SaveData.caches_opened]
## (shared, not copied), so an opening is in the save at once.
##
## - A cache opens once; an opened cache stays open for good (across rests,
##   phases, quit and continue).
## - A cache opens only in its phase: a night cache only at night, a day cache
##   only by day, a "both" cache always (chunk 1, note (a)).
## - A receipt cache adds a Lost Receipt to the set ([ReceiptSet], which reads
##   [member opened]); a Core cache pays exactly one Upgrade Core. Paying is
##   the caller's job (GameState), so the wallet's signal fires.
##
## Pure logic (src/core).

## What [method open] did.
enum Outcome { REFUSED, RECEIPT, CORE }

## The Cores a Core cache pays.
const CORES_PER_CACHE: int = 1

## Cache ids opened, in the order opened (the save's own array).
var opened: Array[StringName]


func _init(p_opened: Array[StringName] = []) -> void:
	opened = p_opened


func is_opened(cache_id: StringName) -> bool:
	return opened.has(cache_id)


## True when the cache of [param cache_phase] may be opened in
## [param phase]: not opened yet, a real id, and in its phase.
func can_open(cache_id: StringName, cache_phase: CacheDef.Phase, phase: StringName) -> bool:
	if cache_id == &"" or is_opened(cache_id):
		return false
	return is_in_phase(cache_phase, phase)


## Opens the cache: records it and returns what it held, or
## [constant Outcome.REFUSED] (nothing recorded) when it cannot be opened.
func open(cache_id: StringName, contents: CacheDef.Contents, cache_phase: CacheDef.Phase,
		phase: StringName) -> Outcome:
	if not can_open(cache_id, cache_phase, phase):
		return Outcome.REFUSED
	opened.append(cache_id)
	return outcome_of(contents)


## Opens the cache whatever the phase (F1's Open all caches). Same result as
## [method open], refused only for an opened cache or an empty id.
func force_open(cache_id: StringName, contents: CacheDef.Contents) -> Outcome:
	if cache_id == &"" or is_opened(cache_id):
		return Outcome.REFUSED
	opened.append(cache_id)
	return outcome_of(contents)


## The Cores an [enum Outcome] pays.
static func cores_paid(outcome: Outcome) -> int:
	return CORES_PER_CACHE if outcome == Outcome.CORE else 0


static func outcome_of(contents: CacheDef.Contents) -> Outcome:
	return Outcome.CORE if contents == CacheDef.Contents.CORE else Outcome.RECEIPT


## True when a cache of [param cache_phase] is open for business in
## [param phase] (day caches by day, night caches at night, both always).
static func is_in_phase(cache_phase: CacheDef.Phase, phase: StringName) -> bool:
	return DayPhase.shows(DayPhase.show_of_cache(cache_phase), phase)
