class_name ShopPanel
extends PanelContainer
## One player's shop: the panel, the cursor and the input that every shop
## shares ([GunsmithShop], [BrassShop]). Slice 2 plan section 4.6, Slice 4.5
## plan section 3. Lives in that player's HUD layer (2P-readiness) and holds
## the player still while open ([member Player.modal]), like [CampfireMenu].
##
## Move up/down selects, Interact buys, Dash or ui_cancel closes. Tests call
## [method move], [method choose] and [method back] directly. A shop fills in
## [method title_text], [method wallet_text], [method row_ids],
## [method row_state], [method row_text] and [method _buy].

## [param id] was bought by [param player].
signal purchased(id: StringName, player: Player)

var player: Player
var game_state: Node
var selected: int = 0

var _title: Label
var _wallet: Label
var _lines: VBoxContainer
## Interact opened the shop; ignore it until it has been released once, so
## the opening press never buys.
var _interact_released: bool = false


## Puts this shop in [param p_player]'s HUD (or under the player without
## one), in place of any menu open there.
func open_on(p_player: Player, p_game_state: Node) -> void:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	player = p_player
	game_state = p_game_state
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(self)
	p_player.open_modal(self)


# --- what each shop fills in ---

func title_text() -> String:
	return ""


## The line under the title: what the wallet holds of what is asked here.
func wallet_text() -> String:
	return ""


## Every row's id, top to bottom.
func row_ids() -> Array[StringName]:
	return []


func row_state(_id: StringName) -> ShopRules.RowState:
	return ShopRules.RowState.LOCKED


## The row of [param _id] as shown.
func row_text(_id: StringName) -> String:
	return ""


## Buys [param _id]. False, changing nothing, when it can't be bought.
func _buy(_id: StringName) -> bool:
	return false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360, 0)
	# Centred on the screen: anchor to the middle, then offset from it. (Setting
	# position here would place the menu at absolute (-180, -200), off screen.)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	offset_left = -180.0
	offset_right = 180.0
	offset_top = -200.0
	offset_bottom = -200.0
	# A nearly solid background, so the hero sprite behind does not show through.
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.09, 0.11, 0.94)
	bg.set_content_margin_all(10.0)
	bg.set_corner_radius_all(4)
	add_theme_stylebox_override(&"panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	_title = Label.new()
	_title.text = title_text()
	_title.add_theme_font_size_override(&"font_size", 16)
	box.add_child(_title)
	_wallet = Label.new()
	_wallet.modulate = Color(0.85, 0.85, 0.8)
	box.add_child(_wallet)
	_lines = VBoxContainer.new()
	box.add_child(_lines)
	if game_state != null and game_state.has_signal(&"wallet_changed"):
		game_state.wallet_changed.connect(_render)
	if game_state != null and game_state.has_signal(&"upgrades_changed"):
		game_state.upgrades_changed.connect(_render)
	_render()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


func selected_id() -> StringName:
	var list: Array[StringName] = row_ids()
	return list[selected] if selected < list.size() else &""


## Every row as shown, in order.
func rows() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in row_ids():
		out.append(row_text(id))
	return out


func move(step: int) -> void:
	var count: int = row_ids().size()
	selected = posmod(selected + step, count)
	_render()


func select_id(id: StringName) -> bool:
	var i: int = row_ids().find(id)
	if i < 0:
		return false
	selected = i
	_render()
	return true


## Interact: buys the selected row if it can be bought. Returns true on
## a purchase.
func choose() -> bool:
	var id: StringName = selected_id()
	if id == &"" or not _buy(id):
		return false
	if player != null and is_instance_valid(player):
		player.flash_wallet(game_state.wallet())
	_render()
	purchased.emit(id, player)
	return true


## Dash / ui_cancel closes.
func back() -> void:
	close()


func close() -> void:
	if game_state != null and game_state.has_signal(&"wallet_changed") \
			and game_state.wallet_changed.is_connected(_render):
		game_state.wallet_changed.disconnect(_render)
	if game_state != null and game_state.has_signal(&"upgrades_changed") \
			and game_state.upgrades_changed.is_connected(_render):
		game_state.upgrades_changed.disconnect(_render)
	if player != null and is_instance_valid(player):
		player.close_modal(self)
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## Called by the player every physics tick while the shop is open.
func handle_input(prefix: String) -> void:
	var interact: StringName = InputSetup.action(prefix, "interact")
	if not Input.is_action_pressed(interact):
		_interact_released = true
	if Input.is_action_just_pressed(InputSetup.action(prefix, "move_up")):
		move(-1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_down")):
		move(1)
	elif _interact_released and Input.is_action_just_pressed(interact):
		choose()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "dash")) \
			or Input.is_action_just_pressed(&"ui_cancel"):
		back()


func _render() -> void:
	if _lines == null or game_state == null:
		return
	_wallet.text = wallet_text()
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	var list: Array[StringName] = row_ids()
	for i: int in list.size():
		var row := Label.new()
		row.text = ("> " if i == selected else "   ") + row_text(list[i])
		match row_state(list[i]):
			ShopRules.RowState.OWNED:
				row.modulate = Color(0.55, 0.75, 0.55)
			ShopRules.RowState.LOCKED, ShopRules.RowState.CANT_AFFORD:
				row.modulate = Color(0.6, 0.6, 0.6)
		if i == selected:
			row.modulate = Color(1.0, 0.85, 0.4)
		_lines.add_child(row)
	var hint := Label.new()
	hint.text = "Interact: buy    Dash: close"
	hint.modulate = Color(0.7, 0.7, 0.65)
	hint.add_theme_font_size_override(&"font_size", 11)
	_lines.add_child(hint)
