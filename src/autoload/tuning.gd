extends Node
## Loads every tuning resource and exposes them to gameplay and the tuning
## panel. Values are read at use time, never cached by callers, so panel edits
## take effect immediately. Each load makes private copies, so runtime edits
## never touch the .tres files on disk and never leak between instances.

const HERO_IDS: Array[StringName] = [&"brute", &"gunslinger"]
const ENEMY_IDS: Array[StringName] = [&"walker", &"shielded", &"flyer", &"digger"]
const DATA_DIR: String = "res://src/data/"

var heroes: Dictionary = {}
var enemies: Dictionary = {}
var matchups: MatchupTable
var globals: GlobalTuning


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


func hero(id: StringName) -> HeroStats:
	return heroes.get(id) as HeroStats


func enemy(id: StringName) -> EnemyStats:
	return enemies.get(id) as EnemyStats


func _load_copy(path: String) -> Resource:
	var res: Resource = load(path)
	assert(res != null, "Missing tuning resource: %s" % path)
	# duplicate() is shallow for Dictionary exports, so deep-copy those too.
	var copy: Resource = res.duplicate(true)
	return copy
