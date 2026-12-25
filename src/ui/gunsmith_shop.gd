class_name GunsmithShop
extends PanelContainer
## One player's Gunsmith shop. Slice 2 plan section 4.6. Lives in that
## player's HUD layer (2P-readiness) and holds the player still while open
## ([member Player.modal]), like [CampfireMenu].
##
## The stall's own row comes first (Slice 4.5 plan sections 2 and 4.2): its
## next level, for Brass Coins, puts higher moves on sale. The cursor starts
## on the first move below it, so a hasty second press never buys a level.
##
## Each row: name, effect text, cost and state (available, can't afford,
## locked: needs ..., owned). Move up/down selects, Interact buys, Dash or
## ui_cancel closes. Buying goes through [code]GameState.buy_upgrade[/code]
## (spends, applies at once through [StatResolver], saves) and flashes the
## buyer's wallet. Tests call [method move], [method choose] and
## [method back] directly.

const MERCHANT: StringName = &"gunsmith"
const TITLE: String = "Gunsmith"
## The id of the stall's row among the upgrade ids.
const STALL_ROW: StringName = &"stall_level"
## What the stall sells from each level on.
const STALL_TEXTS: Dictionary = {
	2: "Gus sells level III moves.",
	3: "Gus sells master moves.",
}

## The upgrade (or [constant STALL_ROW]) was bought by [param player].
signal purchased(id: StringName, player: Player)

var player: Player
var stall: Node
var game_state: Node
var selected: int = 1

var _title: Label
var _wallet: Label
var _lines: VBoxContainer
## Interact opened the shop; ignore it until it has been released once, so
## the opening press never buys.
var _interact_released: bool = false


## Opens a shop for [param p_player] at [param p_stall] in that player's HUD
## (or under the player without one), selling from [param p_game_state]'s
## catalog. Returns the shop.
static func open_for(p_player: Player, p_stall: Node, p_game_state: Node) -> GunsmithShop:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	var shop := GunsmithShop.new()
	shop.name = "GunsmithShop"
	shop.player = p_player
	shop.stall = p_stall
	shop.game_state = p_game_state
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(shop)
	p_player.open_modal(shop)
	return shop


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
	_title.text = TITLE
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


## The upgrade ids on sale here, in catalog order.
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	var catalog: UpgradeCatalog = _catalog()
	if catalog == null:
		return out
	for def: UpgradeDef in catalog.for_merchant(MERCHANT):
		# Slice 4: an upgrade that needs a key item is not on the shelf
		# until the item is held (the Flare Round and the Formula).
		if _upgrades() != null and _upgrades().spec(def.id) != null \
				and _upgrades().is_on_shelf(def.id):
			out.append(def.id)
	return out


## Every row's id, top to bottom: the stall, then the upgrades on sale.
func row_ids() -> Array[StringName]:
	var out: Array[StringName] = [STALL_ROW]
	out.append_array(ids())
	return out


func selected_id() -> StringName:
	var list: Array[StringName] = row_ids()
	return list[selected] if selected < list.size() else &""


func stall_level() -> int:
	return game_state.data.stall_level(MERCHANT)


func row_state(id: StringName) -> ShopRules.RowState:
	if id == STALL_ROW:
		return ShopRules.stall_state(stall_level(), game_state.stall_price(MERCHANT),
			game_state.wallet())
	return ShopRules.row_state(_upgrades(), game_state.wallet(), id)


## The row of [param id] as shown: name, cost, state, then the effect text.
func row_text(id: StringName) -> String:
	var state: ShopRules.RowState = row_state(id)
	if id == STALL_ROW:
		return _stall_text(state)
	var spec: UpgradeSpec = _upgrades().spec(id)
	var needs: String = ""
	if state == ShopRules.RowState.LOCKED:
		needs = ShopRules.needs_text(_upgrades(), id)
	return "%s  [%s]  %s\n      %s" % [spec.display_name, ShopRules.cost_text(spec.cost),
		ShopRules.state_text(state, needs), spec.effect_text]


## The stall's row: the next level with its price, or the last one, owned.
func _stall_text(state: ShopRules.RowState) -> String:
	if state == ShopRules.RowState.OWNED:
		return "Stall level %d  %s\n      Gus sells everything he makes." % [
			StallRules.LAST, ShopRules.state_text(state)]
	var next: int = stall_level() + 1
	return "Stall level %d  [%s]  %s\n      %s" % [next,
		ShopRules.cost_text({Wallet.COINS: game_state.stall_price(MERCHANT)}),
		ShopRules.state_text(state), STALL_TEXTS[next]]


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
	var bought: bool = game_state.buy_stall_level(MERCHANT) if id == STALL_ROW \
			else id != &"" and game_state.buy_upgrade(id)
	if not bought:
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


func _upgrades() -> UpgradeState:
	return game_state.get(&"upgrades") as UpgradeState if game_state != null else null


func _catalog() -> UpgradeCatalog:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"upgrades") as UpgradeCatalog
	return load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog


func _render() -> void:
	if _lines == null or game_state == null:
		return
	var w: Wallet = game_state.wallet()
	_wallet.text = "Cores %d   Shards %d/10   Gear Scrap %d   Wax Seal %d   Brass %d/%d" % [
		w.cores, w.shards, w.material(Wallet.BRASS_SCRAP), w.material(Wallet.WAX_SEAL),
		w.coins, w.coin_limit]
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
