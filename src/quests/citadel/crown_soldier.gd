class_name CrownSoldier
extends RefCounted
## Places *Structurally Unsound*'s three soldiers (Slice 4.5 plan chunk 6):
## the ordinary Digger, Shooter and Heavy as quest enemies, so they count
## toward no kill total and drop nothing. [TollHouseSite] leads them to the
## house and [TollHouseWorks] uses them inside.
##
## They walk home ([method send]) with the leash's own walk: untargetable,
## and healed on arrival.

const SCENES: Array[String] = ["res://scenes/digger.tscn", "res://scenes/shooter.tscn",
	"res://scenes/heavy.tscn"]


## Adds soldier [param kind] to [param parent] at [param at] (global), a quest
## enemy of stage [param stage].
static func place(parent: Node, kind: int, at: Vector2, stage: int, dormant: bool) -> Enemy:
	var e: Enemy = (load(SCENES[kind]) as PackedScene).instantiate() as Enemy
	if e is Shooter:
		(e as Shooter).female = false  # The quest calls him "he".
	e.quest_enemy = true
	e.quest_id = StructurallyUnsound.QUEST
	e.quest_stage = stage
	e.dormant = dormant
	parent.add_child(e)
	e.global_position = at
	# A home to walk to, without the leash's own distance from it: the quest
	# says when he gives up.
	e.set_home(at)
	e.has_home = false
	return e


static func is_standing(e: Enemy) -> bool:
	return e != null and is_instance_valid(e) and not e.is_queued_for_deletion() and e.alive


## Sends him walking to [param to], out of the fight.
static func send(e: Enemy, to: Vector2) -> void:
	e.home_position = to
	e.start_leash()
