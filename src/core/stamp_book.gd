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
##   issued the slip already (a notary met before the clerk hands one over);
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


## True once [param source_id] has stamped the slip.
func has_stamp(source_id: StringName) -> bool:
	return data.stamps.has(source_id)


## The sources that stamped, in order.
func sources() -> Array[StringName]:
	return data.stamps.duplicate()


## True once the clerk took the full slip.
func is_kept() -> bool:
	return data.flag(KEPT_FLAG)


## True when [param source_id] would stamp now.
func can_stamp(source_id: StringName) -> bool:
	return source_id != &"" and not is_full() and not has_stamp(source_id)


## Puts [param source_id]'s stamp on the slip. False (nothing changes) when
## the slip is full or this source has stamped already.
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
