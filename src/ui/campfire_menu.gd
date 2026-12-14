class_name CampfireMenu
extends PanelContainer
## One player's Campfire menu: Rest, Party, Map, Ledger. Slice 2 plan
## section 4.1, Slice 3 plan section 4.1 (Travel moved to the carriages;
## Party added; the Ledger has two pages, the Audit Ledger and the Errands,
## section 4.8). Lives in that player's HUD layer (2P-readiness) and holds
## the player still while open ([member Player.modal]).
##
## Input: move up/down selects, Interact chooses, Dash or ui_cancel goes back
## (or closes on the main page). Tests call [method move], [method choose]
## and [method back] directly.
##
## The Party page lists the roster. Interact presses the selected hero
## ([method RosterState.press]); Dash or ui_cancel confirms the party and
## goes back to the main page, or refuses (and says why) when no hero in it
## can fight. The new party takes effect on confirm: nothing heals and the
## first hero is active. Each player edits their own party.
##
## Rest (Slice 4 section 2) opens the "Wake at" page: the current phase
## first, then the other, so Interact twice is a normal rest; choosing a row
## rests and wakes in that phase. Back returns to the main page.
##
## The Ledger opens on its Audit Ledger page; a row turns to the Errands page
## (one line per active quest and its current step, then the key items held)
## and back, and another (Slice 4 chunk 2) to the Receipts page (the Lost
## Receipts found, in all and per district; [ReceiptSet]) and back. Back
## returns to the main page from any of them.
##
## Map (Slice 3 section 4.10) shows only where the region has a map (a
## district): it closes this menu and opens the region's [MapView], which
## comes back here when closed.

enum Page { MAIN, LEDGER, PARTY, ERRANDS, WAKE, RECEIPTS }

const MAIN_ITEMS: Array[String] = ["Rest", "Party", "Ledger"]
## The main page where the region has a map.
const MAIN_ITEMS_WITH_MAP: Array[String] = ["Rest", "Party", "Map", "Ledger"]
const MAP: String = "Map"
const BACK: String = "Back"
const AUDIT_PAGE: String = "Audit Ledger"
const ERRANDS_PAGE: String = "Errands"
## The Ledger's Lost Receipts page (Slice 4 section 4.2).
const RECEIPTS_PAGE: String = "Receipts"
## The Rest page's title (Slice 4 section 2).
const WAKE_PAGE: String = "Wake at"
const LEDGER_EMPTY: String = AuditLedger.EMPTY
const PARTY_HINT: String = "Interact: in / to front / out. Dash: done."
const PARTY_ORDER_HINT: String = "Interact: to front. Dash: done."
const PARTY_REFUSED: String = "Pick at least one hero who can fight."
const DOWN: String = " (down)"

var player: Player
var campfire: Campfire
var page: Page = Page.MAIN
var selected: int = 0

var _title: Label
var _lines: VBoxContainer
## The Party page's party being edited (null off that page).
var pending: RosterState = null
## True after a refused confirm, until the next press.
var _refused: bool = false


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
	# Centred on the screen: anchor to the middle, then offset from it. (Setting
	# position here would place the menu at absolute (-150, -110), off screen.)
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	offset_left = -150.0
	offset_right = 150.0
	offset_top = -110.0
	offset_bottom = -110.0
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
		Page.PARTY:
			var out: Array[String] = []
			for id: StringName in pending.recruited:
				out.append(party_row(id))
			return out
		Page.LEDGER:
			return [ERRANDS_PAGE, RECEIPTS_PAGE, BACK]
		Page.ERRANDS, Page.RECEIPTS:
			return [AUDIT_PAGE, BACK]
		Page.WAKE:
			var rows: Array[String] = []
			for p: StringName in DayPhase.wake_options(current_phase()):
				rows.append(DayPhase.label(p))
			return rows
	return MAIN_ITEMS_WITH_MAP.duplicate() if has_map() else MAIN_ITEMS.duplicate()


## True where the region has a map (the Map row shows).
func has_map() -> bool:
	var region: Region = Region.of(campfire) if campfire != null else null
	return region != null and region.has_map()


## Closes this menu and opens the region's map on this player; the map comes
## back to this Campfire's menu when closed. Returns the map (null without
## one).
func open_map() -> MapView:
	if not has_map():
		return null
	var region: Region = Region.of(campfire)
	var who: Player = player
	var fire: Campfire = campfire
	close()
	return MapView.open_for(who, region, fire)


