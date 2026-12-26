class_name DialogueBox
extends PanelContainer
## The dialogue box (Slice 3 plan section 4.7, Banjo-Kazooie style): a box at
## the bottom of one player's screen with the speaker's name on top and the
## line typed out below at [constant TypeWriter.DEFAULT_RATE] characters per
## second. A "…" bubble pops over the speaker in the world while their line
## shows.
##
## It lives in the HUD of the player who interacted (2P-readiness) and holds
## that player still ([member Player.modal]). Lines come from Dialogue
## Manager, run against a [DialogueContext].
##
## Controls: Interact finishes the typing, then advances (or picks the
## selected choice). Dash shows the rest of the current line at once, and
## never advances. Choices: move up/down, Interact picks. Tests call
## [method press_interact], [method press_dash], [method move] and
## [method step] directly, and await [signal line_shown] or
## [signal finished].

## A new line is showing (typing starts).
signal line_shown(character: String, text: String)
## The conversation ended and the box closed.
signal finished

const BOX_HEIGHT: float = 120.0
const MARGIN: float = 24.0

var player: Player
var context: DialogueContext
var resource: DialogueResource
## The Talkable that started this, or null.
var talkable: Node = null
## The line showing (null while loading or after the end).
var line: DialogueLine = null
var typer := TypeWriter.new()
## The choices of the current line that are allowed, shown once its typing is
## done.
var choices: Array = []
var selected: int = 0
## False lets a test drive [method step] alone.
var auto_step: bool = true

## True when the conversation ran to its end, false when something else
## closed the box.
var ran_out: bool = false

var _loading: bool = false
var _closed: bool = false
var _name_label: Label
var _text_label: RichTextLabel
var _choice_box: VBoxContainer


## Opens a box for [param p_player] that runs [param p_resource] from
## [param title], against [param p_context]. Returns the box; the first line
## arrives with [signal line_shown] (or [signal finished] if there is none).
static func open_for(p_player: Player, p_resource: DialogueResource, title: String,
		p_context: DialogueContext, p_talkable: Node = null) -> DialogueBox:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	var box := DialogueBox.new()
	box.name = "DialogueBox"
	box.player = p_player
	box.resource = p_resource
	box.context = p_context
	box.talkable = p_talkable
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(box)
	p_player.open_modal(box)
	box._fetch(title)
	return box


static func manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"DialogueManager")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = MARGIN
	offset_right = -MARGIN
	offset_top = -BOX_HEIGHT - MARGIN
	offset_bottom = -MARGIN
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.08, 0.07, 0.94)
	bg.border_color = Color(0.85, 0.7, 0.35)
	bg.set_border_width_all(2)
	bg.set_content_margin_all(12.0)
	bg.set_corner_radius_all(6)
	add_theme_stylebox_override(&"panel", bg)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	add_child(col)
	_name_label = Label.new()
	_name_label.name = "Speaker"
	_name_label.add_theme_font_size_override(&"font_size", 16)
	_name_label.modulate = Color(1.0, 0.85, 0.4)
	col.add_child(_name_label)
	_text_label = RichTextLabel.new()
	_text_label.name = "Text"
	_text_label.bbcode_enabled = true
	_text_label.fit_content = true
	_text_label.scroll_active = false
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.add_theme_font_size_override(&"normal_font_size", 14)
	col.add_child(_text_label)
	_choice_box = VBoxContainer.new()
	_choice_box.name = "Choices"
	col.add_child(_choice_box)
	_render()


func is_open() -> bool:
	return not _closed and is_inside_tree() and not is_queued_for_deletion()


func is_loading() -> bool:
	return _loading


func speaker() -> String:
	return line.character if line != null else ""


## The whole current line (markup removed).
func full_text() -> String:
	return TypeWriter.plain_text(line.text) if line != null else ""


## The part of the current line typed so far.
func shown_text() -> String:
	return full_text().substr(0, typer.shown)


func is_typing() -> bool:
	return line != null and not typer.is_done()


