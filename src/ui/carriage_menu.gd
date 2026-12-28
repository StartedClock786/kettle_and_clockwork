class_name CarriageMenu
extends Control
## One player's travel menu at a carriage stop (Slice 3 plan section 4.9):
## a tab per region with an unlocked stop, that region's stops on the left
## (highest on top, the current one marked "(here)"), a picture of the selected
## stop on the right, and camp at the foot of every page. It opens on the
## region you are in; at camp, on the first one. Lives in that player's HUD
## (2P-readiness) and holds the player still while open, like the Campfire menu.
##
## Input: move left/right turns to another region's page, move up/down selects
## a stop on the page, Interact picks it, Dash or ui_cancel closes. Picking
## "(here)" does nothing; picking another stop closes the menu and the region
## sends the whole party there ([method Region.travel_by_carriage]): HP
## carries, nothing rests, the respawn point stays. Tests call [method move],
## [method turn_page], [method choose] and [method back] directly.
##
## Pictures are [code]assets/travel/stop_<stop id>.png[/code] and
## [code]region_<scene id>.png[/code] (tools/travel/make_travel_art.py). A stop
## or region without one still works: its name or first letter shows instead.

const TITLE: String = "Where to?"
const HINT: String = "Interact: go      Dash: stay      Up / Down: stop"
## Added when there is more than one page.
const PAGES_HINT: String = "      Left / Right: region"
const NO_STOPS: String = "Talk to a coachman and his stop is listed here."
const ART: String = "res://assets/travel/%s_%s.png"
const FONT: Font = preload("res://assets/fonts/libre_caslon_text.woff2")

# Everything is laid out on this and centred in the HUD.
const CANVAS: Vector2 = Vector2(960, 540)
const HEAD_H: float = 66.0
const FOOT_Y: float = 490.0
const PANEL: Rect2 = Rect2(172, 70, 616, 414)
const PAGE: Rect2 = Rect2(186, 152, 588, 322)
const TAB: float = 34.0
const TAB_STEP: float = 42.0
const TABS_X: float = 220.0
const LIST_X: float = 212.0
const LIST_W: float = 216.0
const LIST_Y: float = 172.0
const ROW_H: float = 32.0
const CAMP_Y: float = 430.0
const PICTURE: Rect2 = Rect2(452, 176, 298, 188)
## Seconds a newly selected stop's picture takes to fade in.
const FADE_TIME: float = 0.18

const COLOR_BRASS := Color(0.76, 0.58, 0.3)
const COLOR_TITLE := Color(0.93, 0.84, 0.62)
const COLOR_TEXT := Color(0.86, 0.83, 0.77)
const COLOR_HERE := Color(0.56, 0.54, 0.5)
const COLOR_SELECTED := Color(1.0, 0.95, 0.84)
const COLOR_GLOW := Color(0.8, 0.38, 0.12)

var player: Player
var stop: CarriageStop
## Every region's rows (each a heading, then its stops), built when the menu
## opens.
var rows: Array[CarriageNet.Row] = []
## Index into [member rows] of the selected stop row.
var selected: int = 0
## Index into [member rows] of the heading of the page shown.
var page: int = -1

## File name -> Texture2D, or null where there is none.
var _art: Dictionary = {}
## The stop whose picture shows, the one it fades from, and how far (0 to 1).
var _pictured: StringName = &""
var _fading_from: StringName = &""
var _fade: float = 1.0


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
	menu._open_page()
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(menu)
	p_player.open_modal(menu)
	return menu


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id: StringName in stop.network().stops:
		_load_art("stop", id)
		_load_art("region", stop.network().region_of(id))
	if selected_row() != null:
		_pictured = selected_row().stop_id


func _process(delta: float) -> void:
	if _fade < 1.0:
		_fade = minf(_fade + delta / FADE_TIME, 1.0)
		queue_redraw()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


## The stop rows' texts on every page, in order ("Camp", "Lab West (here)", ...).
func items() -> Array[String]:
	var out: Array[String] = []
	for r: CarriageNet.Row in rows:
		if not r.header:
			out.append(r.text)
	return out