## Read-only text lines of the current page: on the ledger, one block per
## region the save has visited (name, phase, Auditor, Audit Notices
## approved), never the kill count. Slice 2 plan section 4.4.
func info_lines() -> Array[String]:
	if page == Page.PARTY:
		var hint: String = PARTY_ORDER_HINT if pending.order_only() else PARTY_HINT
		return [PARTY_REFUSED if _refused else hint]
	if page == Page.ERRANDS:
		var g: Node = _game_state()
		if g == null or not g.has_method(&"errand_lines"):
			return [QuestRules.NO_ERRANDS]
		var lines: Array[String] = g.call(&"errand_lines")
		return lines
	if page == Page.RECEIPTS:
		return receipt_lines()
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


## The Receipts page: the live save's Lost Receipts ([ReceiptSet]), or an
## empty set without a game.
func receipt_lines() -> Array[String]:
	var g: Node = _game_state()
	var receipts: ReceiptSet = g.call(&"receipts") as ReceiptSet \
			if g != null and g.has_method(&"receipts") else ReceiptSet.new(Tuning.caches)
	return receipts.ledger_lines()


## One Party page row: the hero's place in the party ("1", "2" or blank),
## name, and "(down)" at 0 HP.
func party_row(id: StringName) -> String:
	var place: int = pending.party.find(id)
	var mark: String = "[%d] " % (place + 1) if place >= 0 else "[ ] "
	var down: String = DOWN if player != null and player.down_heroes().has(id) else ""
	return mark + hero_name(id) + down


static func hero_name(id: StringName) -> String:
	return String(id).capitalize()


## Opens the Party page with this player's current party and the roster.
func open_party_page() -> void:
	var roster: Array[StringName] = player.party_ids()
	var gs: Node = _game_state()
	if gs != null:
		roster = gs.data.roster
	pending = RosterState.new(roster, player.party_ids())
	_refused = false
	_go(Page.PARTY)


## Party page, Dash: applies the edited party and goes back to the main page.
## False (the page stays open) when no hero in it can fight.
func confirm_party() -> bool:
	if not pending.can_confirm(player.down_heroes()):
		_refused = true
		_render()
		return false
	var ids: Array[StringName] = pending.party.duplicate()
	player.change_party(ids)
	var gs: Node = _game_state()
	if gs != null:
		gs.set_party(player.player_index, ids)
	pending = null
	_go(Page.MAIN)
	return true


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
					_go(Page.WAKE)
				"Party":
					open_party_page()
				"Map":
					open_map()
				"Ledger":
					_go(Page.LEDGER)
		Page.LEDGER:
			match text:
				ERRANDS_PAGE:
					_go(Page.ERRANDS)
				RECEIPTS_PAGE:
					_go(Page.RECEIPTS)
				_:
					_go(Page.MAIN)
		Page.ERRANDS, Page.RECEIPTS:
			_go(Page.LEDGER if text == AUDIT_PAGE else Page.MAIN)
		Page.WAKE:
			rest(DayPhase.from_label(text))
		Page.PARTY:
			_refused = false
			pending.press(pending.recruited[selected])
			_render()


## Closes the menu and rests at this Campfire, waking in [param wake].
func rest(wake: StringName) -> void:
	var fire: Campfire = campfire
	var who: Player = player
	close()
	fire.rest(who, wake)


## The phase now (the save's; day without a game).
func current_phase() -> StringName:
	var region: Region = Region.of(campfire) if campfire != null else null
	if region != null:
		return region.phase()
	var gs: Node = _game_state()
	return gs.data.time_phase if gs != null else DayPhase.DAY


## Dash / ui_cancel: back to the main page, or close from it. On the Party
## page it confirms the party first (and stays if that is refused).
func back() -> void:
	match page:
		Page.MAIN:
			close()
		Page.PARTY:
			confirm_party()
		_:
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
			_title.text = AUDIT_PAGE
		Page.ERRANDS:
			_title.text = ERRANDS_PAGE
		Page.RECEIPTS:
			_title.text = ReceiptSet.SET_NAME
		Page.PARTY:
			_title.text = "Party"
		Page.WAKE:
			_title.text = WAKE_PAGE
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
