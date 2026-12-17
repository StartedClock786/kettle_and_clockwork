class_name LightTaxHandover
extends Node2D
## Lets an NPC of another file hand over a piece of the Lamplighters'
## formula (*Light Tax*, Slice 4 plan section 4.8 quest 7): the Chandler at
## Wick & Wax (the brass casings) and the Customs Clerk (the confiscated
## formula). A plain node beside the NPC in its interior (written by
## tools/citadel/make_citadel.py); it finds the [Talkable] with
## [member npc_id] among its siblings and, while that NPC's piece is due
## ([method LightTax.handover_item]: the pieces stage, by night, not held),
## makes the NPC run its Light Tax title of [constant LightTax.DIALOGUE]
## instead of its own. When that talk ends the piece goes to the save (a
## COLLECT event, saved) with a green stamp naming it.
##
## Old Hettie, whose own title covers her flint, uses
## [method hand_over] directly.

## The NPC whose piece this hands over.
@export var npc_id: StringName = &""

## The NPC found.
var talkable: Talkable = null


func _ready() -> void:
	_attach.call_deferred()


func _attach() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for n: Node in parent.get_children():
		var t: Talkable = n as Talkable
		if t != null and t.npc_id == npc_id:
			talkable = t
			break
	if talkable == null:
		push_error("LightTaxHandover %s: no Talkable %s" % [name, npc_id])
		return
	talkable.talk_override = self
	talkable.talked.connect(_on_talked)


## Called by [Talkable.interact]: the Light Tax title while the piece is
## due, else nothing (the NPC's own lines).
func override_talk(ctx: DialogueContext) -> Array:
	if ctx == null or due(ctx.data) == &"":
		return []
	return [LightTax.DIALOGUE, String(LightTax.HANDOVER_TITLES.get(npc_id, ""))]


## The piece due from this NPC now, or empty.
func due(data: SaveData) -> StringName:
	return LightTax.handover_item(data, npc_id, data.time_phase if data != null else DayPhase.DAY)


func _on_talked(_id: StringName, _player: Player) -> void:
	hand_over(talkable, npc_id)


## Gives [param giver_id]'s piece through the game state of [param node]'s
## region when it is due, with a green stamp over [param node]. Returns the
## item given, or empty.
static func hand_over(node: Node2D, giver_id: StringName) -> StringName:
	var region: Region = Region.of(node)
	var gs: Node = region.game_state if region != null else null
	if gs == null:
		return &""
	var data: SaveData = gs.get(&"data") as SaveData
	var item: StringName = LightTax.handover_item(data, giver_id, data.time_phase)
	if item == &"" or not bool(gs.call(&"give_key_item", item)):
		return &""
	var stamp := WorldStamp.create(QuestRules.item_name(item).to_upper(),
		node.global_position + Vector2(0, -48), 1.6, WorldStamp.COLOR_GREEN)
	region.add_child(stamp)
	return item
