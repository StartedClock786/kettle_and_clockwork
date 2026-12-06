class_name RunnerStats
extends Resource
## The Loot Runner (the Panicked Tax Auditor). Slice 2 plan section 4.7.
## His matchup multipliers are 1.0 for both heroes, which is the
## [MatchupTable] default for an id it has no entry for.

@export var enemy_id: StringName = &"runner"
@export var max_hp: float = 30.0
## He notices a player within this distance (inclusive) of the nearest one.
@export var spot_radius: float = 220.0
@export var flee_speed: float = 175.0
## Flee rhythm: runs this long, then stumbles (stops, fully hittable).
@export var run_time: float = 2.2
@export var stumble_time: float = 0.9
## Seconds after first being spotted until he vanishes.
@export var escape_time: float = 14.0
## Idle wander radius around his spawn point until spotted.
@export var wander_radius: float = 60.0


## Copies the brain values into [param brain] (a fresh [RunnerBrain] if none
## is passed) and returns it. The Runner calls this every tick, so F1 edits
## apply at once.
func apply_to(brain: RunnerBrain = null) -> RunnerBrain:
	var b: RunnerBrain = brain if brain != null else RunnerBrain.new()
	b.spot_radius = spot_radius
	b.flee_speed = flee_speed
	b.run_time = run_time
	b.stumble_time = stumble_time
	b.escape_time = escape_time
	b.wander_radius = wander_radius
	return b
