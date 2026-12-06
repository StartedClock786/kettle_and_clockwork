class_name LootTuning
extends Resource
## The loot curve and the cap-legibility values. Slice 2 plan section 4.2.
## Every key is tunable on the F1 panel (chunk 10). The pure [LootCurve] gets
## its curve values from [method apply_to] at use time, so panel edits apply
## to the next kill.

@export_group("Curve")
## Shard chance for kills 1 to [member taper_start].
@export var shard_chance_early: float = 0.70
## Shard chance at kill [member cap]; linear taper from the early chance.
@export var shard_chance_late: float = 0.10
## Last kill at the early chance.
@export var taper_start: int = 50
## Last kill that can drop a Shard or a material.
@export var cap: int = 100
## Poop chance per kill after the cap (the rest is Health).
@export var poop_chance_capped: float = 0.30
## Separate Brass Scrap chance per kill, up to the cap.
@export var material_chance: float = 0.05

@export_group("Luck smoothing")
## Shards the region's tally may run ahead of or behind the expected total
## before a drop is forced. 0 turns smoothing off.
@export var luck_band: float = 3.0

@export_group("Cap legibility and challenges")
## Region kill count at which the active hero barks (once per region per save).
@export var bark_kill: int = 90
## Shards paid by a won mini challenge (plus 1 Wax Seal).
@export var challenge_shards: int = 5


## Copies the curve values into [param curve] and returns it. Pass nothing
## to get a fresh [LootCurve].
func apply_to(curve: LootCurve = null) -> LootCurve:
	var c: LootCurve = curve if curve != null else LootCurve.new()
	c.shard_chance_early = shard_chance_early
	c.shard_chance_late = shard_chance_late
	c.taper_start = taper_start
	c.cap = cap
	c.poop_chance_capped = poop_chance_capped
	c.material_chance = material_chance
	c.luck_band = luck_band
	return c
