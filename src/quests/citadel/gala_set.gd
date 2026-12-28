class_name GalaSet
extends Node2D
## The Pompington Gala outside the manor (Slice 4 plan sections 4.1 and 4.8
## quest 9), by night (a [PhaseOnly] child): the two powdered footmen either
## side of the front door with their guest list, the cloakroom window, the
## dowager napping on a garden bench, and a "GALA TONIGHT" banner. One node
## at the scene origin; every position is global.
##
## - The footman by the door wears the powdered wig until it is knocked off
##   ([GalaProp], the wig held): he topples for [constant TOPPLE_TIME] s.
## - **The footmen bounce off** the carried wardrobe (the Delivery): one
##   within [member bounce_radius] of it is knocked aside for
##   [constant BOUNCE_TIME] s, "BOING!". They never block it (no fail state).
## - The cloakroom shows the velvet mask and the dowager her lace cravat
##   until they are taken.
##
## Time is injected through [method tick].

const BOUNCE_TIME: float = 1.5
const BOUNCE_DISTANCE: float = 60.0
const TOPPLE_TIME: float = 2.0
## What the Guide calls the front of the manor.
const GUIDE_ID: StringName = &"manor_front"
const BOUNCE_TEXT: String = "BOING!"

## The footman with the wig and the one with the list (global).
@export var footmen: Array[Vector2] = [SkeletonCloset.WIG_FOOTMAN, SkeletonCloset.LIST_FOOTMAN]
@export var cloakroom_at: Vector2 = SkeletonCloset.CLOAKROOM
@export var dowager_at: Vector2 = SkeletonCloset.DOWAGER
@export var banner_at: Vector2 = SkeletonCloset.FRONT_DOOR + Vector2(0, -70)
@export var bounce_radius: float = 48.0
@export var mortimer_path: NodePath = ^"../MortimerWardrobe"

var auto_step: bool = true
## Each footman's bounce: seconds left, and which way he was knocked.
var bounce_left: Array[float] = [0.0, 0.0]
var bounce_dir: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## Bounces this visit (tests read it).
var bounces: int = 0
## Seconds the wig footman lies toppled.
var topple_left: float = 0.0
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
var _wig_held: bool = false


func _ready() -> void:
	add_to_group(&"gala_sets")
	add_to_group(Guide.PLACES)
	_wig_held = _has(SkeletonCloset.WIG)
	# Solid for heroes, except a footman knocked aside or toppled.
	for i: int in footmen.size():
		PersonBody.attach(self, func() -> Vector2:
			var down: bool = is_bouncing(i) or (i == 0 and topple_left > 0.0)
			return footman_at(i) if is_visible_in_tree() and not down else PersonBody.NOWHERE)
	PersonBody.attach(self, func() -> Vector2:
		return dowager_at if is_visible_in_tree() else PersonBody.NOWHERE)


## The Guide leads to the front of the manor, never to a way in.
func guide_place(id: StringName) -> Node2D:
	return self if id == GUIDE_ID else null


## Between the two footmen (this node itself sits at the scene's origin).
func guide_point() -> Vector2:
	return (footmen[0] + footmen[1]) / 2.0


func mortimer() -> MortimerWardrobe:
	return get_node_or_null(mortimer_path) as MortimerWardrobe


## Where footman [param i] stands now (knocked aside while he bounces).
func footman_at(i: int) -> Vector2:
	var k: float = clampf(bounce_left[i] / BOUNCE_TIME, 0.0, 1.0)
	return footmen[i] + bounce_dir[i] * BOUNCE_DISTANCE * k


func is_bouncing(i: int) -> bool:
	return bounce_left[i] > 0.0


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	for i: int in footmen.size():
		bounce_left[i] = maxf(bounce_left[i] - delta, 0.0)
	topple_left = maxf(topple_left - delta, 0.0)
	var held: bool = _has(SkeletonCloset.WIG)
	if held and not _wig_held:
		topple_left = TOPPLE_TIME
	_wig_held = held
	var m: MortimerWardrobe = mortimer()
	if m != null and m.is_carried():
		for i: int in footmen.size():
			if not is_bouncing(i) and m.global_position.distance_to(footman_at(i)) <= bounce_radius:
				bounce(i, m.global_position)
	queue_redraw()


