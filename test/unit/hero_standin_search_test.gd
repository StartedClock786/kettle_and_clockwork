extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 2, section 5 search tests): the stand-in
## heroes and hero-only stand-ins.
##
## - Every node tagged [code]hero_standin[/code] (a hero-only route or spot
##   built as a stand-in until its hero's slice) is listed here, so that
##   hero's slice finds them all.
## - The stand-in flags ([code]standin_<hero>[/code]) are named only in
##   QuestGate: no other script, scene or dialogue reads or writes them.
## - Only the F1 panel recruits a stand-in ([code]set_standin[/code]).

const TAG: String = "hero_standin"
const ROOTS: Array[String] = ["res://scenes", "res://src", "res://dialogue"]

## "scene path:node name" of every hero_standin node.
const EXPECTED_NODES: Array[String] = [
	"res://scenes/lab.tscn:LabStanceDummy",
	"res://scenes/lab.tscn:DuelistSpot",
	"res://scenes/lab.tscn:EngineerSpot",
	"res://scenes/lab.tscn:NecromancerSpot",
	# Chunk 13: En Garde, En Gaol's Duel route (the Right of Challenge).
	"res://scenes/regions/citadel/interiors/tax_arena.tscn:ChallengeRulebook",
	# Chunk 14: The Skeleton in the Closet's Dance route (the music stand).
	"res://scenes/regions/citadel/citadel.tscn:GalaWaltz",
	# Chunk 15: Overtime's three bell train repairs (the Engineer's turret
	# and spring trap replace them).
	"res://scenes/regions/citadel/bell_train.tscn:DriveWheel",
	"res://scenes/regions/citadel/bell_train.tscn:Escapement",
	"res://scenes/regions/citadel/bell_train.tscn:HammerLine",
	# Chunk 17: the six later-hero spots (plan section 4.7); the hero's own
	# move replaces each stand-in Interact.
	"res://scenes/regions/citadel/citadel.tscn:DuelistBunkhouse",
	"res://scenes/regions/citadel/citadel.tscn:DuelistArenaGate",
	"res://scenes/regions/citadel/citadel.tscn:EngineerSluice",
	"res://scenes/regions/citadel/citadel.tscn:EngineerBattlementSwitch",
	"res://scenes/regions/citadel/citadel.tscn:NecroMudflatBridge",
	"res://scenes/regions/citadel/citadel.tscn:NecroGuestWingLever",
]
## The only file that may spell a stand-in flag.
const FLAG_OWNER: String = "res://src/core/quest_gate.gd"
## Where set_standin may be called (the F1 panel) or defined (GameState).
const SETTERS: Array[String] = ["res://src/ui/tuning_panel.gd", "res://src/autoload/game_state.gd"]


static func files(dir_path: String, exts: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f: String in dir.get_files():
		for e: String in exts:
			if f.ends_with(e):
				out.append(dir_path.path_join(f))
	for sub: String in dir.get_directories():
		out.append_array(files(dir_path.path_join(sub), exts))
	return out


## The names of nodes tagged [constant TAG] in a .tscn text.
static func tagged_in(text: String) -> Array[String]:
	var out: Array[String] = []
	for block: String in text.split("\n[node "):
		var header: String = block.get_slice("\n", 0)
		if not header.contains("groups=") or not header.contains("\"%s\"" % TAG):
			continue
		var m: RegExMatch = RegEx.create_from_string("name=\"([^\"]+)\"").search(header)
		if m != null:
			out.append(m.get_string(1))
	return out


func test_every_hero_standin_node_is_listed() -> void:
	var found: Array[String] = []
	for path: String in files("res://scenes", [".tscn"]):
		for n: String in tagged_in(FileAccess.get_file_as_string(path)):
			found.append(path + ":" + n)
	found.sort()
	var expected: Array[String] = EXPECTED_NODES.duplicate()
	expected.sort()
	assert_array(found).is_equal(expected)


func test_the_search_finds_a_planted_tag() -> void:
	var text: String = "[gd_scene format=3]\n\n[node name=\"Root\" type=\"Node2D\"]\n\n" \
		+ "[node name=\"Spot\" type=\"Area2D\" parent=\".\" groups=[\"poi\", \"hero_standin\"]]\n"
	assert_array(tagged_in(text)).is_equal(["Spot"])


func test_the_lab_dummy_is_tagged_when_loaded() -> void:
	var lab: Node = auto_free((load("res://scenes/lab.tscn") as PackedScene).instantiate())
	assert_bool(lab.get_node("LabStanceDummy").is_in_group(StringName(TAG))).is_true()


func test_only_quest_gate_spells_a_stand_in_flag() -> void:
	var re := RegEx.create_from_string("[\"']standin_")
	var offenders: Array[String] = []
	for root: String in ROOTS:
		for path: String in files(root, [".gd", ".tscn", ".tres", ".dialogue"]):
			if path == FLAG_OWNER:
				continue
			if re.search(FileAccess.get_file_as_string(path)) != null:
				offenders.append(path)
	assert_array(offenders).is_empty()
	assert_bool(re.search(FileAccess.get_file_as_string(FLAG_OWNER)) != null).is_true()


func test_only_the_f1_panel_recruits_a_stand_in() -> void:
	var offenders: Array[String] = []
	for root: String in ROOTS:
		for path: String in files(root, [".gd", ".dialogue"]):
			if SETTERS.has(path):
				continue
			if FileAccess.get_file_as_string(path).contains("set_standin"):
				offenders.append(path)
	assert_array(offenders).is_empty()
	assert_bool(FileAccess.get_file_as_string(SETTERS[0]).contains("set_standin(")).is_true()
