class_name CarriageNet
extends RefCounted
## The carriage network (Slice 3 plan section 4.9, section 3 rule 7): which
## stops exist, which the save has unlocked, what the travel menu lists and
## where a trip lands. Pure (nothing from the scene tree).
##
## [member stops] is stop id -> [scene id, spawn marker id, display name]
## ([constant WorldMap.CARRIAGE_STOPS] in play). A stop's region is its scene
## id: the menu groups stops by it, regions in the order their first stop is
## listed. Stops are listed from the lowest to the highest in the region and
## shown the other way round, highest on top, as on the map. [member unlocked] is the save's own array
## ([member SaveData.carriage_stops_unlocked], shared, not copied), so
## [method unlock] writes the save.

## One row of the travel menu.
class Row:
	## True for a region heading (not selectable).
	var header: bool = false
	var text: String = ""
	## The stop this row travels to (&"" on a heading).
	var stop_id: StringName = &""
	## True on the stop the menu was opened at.
	var here: bool = false

	func _init(p_header: bool, p_text: String, p_stop_id: StringName = &"",
			p_here: bool = false) -> void:
		header = p_header
		text = p_text
		stop_id = p_stop_id
		here = p_here


const HERE_MARK: String = " (here)"

var stops: Dictionary = {}
var unlocked: Array[StringName] = []
## Region (scene) id -> name for the headings; a region missing here shows
## its id capitalised.
var region_names: Dictionary = {}


func _init(p_stops: Dictionary = {}, p_unlocked: Array[StringName] = [],
		p_region_names: Dictionary = {}) -> void:
	stops = p_stops
	unlocked = p_unlocked
	region_names = p_region_names


func knows(stop_id: StringName) -> bool:
	return stops.has(stop_id)


func is_unlocked(stop_id: StringName) -> bool:
	return knows(stop_id) and unlocked.has(stop_id)


## Unlocks a known stop. True the first time (the caller saves then).
func unlock(stop_id: StringName) -> bool:
	if not knows(stop_id) or unlocked.has(stop_id):
		return false
	unlocked.append(stop_id)
	return true


## Unlocks every known stop. Returns how many were new.
func unlock_all() -> int:
	var count: int = 0
	for id: StringName in stops:
		if unlock(id):
			count += 1
	return count


func region_of(stop_id: StringName) -> StringName:
	return (stops[stop_id] as Array)[0] as StringName if knows(stop_id) else &""


func spawn_of(stop_id: StringName) -> StringName:
	return (stops[stop_id] as Array)[1] as StringName if knows(stop_id) else &""


func name_of(stop_id: StringName) -> String:
	return String((stops[stop_id] as Array)[2]) if knows(stop_id) else String(stop_id)


func region_name(region_id: StringName) -> String:
	return String(region_names.get(region_id, String(region_id).capitalize()))


## A trip from [param from_id] to [param to_id] goes ahead: the destination is
## a known, unlocked stop other than the one you stand at.
func can_travel(from_id: StringName, to_id: StringName) -> bool:
	return to_id != from_id and is_unlocked(to_id)


## The travel menu opened at [param here_id]: a heading per region that has an
## unlocked stop, then its unlocked stops; the current stop reads
## "Name (here)". Highest stop first. Locked stops never show.
func menu_rows(here_id: StringName) -> Array[Row]:
	var regions: Array[StringName] = []
	var by_region: Dictionary = {}
	for id: StringName in stops:
		if not unlocked.has(id):
			continue
		var region: StringName = region_of(id)
		if not by_region.has(region):
			regions.append(region)
			by_region[region] = [] as Array[StringName]
		(by_region[region] as Array[StringName]).push_front(id)
	var out: Array[Row] = []
	for region: StringName in regions:
		out.append(Row.new(true, region_name(region)))
		for id: StringName in by_region[region] as Array[StringName]:
			var here: bool = id == here_id
			out.append(Row.new(false, name_of(id) + (HERE_MARK if here else ""), id, here))
	return out