## The stop rows' texts on the page shown (camp last).
func page_items() -> Array[String]:
	var out: Array[String] = []
	for i: int in _page_stops():
		out.append(rows[i].text)
	return out


## The heading of the page shown.
func page_heading() -> String:
	return rows[page].text if page >= 0 else ""


## The region headings, in order.
func headings() -> Array[String]:
	var out: Array[String] = []
	for r: CarriageNet.Row in rows:
		if r.header:
			out.append(r.text)
	return out


func selected_row() -> CarriageNet.Row:
	return rows[selected] if selected >= 0 and selected < rows.size() else null


## Moves the selection [param step] stops on this page (wrapping).
func move(step: int) -> void:
	var on_page: Array[int] = _page_stops()
	if on_page.is_empty():
		return
	_select(on_page[posmod(maxi(on_page.find(selected), 0) + step, on_page.size())])


## Turns [param step] region pages (wrapping).
func turn_page(step: int) -> void:
	var all: Array[int] = pages()
	if all.size() < 2:
		return
	page = all[posmod(all.find(page) + step, all.size())]
	_select(_first_on_page())


## Selects the stop row with this text, turning to its page (tests). False if
## there is none.
func select_item(text: String) -> bool:
	for i: int in rows.size():
		if not rows[i].header and rows[i].text == text:
			if rows[i].stop_id != WorldMap.CAMP_STOP:
				page = _heading_of(i)
			_select(i)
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
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_left")):
		turn_page(-1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "move_right")):
		turn_page(1)
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "interact")):
		choose()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "dash")) \
			or Input.is_action_just_pressed(&"ui_cancel"):
		back()


## The heading rows' indices, one per page. Camp has a page of its own only
## while no other stop is unlocked; otherwise it is at the foot of every page.
func pages() -> Array[int]:
	var out: Array[int] = []
	var camp: int = _camp_row()
	for i: int in rows.size():
		if rows[i].header and i + 1 != camp:
			out.append(i)
	if out.is_empty() and camp > 0:
		out.append(camp - 1)
	return out


func _camp_row() -> int:
	for i: int in rows.size():
		if rows[i].stop_id == WorldMap.CAMP_STOP:
			return i
	return -1


## The heading row above row [param index].
func _heading_of(index: int) -> int:
	var i: int = index
	while i >= 0 and not rows[i].header:
		i -= 1
	return i


## The page's stop rows: its region's, then camp.
func _page_stops() -> Array[int]:
	var out: Array[int] = _region_stops()
	if _camp_row() >= 0:
		out.append(_camp_row())
	return out


## The page's own region's stop rows, without camp.
func _region_stops() -> Array[int]:
	var out: Array[int] = []
	if page < 0:
		return out
	var i: int = page + 1
	while i < rows.size() and not rows[i].header:
		if rows[i].stop_id != WorldMap.CAMP_STOP:
			out.append(i)
		i += 1
	return out


## Where the selection starts on a page: the stop you are at, or the top one.
func _first_on_page() -> int:
	var on_page: Array[int] = _region_stops()
	for i: int in on_page:
		if rows[i].here:
			return i
	return on_page[0] if not on_page.is_empty() else _camp_row()


## The page the menu opens on: your region's; at camp, the first.
func _open_page() -> void:
	var all: Array[int] = pages()
	page = all[0] if not all.is_empty() else -1
	for i: int in rows.size():
		if rows[i].here and all.has(_heading_of(i)):
			page = _heading_of(i)
	selected = _first_on_page()


func _select(index: int) -> void:
	selected = index
	var row: CarriageNet.Row = selected_row()
	if row != null and row.stop_id != _pictured:
		_fading_from = _pictured
		_pictured = row.stop_id
		_fade = 0.0
	queue_redraw()


# --- drawing ---

func _load_art(kind: String, id: StringName) -> void:
	var path: String = ART % [kind, id]
	if not _art.has(path):
		_art[path] = load(path) if ResourceLoader.exists(path, "Texture2D") else null


