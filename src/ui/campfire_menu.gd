class_name CampfireMenu
extends PanelContainer
## One player's Campfire menu: Rest, Audit Ledger, Travel. Slice 2 plan
## section 4.1. Lives in that player's HUD layer (2P-readiness) and holds the
## player still while open ([member Player.modal]).
##
## Input: move up/down selects, Interact chooses, Dash or ui_cancel goes back
## (or closes on the main page). Tests call [method move], [method choose]
## and [method back] directly.

enum Page { MAIN, LEDGER, TRAVEL }

const MAIN_ITEMS: Array[String] = ["Rest", "Audit Ledger", "Travel"]
const BACK: String = "Back"
const HERE: String = " (here)"
const LEDGER_EMPTY: String = AuditLedger.EMPTY

var player: Player
var campfire: Campfire
var page: Page = Page.MAIN
var selected: int = 0

var _title: Label
var _lines: VBoxContainer
## Campfire ids in Travel order (same order as the Travel rows).
var _travel_ids: Array[StringName] = []


## Opens a menu for [param p_player] at [param p_campfire] in that player's
## HUD (or under the player without one). Returns the menu.
static func open_for(p_player: Player, p_campfire: Campfire) -> CampfireMenu:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	var menu := CampfireMenu.new()
	menu.name = "CampfireMenu"
	menu.player = p_player
	menu.campfire = p_campfire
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
	position = Vector2(-150, -110)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 16)
	box.add_child(_title)
	_lines = VBoxContainer.new()
	box.add_child(_lines)
	_render()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


## The selectable rows of the current page.
func items() -> Array[String]:
	match page:
		Page.TRAVEL:
			var out: Array[String] = []
			for id: StringName in _travel_ids:
				out.append(WorldMap.campfire_name(id) + (HERE if id == campfire.campfire_id else ""))
			out.append(BACK)
			return out
		Page.LEDGER:
			return [BACK]
	return MAIN_ITEMS.duplicate()


## Read-only text lines of the current page: on the ledger, one block per
## region the save has visited (name, phase, Auditor, Audit Notices
## approved), never the kill count. Slice 2 plan section 4.4.
func info_lines() -> Array[String]:
	if page != Page.LEDGER:
		return []
	var gs: Node = _game_state()
	if gs == null:
		return [LEDGER_EMPTY]
	return ledger_lines(gs.data)


## The ledger for [param data], with the live loot curve (so tuned phase
## boundaries show) and the Audit Notices placed in each region.
static func ledger_lines(data: SaveData) -> Array[String]:
	var names: Dictionary = {}
	var notices: Dictionary = {}
	for id: StringName in data.region_ids():
		names[id] = WorldMap.scene_name(id)
		notices[id] = 0
	for challenge_id: StringName in Tuning.challenges:
		var def: ChallengeDef = Tuning.challenge(challenge_id)
		if def != null and notices.has(def.region_id):
			notices[def.region_id] = int(notices[def.region_id]) + 1
	return AuditLedger.lines(data, Tuning.loot.apply_to(), names, notices)


## Campfire ids Travel offers: discovered ones known to the world map.
func travel_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	var gs: Node = _game_state()
	if gs == null:
		return out
	for id: StringName in gs.data.campfires_discovered:
		if WorldMap.has_campfire(id):
			out.append(id)
	return out


func move(step: int) -> void:
	var count: int = items().size()
	selected = posmod(selected + step, count)
	_render()


func select(index: int) -> void:
	selected = clampi(index, 0, items().size() - 1)
	_render()


## Selects the row with this text (tests). False if there is none.
func select_item(text: String) -> bool:
	var i: int = items().find(text)
	if i < 0:
		return false
	select(i)
	return true


## Interact on the selected row.
func choose() -> void:
	var text: String = items()[selected]
	match page:
		Page.MAIN:
			match text:
				"Rest":
					close()
					campfire.rest(player)
				"Audit Ledger":
					_go(Page.LEDGER)
				"Travel":
					_travel_ids = travel_ids()
					_go(Page.TRAVEL)
		Page.LEDGER:
			_go(Page.MAIN)
		Page.TRAVEL:
			if text == BACK:
				_go(Page.MAIN)
				return
			var id: StringName = _travel_ids[selected]
			if id == campfire.campfire_id:
				return
			close()
			var region: Region = Region.of(campfire)
			if region != null:
				region.travel_to(id)


## Dash / ui_cancel: back to the main page, or close from it.
func back() -> void:
	if page == Page.MAIN:
		close()
	else:
		_go(Page.MAIN)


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


func _go(p_page: Page) -> void:
	page = p_page
	selected = 0
	_render()


func _game_state() -> Node:
	var region: Region = Region.of(campfire) if campfire != null else null
	if region != null and region.game_state != null:
		return region.game_state
	return get_node_or_null(^"/root/GameState") if is_inside_tree() else null


func _render() -> void:
	if _title == null:
		return
	match page:
		Page.LEDGER:
			_title.text = "Audit Ledger"
		Page.TRAVEL:
			_title.text = "Travel"
		_:
			_title.text = campfire.display_name() if campfire != null else "Campfire"
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for line: String in info_lines():
		var info := Label.new()
		info.text = line
		info.modulate = Color(0.85, 0.85, 0.8)
		_lines.add_child(info)
	var rows: Array[String] = items()
	for i: int in rows.size():
		var row := Label.new()
		row.text = ("> " if i == selected else "   ") + rows[i]
		if i == selected:
			row.modulate = Color(1.0, 0.85, 0.4)
		_lines.add_child(row)
