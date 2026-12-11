class_name ForeclosureGrid
extends RefCounted
## The FORECLOSED floor patches of the Tax Collector's phase 3 (Slice 3 plan
## section 4.11), pure: every stamp slam stamps a [member patch_tiles] x
## [member patch_tiles] tile patch around where it landed; a player standing
## on one takes [member TaxCollectorStats.patch_dps]. Patches never cover
## more than [member max_fraction] of the arena floor: a patch that would
## go past it is not stamped at all. Overlapping patches count each tile
## once. Everything vanishes on [method clear] (a wipe, or his death).
##
## The floor is a set of walkable tiles (tile coordinates); a patch only
## covers floor tiles, so walls and gears never count.

var tile_size: float = 32.0
var patch_tiles: int = 2
var max_fraction: float = 0.4

## Walkable tiles (Vector2i -> true).
var _floor: Dictionary = {}
## Foreclosed tiles (Vector2i -> true), all on the floor.
var _cells: Dictionary = {}


func _init(floor_cells: Array[Vector2i] = [], p_tile_size: float = 32.0,
		p_patch_tiles: int = 2, p_max_fraction: float = 0.4) -> void:
	for c: Vector2i in floor_cells:
		_floor[c] = true
	tile_size = p_tile_size
	patch_tiles = p_patch_tiles
	max_fraction = p_max_fraction


## Copies the live patch size and cap from [param stats] (patches already
## stamped stay as they are).
func configure(stats: TaxCollectorStats) -> void:
	patch_tiles = stats.patch_tiles
	max_fraction = stats.patch_max_fraction


func floor_count() -> int:
	return _floor.size()


## Foreclosed tiles now.
func covered_count() -> int:
	return _cells.size()


## Foreclosed share of the floor (0 to 1).
func covered_fraction() -> float:
	return float(_cells.size()) / float(_floor.size()) if not _floor.is_empty() else 0.0


## The most tiles patches may cover: [member max_fraction] of the floor.
func cap() -> int:
	return int(floor(max_fraction * float(_floor.size()) + 0.000001))


## The tile under [param world_pos].
func cell_at(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / tile_size), floori(world_pos.y / tile_size))


## The floor tiles a patch stamped at [param world_pos] would cover: the
## [member patch_tiles] square whose centre is the tile corner nearest the
## point (so a 2 x 2 patch is centred on the slam), walls left out.
func patch_cells(world_pos: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n: int = maxi(patch_tiles, 1)
	var half: float = float(n) * 0.5
	var top_left := Vector2i(roundi(world_pos.x / tile_size - half),
		roundi(world_pos.y / tile_size - half))
	for y: int in n:
		for x: int in n:
			var c := top_left + Vector2i(x, y)
			if _floor.has(c):
				out.append(c)
	return out


## Stamps a patch at [param world_pos]. False (nothing stamped) when it
## would cover no floor, nothing new, or more than [method cap] in all.
func stamp(world_pos: Vector2) -> bool:
	var new_cells: Array[Vector2i] = []
	for c: Vector2i in patch_cells(world_pos):
		if not _cells.has(c):
			new_cells.append(c)
	if new_cells.is_empty():
		return false
	if _cells.size() + new_cells.size() > cap():
		return false
	for c: Vector2i in new_cells:
		_cells[c] = true
	return true


func is_foreclosed(world_pos: Vector2) -> bool:
	return _cells.has(cell_at(world_pos))


## Every foreclosed tile (for drawing).
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in _cells:
		out.append(c as Vector2i)
	return out


## Every patch gone (a wipe, or his death).
func clear() -> void:
	_cells.clear()
