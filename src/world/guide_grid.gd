class_name GuideGrid
extends RefCounted
## Where a hero can walk in a region, for the Guide (Slice 5.5 plan section 3
## rule 6): Godot's own [AStarGrid2D] over the region's floor tiles, minus
## everything solid that stands on them: building fronts, the Toll House, the
## falls, the raised drawbridge, the shut Tax Office gate, an arena's bars.
##
## It finds the solid things itself (every body on the [code]world[/code] layer
## whose shape is on), so a new one needs no entry here. [method refresh] looks
## again and fills the grid only when one of them changed.
##
## A tile that a solid thing touches is closed as a whole and a diagonal step
## needs both tiles beside it, so a route keeps [constant CLEARANCE] from every
## wall and cuts no corner.

const TILE: int = Region.TILE
## The least room a route leaves on both sides, in px (a hero's radius is 10).
const CLEARANCE: float = 14.0
## How far from a closed tile (a hero against a wall, a person behind a desk) a
## route may still start or end, in tiles.
const REACH: int = 2
const SAMPLE: float = 8.0
const NO_CELL := Vector2i(-1, -1)

var astar := AStarGrid2D.new()
## The solid things on the floor, as they were at the last fill.
var solids: Array[Rect2] = []
## How often the grid was filled (tests).
var fills: int = 0

## Tiles in running water are closed too (the Vampire's grid).
var dry: bool = false

var _region: Region


func _init(region: Region, p_dry: bool = false) -> void:
	dry = p_dry
	_region = region
	astar.region = Rect2i(0, 0, region.cols, region.rows)
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(TILE, TILE) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()


## Looks at the solid things again. True when the grid had to be filled.
func refresh() -> bool:
	var now: Array[Rect2] = _solids_now()
	if fills > 0 and now == solids:
		return false
	solids = now
	fills += 1
	var inner := Rect2i(1, 1, _region.cols - 2, _region.rows - 2)
	astar.fill_solid_region(astar.region, true)
	if _region.walkable_rects.is_empty():
		_fill(inner, inner, false)
	for r: Rect2i in _region.walkable_rects:
		_fill(r, inner, false)
	for r: Rect2i in _region.wall_rects:
		_fill(r, inner, true)
	for c: Vector2i in _region.pillars:
		_fill(Rect2i(c, Vector2i.ONE), inner, true)
	for r: Rect2 in solids:
		var from := Vector2i((r.position / TILE).floor())
		_fill(Rect2i(from, Vector2i((r.end / TILE).ceil()) - from), inner, true)
	if dry:
		_close_water()
	return true


func _close_water() -> void:
	for area: Rect2 in RunningWater.areas(_region):
		var from := Vector2i((area.position / TILE).floor())
		var to := Vector2i((area.end / TILE).ceil())
		for y: int in range(from.y, to.y):
			for x: int in range(from.x, to.x):
				var cell := Vector2i(x, y)
				if is_open(cell) and RunningWater.depth(_region, astar.get_point_position(cell)) > -CLEARANCE:
					astar.set_point_solid(cell, true)


func cell_of(at: Vector2) -> Vector2i:
	return Vector2i((at / TILE).floor())


func is_open(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## The way on foot from [param from] to [param to], tile by tile; empty when
## there is none.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a: Vector2i = _way_onto(from)
	var b: Vector2i = _way_onto(to)
	if a == NO_CELL or b == NO_CELL:
		return out
	# Looked for from the goal's end: what is shut off (the gaol, the Tax Office)
	# is far smaller than the city, so "no way" is found quickly.
	var way: PackedVector2Array = astar.get_point_path(b, a)
	if way.is_empty():
		return out
	way.reverse()
	out.append(from)
	out.append_array(way)
	out.append(to)
	return out


static func length_of(way: PackedVector2Array) -> float:
	var out: float = 0.0
	for i: int in range(1, way.size()):
		out += way[i - 1].distance_to(way[i])
	return out


## The first [param longest] px of [param way].
static func cut(way: PackedVector2Array, longest: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left: float = longest
	for i: int in way.size():
		if i > 0:
			var step: float = way[i - 1].distance_to(way[i])
			if step > left:
				out.append(way[i - 1].move_toward(way[i], left))
				return out
			left -= step
		out.append(way[i])
	return out


## [param way] without the steps of the tiles: straight wherever there is room
## for it on both sides.
func straighten(way: PackedVector2Array) -> PackedVector2Array:
	if way.size() < 3:
		return way
	var out := PackedVector2Array([way[0]])
	var anchor: int = 0
	for i: int in range(2, way.size()):
		if not _has_room(way[anchor], way[i]):
			anchor = i - 1
			out.append(way[anchor])
	out.append(way[way.size() - 1])
	return out


## The open tile a route starts or ends on for something standing at
## [param at]: its own, or the nearest one it can be reached from in a straight
## line.
func _way_onto(at: Vector2) -> Vector2i:
	var home: Vector2i = cell_of(at)
	if is_open(home):
		return home
	var best: Vector2i = NO_CELL
	var best_dist: float = INF
	for y: int in range(home.y - REACH, home.y + REACH + 1):
		for x: int in range(home.x - REACH, home.x + REACH + 1):
			var cell := Vector2i(x, y)
			if not is_open(cell):
				continue
			var centre: Vector2 = astar.get_point_position(cell)
			var dist: float = at.distance_squared_to(centre)
			if dist < best_dist and _nothing_between(at, centre):
				best = cell
				best_dist = dist
	return best


## True when the straight line from [param a] to [param b] meets no wall tile
## and no solid thing (exactly, not by whole tiles).
func _nothing_between(a: Vector2, b: Vector2) -> bool:
	var steps: int = maxi(ceili(a.distance_to(b) / 4.0), 1)
	for i: int in steps + 1:
		var at: Vector2 = a.lerp(b, float(i) / float(steps))
		if not _region.is_floor(cell_of(at)):
			return false
		for r: Rect2 in solids:
			if r.has_point(at):
				return false
	return true


func _has_room(a: Vector2, b: Vector2) -> bool:
	var side: Vector2 = a.direction_to(b).orthogonal() * CLEARANCE
	var steps: int = maxi(ceili(a.distance_to(b) / SAMPLE), 1)
	for i: int in steps + 1:
		var at: Vector2 = a.lerp(b, float(i) / float(steps))
		if not is_open(cell_of(at + side)) or not is_open(cell_of(at - side)):
			return false
	return true


func _fill(r: Rect2i, inner: Rect2i, solid: bool) -> void:
	var clipped: Rect2i = r.intersection(inner)
	if clipped.has_area():
		astar.fill_solid_region(clipped, solid)


## The ground every solid thing takes now, in the world.
func _solids_now() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: Node in _region.find_children("*", "StaticBody2D", true, false):
		var body: StaticBody2D = node as StaticBody2D
		# A body that does not process ([PhaseOnly]) is out of physics too.
		if body.collision_layer & (CollisionLayers.WORLD | CollisionLayers.LOW_RAIL) == 0 or not body.can_process():
			continue
		for child: Node in body.get_children():
			var shape: CollisionShape2D = child as CollisionShape2D
			if shape != null and shape.shape != null and not shape.disabled:
				out.append(shape.global_transform * shape.shape.get_rect())
	return out
