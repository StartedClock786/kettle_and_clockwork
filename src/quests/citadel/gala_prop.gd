class_name GalaProp
extends QuestProp
## One piece of Mortimer's makeover (Slice 4 plan section 4.8 quest 9): a
## [QuestProp] of *The Skeleton in the Closet*'s Gala stage, by night (a
## [PhaseOnly] child). Interact takes it as a key item:
##
## - [constant WIG]: knocks the powdered wig off the footman by the front
##   door (he topples, [GalaSet]);
## - [constant MASK]: the velvet mask from the cloakroom window;
## - [constant CRAVAT]: the lace cravat off the napping dowager (she does not
##   wake).
##
## Each stamps its own name instead of "GOT IT". The footman, the cloakroom
## and the dowager, with their pieces, are drawn by [GalaSet]; this draws
## only a glint while the piece can be taken.

enum Kind { WIG, MASK, CRAVAT }

const ITEMS: Array[StringName] = [SkeletonCloset.WIG, SkeletonCloset.MASK, SkeletonCloset.CRAVAT]
const NAMES: Array[String] = ["POWDERED WIG", "VELVET MASK", "LACE CRAVAT"]

@export var kind: Kind = Kind.WIG


func _ready() -> void:
	item_id = ITEMS[kind]
	quest_id = SkeletonCloset.QUEST
	stage = SkeletonCloset.GALA_STAGE
	label = NAMES[kind].capitalize()
	super._ready()


func interact(player: Player) -> PropRules.Pick:
	var got: PropRules.Pick = super.interact(player)
	if got == PropRules.Pick.TAKEN and last_stamp != null:
		last_stamp.text = NAMES[kind]
		last_stamp.queue_redraw()
	return got


func _draw() -> void:
	# The piece itself is drawn on its owner by [GalaSet] (the footman's wig,
	# the cloakroom's mask, the dowager's cravat); this only glints while it
	# can be taken.
	var at: Vector2 = Vector2(0, -44) if kind != Kind.MASK else Vector2(0, -20)
	draw_line(at + Vector2(-5, 0), at + Vector2(5, 0), Color(1, 1, 0.8), 1.5)
	draw_line(at + Vector2(0, -5), at + Vector2(0, 5), Color(1, 1, 0.8), 1.5)