## Footman [param i] bounces off something at [param from].
func bounce(i: int, from: Vector2) -> void:
	var away: Vector2 = footmen[i] - from
	bounce_dir[i] = away.normalized() if away.length() > 0.01 else Vector2.RIGHT
	bounce_left[i] = BOUNCE_TIME
	bounces += 1
	var parent: Node = get_parent()
	if parent != null:
		last_stamp = WorldStamp.create(BOUNCE_TEXT, footmen[i] + Vector2(0, -60), 0.8,
			WorldStamp.COLOR_GREEN)
		parent.add_child(last_stamp)


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


func _has(item: StringName) -> bool:
	var data: SaveData = _data()
	return data != null and data.key_items.has(item)


func _data() -> SaveData:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return region.game_state.get(&"data") as SaveData


func _draw() -> void:
	var powder := Color(0.97, 0.97, 0.99)
	var livery := Color(0.55, 0.12, 0.2)
	# The banner over the door.
	draw_rect(Rect2(banner_at + Vector2(-60, -10), Vector2(120, 18)), Color(0.5, 0.1, 0.25))
	draw_string(ThemeDB.fallback_font, banner_at + Vector2(-60, 4), "GALA TONIGHT",
		HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(0.98, 0.88, 0.5))
	# The footmen: red livery, white stockings; the first with the wig (or
	# toppled once it is knocked off), the second with the list.
	for i: int in footmen.size():
		var at: Vector2 = footman_at(i)
		draw_colored_polygon(Talkable._ellipse(at + Vector2(0, 2), Vector2(10, 4)), Color(0, 0, 0, 0.3))
		if i == 0 and topple_left > 0.0:
			draw_rect(Rect2(at + Vector2(-16, -10), Vector2(30, 10)), livery)
			draw_circle(at + Vector2(-20, -5), 6.0, Color(0.92, 0.82, 0.72))
			continue
		draw_rect(Rect2(at + Vector2(-3, -10), Vector2(6, 10)), powder)
		draw_rect(Rect2(at + Vector2(-7, -28), Vector2(14, 18)), livery)
		draw_circle(at + Vector2(0, -34), 6.0, Color(0.92, 0.82, 0.72))
		if i == 0 and not _has(SkeletonCloset.WIG):
			draw_circle(at + Vector2(0, -40), 8.0, powder)
			draw_circle(at + Vector2(-6, -34), 3.5, powder)
			draw_circle(at + Vector2(6, -34), 3.5, powder)
		if i == 1:
			draw_rect(Rect2(at + Vector2(7, -24), Vector2(8, 11)), Color(0.95, 0.92, 0.82))
	# The cloakroom window, a mask on its counter until it is taken.
	draw_rect(Rect2(cloakroom_at + Vector2(-20, -40), Vector2(40, 30)), Color(0.95, 0.8, 0.45, 0.8))
	draw_rect(Rect2(cloakroom_at + Vector2(-20, -40), Vector2(40, 30)), Color(0.3, 0.2, 0.1), false, 2.0)
	draw_string(ThemeDB.fallback_font, cloakroom_at + Vector2(-40, -46), "CLOAKROOM",
		HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color(0.95, 0.9, 0.7))
	if not _has(SkeletonCloset.MASK):
		draw_rect(Rect2(cloakroom_at + Vector2(-12, -24), Vector2(24, 9)), Color(0.35, 0.1, 0.35))
	# The dowager asleep on her bench, her cravat until it is taken.
	draw_rect(Rect2(dowager_at + Vector2(-26, -8), Vector2(52, 8)), Color(0.4, 0.3, 0.2))
	draw_rect(Rect2(dowager_at + Vector2(-10, -26), Vector2(20, 18)), Color(0.4, 0.45, 0.6))
	draw_circle(dowager_at + Vector2(0, -32), 7.0, Color(0.92, 0.84, 0.78))
	draw_string(ThemeDB.fallback_font, dowager_at + Vector2(6, -40), "z z",
		HORIZONTAL_ALIGNMENT_LEFT, 30, 10, Color(0.9, 0.9, 1.0))
	if not _has(SkeletonCloset.CRAVAT):
		draw_colored_polygon(PackedVector2Array([dowager_at + Vector2(-5, -26),
			dowager_at + Vector2(5, -26), dowager_at + Vector2(2, -16),
			dowager_at + Vector2(-2, -16)]), Color(0.98, 0.96, 0.9))
