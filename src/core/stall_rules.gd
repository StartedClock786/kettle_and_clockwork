class_name StallRules
extends RefCounted
## A merchant's stall level at camp. Slice 4.5 plan sections 2 and 4.2: a
## stall starts at level 1 and sells L2 moves; level 2 adds the L3 moves and
## level 3 the masters. Levels cost Brass Coins only. Pure rules.

const FIRST: int = 1
const LAST: int = 3


## The stall level that sells moves of [param tier].
static func level_for(tier: UpgradeSpec.Tier) -> int:
	match tier:
		UpgradeSpec.Tier.L3:
			return 2
		UpgradeSpec.Tier.MASTER:
			return 3
	return FIRST


## True if a stall at [param level] sells moves of [param tier].
static func sells(level: int, tier: UpgradeSpec.Tier) -> bool:
	return level >= level_for(tier)


## [param level] held inside the levels a stall can have.
static func clamped(level: int) -> int:
	return clampi(level, FIRST, LAST)


## The price of the next level of a stall at [param level], or 0 at the last.
static func next_price(level: int, level_2_price: int, level_3_price: int) -> int:
	match clamped(level):
		1:
			return level_2_price
		2:
			return level_3_price
	return 0


## The lowest level that sells every move in [param owned] (their tiers).
static func implied(owned: Array[UpgradeSpec.Tier]) -> int:
	var level: int = FIRST
	for tier: UpgradeSpec.Tier in owned:
		level = maxi(level, level_for(tier))
	return level
