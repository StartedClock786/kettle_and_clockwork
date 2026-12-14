class_name CampResidentCatalog
extends Resource
## Every camp resident and gag. Slice 4 plan section 4.3.

@export var residents: Array[CampResidentDef] = []


func get_def(resident_id: StringName) -> CampResidentDef:
	for r: CampResidentDef in residents:
		if r != null and r.resident_id == resident_id:
			return r
	return null


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: CampResidentDef in residents:
		out.append(r.resident_id)
	return out


## Problems with the data, one line each; empty when valid: ids non-empty
## and unique, and every resident has at least one condition (nobody is at
## camp from New Game).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary = {}
	for r: CampResidentDef in residents:
		if r == null:
			errors.append("null entry")
			continue
		if r.resident_id == &"":
			errors.append("resident with an empty id")
		elif seen.has(r.resident_id):
			errors.append("duplicate id %s" % r.resident_id)
		seen[r.resident_id] = true
		if r.requires_quests_done.is_empty() and r.requires_flags.is_empty():
			errors.append("%s: no condition" % r.resident_id)
	return errors
