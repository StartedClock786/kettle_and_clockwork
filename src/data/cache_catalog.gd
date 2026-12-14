class_name CacheCatalog
extends Resource
## Every hidden cache of the game. Slice 4 plan section 4.2 (the Citadel's
## 24: 21 Lost Receipts, 14 by day and 7 by night, and 3 Cores).

## The district ids a cache may name (Citadel Area Design doc section 2).
const DISTRICTS: Array[StringName] = [&"wharf", &"bakers_row", &"garrison_steps",
		&"bureau_terrace", &"gilded_heights", &"outer_ward", &"keep"]
## What the Ledger's Receipts page calls each district: the names of the
## Citadel's District nodes (Slice 4 chunk 2).
const DISTRICT_NAMES: Dictionary = {
	&"wharf": "Floodgate Wharf",
	&"bakers_row": "Baker's Row",
	&"garrison_steps": "Garrison Steps",
	&"bureau_terrace": "Bureau Terrace",
	&"gilded_heights": "Gilded Heights",
	&"outer_ward": "The Outer Ward",
	&"keep": "The Keep",
}

@export var caches: Array[CacheDef] = []


## A district's display name (the id, capitalised, for one not listed).
static func district_name(district: StringName) -> String:
	return String(DISTRICT_NAMES.get(district, String(district).capitalize()))


func get_def(cache_id: StringName) -> CacheDef:
	for c: CacheDef in caches:
		if c != null and c.cache_id == cache_id:
			return c
	return null


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: CacheDef in caches:
		out.append(c.cache_id)
	return out


## Caches holding a receipt (the collectible set), in catalog order.
func receipts() -> Array[CacheDef]:
	var out: Array[CacheDef] = []
	for c: CacheDef in caches:
		if c.is_receipt():
			out.append(c)
	return out


## Caches in [param district], in catalog order.
func in_district(district: StringName) -> Array[CacheDef]:
	var out: Array[CacheDef] = []
	for c: CacheDef in caches:
		if c.district == district:
			out.append(c)
	return out


## Problems with the data, one line each; empty when valid: ids non-empty
## and unique, every district known.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary = {}
	for c: CacheDef in caches:
		if c == null:
			errors.append("null entry")
			continue
		if c.cache_id == &"":
			errors.append("cache with an empty id")
		elif seen.has(c.cache_id):
			errors.append("duplicate id %s" % c.cache_id)
		seen[c.cache_id] = true
		if not DISTRICTS.has(c.district):
			errors.append("%s: unknown district %s" % [c.cache_id, c.district])
	return errors
