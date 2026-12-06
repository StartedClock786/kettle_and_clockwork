class_name LootCurve
extends RefCounted
## The graduated loot curve and luck smoothing. Slice 2 plan section 4.2.
##
## Pure: every value is a plain field (chunk 0's LootTuning resource copies
## its values in), and randomness comes from the caller's seeded
## [RandomNumberGenerator]. Kill numbers start at 1 for a region's first kill.

enum Drop { SHARD, HEALTH, POOP }
enum Phase { PLENTIFUL, THINNING, PICKED_CLEAN }

const PHASE_NAMES: Dictionary = {
	Phase.PLENTIFUL: "Plentiful",
	Phase.THINNING: "Thinning",
	Phase.PICKED_CLEAN: "Picked Clean",
}

## Shard chance for kills 1 to [member taper_start].
var shard_chance_early: float = 0.70
## Shard chance at kill [member cap]; the taper is linear down to it.
var shard_chance_late: float = 0.10
## Last kill at the early chance (the taper starts on the next kill).
var taper_start: int = 50
## Last kill that can drop a Shard or a material.
var cap: int = 100
## Poop chance per kill after the cap (the rest is Health).
var poop_chance_capped: float = 0.30
## Chance of a separate Brass Scrap drop per kill, up to the cap.
var material_chance: float = 0.05
## How far (in Shards) the region's tally may run ahead of or behind the
## expected total before a drop is forced. 0 turns smoothing off.
var luck_band: float = 3.0


## Chance that kill [param k] drops a Shard (the rest is Health), before
## luck smoothing. 0 after the cap.
func shard_chance(k: int) -> float:
	if k <= taper_start:
		return shard_chance_early
	if k <= cap:
		var span: int = maxi(cap - taper_start, 1)
		return shard_chance_early \
				- (shard_chance_early - shard_chance_late) * float(k - taper_start) / span
	return 0.0


## Expected Shards from kills 1 to [param k] (the sum of [method shard_chance]).
## Closed form, so it costs the same at any k and carries no summing drift.
## [code]expected_shards(0)[/code] is 0.
func expected_shards(k: int) -> float:
	if k <= 0:
		return 0.0
	var early_kills: int = mini(k, taper_start)
	var total: float = shard_chance_early * early_kills
	var taper_kills: int = clampi(k, taper_start, cap) - taper_start
	if taper_kills > 0:
		# Sum of early - step * m for m = 1..n.
		var span: int = maxi(cap - taper_start, 1)
		var step: float = (shard_chance_early - shard_chance_late) / span
		total += shard_chance_early * taper_kills \
				- step * taper_kills * (taper_kills + 1) / 2.0
	return total


## Decides the one primary drop for kill [param k], given the region's
## Shard tally [param shards_dropped] from kills 1 to k - 1. The caller adds
## 1 to its tally when the result is [constant Drop.SHARD].[br]
## Up to the cap, luck smoothing may force the result without a roll; a
## forced result does not consume a random number. After the cap the poop
## roll is never smoothed.
func decide(k: int, shards_dropped: int, rng: RandomNumberGenerator) -> Drop:
	if k > cap:
		return Drop.POOP if rng.randf() < poop_chance_capped else Drop.HEALTH
	var chance: float = shard_chance(k)
	if luck_band > 0.0:
		var ahead: float = shards_dropped - expected_shards(k - 1)
		if ahead > luck_band:
			return Drop.HEALTH
		if ahead < -luck_band and chance > 0.0:
			return Drop.SHARD
	return Drop.SHARD if rng.randf() < chance else Drop.HEALTH


## True if kill [param k] also drops one Brass Scrap. An independent roll,
## not smoothed. No random number is used after the cap.
func material_roll(k: int, rng: RandomNumberGenerator) -> bool:
	if k > cap or material_chance <= 0.0:
		return false
	return rng.randf() < material_chance


## The ledger phase for a region whose kill count is [param k].
func phase(k: int) -> Phase:
	if k <= taper_start:
		return Phase.PLENTIFUL
	if k <= cap:
		return Phase.THINNING
	return Phase.PICKED_CLEAN


static func phase_name(p: Phase) -> String:
	return PHASE_NAMES[p]
