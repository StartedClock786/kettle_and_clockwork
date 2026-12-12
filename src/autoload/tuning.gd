extends Node
## Loads every tuning resource and exposes them to gameplay and the tuning
## panel. Values are read at use time, never cached by callers, so panel edits
## take effect immediately. Each load makes private copies, so runtime edits
## never touch the .tres files on disk and never leak between instances.

const HERO_IDS: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
const ENEMY_IDS: Array[StringName] = [&"walker", &"shielded", &"flyer", &"digger",
		&"shooter", &"heavy"]
const DATA_DIR: String = "res://src/data/"
## Mini challenges, loaded from challenge_<id>.tres (Slice 2 section 4.5),
## and the Citadel's four Audit Notices (Slice 3 chunk 17, area doc 5).
const CHALLENGE_IDS: Array[StringName] = [&"test_field_c4", &"test_field_c6",
		&"citadel_wharf_c1", &"citadel_garrison_c1", &"citadel_gilded_c1",
		&"citadel_outer_ward_c1"]

var heroes: Dictionary = {}
var enemies: Dictionary = {}
var matchups: MatchupTable
var globals: GlobalTuning
## Slice 2: loot curve, Loot Runner, upgrade catalog and mini challenges.
var loot: LootTuning
var runner: RunnerStats
var upgrades: UpgradeCatalog
## challenge_id -> ChallengeDef.
var challenges: Dictionary = {}
## Slice 3: garlic (section 4.5) and the Clockwork Tax Collector (4.11).
var garlic: GarlicTuning
var tax_collector: TaxCollectorStats
## Slice 3: citizens (section 4.9).
var citizens: CitizenTuning


func _ready() -> void:
	load_all()


## (Re)loads all defaults from disk, discarding runtime edits.
func load_all() -> void:
	heroes.clear()
	enemies.clear()
	for id: StringName in HERO_IDS:
		heroes[id] = _load_copy("%s%s_stats.tres" % [DATA_DIR, id]) as HeroStats
	for id: StringName in ENEMY_IDS:
		enemies[id] = _load_copy("%s%s_stats.tres" % [DATA_DIR, id]) as EnemyStats
	matchups = _load_copy(DATA_DIR + "matchups.tres") as MatchupTable
	globals = _load_copy(DATA_DIR + "global_tuning.tres") as GlobalTuning
	loot = _load_copy(DATA_DIR + "loot_tuning.tres") as LootTuning
	runner = _load_copy(DATA_DIR + "runner_stats.tres") as RunnerStats
	upgrades = _load_copy(DATA_DIR + "upgrade_catalog.tres") as UpgradeCatalog
	challenges.clear()
	for id: StringName in CHALLENGE_IDS:
		challenges[id] = _load_copy("%schallenge_%s.tres" % [DATA_DIR, id]) as ChallengeDef
	garlic = _load_copy(DATA_DIR + "garlic_tuning.tres") as GarlicTuning
	tax_collector = _load_copy(DATA_DIR + "tax_collector_stats.tres") as TaxCollectorStats
	citizens = _load_copy(DATA_DIR + "citizen_tuning.tres") as CitizenTuning


func hero(id: StringName) -> HeroStats:
	return heroes.get(id) as HeroStats


func enemy(id: StringName) -> EnemyStats:
	return enemies.get(id) as EnemyStats


func challenge(id: StringName) -> ChallengeDef:
	return challenges.get(id) as ChallengeDef


func _load_copy(path: String) -> Resource:
	var res: Resource = load(path)
	assert(res != null, "Missing tuning resource: %s" % path)
	# duplicate() is shallow for Dictionary exports, so deep-copy those too.
	var copy: Resource = res.duplicate(true)
	return copy
