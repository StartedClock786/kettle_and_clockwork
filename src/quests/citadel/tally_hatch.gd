class_name TallyHatch
extends Talkable
## The hatch behind the gears in the Great Tally Works (Slice 4 plan section
## 4.8 quest 10, *Overtime* stage 1). Anyone can read it ("Read" prompt):
## painted shut before the quest, and during the hatch stage reading it is
## the TALK event for [constant Overtime.HATCH] that opens it. Once open
## ([method Overtime.hatch_open]: the repairs stage reached, or the quest
## done) it is no longer read: its [member gate_path] [RegionGate] to the
## bell train room works and shows ("Bell Train"). Before that the gate is
## off and hidden.

const READ: String = "Read"

@export var gate_path: NodePath = ^"../BellTrainGate"

## True while the hatch is open (the gate works).
var open: bool = false
var _set_up: bool = false


func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = Overtime.HATCH
	if speaker_name == "":
		speaker_name = "Hatch"
	if dialogue_file == "":
		dialogue_file = Overtime.DIALOGUE
	start_title = "hatch"
	draw_body = false
	super._ready()
	add_to_group(&"tally_hatches")
	refresh()


func gate() -> RegionGate:
	return get_node_or_null(gate_path) as RegionGate


## Opens or shuts the hatch and its gate for the saved quest state.
func refresh() -> void:
	var now_open: bool = Overtime.hatch_open(_data())
	if now_open == open and _set_up:
		return
	_set_up = true
	open = now_open
	if open:
		remove_from_group(&"interactables")
	elif not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	var g: RegionGate = gate()
	if g != null:
		g.set_deferred(&"monitoring", open)
		g.visible = open
	queue_redraw()


func _physics_process(_delta: float) -> void:
	refresh()


func interact(player: Player) -> DialogueBox:
	if open:
		return null
	return super.interact(player)


func prompt_text() -> String:
	return READ


func update_prompt() -> void:
	if open:
		if _prompt != null:
			_prompt.hide()
		return
	super.update_prompt()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: a small iron hatch in the north wall, grey paint over it
	# until it opens.
	var frame := Rect2(-18, -30, 36, 28)
	if open:
		draw_rect(frame, Color(0.08, 0.07, 0.06))
		draw_rect(frame, Color(0.55, 0.45, 0.3), false, 2.0)
		draw_rect(Rect2(-30, -30, 12, 28), Color(0.4, 0.38, 0.36))
		return
	draw_rect(frame, Color(0.5, 0.5, 0.52))
	draw_rect(frame, Color(0.3, 0.3, 0.32), false, 2.0)
	draw_circle(Vector2(12, -16), 2.5, Color(0.45, 0.3, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(-30, -34), "BELL TRAIN",
		HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color(0.9, 0.85, 0.7))
