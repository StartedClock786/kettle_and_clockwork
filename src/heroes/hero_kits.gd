class_name HeroKits
extends RefCounted
## Which kit each hero uses. Heroes without a kit yet get null (the Gunslinger
## until chunk 6): they can move, dash and swap but not attack.


static func create(hero_id: StringName) -> HeroKit:
	match hero_id:
		&"brute":
			return BruteKit.new()
	return null
