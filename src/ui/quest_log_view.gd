class_name QuestLogView
extends PanelContainer
## One player's Quest Log (Slice 5.5 plan section 4.1), opened anywhere with
## the quest_log action: the active quests on the left with a kettle at the
## followed one, the selected quest's step on the right, the key items at the
## bottom. It only draws a [QuestLogModel]; following goes through GameState,
## which saves it. The followed quest is shared by both players, the window is
## not.
##
## Lives in that player's HUD and holds the player still like the other menus,
## but the game goes on: taking a hit closes it (section 2 row 10). It never
## opens over another menu, a talk or a ride.
##
## Input: move up/down selects, Interact follows, the guide action follows and
## closes, quest_log, Dash or ui_cancel closes. Tests call [method move],
## [method follow], [method guide] and [method close] directly.

const SIZE: Vector2 = Vector2(660, 330)
const LIST_WIDTH: float = 250.0
const TITLE: String = "Quest Log"
const KEY_ITEMS: String = "Key items: "
const WHERE: String = "Where: "
const HINT: String = "Interact: follow    Guide: follow and close    Dash: close"
const TICKED: String = "[x] "
const UNTICKED: String = "[  ] "

const COLOR_TITLE := Color(0.95, 0.85, 0.4)
const COLOR_SELECTED := Color(1.0, 0.85, 0.4)
const COLOR_TEXT := Color(0.9, 0.9, 0.86)
const COLOR_SOFT := Color(0.72, 0.72, 0.68)
const COLOR_MISSING := Color(1.0, 0.6, 0.45)


