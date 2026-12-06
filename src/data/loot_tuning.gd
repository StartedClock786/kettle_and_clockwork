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
## Seconds a bark or poop quip stays in its speech bubble.
@export var speech_time: float = 2.5
## Seconds between two poop quips of one player.
@export var quip_interval: float = 6.0
## Seconds the first-poop "OVER QUOTA" stamp (and the challenge APPROVED /
## VOID stamps) stay on screen.
@export var stamp_time: float = 1.2
## A player this close (px) to the nearest living member of a cluster sees
## its Audit Notice (section 4.5).
@export var notice_radius: float = 320.0
## The notice shows again only after every player has been further than this
## (px) from every living member of the cluster.
@export var notice_rearm_radius: float = 400.0
## Seconds the Audit Notice card stays on screen.
@export var notice_time: float = 3.0

@export_group("Pickups")
## A player this close (px) pulls Shards, Cores, materials and Health in.
@export var magnet_radius: float = 72.0
## Speed (px/s) of a pulled pickup.
@export var magnet_speed: float = 360.0
## A player this close (px) collects a pickup.
@export var collect_radius: float = 16.0
## Fraction of the active hero's max HP a Health pickup heals.
@export var health_heal_percent: float = 0.15
## Seconds a Health pickup stays on the ground (blinks before it goes).
@export var health_lifetime: float = 15.0
## Seconds of blinking at the end of a Health pickup's life.
@export var health_blink: float = 3.0
## Seconds a poop stays on the ground.
@export var poop_lifetime: float = 4.0
## Seconds of the hop out of a kill.
@export var hop_time: float = 0.2
## Furthest (px) a drop lands from the kill.
@export var hop_distance: float = 24.0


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


## Copies the pickup values (section 4.3) into [param rules] and returns it.
## Pass nothing to get a fresh [PickupRules].
func apply_pickups_to(rules: PickupRules = null) -> PickupRules:
	var r: PickupRules = rules if rules != null else PickupRules.new()
	r.magnet_radius = magnet_radius
	r.magnet_speed = magnet_speed
	r.collect_radius = collect_radius
	r.health_heal_percent = health_heal_percent
	r.health_lifetime = health_lifetime
	r.health_blink = health_blink
	r.poop_lifetime = poop_lifetime
	r.hop_time = hop_time
	r.hop_distance = hop_distance
	return r
