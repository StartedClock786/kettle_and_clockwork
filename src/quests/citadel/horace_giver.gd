class_name HoraceGiver
extends Talkable
## Horace Trufflebottom, *Over Quota*'s giver (Slice 4 plan section 4.8
## quest 12): a big, sweaty, furious pig in a flat cap and a union armband,
## waiting beside the Campfire where he arrived ([method OverQuota.arrive])
## until the quest is done. Any Campfire, any region: the Campfire makes
## him its child through [method sync] when it loads and after every rest.
##
## Talking to him is the TALK event for [constant OverQuota.HORACE] (the
## invoice, stage 0; the piglets and the sign, stage 2). From the return
## stage three piglets in TRAINEE caps stand beside him. Once the quest is
## done he waddles off (to camp, where chunk 4's resident takes over) and
## is gone.

const NODE_NAME: String = "Horace"
## Where he stands, from the Campfire.
const OFFSET: Vector2 = Vector2(72, 20)
const LEAVE_SPEED: float = 80.0
const LEAVE_DISTANCE: float = 220.0

## True while he waddles off after the quest.
var leaving: bool = false
var _left: float = 0.0


## Puts Horace beside [param fire] while he waits there, and takes him
## away when he should not be there. Returns him, or null.
static func sync(fire: Campfire) -> HoraceGiver:
	if fire == null or not fire.is_inside_tree():
		return null
	var existing: HoraceGiver = fire.get_node_or_null(NODE_NAME) as HoraceGiver
	var region: Region = Region.of(fire)
	var data: SaveData = null
	if region != null and region.game_state != null:
		data = region.game_state.get(&"data") as SaveData
	var want: bool = OverQuota.horace_at(data, fire.campfire_id)
	# An older save's Campfire may be gone: he waits in camp then.
	var waits_at: StringName = OverQuota.waiting_campfire(data)
	if fire.campfire_id == WorldMap.CAMP_CAMPFIRE and waits_at != &"" \
			and not WorldMap.has_campfire(waits_at):
		want = OverQuota.horace_at(data, waits_at)
	if want and existing == null:
		existing = HoraceGiver.new()
		existing.name = NODE_NAME
		existing.position = OFFSET
		fire.add_child(existing)
		# Placed after the region wired its talks: his TALK events need it.
		if region != null and region.quest_director != null:
			region.quest_director.wire_node(existing)
	elif not want and existing != null and not existing.leaving:
		existing.queue_free()
		existing = null
	return existing


func _ready() -> void:
	if npc_id == &"":
		npc_id = OverQuota.HORACE
	if speaker_name == "":
		speaker_name = "Horace"
	if dialogue_file == "":
		dialogue_file = OverQuota.DIALOGUE
	start_title = "horace"
	draw_body = false
	quest_mark_height = 68.0  # over his cap
	super._ready()
	queue_redraw()


## True from the return stage: the piglets have turned up.
func piglets_here() -> bool:
	return OverQuota.stage(_data()) >= OverQuota.RETURN_STAGE or OverQuota.is_done(_data())


func _process(delta: float) -> void:
	super._process(delta)
	step(delta)
	queue_redraw()


## Advances his walk off once the quest is done.
func step(delta: float) -> void:
	if not leaving and OverQuota.is_done(_data()) and not is_talking():
		leaving = true
		remove_from_group(&"interactables")
		remove_from_group(&"poi")
	if leaving:
		var d: float = LEAVE_SPEED * delta
		position.x += d
		_left += d
		if _left >= LEAVE_DISTANCE:
			queue_free()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var pink := Color(0.92, 0.66, 0.68)
	var cap := Color(0.3, 0.28, 0.26)
	# Placeholder: a big pig on two legs, flat cap, armband, invoice.
	draw_colored_polygon(_ellipse(Vector2(0, 4), Vector2(18, 6)), Color(0, 0, 0, 0.3))
	draw_colored_polygon(_ellipse(Vector2(0, -14), Vector2(15, 18)), pink)
	draw_circle(Vector2(0, -36), 11.0, pink)
	draw_circle(Vector2(0, -33), 4.0, pink.darkened(0.15))
	draw_rect(Rect2(-12, -50, 24, 6), cap)
	draw_rect(Rect2(-15, -20, 6, 4), Color(0.75, 0.15, 0.15))
	draw_circle(Vector2(6, -18), 3.0, Color(0.85, 0.7, 0.3))
	if not leaving:
		draw_rect(Rect2(14, -28, 10, 16), Color(0.95, 0.93, 0.85))
	if piglets_here():
		for i: int in 3:
			var at := Vector2(-34 + 14 * i, 2)
			draw_circle(at, 5.0, pink)
			draw_rect(Rect2(at.x - 4, at.y - 9, 8, 3), cap)
