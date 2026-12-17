class_name StampBook
extends RefCounted
## The Appointment Slip (Slice 3 plan section 4.10): three stamp slots, saved
## per source in [member SaveData.stamps] (the save's own array, shared, not
## copied).
##
## [method give_stamp] adds a stamp only while the slip has fewer than
## [constant SLOTS] and this source has not stamped yet; after three, nobody
## gives one. A stamp also raises the slip's flags (set on the save and
## listed in [member raised], so QuestRules can turn them into FLAG events):
## - [constant ISSUED_FLAG] with the first stamp ever, if the clerk has not
##   issued the slip already (a stamp quest done before the clerk hands one
##   over);
## - [constant FULL_FLAG] with the third stamp.
## The slip itself (the key item [constant SLIP]) is given and taken by the
## quest [constant QUEST] (data, section 3 rule 2), never here.
##
## Pure logic (src/core).

const SLOTS: int = SaveData.STAMP_SLOTS
## The key item.
const SLIP: StringName = &"appointment_slip"
## Set when the slip is issued (the clerk's first talk, or the first stamp).
const ISSUED_FLAG: StringName = &"appointment_slip_issued"
## Set when the third stamp goes on.
const FULL_FLAG: StringName = &"appointment_slip_full"
## Set when the clerk takes the full slip; the Tax Office gate is open for
## good from then on.
const KEPT_FLAG: StringName = &"appointment_kept"
## The quest that gives and takes the slip.
const QUEST: StringName = &"quest_appointment"
## Slice 4: exactly three quests stamp the slip (plan section 2).
const COLLATERAL: StringName = &"collateral"
const PENDING_DECEASED: StringName = &"pending_deceased"
const OFF_WITH_HIS_HEAD: StringName = &"off_with_his_head"
## Slice 4: each Slice 3 stand-in notary is an alias of the stamp quest that
## replaces it (Crumb, Quill, Gilt). The notaries are gone (chunk 8) and a
## Slice 3 save's stamps are swapped on load (SaveMigration), but a version 3
## save made while they still stood (chunks 0 to 7) can hold a notary's
## stamp under his own id: the alias keeps that one stamp from being earned
## twice.
const ALIASES: Dictionary = {
	&"notary_bakers_row": COLLATERAL,
	&"notary_bureau_terrace": PENDING_DECEASED,
	&"notary_gilded_heights": OFF_WITH_HIS_HEAD,
}

var data: SaveData
## The flags the last [method give_stamp] set (empty when it was refused or
## raised none).
var raised: Array[StringName] = []


func _init(p_data: SaveData = null) -> void:
	data = p_data if p_data != null else SaveData.new()


## Stamps on the slip.
func count() -> int:
	return data.stamps.size()


func is_full() -> bool:
	return count() >= SLOTS


## The source a stamp counts as: a (Slice 3) notary's quest, or itself.
static func canonical(source_id: StringName) -> StringName:
	return ALIASES.get(source_id, source_id)


## True once [param source_id], or a source with the same canonical source
## (a notary and its quest), has stamped the slip.
func has_stamp(source_id: StringName) -> bool:
	var want: StringName = canonical(source_id)
	for s: StringName in data.stamps:
		if canonical(s) == want:
			return true
	return false


## The sources that stamped, in order.
func sources() -> Array[StringName]:
	return data.stamps.duplicate()


## True once the clerk took the full slip.
func is_kept() -> bool:
	return data.flag(KEPT_FLAG)


## True when [param source_id] would stamp now.
func can_stamp(source_id: StringName) -> bool:
	return source_id != &"" and not is_full() and not has_stamp(source_id)


## Puts [param source_id]'s stamp on the slip (saved under the id given).
## False (nothing changes) when the slip is full or this source, or its
## alias, has stamped already.
func give_stamp(source_id: StringName) -> bool:
	raised = []
	if not can_stamp(source_id):
		return false
	data.stamps.append(source_id)
	if not data.flag(ISSUED_FLAG):
		data.set_flag(ISSUED_FLAG, true)
		raised.append(ISSUED_FLAG)
	if is_full() and not data.flag(FULL_FLAG):
		data.set_flag(FULL_FLAG, true)
		raised.append(FULL_FLAG)
	return true
