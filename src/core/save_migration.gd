class_name SaveMigration
extends RefCounted
## Brings an older save up to version 3 after [SaveCodec] has read it.
## Slice 4 plan section 4.12. Nothing a player earned is lost.
##
## Version 2 (or 1) to 3:
## - Stand-in notary stamps are swapped for the stamp of the quest that
##   replaces each notary (Crumb to Collateral, Quill to Pending Deceased,
##   Gilt to Off With His Head). A kept appointment stays kept.
## - The three notary quests are dropped from the quest list.
## - time_phase is day and no cache is opened (the codec's defaults).
## - poops_dropped becomes 1 if the first poop was seen (the count before
##   Slice 4 is unknown), and Horace is then due at the next Citadel rest
##   (flag over_quota_due_citadel) unless Over Quota has started.
## - Tobin is untagged: the next militia kill at or past 34 tags him.
##
## Pure logic (src/core).

## The quests of the three stand-in notaries (Slice 3), dropped on migration.
const NOTARY_QUESTS: Array[StringName] = [&"quest_notary_bakers_row",
		&"quest_notary_bureau_terrace", &"quest_notary_gilded_heights"]
const OVER_QUOTA_QUEST: StringName = &"quest_over_quota"
## Set when Horace waits at the next rest in this region.
const OVER_QUOTA_DUE_CITADEL: StringName = &"over_quota_due_citadel"


## Migrates [param data], read from a file of [param file_version], in
## place. A version 3 save is left as it is.
static func migrate(data: SaveData, file_version: int) -> void:
	if file_version < 3:
		_to_v3(data)


static func _to_v3(data: SaveData) -> void:
	var stamps: Array[StringName] = []
	for s: StringName in data.stamps:
		var c: StringName = StampBook.canonical(s)
		if not stamps.has(c):
			stamps.append(c)
	data.stamps = stamps
	for id: StringName in NOTARY_QUESTS:
		data.quests.erase(id)
	if data.flag(SaveData.FLAG_FIRST_POOP_SEEN):
		data.poops_dropped = maxi(data.poops_dropped, 1)
		if not data.quests.has(OVER_QUOTA_QUEST):
			data.set_flag(OVER_QUOTA_DUE_CITADEL, true)