## The followed quest's mark: a small kettle, drawn by hand (no art needed).
class KettleMark:
	extends Control

	var followed: bool = false

	func _init(p_followed: bool) -> void:
		followed = p_followed
		custom_minimum_size = Vector2(20, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if not followed:
			return
		var brass := Color(0.95, 0.7, 0.25)
		var c := Vector2(9, size.y * 0.5 + 2.0)
		draw_circle(c, 5.0, brass)
		draw_line(c + Vector2(4, 1), c + Vector2(8, -4), brass, 2.0)
		draw_arc(c + Vector2(0, -3), 4.5, PI, TAU, 8, brass, 1.5)
		draw_circle(c + Vector2(0, -5), 1.2, brass)


var player: Player
var game_state: Node
var model: QuestLogModel
## The selected quest, kept by id so a changing list does not move it.
var selected_id: StringName = &""
var selected: int = 0

var _shown: String = ""
var _list: VBoxContainer
var _detail: VBoxContainer
var _items: Label


## Opens the log for [param p_player] in that player's HUD (or under the player
## without one). Null, opening nothing, during a talk, a ride or another menu.
static func open_for(p_player: Player, p_game_state: Node) -> QuestLogView:
	if p_game_state == null or p_player.party == null or p_player.has_modal():
		return null
	var view := QuestLogView.new()
	view.name = "QuestLogView"
	view.player = p_player
	view.game_state = p_game_state
	view.selected_id = view.rules().followed()
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(view)
	p_player.open_modal(view)
	p_player.hurt.connect(view._on_hurt)
	return view


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	set_anchors_preset(Control.PRESET_CENTER)
	minimum_size_changed.connect(_fit)
	_fit()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.09, 0.11, 0.94)
	bg.set_content_margin_all(12.0)
	bg.set_corner_radius_all(4)
	add_theme_stylebox_override(&"panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	add_child(box)
	box.add_child(_label(TITLE, 16, COLOR_TITLE))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = LIST_WIDTH
	_list.add_theme_constant_override(&"separation", 0)
	columns.add_child(_list)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override(&"separation", 3)
	columns.add_child(_detail)
	_items = _label("", 11, COLOR_SOFT, SIZE.x - 24.0)
	box.add_child(_items)
	box.add_child(_label(HINT, 11, COLOR_SOFT))
	refresh()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


## The live quests (New Game and Continue replace the object).
func rules() -> QuestRules:
	return game_state.get(&"quests") as QuestRules


## The selected row, or null while there are no quests.
func row() -> QuestLogModel.Row:
	return model.rows[selected] if selected < model.rows.size() else null


func move(step: int) -> void:
	if model.rows.is_empty():
		return
	selected_id = model.rows[posmod(selected + step, model.rows.size())].quest_id
	refresh()


## Interact: follows the selected quest (saved). False with nothing to follow.
func follow() -> bool:
	if row() == null or not bool(game_state.call(&"follow_quest", row().quest_id)):
		return false
	refresh()
	return true


## The guide action: follows the selected quest, closes, and says its step.
func guide() -> void:
	if not follow():
		return
	var who: Player = player
	var text: String = row().text
	close()
	who.show_step(text)


func close() -> void:
	if player != null and is_instance_valid(player):
		player.close_modal(self)
		if player.hurt.is_connected(_on_hurt):
			player.hurt.disconnect(_on_hurt)
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## Called by the player every physics tick while the log is open.
func handle_input(prefix: String) -> void:
	if Input.is_action_just_pressed(InputSetup.action(prefix, "quest_log")) \
			or Input.is_action_just_pressed(InputSetup.action(prefix, "dash")) \
			or Input.is_action_just_pressed(&"ui_cancel"):
		close()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "guide")):
		guide()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "interact")):
		follow()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_up")):
		move(-1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_down")):
		move(1)


## The game goes on while the log is open (the other player may finish a step),
## so it looks again every frame and redraws only on a change.
func _process(_delta: float) -> void:
	# Something took over the rig without closing this first.
	if not is_instance_valid(player) or player.modal != self:
		close()
		return
	refresh()


func _on_hurt(_amount: float) -> void:
	close()


## Reads the quests again and redraws if anything shown changed.
func refresh() -> void:
	model = QuestLogModel.build(rules(), player.party_ids())
	var at: int = -1
	for i: int in model.rows.size():
		if model.rows[i].quest_id == selected_id:
			at = i
	selected = at if at >= 0 else clampi(selected, 0, maxi(model.rows.size() - 1, 0))
	selected_id = row().quest_id if row() != null else &""
	var now: String = "\n".join(list_lines() + detail_lines() + [items_line()])
	if now == _shown:
		return
	_shown = now
	_render()


## The left side as text: ">" at the selected quest, "*" at the followed one.
func list_lines() -> Array[String]:
	var out: Array[String] = []
	for i: int in model.rows.size():
		out.append("%s%s%s" % [">" if i == selected else " ",
			"*" if model.rows[i].followed else " ", model.rows[i].title])
	return out


## The right side, line by line.
func detail_lines() -> Array[String]:
	var r: QuestLogModel.Row = row()
	if r == null:
		return [QuestLogModel.EMPTY]
	var out: Array[String] = [r.title, r.text]
	for item: QuestLogModel.Item in r.items:
		out.append((TICKED if item.held else UNTICKED) + item.name)
	if r.count != "":
		out.append(r.count)
	out.append_array(r.missing)
	if not r.places.is_empty():
		out.append(WHERE + ", ".join(r.places))
	return out


## The bottom line; empty without key items.
func items_line() -> String:
	return KEY_ITEMS + ", ".join(model.key_items) if not model.key_items.is_empty() else ""


func _render() -> void:
	for box: VBoxContainer in [_list, _detail]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for i: int in model.rows.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 2)
		line.add_child(KettleMark.new(model.rows[i].followed))
		var chosen: bool = i == selected
		line.add_child(_label(("> " if chosen else "   ") + model.rows[i].title, 13,
			COLOR_SELECTED if chosen else COLOR_TEXT))
		_list.add_child(line)
	var r: QuestLogModel.Row = row()
	var lines: Array[String] = detail_lines()
	for i: int in lines.size():
		var color: Color = COLOR_TEXT
		if r != null and i == 0:
			color = COLOR_TITLE
		elif r != null and r.missing.has(lines[i]):
			color = COLOR_MISSING
		elif lines[i].begins_with(WHERE):
			color = COLOR_SOFT
		_detail.add_child(_label(lines[i], 15 if r != null and i == 0 else 13, color,
			SIZE.x - LIST_WIDTH - 40.0))
	_items.text = items_line()
	_items.visible = _items.text != ""


## Keeps the window centred, as tall as what it holds and never under
## [constant SIZE].
func _fit() -> void:
	var half: Vector2 = SIZE.max(get_combined_minimum_size()) * 0.5
	offset_left = -half.x
	offset_right = half.x
	offset_top = -half.y
	offset_bottom = half.y


## [param wrap_width]: the width the text wraps at; 0 for one line. A wrapping
## label needs it at once, or its first layout is one letter wide.
static func _label(text: String, font_size: int, color: Color, wrap_width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate = color
	l.add_theme_font_size_override(&"font_size", font_size)
	if wrap_width > 0.0:
		l.custom_minimum_size.x = wrap_width
		l.size.x = wrap_width
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
