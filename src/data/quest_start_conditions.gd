class_name QuestStartConditions
extends Resource
## What must hold before a quest can start. Slice 4 plan section 3 rule 2:
## quest starts are data. All conditions must hold; an empty list or an
## unset field is no condition. QuestGate (chunk 3) evaluates them; a giver
## whose quest cannot start plays its "not now" title.

enum PhaseRule { ANY, DAY, NIGHT }

## Every flag listed must be set.
@export var flags: Array[StringName] = []
## Every hero listed must be recruited (or recruited as an F1 stand-in).
@export var heroes: Array[StringName] = []
## Every upgrade listed must be owned (Light Tax: all four Gunsmith upgrades).
@export var upgrades_owned: Array[StringName] = []
## The region boss must be beaten (Overtime).
@export var boss_defeated: bool = false
## The phase the quest can start in (Kill #34: night).
@export var phase: PhaseRule = PhaseRule.ANY
## A named rule the code checks, or empty. Only "tobin_tagged" (Kill #34:
## a militia kill at or past 34 is on record).
@export var kill_rule: StringName = &""


## True when no condition is set.
func is_empty() -> bool:
	return flags.is_empty() and heroes.is_empty() and upgrades_owned.is_empty() \
			and not boss_defeated and phase == PhaseRule.ANY and kill_rule == &""
