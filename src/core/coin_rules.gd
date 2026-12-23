class_name CoinRules
extends RefCounted
## How many Brass Coins a kill drops. Slice 4.5 plan section 4.1.
##
## Always random: a kill first rolls for nothing ([member none_chance]);
## otherwise it drops a whole amount in its enemy's range, every amount
## equally likely. The odds are the same at every kill number, so coins never
## stop at the cap. Randomness comes from the caller's generator, which is
## not the loot curve's, so Shard, material and poop rolls never shift.
##
## Pure: every value is a plain field ([method EconomyTuning.apply_to_coins]
## copies the tuned values in).

enum Size { SMALL, MEDIUM, LARGE }

## Enemy id to size. An id that is not listed is SMALL.
const SIZES: Dictionary = {
	&"walker": Size.SMALL,
	&"flyer": Size.SMALL,
	&"digger": Size.SMALL,
	&"shielded": Size.MEDIUM,
	&"shooter": Size.MEDIUM,
	&"heavy": Size.LARGE,
}

## Chance that a kill drops no coins at all.
var none_chance: float = 0.25
var small_min: int = 4
var small_max: int = 7
var medium_min: int = 5
var medium_max: int = 10
var large_min: int = 6
var large_max: int = 12


## The size of an enemy with [param enemy_id]. A Garlic-Censer Monk carries
## the Walker's id (it uses his stats), so the caller says when it
## [param swings_censer]: a monk is MEDIUM.
static func size_of(enemy_id: StringName, swings_censer: bool = false) -> Size:
	if swings_censer:
		return Size.MEDIUM
	return SIZES.get(enemy_id, Size.SMALL)


## The lowest and highest amount a coin drop of [param size] can hold. A
## highest below the lowest (a slider pulled too far) counts as the lowest.
func amounts(size: Size) -> Vector2i:
	var r := Vector2i(small_min, small_max)
	match size:
		Size.MEDIUM:
			r = Vector2i(medium_min, medium_max)
		Size.LARGE:
			r = Vector2i(large_min, large_max)
	return Vector2i(r.x, maxi(r.x, r.y))


## The coins one kill of [param size] drops; 0 = none.
func roll(size: Size, rng: RandomNumberGenerator) -> int:
	if rng.randf() < none_chance:
		return 0
	var r: Vector2i = amounts(size)
	return rng.randi_range(r.x, r.y)


## The average coins per kill of [param size].
func average(size: Size) -> float:
	var r: Vector2i = amounts(size)
	return (1.0 - clampf(none_chance, 0.0, 1.0)) * (r.x + r.y) / 2.0
