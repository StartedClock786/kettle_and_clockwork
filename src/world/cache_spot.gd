class_name CacheSpot
extends Node2D
## A hidden cache's spot (Slice 3 plan chunk 16, area doc section 10;
## Slice 4 plan section 4.2): hand-placed, at least two per district. It is a
## point of interest so the one-reason-per-screen check knows the spot is
## planned.
##
## Day and night (Slice 4 section 4.1, chunk 1): a cache opens only in its
## phase. A night cache is shut by day (a shuttered hatch with a sleeping cat
## on it); a day cache is shut at night (the hatch is bolted). Its phase is
## the cache catalog's ([member Tuning.caches]) for a catalogued id, else
## [member phase] (the Lab's own caches).
##
## Contents and opening (Slice 4 chunk 2): Interact on its [member hatch]
## opens it through GameState ([method GameState.open_cache]): a Lost
## Receipt goes to the set ("LOST RECEIPT 7/21" world stamp), a Core into the
## wallet ("+1 CORE"). Its contents are the catalog's, else
## [member contents]. An opened cache stays open for good (saved in
## caches_opened) and draws as an empty, open box. While shut or opened the
## hatch is not an interactable, so it never takes an Interact from someone
## standing next to it.

## The stamp of a Core cache.
const CORE_STAMP: String = "+1 CORE"
## Seconds the opening stamp stays.
const STAMP_TIME: float = 1.6
## Where the stamp lands, from the spot.
const STAMP_OFFSET := Vector2(0, -48)
## How close a player must be to open it (the hatch's radius).
const HATCH_RADIUS: float = 24.0
const ART: StringName = &"cache"
## The foot of its picture, below the spot, so that the box stands on it.
const PICTURE_FOOT: float = 14.0

@export var cache_id: StringName = &""
## Where it is, for whoever fills it ("behind the great falls").
@export var note: String = ""
## The phase of a cache the catalog does not know.
@export var phase: CacheDef.Phase = CacheDef.Phase.DAY
## The contents of a cache the catalog does not know.
@export var contents: CacheDef.Contents = CacheDef.Contents.RECEIPT

## True while the cache is shut (out of its phase), after [method apply_phase].
var shut: bool = false
## Its picture; hidden while it has none, and the box is drawn by code.
var picture: ActorSprite = null
## The Area2D a player's Interact finds (made in [method _ready]).
var hatch: CacheHatch = null
## The last opening stamp (tests).
var last_stamp: WorldStamp = null
## Opened without a GameState (a scene opened on its own).
var _opened_local: bool = false


func _enter_tree() -> void:
	add_to_group(&"cache_spots")
	add_to_group(&"poi")


func _ready() -> void:
	hatch = CacheHatch.new()
	hatch.name = "Hatch"
	hatch.spot = self
	add_child(hatch)
	picture = ActorSprite.new()
	picture.name = "Picture"
	picture.position.y = PICTURE_FOOT
	picture.art_changed.connect(queue_redraw)
	add_child(picture)
	picture.set_art(ART)
	_refresh_hatch()


## The picture for its state now: a night cache has the cat on it by day.
func picture_state() -> StringName:
	if shut:
		return &"cat" if cache_phase() == CacheDef.Phase.NIGHT else &"shut"
	return &"open" if is_opened() else &"idle"


## The cache's catalog entry, or null (the Lab's own caches).
func def() -> CacheDef:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var catalog: CacheCatalog = tuning.get(&"caches") as CacheCatalog if tuning != null else null
	return catalog.get_def(cache_id) if catalog != null else null


## The cache's phase: the catalog's, else [member phase].
func cache_phase() -> CacheDef.Phase:
	var d: CacheDef = def()
	return d.phase if d != null else phase


## What it holds: the catalog's, else [member contents].
func cache_contents() -> CacheDef.Contents:
	var d: CacheDef = def()
	return d.contents if d != null else contents


