class_name ReceiptSet
extends RefCounted
## The Lost Receipts (Slice 4 plan sections 4.2 and 4.3): the collectible
## set. Every receipt cache of the [CacheCatalog] holds one (21 in the
## Citadel); the count is derived from the opened caches (save section 4.12:
## "the Lost Receipts count derives from caches_opened"), so nothing else is
## saved for it. Caches the catalog does not know (the Lab's practice caches)
## never count.
##
## Finding the last one raises [constant COMPLETE_FLAG] once (GameState sets
## it), and the camp resident "The Refund" waits on that flag.
##
## Pure logic (src/core).

## Set once every receipt is found (the Refund's condition, section 4.3).
const COMPLETE_FLAG: StringName = &"receipts_complete"
## The Ledger's Receipts page and the world stamp (section 4.2).
const SET_NAME: String = "Lost Receipts"
const STAMP_TEXT: String = "LOST RECEIPT %d/%d"
## The stamp of a receipt the catalog does not know (the Lab's).
const PRACTICE_STAMP: String = "PRACTICE RECEIPT"

var catalog: CacheCatalog
var opened: Array[StringName]


func _init(p_catalog: CacheCatalog, p_opened: Array[StringName] = []) -> void:
	catalog = p_catalog
	opened = p_opened


## How many receipts there are (21 in the Citadel).
func total() -> int:
	return catalog.receipts().size() if catalog != null else 0


## How many have been found.
func found() -> int:
	if catalog == null:
		return 0
	return _found_in(catalog.receipts())


func is_complete() -> bool:
	return total() > 0 and found() >= total()


## True when [param cache_id] is one of the set's receipts.
func is_receipt(cache_id: StringName) -> bool:
	if catalog == null:
		return false
	var def: CacheDef = catalog.get_def(cache_id)
	return def != null and def.is_receipt()


## Found and total receipts of [param district] (x = found, y = total).
func district_count(district: StringName) -> Vector2i:
	if catalog == null:
		return Vector2i.ZERO
	var mine: Array[CacheDef] = []
	for def: CacheDef in catalog.in_district(district):
		if def.is_receipt():
			mine.append(def)
	return Vector2i(_found_in(mine), mine.size())


## The Ledger's Receipts page: "Lost Receipts: n / 21", then one line per
## district that has receipts, in the catalog's district order ("Baker's Row
## 2 / 3"). No positions (section 4.2).
func ledger_lines() -> Array[String]:
	var out: Array[String] = ["%s: %d / %d" % [SET_NAME, found(), total()]]
	for district: StringName in CacheCatalog.DISTRICTS:
		var count: Vector2i = district_count(district)
		if count.y > 0:
			out.append("%s %d / %d" % [CacheCatalog.district_name(district), count.x, count.y])
	return out


## The world stamp for opening receipt cache [param cache_id], counted after
## the opening ("LOST RECEIPT 7/21"); [constant PRACTICE_STAMP] for one the
## catalog does not know.
func stamp_text(cache_id: StringName) -> String:
	if not is_receipt(cache_id):
		return PRACTICE_STAMP
	return STAMP_TEXT % [found(), total()]


func _found_in(defs: Array[CacheDef]) -> int:
	var n: int = 0
	for def: CacheDef in defs:
		if opened.has(def.cache_id):
			n += 1
	return n
