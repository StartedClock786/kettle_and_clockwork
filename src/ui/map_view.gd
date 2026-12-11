class_name MapView
extends Control
## One player's region map (Slice 3 plan section 4.10), opened from the
## Campfire menu's Map row or a carriage stop's map post, never from the HUD.
## Draws a [MapModel] built by [method Region.map_model] when it opens:
## district rects (visited ones named, the rest greyed "UNSURVEYED"),
## discovered Campfires, unlocked carriage stops and shortcuts, the Tax
## Office, and a you-are-here marker that follows the player every frame.
##
## Lives in that player's HUD (2P-readiness) and holds the player still while
## open, like the other menus. Interact, Dash or ui_cancel closes it; opened
## from a Campfire, it goes back to that Campfire's menu. Tests call
## [method back] and [method close] directly.

const SIZE: Vector2 = Vector2(620, 420)
const HINT: String = "Dash: close"
const MARGIN: float = 16.0
const TOP: float = 34.0
const BOTTOM: float = 26.0

const BG: Color = Color(0.09, 0.09, 0.11, 0.94)
const PAPER: Color = Color(0.86, 0.8, 0.64)
const INK: Color = Color(0.25, 0.18, 0.1)
const VISITED: Color = Color(0.7, 0.6, 0.38, 0.55)
const UNVISITED: Color = Color(0.45, 0.45, 0.45, 0.55)
const CAMPFIRE_COLOR: Color = Color(1.0, 0.55, 0.15)
const STOP_COLOR: Color = Color(0.35, 0.22, 0.12)
const SHORTCUT_COLOR: Color = Color(0.3, 0.3, 0.55)
const TAX_COLOR: Color = Color(0.75, 0.15, 0.12)
const HERE_COLOR: Color = Color(0.95, 0.2, 0.6)

var player: Player
var region: Region
## The Campfire it was opened from (Dash returns to its menu), or null.
var campfire: Campfire
var model: MapModel


## Opens [param p_region]'s map for [param p_player] in that player's HUD (or
## under the player without one). [param from_campfire] is the Campfire
## whose menu it came from, if any. Returns the map.
static func open_for(p_player: Player, p_region: Region,
		from_campfire: Campfire = null) -> MapView:
	if p_player.has_modal():
		p_player.modal.call(&"close")
	var view := MapView.new()
	view.name = "MapView"
	view.player = p_player
	view.region = p_region
	view.campfire = from_campfire
	view.model = p_region.map_model()
	var parent: Node = p_player.get_node_or_null(^"HUD")
	if parent == null:
		parent = p_player
	parent.add_child(view)
	p_player.open_modal(view)
	return view


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = -SIZE.y * 0.5
	offset_bottom = SIZE.y * 0.5
	refresh()


func is_open() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


## Moves the you-are-here marker to the player and redraws.
func refresh() -> void:
	if model != null and player != null and is_instance_valid(player):
		model.set_here(player.global_position)
	queue_redraw()


## Where the you-are-here marker is (world space).
func you_are_here() -> Vector2:
	return model.here


func _process(_delta: float) -> void:
	refresh()


## Interact, Dash or ui_cancel: closes, and returns to the Campfire menu it
## came from.
func back() -> void:
	var fire: Campfire = campfire
	var who: Player = player
	close()
	if fire != null and is_instance_valid(fire) and who != null and is_instance_valid(who):
		CampfireMenu.open_for(who, fire)


func close() -> void:
	if player != null and is_instance_valid(player):
		player.close_modal(self)
	if is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


## Called by the player every physics tick while the map is open.
func handle_input(prefix: String) -> void:
	if Input.is_action_just_pressed(InputSetup.action(prefix, "interact")) \
			or Input.is_action_just_pressed(InputSetup.action(prefix, "dash")) \
			or Input.is_action_just_pressed(&"ui_cancel"):
		back()


## The area inside the frame where the region is drawn (local space).
func map_area() -> Rect2:
	return Rect2(MARGIN, TOP, SIZE.x - MARGIN * 2.0, SIZE.y - TOP - BOTTOM)


func _to_area(world: Vector2) -> Vector2:
	var area: Rect2 = map_area()
	return area.position + model.to_view(world, area.size)


func _draw() -> void:
	if model == null:
		return
	var font: Font = ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, SIZE), BG)
	draw_string(font, Vector2(MARGIN, 22), model.title, HORIZONTAL_ALIGNMENT_LEFT,
		-1, 16, Color(0.95, 0.85, 0.4))
	draw_string(font, Vector2(MARGIN, SIZE.y - 8), HINT, HORIZONTAL_ALIGNMENT_LEFT,
		-1, 11, Color(0.8, 0.8, 0.75))
	var area: Rect2 = map_area()
	var paper := Rect2(area.position + model.to_view(model.bounds.position, area.size),
		model.bounds.size * model.view_scale(area.size))
	draw_rect(paper, PAPER)
	draw_rect(paper, INK, false, 2.0)
	for d: MapModel.DistrictInfo in model.districts:
		var r: Rect2 = model.rect_to_view(d.rect, area.size)
		r.position += area.position
		var visited: bool = model.is_visited(d.id)
		draw_rect(r, VISITED if visited else UNVISITED)
		draw_rect(r, INK, false, 1.0)
		draw_string(font, Vector2(r.position.x, r.get_center().y + 4), model.district_label(d.id),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, INK if visited else Color(0.2, 0.2, 0.2))
	for m: MapModel.Marker in model.markers():
		var at: Vector2 = _to_area(m.position)
		match m.kind:
			MapModel.Kind.CAMPFIRE:
				draw_circle(at, 5.0, CAMPFIRE_COLOR)
			MapModel.Kind.STOP:
				draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 8)), STOP_COLOR)
			MapModel.Kind.SHORTCUT:
				var end: Vector2 = _to_area(m.end)
				draw_line(at, end, SHORTCUT_COLOR, 2.0)
				draw_circle(at, 3.0, SHORTCUT_COLOR)
				draw_circle(end, 3.0, SHORTCUT_COLOR)
			MapModel.Kind.TAX_OFFICE:
				draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), TAX_COLOR)
			_:
				draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), INK)
		draw_string(font, at + Vector2(-50, -8), m.text, HORIZONTAL_ALIGNMENT_CENTER,
			100, 9, INK)
	if model.has_here:
		var h: Vector2 = _to_area(model.here)
		draw_colored_polygon(PackedVector2Array([h + Vector2(0, -9), h + Vector2(7, 5),
			h + Vector2(-7, 5)]), HERE_COLOR)
		draw_string(font, h + Vector2(-50, 18), MapModel.YOU_ARE_HERE,
			HORIZONTAL_ALIGNMENT_CENTER, 100, 9, HERE_COLOR)
