extends GdUnitTestSuite
## Slice 3 chunk 19, interiors and gag shops pass (plan chunk 19, Citadel Area
## Design doc section 7): every one of the 42 interiors loads as a room with
## its NPCs, has one exit back to its own door, and every NPC's dialogue runs
## to its end for every active hero. Each of the 25 shells has a keeper (the
## Half-Sunk Customs House's is chunk 18's clerk) who says the shop's gag,
## answered by the active hero only, and gives nothing (section 3 rule 2).
## Loading every interior through the router, every NPC's dialogue under
## several save states, a real talk and the walk through every door are in
## test/slow/citadel_interiors_slow_test.gd.

const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const HERO_NAMES: Array[String] = ["Brute", "Gunslinger", "Vampire"]
const KEEPER_DIALOGUE: String = "res://dialogue/citadel_interiors.dialogue"
## A keeper's title is its interior id but for these (the reward search of
## rule 2 bans the word in the Recruiting Office's id).
const TITLES: Dictionary = {&"recruiting_office": "enlistment_office"}

## Doc section 7.1: the quest and story buildings (17), with the Talkables
## each holds in Slice 3 (by class name).
const STORY: Dictionary = {
	&"water_gaol": ["CellVampire"], &"toll_house": [], &"edmunds_bakery": [],
	# Slice 4 chunk 6: Collateral fills the Ward (Ivy, the Matron, the ledger).
	&"collateral_ward": ["WardIvy", "WardMatron", "WardLedger"], &"the_mill": [],
	# Slice 4 chunk 9: Kill #34's paper trail (the roster, the orderly, the
	# helmet shelf, the Quartermaster).
	&"barracks": ["Kill34Clue"], &"infirmary": ["Kill34Clue"],
	&"lost_and_found": ["Kill34Clue"], &"quartermasters": ["Kill34Clue"],
	# Slice 4 chunk 7: Pending Deceased fills the Hall (the four read clues,
	# Mrs. Higgle, Pendleworth).
	&"hall_of_windows": ["HallClue", "HallClue", "HallClue", "HallClue", "HallClue", "Pendleworth"],
	# Slice 4 chunk 11: The Glorious Heritage Tour's two interior stops
	# (the exhibit, the plaque, Dossie's twin). Chunk 13: En Garde, En
	# Gaol's Florian and Herald Trumpington in the Tax Arena. Chunk 14: The
	# Skeleton in the Closet's ballroom (Mortimer, Lord Pompington, the
	# Duchess).
	&"pompington_manor": ["GalaMortimer", "GalaGuest", "GalaGuest"],
	&"tax_arena": ["Florian", "HeraldTrumpington"],
	&"hall_of_smiles": ["TourProp", "TourProp", "Dossie"],
	# Slice 4 chunk 18: the Head Cook in the Castle Kitchens.
	&"castle_kitchens": ["KitchenCook"], &"impound_vault": [],
	&"guest_wing": ["TourProp", "TourProp", "Dossie"],
	# Slice 4 chunk 15: Overtime's hatch behind the gears.
	&"great_tally_works": ["TallyHatch"],
}
## Doc section 7.2: the 25 shells, each with its keeper's name.
const SHELLS: Dictionary = {
	&"leaky_ledger": "Landlord", &"eel_mongers_shack": "Eel-Monger",
	&"bargees_flophouse": "Flophouse Keeper", &"knot_exactly": "Ropemaker",
	&"customs_house": "Customs Clerk",
	&"confiscated_hats": "Milliner", &"wick_and_wax": "Chandler",
	&"one_shoe_cobbler": "Cobbler", &"madame_fortuna": "Madame Fortuna",
	&"teeth_pulled": "Barber-Dentist",
	&"mess_hall": "Mess Cook", &"dents_in_and_out": "Armourer",
	&"recruiting_office": "Recruiting Sergeant", &"laundry_of_grievances": "Laundress",
	&"bunkhouse_7": "Retired Sergeant",
	&"office_of_forms": "Clerk of Forms", &"notary_of_notaries": "Head Notary",
	&"archive_of_lost_applications": "Archivist", &"ministry_of_queues": "Queue Warden",
	&"the_rubber_stamp": "Tea Lady",
	&"parfumerie_exquise": "Parfumier", &"smile_studio": "Portraitist",
	&"the_wig_bracket": "Wigmaker", &"featherstone_salon": "Lady Featherstone",
	&"croquet_club": "Club Secretary",
}
## A gag line from each keeper (the doc's gag, section 7.2).
const GAGS: Dictionary = {
	&"leaky_ledger": "invoice", &"eel_mongers_shack": "Eel licence",
	&"bargees_flophouse": "by the minute", &"knot_exactly": "certificate",
	&"confiscated_hats": "evidence tag", &"wick_and_wax": "Darkness is taxed",
	&"one_shoe_cobbler": "luxury", &"madame_fortuna": "a fine",
	&"teeth_pulled": "collateral", &"mess_hall": "Regulation",
	&"dents_in_and_out": "free of charge", &"recruiting_office": "asterisk",
	&"laundry_of_grievances": "Unread", &"bunkhouse_7": "outranks me",
	&"office_of_forms": "form for asking", &"notary_of_notaries": "Nobody notarises mine",
	&"archive_of_lost_applications": "PENDING", &"ministry_of_queues": "practice queue",
	&"the_rubber_stamp": "APPROVED", &"parfumerie_exquise": "Eau de Sans-Ail",
	&"smile_studio": "painted on afterwards", &"the_wig_bracket": "tax bracket",
	&"featherstone_salon": "Wuff", &"croquet_club": "the mole",
}

