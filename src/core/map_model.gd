class_name MapModel
extends RefCounted
## What a region's map shows (Slice 3 plan section 4.10). Pure (nothing from
## the scene tree): [method Region.map_model] fills it from the scene and the
## save, the map UI only draws it.
##
## - **Districts** (greybox rects): a visited district shows its name, an
##   unvisited one is greyed and reads [constant UNSURVEYED]. [member visited]
##   is the save's own array ([member SaveData.districts_visited], shared, not
##   copied), so [method visit] writes the save.
## - **Markers:** Campfires only once discovered, carriage stops only once
##   unlocked, shortcuts only once unlocked; the Tax Office (and any other
##   landmark) always.
## - **You are here:** [method set_here], moved every frame by the map UI.

const UNSURVEYED: String = "UNSURVEYED"
const YOU_ARE_HERE: String = "You are here"

enum Kind { CAMPFIRE, STOP, SHORTCUT, TAX_OFFICE, LANDMARK }


class DistrictInfo:
	var id: StringName = &""
	var name: String = ""
	var rect: Rect2 = Rect2()

	func _init(p_id: StringName, p_name: String, p_rect: Rect2) -> void:
		id = p_id
		name = p_name
		rect = p_rect


class Marker:
	var kind: int = Kind.LANDMARK
	var id: StringName = &""
	var text: String = ""
	var position: Vector2 = Vector2.ZERO
	## The other end of a shortcut (its bottom); [member position] is the top.
	var end: Vector2 = Vector2.ZERO
	## False while not yet discovered or unlocked: not drawn.
	var shown: bool = true

	func _init(p_kind: int, p_id: StringName, p_text: String, p_position: Vector2,
			p_shown: bool, p_end: Vector2 = Vector2.ZERO) -> void:
		kind = p_kind
		id = p_id
		text = p_text
		position = p_position
		shown = p_shown
		end = p_end


## The area the map frames (the region's whole floor), in world space.
var bounds: Rect2 = Rect2()
var title: String = ""
var districts: Array[DistrictInfo] = []
var visited: Array[StringName] = []
var here: Vector2 = Vector2.ZERO
var has_here: bool = false

var _markers: Array[Marker] = []


func _init(p_bounds: Rect2 = Rect2(), p_visited: Array[StringName] = [],
		p_title: String = "") -> void:
	bounds = p_bounds
	visited = p_visited
	title = p_title


# --- districts ---

func add_district(id: StringName, p_name: String, rect: Rect2) -> void:
	districts.append(DistrictInfo.new(id, p_name, rect))


func has_district(id: StringName) -> bool:
	return district(id) != null


func district(id: StringName) -> DistrictInfo:
	for d: DistrictInfo in districts:
		if d.id == id:
			return d
	return null


func is_visited(id: StringName) -> bool:
	return visited.has(id)


## Marks a district visited. True the first time (the caller saves then).
## Unknown districts are refused.
func visit(id: StringName) -> bool:
	if not has_district(id) or visited.has(id):
		return false
	visited.append(id)
	return true


## The district under [param point] (the first listed, if rects overlap), or
## &"" outside every district.
func district_at(point: Vector2) -> StringName:
	for d: DistrictInfo in districts:
		if d.rect.has_point(point):
			return d.id
	return &""


## What the map writes on a district: its name once visited, else
## [constant UNSURVEYED].
func district_label(id: StringName) -> String:
	var d: DistrictInfo = district(id)
	if d == null:
		return ""
	return d.name if is_visited(id) else UNSURVEYED


## Every district's label, in order.
func district_labels() -> Array[String]:
	var out: Array[String] = []
	for d: DistrictInfo in districts:
		out.append(district_label(d.id))
	return out


# --- markers ---

func add_campfire(id: StringName, text: String, at: Vector2, discovered: bool) -> Marker:
	return _add(Marker.new(Kind.CAMPFIRE, id, text, at, discovered))


func add_stop(id: StringName, text: String, at: Vector2, unlocked: bool) -> Marker:
	return _add(Marker.new(Kind.STOP, id, text, at, unlocked))


func add_shortcut(id: StringName, text: String, top: Vector2, bottom: Vector2,
		unlocked: bool) -> Marker:
	return _add(Marker.new(Kind.SHORTCUT, id, text, top, unlocked, bottom))


## The Tax Office and other landmarks: always on the map.
func add_landmark(kind: int, id: StringName, text: String, at: Vector2) -> Marker:
	return _add(Marker.new(kind, id, text, at, true))


## The markers drawn: only those shown (discovered, unlocked, or landmarks).
func markers() -> Array[Marker]:
	var out: Array[Marker] = []
	for m: Marker in _markers:
		if m.shown:
			out.append(m)
	return out


## Every marker, shown or not.
func all_markers() -> Array[Marker]:
	return _markers.duplicate()


## The shown markers of one kind.
func markers_of(kind: int) -> Array[Marker]:
	var out: Array[Marker] = []
	for m: Marker in markers():
		if m.kind == kind:
			out.append(m)
	return out


## The shown markers' ids.
func shown_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for m: Marker in markers():
		out.append(m.id)
	return out


# --- you are here ---

func set_here(at: Vector2) -> void:
	here = at
	has_here = true


# --- drawing ---

## The scale and offset that fit [member bounds] into a view of
## [param view_size], keeping its shape and centring it.
func view_scale(view_size: Vector2) -> float:
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return 1.0
	return minf(view_size.x / bounds.size.x, view_size.y / bounds.size.y)


## [param world] in the view's space (see [method view_scale]).
func to_view(world: Vector2, view_size: Vector2) -> Vector2:
	var s: float = view_scale(view_size)
	var used: Vector2 = bounds.size * s
	var offset: Vector2 = (view_size - used) * 0.5
	return offset + (world - bounds.position) * s


## [param rect] (world space) in the view's space.
func rect_to_view(rect: Rect2, view_size: Vector2) -> Rect2:
	var s: float = view_scale(view_size)
	return Rect2(to_view(rect.position, view_size), rect.size * s)


func _add(m: Marker) -> Marker:
	_markers.append(m)
	return m
