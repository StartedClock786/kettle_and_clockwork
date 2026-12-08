class_name HeroKits
extends RefCounted
## Which kit each hero uses. A hero without a kit gets null: it can move, dash
## and swap but not attack.


static func create(hero_id: StringName) -> HeroKit:
	match hero_id:
		&"brute":
			return BruteKit.new()
		&"gunslinger":
			return GunslingerKit.new()
		&"vampire":
			return VampireKit.new()
	return null