func _texture(kind: String, id: StringName) -> Texture2D:
	return _art.get(ART % [kind, id]) as Texture2D


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.55))
	var at: Vector2 = ((size - CANVAS) * 0.5).floor()
	# The bands reach the screen's sides however wide it is.
	draw_set_transform(Vector2(0, at.y))
	_band(0.0, HEAD_H, HEAD_H - 5.0)
	_band(FOOT_Y, CANVAS.y - FOOT_Y, FOOT_Y + 5.0)
	draw_set_transform(at)
	_wheel(Vector2(200, 31), 16.0)
	_text(Vector2(228, 39), TITLE, 22, COLOR_TITLE)
	_text(Vector2(LIST_X, 521), HINT + (PAGES_HINT if pages().size() > 1 else ""), 13, COLOR_TEXT)
	if page < 0:
		return
	_plate(PANEL, Color(0.075, 0.07, 0.08, 0.95), Color(0.045, 0.042, 0.05, 0.95))
	_text(Vector2(TABS_X, 93), page_heading(), 18, COLOR_TITLE)
	_rule(102.0, PANEL.position.x + 14.0, PANEL.end.x - 14.0)
	_plate(PAGE, Color(0.125, 0.115, 0.125), Color(0.06, 0.056, 0.066))
	_draw_tabs()
	_frame(PAGE.grow(-7.0))
	var y: float = LIST_Y
	for i: int in _region_stops():
		_draw_row(i, y)
		y += ROW_H
	if _region_stops().is_empty():
		draw_multiline_string(FONT, Vector2(LIST_X, LIST_Y + 22), NO_STOPS,
			HORIZONTAL_ALIGNMENT_LEFT, LIST_W, 13, -1, COLOR_HERE)
	if _camp_row() >= 0:
		_draw_row(_camp_row(), CAMP_Y)
	_draw_picture()


func _draw_tabs() -> void:
	var all: Array[int] = pages()
	var x: float = TABS_X
	for i: int in all:
		var on: bool = i == page
		var box := Rect2(x, 114, TAB, TAB)
		if on:
			box = Rect2(x - 4, 107, TAB + 8, TAB + 14)
		_plate(box, Color(0.2, 0.22, 0.29) if on else Color(0.11, 0.115, 0.14),
			Color(0.11, 0.12, 0.17) if on else Color(0.07, 0.07, 0.09))
		draw_rect(box, COLOR_BRASS if on else COLOR_BRASS.darkened(0.5), false, 1.0)
		var tint := Color.WHITE if on else Color(0.5, 0.5, 0.52)
		var region: StringName = stop.network().region_of(rows[i + 1].stop_id)
		var icon := Rect2(box.get_center() - Vector2.ONE * (box.size.x * 0.5 - 4), Vector2.ONE * (box.size.x - 8))
		if _texture("region", region) != null:
			draw_texture_rect(_texture("region", region), icon, false, tint)
		else:
			draw_string(FONT, Vector2(box.position.x, box.get_center().y + 8), rows[i].text.left(1),
				HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 22, COLOR_BRASS * tint)
		x += TAB_STEP
	if all.size() > 1:
		_arrow(Vector2(TABS_X - 17, 131), -1.0)
		_arrow(Vector2(x + 9, 131), 1.0)


func _draw_row(index: int, y: float) -> void:
	var row: CarriageNet.Row = rows[index]
	var color: Color = COLOR_HERE if row.here else COLOR_TEXT
	if index == selected:
		color = COLOR_SELECTED
		# Dimmer on the stop you are at: there is nothing to pick there.
		var glow := Color(COLOR_GLOW, 0.4 if row.here else 0.95)
		_fade_bar(LIST_X - 12.0, LIST_X + LIST_W * 0.3, y + 2.0, ROW_H - 5.0, Color(glow, 0.0), glow)
		_fade_bar(LIST_X + LIST_W * 0.3, LIST_X + LIST_W, y + 2.0, ROW_H - 5.0, glow, Color(glow, 0.0))
	_text(Vector2(LIST_X, y + 21), row.text, 15, color)
	_fade_bar(LIST_X, LIST_X + LIST_W, y + ROW_H - 3.0, 1.0, Color(0.7, 0.67, 0.6, 0.75),
		Color(0.7, 0.67, 0.6, 0.0))