static func title_of(id: StringName) -> String:
	return TITLES.get(id, String(id)) as String


func _all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in STORY:
		out.append(id)
	for id: StringName in SHELLS:
		out.append(id)
	return out


## The interior's scene, instantiated but not in the tree (exports only).
func _instance(id: StringName) -> Region:
	return (load(WorldMap.scene_path(id)) as PackedScene).instantiate() as Region


func _talkables(root: Node) -> Array[Talkable]:
	var out: Array[Talkable] = []
	for node: Node in root.find_children("*", "", true, false):
		if node is Talkable:
			out.append(node as Talkable)
	return out


## Every line of [param title] in [param res] for [param ctx], as
## "Speaker: text"; at most 200 (a loop fails the test).
func _run(res: DialogueResource, title: String, ctx: DialogueContext) -> Array[String]:
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	assert_int(out.size()).override_failure_message("%s never ends" % title).is_less(200)
	return out


func _speakers(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for l: String in lines:
		out.append(l.split(": ", true, 1)[0])
	return out


# --- the rooms ---

func test_the_area_docs_42_interiors_are_all_registered_and_named() -> void:
	var ids: Array[StringName] = _all_ids()
	assert_int(ids.size()).is_equal(42)
	for id: StringName in ids:
		assert_bool(WorldMap.has_scene(id)).override_failure_message(String(id)).is_true()
		var r: Region = _instance(id)
		assert_str(String(r.region_id)).is_equal(String(id))
		assert_bool(r.is_combat_region).override_failure_message(String(id)).is_false()
		r.free()


func test_every_interior_has_one_exit_back_to_its_own_door() -> void:
	for id: StringName in _all_ids():
		var r: Region = _instance(id)
		var exits: Array[RegionGate] = []
		for g: Node in r.find_children("*", "Area2D", true, false):
			if g is RegionGate:
				exits.append(g as RegionGate)
		# Slice 4 chunk 15: the Works' hatch is a second gate, up into the
		# bell train (its own scene); every other room has only its exit.
		if id == WorldMap.GREAT_TALLY_WORKS:
			assert_int(exits.size()).is_equal(2)
			var hatch: RegionGate = r.get_node("BellTrainGate") as RegionGate
			assert_str(String(hatch.target_scene)).is_equal(String(WorldMap.BELL_TRAIN))
			exits.erase(hatch)
		assert_int(exits.size()).override_failure_message(String(id)).is_equal(1)
		assert_str(String(exits[0].target_scene)).is_equal("citadel")
		var back: String = "keep_tally" if id == WorldMap.GREAT_TALLY_WORKS else "%s_door" % id
		assert_str(String(exits[0].target_spawn)).override_failure_message(String(id)).is_equal(back)
		r.free()


func test_every_gag_shop_has_its_keeper_and_the_story_buildings_their_people() -> void:
	var npc_ids: Dictionary = {}
	for id: StringName in _all_ids():
		var r: Region = _instance(id)
		var found: Array[Talkable] = _talkables(r)
		if id in SHELLS:
			# Slice 4 chunk 18: nine shops also hold their gag (a ShopGag).
			var gag: bool = ShopSecrets.is_gag_shop(id)
			assert_int(found.size()).override_failure_message(String(id)).is_equal(2 if gag else 1)
			if gag:
				var g: ShopGag = found[1] as ShopGag
				assert_object(g).override_failure_message(String(id)).is_not_null()
				assert_str(String(g.shop)).is_equal(String(id))
				assert_str(String(g.npc_id)).is_equal("%s_gag" % id)
			if id != &"customs_house":
				var k: ShopKeeper = found[0] as ShopKeeper
				assert_object(k).override_failure_message(String(id)).is_not_null()
				assert_str(k.speaker_name).is_equal(SHELLS[id] as String)
				assert_str(k.start_title).is_equal(title_of(id))
				assert_str(String(k.npc_id)).is_equal("%s_keeper" % id)
			else:
				assert_object(found[0] as CustomsClerk).is_not_null()
		else:
			var classes: Array = []
			for t: Talkable in found:
				classes.append((t.get_script() as Script).get_global_name())
			assert_array(classes).override_failure_message(String(id)).is_equal(STORY[id] as Array)
		for t: Talkable in found:
			if t.npc_id != &"":
				assert_bool(npc_ids.has(t.npc_id)).override_failure_message(String(t.npc_id)).is_false()
				npc_ids[t.npc_id] = true
		r.free()


func test_every_keeper_says_the_shops_gag_and_only_the_active_hero_answers() -> void:
	var res: DialogueResource = load(KEEPER_DIALOGUE) as DialogueResource
	assert_object(res).is_not_null()
	for id: StringName in GAGS:
		var answers: Dictionary = {}
		for i: int in HEROES.size():
			var lines: Array[String] = await _run(res, title_of(id), DialogueContext.make(HEROES[i]))
			assert_int(lines.size()).override_failure_message(String(id)).is_greater_equal(3)
			assert_str(lines[0]).override_failure_message(String(id)) \
				.starts_with((SHELLS[id] as String) + ": ")
			assert_bool(lines.any(func(l: String) -> bool: return l.contains(GAGS[id] as String))) \
				.override_failure_message("%s: %s" % [id, lines]).is_true()
			var own: Array = lines.filter(func(l: String) -> bool: return l.begins_with(HERO_NAMES[i] + ": "))
			assert_int(own.size()).override_failure_message("%s %s" % [id, HEROES[i]]).is_greater_equal(1)
			answers[own[0]] = true
			for s: String in _speakers(lines):
				assert_bool(s == SHELLS[id] or s == HERO_NAMES[i]) \
					.override_failure_message("%s, %s: %s speaks" % [id, HEROES[i], s]).is_true()
		# A different answer from each hero.
		assert_int(answers.size()).override_failure_message(String(id)).is_equal(3)


func test_the_keepers_dialogue_has_a_title_for_every_shop_and_no_other() -> void:
	var res: DialogueResource = load(KEEPER_DIALOGUE) as DialogueResource
	var titles: Array = Array(res.get_titles())
	titles.sort()
	var expected: Array = []
	for id: StringName in GAGS:
		expected.append(title_of(id))
	expected.sort()
	assert_array(titles).is_equal(expected)


func test_keepers_set_nothing_and_give_nothing() -> void:
	var res: DialogueResource = load(KEEPER_DIALOGUE) as DialogueResource
	for id: StringName in GAGS:
		for hero: String in HEROES:
			var data := SaveData.new()
			var advanced: Array[String] = []
			var ctx := DialogueContext.make(hero, data)
			ctx.quest_handler = func(q: StringName) -> void: advanced.append(String(q))
			await _run(res, title_of(id), ctx)
			assert_array(advanced).is_empty()
			assert_dict(data.flags).override_failure_message(String(id)).is_equal(SaveData.new().flags)
			assert_dict(data.quests).is_empty()
			assert_array(data.key_items).is_empty()
			assert_array(data.stamps).is_empty()