## True while the finished line offers choices to pick from.
func is_choosing() -> bool:
	return line != null and typer.is_done() and not choices.is_empty()


## The choice texts offered now (empty while typing).
func choice_texts() -> Array[String]:
	var out: Array[String] = []
	if not is_choosing():
		return out
	for response: DialogueResponse in choices:
		out.append(TypeWriter.plain_text(response.text))
	return out


func step(delta: float) -> void:
	if line == null or typer.is_done():
		return
	typer.step(delta)
	_render()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


## Interact: finishes the typing, else picks the choice, else advances.
func press_interact() -> void:
	if line == null or _loading:
		return
	if not typer.is_done():
		typer.complete()
		_render()
		return
	if not choices.is_empty():
		var response: DialogueResponse = choices[selected] as DialogueResponse
		_fetch(response.next_id)
		return
	_fetch(line.next_id)


## Dash: shows the rest of the current line at once. Never advances.
func press_dash() -> void:
	if line == null or _loading:
		return
	typer.complete()
	_render()


func move(delta_index: int) -> void:
	if not is_choosing():
		return
	selected = posmod(selected + delta_index, choices.size())
	_render()


## Picks choice [param index] (tests).
func select(index: int) -> void:
	if is_choosing():
		selected = clampi(index, 0, choices.size() - 1)
		_render()


## Called by the player every physics tick while this box is open.
func handle_input(prefix: String) -> void:
	if Input.is_action_just_pressed(InputSetup.action(prefix, "move_up")):
		move(-1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_down")):
		move(1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "interact")):
		press_interact()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "dash")):
		press_dash()


## Ends the conversation at once (another menu opened on this player, or the
## scene is going away).
func close() -> void:
	if _closed:
		return
	_closed = true
	line = null
	_show_bubble("")
	if player != null and is_instance_valid(player):
		player.close_modal(self)
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()
	finished.emit()


func _fetch(next_id: String) -> void:
	if next_id in ["", DMConstants.ID_END, DMConstants.ID_END_CONVERSATION, DMConstants.ID_NULL]:
		ran_out = true
		close()
		return
	_loading = true
	line = null
	choices = []
	var dm: Node = DialogueBox.manager()
	var next: DialogueLine = await dm.get_next_dialogue_line(resource, next_id, [context])
	_loading = false
	if _closed:
		return
	if next == null:
		ran_out = true
		close()
		return
	line = next
	choices = []
	for response: Variant in next.responses:
		if (response as DialogueResponse).is_allowed:
			choices.append(response)
	selected = 0
	typer.start(TypeWriter.plain_text(next.text).length())
	_show_bubble(next.character)
	_render()
	line_shown.emit(next.character, TypeWriter.plain_text(next.text))


## Shows the "…" bubble over whoever says [param character]: the Talkable
## when it is its speaker, the player when it is the active hero's name.
func _show_bubble(character: String) -> void:
	var on_npc: bool = talkable != null and is_instance_valid(talkable) \
		and character != "" and character == String(talkable.get(&"speaker_name"))
	var on_player: bool = player != null and is_instance_valid(player) and player.party != null \
		and character != "" and character == CampfireMenu.hero_name(player.active_hero_id())
	if talkable != null and is_instance_valid(talkable) and talkable.has_method(&"show_talking"):
		talkable.call(&"show_talking", on_npc)
	if player != null and is_instance_valid(player) and player.talk_bubble != null:
		player.talk_bubble.visible = on_player


func _render() -> void:
	if _name_label == null:
		return
	_name_label.text = speaker()
	_text_label.text = line.text if line != null else ""
	_text_label.visible_characters = typer.shown if line != null else 0
	for child: Node in _choice_box.get_children():
		_choice_box.remove_child(child)
		child.queue_free()
	var texts: Array[String] = choice_texts()
	for i: int in texts.size():
		var row := Label.new()
		row.text = ("> " if i == selected else "   ") + texts[i]
		if i == selected:
			row.modulate = Color(1.0, 0.85, 0.4)
		_choice_box.add_child(row)
