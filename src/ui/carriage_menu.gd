class_name CarriageMenu
extends PanelContainer
## One player's travel menu at a carriage stop (Slice 3 plan section 4.9):
## the unlocked stops grouped by region ([method CarriageNet.menu_rows]), the
## current one marked "(here)". Lives in that player's HUD (2P-readiness) and
## holds the player still while open, like the Campfire menu.
##
## Input: move up/down selects a stop (headings are skipped), Interact picks
## it, Dash or ui_cancel closes. Picking "(here)" does nothing; picking
## another stop closes the menu and the region sends the whole party there
## ([method Region.travel_by_carriage]): HP carries, nothing rests, the
## respawn point stays. Tests call [method move], [method choose] and
## [method back] directly.

const TITLE: String = "Where to?"
const HINT: String = "Interact: go. Dash: stay."

var player: Player
var stop: CarriageStop
## The rows shown (headings and stops), built when the menu opens.
var rows: Array[CarriageNet.Row] = []
## Index into [member rows] of the selected stop row.
var selected: int = 0

var _lines: VBoxContainer


## Opens a travel menu for [param p_player] at [param p_stop] in that
## player's HUD (or under the player without one). Returns the menu.
static func open_for(p_player: Player, p_stop: CarriageStop) -> CarriageMenu:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	var menu := CarriageMenu.new()
	menu.name = "CarriageMenu"
	menu.player = p_player
	menu.stop = p_stop
	menu.rows = p_stop.network().menu_rows(p_stop.stop_id)
	menu.selected = menu._first_selectable()
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(menu)
	p_player.open_modal(menu)
	return menu


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(300, 0)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	offset_left = -150.0
	offset_right = 150.0
	offset_top = -110.0
	offset_bottom = -110.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.09, 0.11, 0.94)
	bg.set_content_margin_all(10.0)
	bg.set_corner_radius_all(4)
	add_theme_stylebox_override(&"panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	var title := Label.new()
	title.text = TITLE
	title.add_theme_font_size_override(&"font_size", 16)
	box.add_child(title)
	var hint := Label.new()
	hint.text = HINT
	hint.modulate = Color(0.85, 0.85, 0.8)
	box.add_child(hint)
	_lines = VBoxContainer.new()
	box.add_child(_lines)
	_render()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


## The stop rows' texts, in order ("Lab West (here)", "Camp", ...).
func items() -> Array[String]:
	var out: Array[String] = []
	for r: CarriageNet.Row in rows:
		if not r.header:
			out.append(r.text)
	return out


## The region headings, in order.
func headings() -> Array[String]:
	var out: Array[String] = []
	for r: CarriageNet.Row in rows:
		if r.header:
			out.append(r.text)
	return out


func selected_row() -> CarriageNet.Row:
	return rows[selected] if selected >= 0 and selected < rows.size() else null


## Moves the selection [param step] stop rows (wrapping, skipping headings).
func move(step: int) -> void:
	var stops: Array[int] = _selectable()
	if stops.is_empty():
		return
	var at: int = maxi(stops.find(selected), 0)
	selected = stops[posmod(at + step, stops.size())]
	_render()


## Selects the stop row with this text (tests). False if there is none.
func select_item(text: String) -> bool:
	for i: int in rows.size():
		if not rows[i].header and rows[i].text == text:
			selected = i
			_render()
			return true
	return false


## Interact: travel to the selected stop. False (the menu stays) on "(here)"
## or when the trip cannot go.
func choose() -> bool:
	var row: CarriageNet.Row = selected_row()
	if row == null or row.header or row.here:
		return false
	var region: Region = Region.of(stop)
	if region == null:
		return false
	var from: StringName = stop.stop_id
	close()
	return region.travel_by_carriage(from, row.stop_id)


func back() -> void:
	close()


func close() -> void:
	if player != null and is_instance_valid(player):
		player.close_modal(self)
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## Called by the player every physics tick while this menu is open.
func handle_input(prefix: String) -> void:
	if Input.is_action_just_pressed(InputSetup.action(prefix, "move_up")):
		move(-1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_down")):
		move(1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "interact")):
		choose()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "dash")) \
			or Input.is_action_just_pressed(&"ui_cancel"):
		back()


func _selectable() -> Array[int]:
	var out: Array[int] = []
	for i: int in rows.size():
		if not rows[i].header:
			out.append(i)
	return out


func _first_selectable() -> int:
	var stops: Array[int] = _selectable()
	return stops[0] if not stops.is_empty() else -1


func _render() -> void:
	if _lines == null:
		return
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for i: int in rows.size():
		var r: CarriageNet.Row = rows[i]
		var label := Label.new()
		if r.header:
			label.text = r.text
			label.modulate = Color(0.95, 0.85, 0.3)
		else:
			label.text = ("> " if i == selected else "   ") + r.text
			if i == selected:
				label.modulate = Color(1.0, 0.85, 0.4)
			elif r.here:
				label.modulate = Color(0.6, 0.6, 0.6)
		_lines.add_child(label)
