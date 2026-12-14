class_name CacheSpot
extends Node2D
## A hidden cache's spot (Slice 3 plan chunk 16, area doc section 10;
## Slice 4 plan section 4.2): hand-placed, at least two per district. It is a
## point of interest so the one-reason-per-screen check knows the spot is
## planned. Slice 4 chunk 2 gives it contents and opening.
##
## Day and night (Slice 4 section 4.1, chunk 1): a cache opens only in its
## phase. A night cache is shut by day (a shuttered hatch with a sleeping cat
## on it); a day cache is shut at night (the hatch is bolted). Its phase is
## the cache catalog's ([member Tuning.caches]) for a catalogued id, else
## [member phase] (the Lab's own caches).

@export var cache_id: StringName = &""
## Where it is, for whoever fills it ("behind the great falls").
@export var note: String = ""
## The phase of a cache the catalog does not know.
@export var phase: CacheDef.Phase = CacheDef.Phase.DAY

## True while the cache is shut (out of its phase), after [method apply_phase].
var shut: bool = false


func _enter_tree() -> void:
	add_to_group(&"cache_spots")
	add_to_group(&"poi")


## The cache's phase: the catalog's, else [member phase].
func cache_phase() -> CacheDef.Phase:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var catalog: CacheCatalog = tuning.get(&"caches") as CacheCatalog if tuning != null else null
	if catalog != null:
		var def: CacheDef = catalog.get_def(cache_id)
		if def != null:
			return def.phase
	return phase


## True when the cache can be opened in [param p_phase].
func is_open_in(p_phase: StringName) -> bool:
	return DayPhase.shows(DayPhase.show_of_cache(cache_phase()), p_phase)


## Shuts or opens the spot for [param p_phase] (its Region calls this).
func apply_phase(p_phase: StringName) -> void:
	var next: bool = not is_open_in(p_phase)
	if next != shut:
		shut = next
		queue_redraw()


func _draw() -> void:
	if not shut:
		return
	# Placeholder: a shuttered hatch; a night cache by day has a sleeping cat on it.
	draw_rect(Rect2(-14, -10, 28, 20), Color(0.32, 0.24, 0.16))
	for i: int in 3:
		draw_line(Vector2(-12, -6 + i * 6), Vector2(12, -6 + i * 6), Color(0.2, 0.15, 0.1), 2.0)
	if cache_phase() == CacheDef.Phase.NIGHT:
		draw_circle(Vector2(0, -14), 7.0, Color(0.55, 0.5, 0.45))
		draw_circle(Vector2(6, -18), 3.0, Color(0.55, 0.5, 0.45))
