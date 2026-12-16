class_name HeroSpotRules
extends RefCounted
## Hero spots (Slice 4 plan sections 3 rule 7 and 4.7): small obstacles a
## hero's move opens, leading to a Core, a shortcut or a gag. Pure rules.
##
## A spot is open to its hero once that hero is recruited (the roster, or an
## F1 stand-in, through [QuestGate]) and owns the move: a base move as soon
## as the hero joins, a learned level once its upgrade is owned. A stand-in
## hero has no kit to learn levels with, so it counts as owning its moves
## (the spot's real mechanic replaces the stand-in in the hero's slice).
## Its reward pays once: the spot's flag [code]spot_<id>[/code] is saved when
## it is claimed.

## A learned move -> the upgrade that teaches it.
const MOVE_UPGRADES: Dictionary = {
	&"flare_round": &"gs_flare_round",
}


## The flag saved once the spot is claimed.
static func spot_flag(spot_id: StringName) -> StringName:
	return StringName("spot_%s" % spot_id)


## True when the hero owns [param move]: a base move always; a learned one
## through its upgrade, or for a stand-in hero.
static func owns_move(move: StringName, base_move: bool, standin: bool,
		upgrades_owned: Array[StringName]) -> bool:
	if base_move or standin:
		return true
	var upgrade: StringName = MOVE_UPGRADES.get(move, &"") as StringName
	return upgrade != &"" and upgrades_owned.has(upgrade)


## True when the spot is open to its hero.
static func is_open_to(recruited: bool, owns: bool) -> bool:
	return recruited and owns


## The whole check on a save: [param hero] recruited (roster or stand-in) and
## owning [param move].
static func open_on(data: SaveData, hero: StringName, move: StringName,
		base_move: bool) -> bool:
	if data == null or hero == &"":
		return false
	var gate := QuestGate.new(data)
	var standin: bool = gate.is_standin(hero)
	return is_open_to(gate.is_recruited(hero),
		owns_move(move, base_move, standin, data.upgrades_owned))


## True when the reward is still due: open, its obstacle cleared, and not
## claimed before.
static func reward_due(open: bool, cleared: bool, claimed: bool) -> bool:
	return open and cleared and not claimed
