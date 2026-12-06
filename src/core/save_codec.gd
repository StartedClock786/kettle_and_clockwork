class_name SaveCodec
extends RefCounted
## Converts [SaveData] to and from the save file's JSON. Slice 2 plan
## section 4.8.[br]
## Reading is forgiving: unknown keys are ignored, missing or wrongly typed
## keys take their New Game defaults, negative counts become 0, and a Shard
## count of 10 or more becomes Cores (a valid save always holds 0 to 9).
## Only two things refuse to load: text that is not a JSON object (CORRUPT)
## and a version newer than [constant SaveData.VERSION] (TOO_NEW).


# --- writing ---

static func to_dict(data: SaveData) -> Dictionary:
	var materials: Dictionary = {}
	for id: StringName in SaveData.MATERIAL_IDS:
		materials[String(id)] = data.wallet.material(id)
	var flags: Dictionary = {}
	for id: StringName in SaveData.DEFAULT_FLAGS:
		flags[String(id)] = data.flag(id)
	var regions: Dictionary = {}
	for id: StringName in data.regions:
		regions[String(id)] = _region_to_dict(data.regions[id] as RegionState)
	return {
		"version": SaveData.VERSION,
		"wallet": {
			"shards": data.wallet.shards,
			"cores": data.wallet.cores,
			"materials": materials,
		},
		"upgrades_owned": _names_to_strings(data.upgrades_owned),
		"flags": flags,
		"campfires_discovered": _names_to_strings(data.campfires_discovered),
		"respawn_campfire": String(data.respawn_campfire),
		"regions": regions,
	}


static func encode(data: SaveData) -> String:
	return JSON.stringify(to_dict(data), "\t", false)


static func _region_to_dict(r: RegionState) -> Dictionary:
	return {
		"kill_count": r.kill_count,
		"shards_dropped": r.shards_dropped,
		"bark_fired": r.bark_fired,
		"runner_caught": r.runner_caught,
		"clusters_first_cleared": _names_to_strings(r.clusters_first_cleared),
		"challenges_completed": _names_to_strings(r.challenges_completed),
	}


static func _names_to_strings(names: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for n: StringName in names:
		out.append(String(n))
	return out


# --- reading ---

static func decode(text: String) -> SaveDecodeResult:
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return SaveDecodeResult.failed(SaveDecodeResult.Status.CORRUPT)
	var root: Dictionary = json.data
	var file_version: int = _count(root.get("version"), SaveData.VERSION)
	if file_version > SaveData.VERSION:
		return SaveDecodeResult.failed(SaveDecodeResult.Status.TOO_NEW, file_version)
	return SaveDecodeResult.ok(from_dict(root), file_version)


## Builds a SaveData from an already parsed JSON object (no version check).
static func from_dict(root: Dictionary) -> SaveData:
	var data := SaveData.new()
	var wallet: Dictionary = _dict(root.get("wallet"))
	data.wallet.cores = _count(wallet.get("cores"), 0)
	# Through add_shards so 10 or more become Cores.
	data.wallet.add_shards(_count(wallet.get("shards"), 0))
	var materials: Dictionary = _dict(wallet.get("materials"))
	for id: StringName in SaveData.MATERIAL_IDS:
		data.wallet.add_material(id, _count(materials.get(String(id)), 0))

	data.upgrades_owned = _names(root.get("upgrades_owned"), [])

	var flags: Dictionary = _dict(root.get("flags"))
	for id: StringName in SaveData.DEFAULT_FLAGS:
		data.set_flag(id, _bool(flags.get(String(id)), SaveData.DEFAULT_FLAGS[id]))

	data.campfires_discovered = _names(root.get("campfires_discovered"),
			[SaveData.CAMP_CAMPFIRE])
	var respawn: Variant = root.get("respawn_campfire")
	if (respawn is String or respawn is StringName) and String(respawn) != "":
		data.respawn_campfire = StringName(respawn)
	# The respawn point is always a discovered Campfire.
	data.discover_campfire(data.respawn_campfire)

	var regions: Dictionary = _dict(root.get("regions"))
	for key: Variant in regions:
		if not (key is String) or String(key) == "" or not (regions[key] is Dictionary):
			continue
		_region_from_dict(data.region(StringName(key)), regions[key])
	return data


static func _region_from_dict(r: RegionState, d: Dictionary) -> void:
	r.kill_count = _count(d.get("kill_count"), 0)
	r.shards_dropped = _count(d.get("shards_dropped"), 0)
	r.bark_fired = _bool(d.get("bark_fired"), false)
	r.runner_caught = _bool(d.get("runner_caught"), false)
	r.clusters_first_cleared = _names(d.get("clusters_first_cleared"), [])
	r.challenges_completed = _names(d.get("challenges_completed"), [])


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## A whole, non-negative number, or [param fallback] if [param v] is not one.
static func _count(v: Variant, fallback: int) -> int:
	if v is int:
		return maxi(v, 0)
	if v is float and is_finite(v):
		return maxi(roundi(v), 0)
	return fallback


static func _bool(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## A list of unique, non-empty names, or [param fallback] if [param v] is not
## a list. Entries that are not strings are skipped.
static func _names(v: Variant, fallback: Array[StringName]) -> Array[StringName]:
	if not (v is Array):
		return fallback.duplicate()
	var out: Array[StringName] = []
	for item: Variant in v:
		if (item is String or item is StringName) and String(item) != "":
			var n := StringName(item)
			if not out.has(n):
				out.append(n)
	return out
