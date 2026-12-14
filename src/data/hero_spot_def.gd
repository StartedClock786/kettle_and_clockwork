class_name HeroSpotDef
extends Resource
## One hero spot: a small obstacle that one of a hero's moves opens, leading
## to a Core, a shortcut or a gag, never to the main path. Slice 4 plan
## section 4.7 (Grilling Log, "Backtracking"). Hero spots are not caches.

enum Reward { CORE, SHORTCUT, GAG }

## Saved as the flag spot_<spot_id> once opened.
@export var spot_id: StringName = &""
## The hero whose move opens it.
@export var hero: StringName = &""
## The move (Hero Moves doc): a base move or a learned level.
@export var move: StringName = &""
## True when [member move] is the hero's base move (open as soon as the hero
## joins); false when it is a level the hero must own.
@export var base_move: bool = false
@export var district: StringName = &""
@export var position: Vector2 = Vector2.ZERO
## What stands in the way, for the scene and the stand-in prompt.
@export var obstacle: String = ""
@export var reward: Reward = Reward.CORE
## SHORTCUT only: the flag the shortcut saves.
@export var shortcut_flag: StringName = &""
## GAG only, or a note on the Core: what the player finds.
@export var reward_text: String = ""


## The flag saved once the spot is open.
func open_flag() -> StringName:
	return StringName("spot_%s" % spot_id)
