class_name PendingZone
extends Node2D
## Where "Nobody Dies" holds (Slice 4 plan section 4.8 quest 5, *Death and
## Taxes*): the Impound Vault Yard and the top of the Tradesmen's Stair.
## While the quest's stage 2 runs ([method DeathAndTaxes.pending_runs]), an
## enemy that reaches 0 HP inside [member size] (from this node) goes
## pending ([PendingState], [method Enemy.go_pending]) instead of dying;
## knocked within [member QuestMinigameTuning.coffin_cart_radius] of one of
## its [CoffinCart] children, or over the ledge ([member ledge_y] below this
## node, the Outer Ward's retaining wall), it is finished for good.
##
## Everywhere else, and outside the stage, enemies die normally: an enemy
## asks [method catching] when its HP reaches 0. Bosses and mini-bosses are
## exempt ([method Enemy.pending_exempt]).

const GROUP: StringName = &"pending_zones"
const BOXED_TEXT: String = "BOXED"
const LEDGE_TEXT: String = "OVER THE EDGE"
const EDGE_COLOR: Color = Color(0.55, 0.5, 0.7, 0.55)

## The zone's size; it runs right and down from this node.
@export var size: Vector2 = Vector2(1400, 600)
## The ledge line, this far below this node.
@export var ledge_y: float = 600.0

## The last stamp shown for a finished enemy (tests read its text).
var last_stamp: WorldStamp = null
var _drawn_active: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	z_index = -1


func _physics_process(_delta: float) -> void:
	if is_active() != _drawn_active:
		queue_redraw()


## The zone that catches [param enemy] at 0 HP now, or null (it dies).
static func catching(enemy: Enemy) -> PendingZone:
	if enemy == null or not enemy.is_inside_tree() or enemy.pending_exempt():
		return null
	for node: Node in enemy.get_tree().get_nodes_in_group(GROUP):
		var zone: PendingZone = node as PendingZone
		if zone != null and zone.catches(enemy):
			return zone
	return null


## True when [param enemy] at 0 HP goes pending here: inside, during the
## stage, not exempt, and in this zone's region.
func catches(enemy: Enemy) -> bool:
	var region: Region = Region.of(self)
	if region != null and not region.is_ancestor_of(enemy):
		return false
	return PendingState.applies(contains(enemy.global_position), is_active(),
		enemy.pending_exempt())


## The zone in world space.
func world_rect() -> Rect2:
	return Rect2(global_position, size)


func contains(at: Vector2) -> bool:
	return world_rect().has_point(at)


## The ledge line in world space (y).
func ledge_world_y() -> float:
	return global_position.y + ledge_y


## True while the rule holds: the quest's stage 2 runs.
func is_active() -> bool:
	return DeathAndTaxes.pending_runs(_data())


## Where the coffin carts stand (world).
func cart_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for child: Node in get_children():
		var cart: CoffinCart = child as CoffinCart
		if cart != null:
			out.append(cart.global_position)
	return out


## True when a pending enemy at [param at] is finished for good (a cart or
## the ledge); shows the stamp ("BOXED" or "OVER THE EDGE").
func finishes(at: Vector2) -> bool:
	var t: QuestMinigameTuning = Tuning.quest_minigames
	var in_cart: bool = PendingState.in_cart(at, cart_points(), t.coffin_cart_radius)
	var over: bool = PendingState.over_ledge(at, ledge_world_y(), t.ledge_margin)
	if not (in_cart or over):
		return false
	var region: Region = Region.of(self)
	if region != null:
		last_stamp = WorldStamp.create(BOXED_TEXT if in_cart else LEDGE_TEXT,
			at + Vector2(0, -40), 1.2, WorldStamp.COLOR_GREEN)
		region.add_child(last_stamp)
	return true


func _data() -> SaveData:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return region.game_state.get(&"data") as SaveData


func _draw() -> void:
	_drawn_active = is_active()
	if not _drawn_active:
		return
	# Placeholder: the zone's edge and the ledge line while nobody dies.
	draw_rect(Rect2(Vector2.ZERO, size), EDGE_COLOR, false, 2.0)
	draw_line(Vector2(0, ledge_y), Vector2(size.x, ledge_y), Color(0.85, 0.75, 0.3, 0.7), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(12, 24), "NOBODY DIES (by order)",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.82, 0.95, 0.8))
