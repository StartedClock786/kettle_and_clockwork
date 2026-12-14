class_name HeroSpotCatalog
extends Resource
## Every hero spot of the game. Slice 4 plan section 4.7 (the Citadel's 8:
## 2 each for the Duelist, the Clockwork Engineer and the Necromancer, and 2
## for the Gunslinger's Flare Round).

@export var spots: Array[HeroSpotDef] = []


func get_def(spot_id: StringName) -> HeroSpotDef:
	for s: HeroSpotDef in spots:
		if s != null and s.spot_id == spot_id:
			return s
	return null


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for s: HeroSpotDef in spots:
		out.append(s.spot_id)
	return out


## Spots opened by [param hero], in catalog order.
func for_hero(hero: StringName) -> Array[HeroSpotDef]:
	var out: Array[HeroSpotDef] = []
	for s: HeroSpotDef in spots:
		if s.hero == hero:
			out.append(s)
	return out


## Problems with the data, one line each; empty when valid: ids non-empty
## and unique, a hero, a move and a known district each, and every shortcut
## names its flag.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary = {}
	for s: HeroSpotDef in spots:
		if s == null:
			errors.append("null entry")
			continue
		if s.spot_id == &"":
			errors.append("spot with an empty id")
		elif seen.has(s.spot_id):
			errors.append("duplicate id %s" % s.spot_id)
		seen[s.spot_id] = true
		if s.hero == &"" or s.move == &"":
			errors.append("%s: no hero or move" % s.spot_id)
		if not CacheCatalog.DISTRICTS.has(s.district):
			errors.append("%s: unknown district %s" % [s.spot_id, s.district])
		if s.reward == HeroSpotDef.Reward.SHORTCUT and s.shortcut_flag == &"":
			errors.append("%s: shortcut without a flag" % s.spot_id)
	return errors
