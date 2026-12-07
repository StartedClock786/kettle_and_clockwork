class_name UpgradeStats
extends RefCounted
## Maps the upgradeable stat keys of Slice 2 plan section 4.6 to their base
## values in the tuning data, and builds the [StatResolver] gameplay reads
## them through (section 3, rule 3: upgrades never edit Tuning or a .tres).
##
## The base is read from the live resources at every call, so an F1 edit
## shows through at once, under any owned upgrade.

const MAX_BOUNCES: StringName = &"gunslinger.max_bounces"
const SHOT_DAMAGE: StringName = &"gunslinger.shot_damage"
const VOLLEY_COUNT: StringName = &"gunslinger.volley_count"
const VOLLEY_FAN: StringName = &"gunslinger.volley_fan_deg"

## Every key an upgrade effect may name.
const KEYS: Array[StringName] = [MAX_BOUNCES, SHOT_DAMAGE, VOLLEY_COUNT, VOLLEY_FAN]


## The base (un-upgraded) value of [param key]: max bounces from
## [param globals], the rest from the Gunslinger's [param hero] stats.
## An unknown key is an error and reads 0.
static func base_value(key: StringName, hero: HeroStats, globals: GlobalTuning) -> float:
	match key:
		MAX_BOUNCES:
			return float(globals.max_bounces)
		SHOT_DAMAGE:
			return hero.attack_damage
		VOLLEY_COUNT:
			return float(hero.fan_count)
		VOLLEY_FAN:
			return hero.fan_spread_deg
	push_error("UpgradeStats: unknown stat key %s" % key)
	return 0.0


## A resolver over [param hero] and [param globals] (read live) with the
## upgrades owned in [param upgrades]. A null [param upgrades] means none.
static func resolver(hero: HeroStats, globals: GlobalTuning,
		upgrades: UpgradeState) -> StatResolver:
	var owned: UpgradeState = upgrades if upgrades != null else UpgradeState.new()
	return StatResolver.new(
		func(key: StringName) -> float: return base_value(key, hero, globals), owned)
