class_name SaveCodec
extends RefCounted
## Converts [SaveData] to and from the save file's JSON. Slice 2 plan
## section 4.8, version 2 from Slice 3 plan section 4.14.[br]
## Reading is forgiving: unknown keys are ignored, missing or wrongly typed
## keys take their New Game defaults, negative counts become 0, and a Shard
## count of 10 or more becomes Cores (a valid save always holds 0 to 9).
## A version 1 (Slice 2) save reads with every Slice 3 key at its default.
## Version 3 (Slice 4 plan section 4.12) adds the phase, caches opened, poops
## dropped, quest counters and Tobin's kill; an older save gets them at
## their defaults and is then migrated by [SaveMigration].
## Version 4 (Slice 4.5 plan section 4.9) adds coins, stall and Campfire
## levels, consumables, the lasting upgrades and gag items; levels and counts
## are clamped and unknown merchants, regions and items dropped.
## Version 5 (Eel Lady Plan) adds the eel lady's progress; an older save starts
## her at stage 1.
## Version 6 (Mud Kid Plan) adds the mud kid's; an older save starts him at stage
## 1, with a glint in the mud.
## Flags are an open dictionary: every flag with a true/false value is kept.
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
	for id: Variant in data.flags:
		if not SaveData.DEFAULT_FLAGS.has(id):
			flags[String(id)] = bool(data.flags[id])
	var quests: Dictionary = {}
	for id: Variant in data.quests:
		var q: Dictionary = data.quests[id]
		quests[String(id)] = {"stage": int(q.get("stage", 0)), "done": bool(q.get("done", false))}
	var regions: Dictionary = {}
	for id: StringName in data.regions:
		regions[String(id)] = _region_to_dict(data.regions[id] as RegionState)
	var counters: Dictionary = {}
	for id: Variant in data.counters:
		counters[String(id)] = int(data.counters[id])
	var stalls: Dictionary = {}
	for id: StringName in SaveData.MERCHANTS:
		stalls[String(id)] = data.stall_level(id)
	return {
		"version": SaveData.VERSION,
		"wallet": {
			"shards": data.wallet.shards,
			"cores": data.wallet.cores,
			"coins": data.wallet.coins,
			"materials": materials,
		},
		"upgrades_owned": _names_to_strings(data.upgrades_owned),
		"flags": flags,
		"campfires_discovered": _names_to_strings(data.campfires_discovered),
		"respawn_campfire": String(data.respawn_campfire),
		"regions": regions,
		"roster": _names_to_strings(data.roster),
		"party": _names_to_strings(data.party),
		"quests": quests,
		"key_items": _names_to_strings(data.key_items),
		"stamps": _names_to_strings(data.stamps),
		"carriage_stops_unlocked": _names_to_strings(data.carriage_stops_unlocked),
		"districts_visited": _names_to_strings(data.districts_visited),
		"time_phase": String(data.time_phase),
		"caches_opened": _names_to_strings(data.caches_opened),
		"poops_dropped": data.poops_dropped,
		"counters": counters,
		"stall_levels": stalls,
		"campfire_level": data.campfire_level,
		"tonics": data.tonics,
		"salts": data.salts,
		"until_rest": _names_to_strings(data.until_rest),
		"health_certificates": _names_to_strings(data.health_certificates),
		"purse_extensions": _names_to_strings(data.purse_extensions),
		"soup_pots": _names_to_strings(data.soup_pots),
		"gags_owned": _names_to_strings(data.gags_owned),
		"quest_followed": String(data.quest_followed),
		"eel_lady": {
			"stage": data.eel_lady.stage,
			"points": data.eel_lady.points,
			"rests": data.eel_lady.rests,
			"bought": data.eel_lady.bought,
			"purchases": data.eel_lady.purchases,
			"licence": data.eel_lady.licence,
		},
		"mud_kid": {
			"stage": data.mud_kid.stage,
			"points": data.mud_kid.points,
			"rests": data.mud_kid.rests,
			"glint": int(data.mud_kid.glint),
			"glint_spot": data.mud_kid.glint_spot,
			"glints_given": data.mud_kid.glints_given,
			"iou_paid": data.mud_kid.iou_paid,
		},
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
		"tobin_kill": r.tobin_kill,
		"tobin_hero": String(r.tobin_hero),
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


## Builds a SaveData from an already parsed JSON object (no version check),
## migrated to the current version from the version the object declares (a
## missing version counts as current).
static func from_dict(root: Dictionary) -> SaveData:
	var data: SaveData = _read(root)
	SaveMigration.migrate(data, _count(root.get("version"), SaveData.VERSION))
	return data


static func _read(root: Dictionary) -> SaveData:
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
	# Open dictionary (Slice 3): any other flag with a true/false value is kept.
	for key: Variant in flags:
		if key is String and String(key) != "" and flags[key] is bool \
				and not SaveData.DEFAULT_FLAGS.has(StringName(key)):
			data.set_flag(StringName(key), flags[key])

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

	_read_slice3(data, root)
	_read_slice4(data, root)
	_read_slice4_5(data, root)
	_read_eel_lady(data.eel_lady, _dict(root.get("eel_lady")))
	_read_mud_kid(data.mud_kid, _dict(root.get("mud_kid")))
	var followed: Variant = root.get("quest_followed")
	if followed is String or followed is StringName:
		data.quest_followed = StringName(followed)
	return data


## The version 2 keys. Missing in a version 1 save, so all take defaults.
static func _read_slice3(data: SaveData, root: Dictionary) -> void:
	# Roster: known heroes only, starters always recruited, starters first.
	var roster: Array[StringName] = SaveData.STARTER_HEROES.duplicate()
	for id: StringName in _names(root.get("roster"), []):
		if SaveData.HERO_IDS.has(id) and not roster.has(id):
			roster.append(id)
	data.roster = roster
	# Party: recruited heroes only, at most PARTY_MAX; none left = default.
	var party: Array[StringName] = []
	for id: StringName in _names(root.get("party"), []):
		if roster.has(id) and party.size() < SaveData.PARTY_MAX:
			party.append(id)
	data.party = party if not party.is_empty() else SaveData.STARTER_HEROES.duplicate()

	var quests: Dictionary = _dict(root.get("quests"))
	for key: Variant in quests:
		if not (key is String) or String(key) == "" or not (quests[key] is Dictionary):
			continue
		var q: Dictionary = quests[key]
		data.quests[StringName(key)] = {
			"stage": _count(q.get("stage"), 0),
			"done": _bool(q.get("done"), false),
		}

	data.key_items = _names(root.get("key_items"), [])
	var stamps: Array[StringName] = _names(root.get("stamps"), [])
	data.stamps = stamps.slice(0, SaveData.STAMP_SLOTS)
	var stops: Array[StringName] = _names(root.get("carriage_stops_unlocked"), [])
	if not stops.has(SaveData.CAMP_STOP):
		stops.push_front(SaveData.CAMP_STOP)
	data.carriage_stops_unlocked = stops
	data.districts_visited = _names(root.get("districts_visited"), [])


## The version 3 keys. Missing in older saves, so all take defaults.
static func _read_slice4(data: SaveData, root: Dictionary) -> void:
	var phase: Variant = root.get("time_phase")
	if (phase is String or phase is StringName) and SaveData.PHASES.has(StringName(phase)):
		data.time_phase = StringName(phase)
	data.caches_opened = _names(root.get("caches_opened"), [])
	data.poops_dropped = _count(root.get("poops_dropped"), 0)
	var counters: Dictionary = _dict(root.get("counters"))
	for key: Variant in counters:
		if key is String and String(key) != "" and _is_number(counters[key]):
			data.set_counter(StringName(key), _count(counters[key], 0))


## The version 4 keys. Missing in older saves, so all take defaults (the
## stall levels an old save has earned come from [SaveMigration]).
static func _read_slice4_5(data: SaveData, root: Dictionary) -> void:
	var stalls: Dictionary = _dict(root.get("stall_levels"))
	for id: StringName in SaveData.MERCHANTS:
		data.set_stall_level(id, _count(stalls.get(String(id)), StallRules.FIRST))
	data.campfire_level = CampLevels.clamped(_count(root.get("campfire_level"), CampLevels.FIRST))
	data.tonics = mini(_count(root.get("tonics"), 0), SaveData.TONICS_MAX)
	data.salts = mini(_count(root.get("salts"), 0), ConsumableRules.SALTS_MAX)
	data.until_rest = _known(root.get("until_rest"), ConsumableRules.UNTIL_REST)
	data.health_certificates = _known(root.get("health_certificates"), SaveData.UPGRADE_REGIONS)
	data.purse_extensions = _known(root.get("purse_extensions"), SaveData.UPGRADE_REGIONS)
	data.soup_pots = _known(root.get("soup_pots"), SaveData.UPGRADE_REGIONS)
	data.gags_owned = _known(root.get("gags_owned"), GagItems.IDS)
	# The purse first, so the coins are held to its limit.
	data.wallet.coin_limit = Wallet.limit_for(data.purse_extensions.size())
	data.wallet.add_coins(_count(_dict(root.get("wallet")).get("coins"), 0))


## The version 5 key.
static func _read_eel_lady(her: EelLady, d: Dictionary) -> void:
	her.stage = clampi(_count(d.get("stage"), EelLady.FIRST), EelLady.FIRST, EelLady.LAST)
	her.points = _count(d.get("points"), 0)
	her.rests = _count(d.get("rests"), 0)
	her.bought = _bool(d.get("bought"), false)
	her.purchases = _count(d.get("purchases"), 0)
	her.licence = _bool(d.get("licence"), false)


## The version 6 key.
static func _read_mud_kid(him: MudKid, d: Dictionary) -> void:
	him.stage = clampi(_count(d.get("stage"), MudKid.FIRST), MudKid.FIRST, MudKid.LAST)
	him.points = _count(d.get("points"), 0)
	him.rests = _count(d.get("rests"), 0)
	him.glint = mini(_count(d.get("glint"), 0), MudKid.Glint.GIVEN) as MudKid.Glint
	him.glint_spot = _count(d.get("glint_spot"), 0)
	him.glints_given = _count(d.get("glints_given"), 0)
	him.iou_paid = him.has_medicine() and _bool(d.get("iou_paid"), false)


## The names of the list [param v] that are in [param known].
static func _known(v: Variant, known: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for n: StringName in _names(v, []):
		if known.has(n):
			out.append(n)
	return out


static func _is_number(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v))


static func _region_from_dict(r: RegionState, d: Dictionary) -> void:
	r.kill_count = _count(d.get("kill_count"), 0)
	r.shards_dropped = _count(d.get("shards_dropped"), 0)
	r.bark_fired = _bool(d.get("bark_fired"), false)
	r.runner_caught = _bool(d.get("runner_caught"), false)
	r.clusters_first_cleared = _names(d.get("clusters_first_cleared"), [])
	r.challenges_completed = _names(d.get("challenges_completed"), [])
	r.tobin_kill = _count(d.get("tobin_kill"), 0)
	var hero: Variant = d.get("tobin_hero")
	if (hero is String or hero is StringName) and r.tobin_kill > 0:
		r.tobin_hero = StringName(hero)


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