func _draw_picture() -> void:
	draw_rect(PICTURE.grow(4.0), Color(0.02, 0.02, 0.025))
	if _fade < 1.0:
		_draw_view(_fading_from, 1.0)
	_draw_view(_pictured, _fade)
	draw_rect(PICTURE.grow(1.0), COLOR_BRASS, false, 1.0)
	draw_rect(PICTURE.grow(4.0), COLOR_BRASS.darkened(0.45), false, 1.0)


func _draw_view(id: StringName, alpha: float) -> void:
	if _texture("stop", id) != null:
		draw_texture_rect(_texture("stop", id), PICTURE, false, Color(1, 1, 1, alpha))
		return
	draw_rect(PICTURE, Color(0.1, 0.1, 0.12, alpha))
	draw_string(FONT, Vector2(PICTURE.position.x, PICTURE.get_center().y + 6), stop.network().name_of(id),
		HORIZONTAL_ALIGNMENT_CENTER, PICTURE.size.x, 18, Color(COLOR_BRASS, alpha))


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(FONT, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.7))
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## A dark strip across the whole screen with a brass line at [param line_y].
func _band(y: float, height: float, line_y: float) -> void:
	draw_rect(Rect2(0, y, size.x, height), Color(0.03, 0.03, 0.035, 0.9))
	_rule(line_y, 0.0, size.x)


## A box shaded from top to bottom.
func _plate(box: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y)]), PackedColorArray([top, top, bottom, bottom]))


## A bar shaded from left to right.
func _fade_bar(from_x: float, to_x: float, y: float, height: float, left: Color, right: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(from_x, y), Vector2(to_x, y), Vector2(to_x, y + height),
		Vector2(from_x, y + height)]), PackedColorArray([left, right, right, left]))


## A brass line that fades out at both ends.
func _rule(y: float, from_x: float, to_x: float) -> void:
	var clear := Color(COLOR_BRASS, 0.0)
	var mid: float = (from_x + to_x) * 0.5
	_fade_bar(from_x, mid, y, 1.0, clear, COLOR_BRASS)
	_fade_bar(mid, to_x, y, 1.0, COLOR_BRASS, clear)


## The page's border: a thin brass line, a riveted plate at each corner.
func _frame(box: Rect2) -> void:
	draw_rect(box, Color(COLOR_BRASS, 0.35), false, 1.0)
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		var c: Vector2 = box.position + box.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2.0
		draw_line(c, c + Vector2(26 * inward.x, 0), COLOR_BRASS, 2.0)
		draw_line(c, c + Vector2(0, 26 * inward.y), COLOR_BRASS, 2.0)
		draw_circle(c + inward * 8.0, 2.5, COLOR_BRASS, true, -1.0, true)


## A coach wheel.
func _wheel(c: Vector2, radius: float) -> void:
	draw_arc(c, radius, 0.0, TAU, 40, COLOR_BRASS, 3.0, true)
	draw_arc(c, radius - 4.5, 0.0, TAU, 32, COLOR_BRASS.darkened(0.3), 1.0, true)
	for i: int in 8:
		draw_line(c, c + Vector2.from_angle(i * TAU / 8.0) * radius, COLOR_BRASS, 1.5, true)
	draw_circle(c, 4.0, COLOR_BRASS, true, -1.0, true)


func _arrow(c: Vector2, way: float) -> void:
	for dx: float in [-3.0, 3.0]:
		draw_polyline(PackedVector2Array([c + Vector2(dx - 3.0 * way, -6), c + Vector2(dx + 3.0 * way, 0),
			c + Vector2(dx - 3.0 * way, 6)]), COLOR_BRASS, 1.5, true)
