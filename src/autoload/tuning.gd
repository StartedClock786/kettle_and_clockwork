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
## Slice 4: day and night (4.1), the Flare Round (4.6), the quests' small
## rules (4.8), the two mini-bosses (4.9).
var day_night: DayNightTuning
var flare: FlareTuning
var quest_minigames: QuestMinigameTuning
var ame1: Ame1Stats
var brassbottom: BrassbottomStats
## Slice 4 catalogs: hidden caches (4.2), hero spots (4.7), camp residents
## (4.3).
var caches: CacheCatalog
var hero_spots: HeroSpotCatalog
var camp_residents: CampResidentCatalog
## Slice 4.5: Brass Coins, prices and perks (section 4).
var economy: EconomyTuning
## Slice 5: how the art is shown (section 4.9).
var art: ArtTuning
## Slice 5.5: the Quest Log's step text and the Guide (section 4.7).
var guide: GuideTuning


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
	day_night = _load_copy(DATA_DIR + "day_night_tuning.tres") as DayNightTuning
	flare = _load_copy(DATA_DIR + "flare_tuning.tres") as FlareTuning
	quest_minigames = _load_copy(DATA_DIR + "quest_minigame_tuning.tres") as QuestMinigameTuning
	ame1 = _load_copy(DATA_DIR + "ame1_stats.tres") as Ame1Stats
	brassbottom = _load_copy(DATA_DIR + "brassbottom_stats.tres") as BrassbottomStats
	caches = _load_copy(DATA_DIR + "cache_catalog.tres") as CacheCatalog
	hero_spots = _load_copy(DATA_DIR + "hero_spot_catalog.tres") as HeroSpotCatalog
	camp_residents = _load_copy(DATA_DIR + "camp_residents.tres") as CampResidentCatalog
	economy = _load_copy(DATA_DIR + "economy_tuning.tres") as EconomyTuning
	art = _load_copy(DATA_DIR + "art_tuning.tres") as ArtTuning
	guide = _load_copy(DATA_DIR + "guide_tuning.tres") as GuideTuning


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
