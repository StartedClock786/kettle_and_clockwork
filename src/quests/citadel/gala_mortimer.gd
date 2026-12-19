class_name GalaMortimer
extends Talkable
## Mortimer in the Pompington Manor ballroom (Slice 4 plan section 4.8 quest
## 9; Side Quests doc, Side Quest 8, stage 3): once he is in the Gala (any
## route) he stands in the middle of the dance floor, and talking to him is
## the family reunion, the TALK event for
## [constant SkeletonCloset.MORTIMER_GALA] that ends the quest (its data
## gives the dinner bell).
##
## He is there only from the reunion stage on; after the reunion he stays
## for the rest of the visit (his after line), and a ballroom loaded with the
## quest done is empty of him (he visits camp at night, chunk 4's
## resident). The ballroom is the same by day and by night (interiors are).

## The last state shown: true while he stands here.
var present: bool = false


func _ready() -> void:
	if npc_id == &"":
		npc_id = SkeletonCloset.MORTIMER_GALA
	if speaker_name == "":
		speaker_name = "Mortimer"
	if dialogue_file == "":
		dialogue_file = SkeletonCloset.DIALOGUE
	start_title = "mortimer_gala"
	draw_body = false
	super._ready()
	add_to_group(&"skeleton_closet_people")
	present = SkeletonCloset.stage_runs(_data(), SkeletonCloset.REUNION_STAGE)
	_apply()


## Re-reads the save: he appears when the reunion stage starts (he never
## leaves during a visit).
func refresh() -> void:
	if not present and SkeletonCloset.stage_runs(_data(), SkeletonCloset.REUNION_STAGE):
		present = true
		_apply()


func is_present() -> bool:
	return present


func interact(player: Player) -> DialogueBox:
	if not present:
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not present:
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(_delta: float) -> void:
	refresh()


func _apply() -> void:
	visible = present
	monitorable = present
	if present:
		if not is_in_group(&"interactables"):
			add_to_group(&"interactables")
		if not is_in_group(&"talkables"):
			add_to_group(&"talkables")
	else:
		remove_from_group(&"interactables")
		remove_from_group(&"talkables")
		if _prompt != null:
			_prompt.visible = false
	queue_redraw()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if not present:
		return
	# Placeholder: a skeleton in a moth-eaten dinner jacket and a dusty top
	# hat, the makeover's wig on if he came in dressed.
	var bone := Color(0.93, 0.91, 0.84)
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(10, 4)), Color(0, 0, 0, 0.3))
	draw_line(Vector2(-4, 0), Vector2(-3, -14), bone, 2.0)
	draw_line(Vector2(4, 0), Vector2(3, -14), bone, 2.0)
	draw_rect(Rect2(-7, -28, 14, 14), Color(0.15, 0.15, 0.2))
	draw_circle(Vector2(0, -34), 7.0, bone)
	if SkeletonCloset.route(_data()) == SkeletonCloset.MAKEOVER:
		draw_circle(Vector2(0, -40), 8.0, Color(0.97, 0.97, 0.99))
	else:
		draw_rect(Rect2(-6, -48, 12, 8), Color(0.15, 0.15, 0.18))