## True when the cache can be opened in [param p_phase].
func is_open_in(p_phase: StringName) -> bool:
	return CacheRules.is_in_phase(cache_phase(), p_phase)


## True once opened (saved).
func is_opened() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return bool(gs.call(&"is_cache_opened", cache_id))
	return _opened_local


## True when a player's Interact would open it now.
func can_open() -> bool:
	return not shut and not is_opened() and cache_id != &""


## Shuts or opens the spot for [param p_phase] (its Region calls this).
func apply_phase(p_phase: StringName) -> void:
	var next: bool = not is_open_in(p_phase)
	if next != shut:
		shut = next
	_refresh_hatch()
	queue_redraw()


## Interact (through [member hatch]): opens the cache if it can, stamps what
## it held over it and returns the outcome.
func open_by(_player: Player) -> CacheRules.Outcome:
	if not can_open():
		return CacheRules.Outcome.REFUSED
	var outcome: CacheRules.Outcome
	var gs: Node = _game_state()
	if gs != null:
		outcome = gs.call(&"open_cache", cache_id, cache_contents(), cache_phase())
	else:
		_opened_local = true
		outcome = CacheRules.outcome_of(cache_contents())
	if outcome == CacheRules.Outcome.REFUSED:
		return outcome
	_stamp(outcome, gs)
	_refresh_hatch()
	queue_redraw()
	return outcome


func _stamp(outcome: CacheRules.Outcome, gs: Node) -> void:
	var text: String = CORE_STAMP
	if outcome == CacheRules.Outcome.RECEIPT:
		var receipt_set: ReceiptSet = gs.call(&"receipts") as ReceiptSet if gs != null \
				else ReceiptSet.new(null)
		text = receipt_set.stamp_text(cache_id)
	last_stamp = WorldStamp.create(text, global_position + STAMP_OFFSET, STAMP_TIME,
		WorldStamp.COLOR_GREEN)
	var region: Region = Region.of(self)
	var parent: Node = region if region != null else get_parent()
	if parent != null:
		parent.add_child(last_stamp)


## The hatch is an interactable only while the cache can be opened.
func _refresh_hatch() -> void:
	if hatch == null:
		return
	if can_open():
		hatch.add_to_group(&"interactables")
	else:
		hatch.remove_from_group(&"interactables")


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	if picture != null and picture.is_shown():
		picture.show_pose(picture_state(), Vector2.ZERO)
		return
	if shut:
		# Placeholder: a shuttered hatch; a night cache by day has a sleeping cat on it.
		draw_rect(Rect2(-14, -10, 28, 20), Color(0.32, 0.24, 0.16))
		for i: int in 3:
			draw_line(Vector2(-12, -6 + i * 6), Vector2(12, -6 + i * 6), Color(0.2, 0.15, 0.1), 2.0)
		if cache_phase() == CacheDef.Phase.NIGHT:
			draw_circle(Vector2(0, -14), 7.0, Color(0.55, 0.5, 0.45))
			draw_circle(Vector2(6, -18), 3.0, Color(0.55, 0.5, 0.45))
		return
	if is_opened():
		# An open, empty box, lid tipped back.
		draw_rect(Rect2(-12, -6, 24, 14), Color(0.3, 0.22, 0.14))
		draw_rect(Rect2(-10, -4, 20, 8), Color(0.12, 0.1, 0.08))
		draw_line(Vector2(-12, -6), Vector2(-6, -18), Color(0.45, 0.34, 0.2), 3.0)
		return
	# A small closed box, easy to miss.
	draw_rect(Rect2(-12, -8, 24, 16), Color(0.45, 0.34, 0.2))
	draw_rect(Rect2(-12, -8, 24, 16), Color(0.25, 0.18, 0.1), false, 2.0)
	draw_line(Vector2(-12, -2), Vector2(12, -2), Color(0.25, 0.18, 0.1), 1.0)
