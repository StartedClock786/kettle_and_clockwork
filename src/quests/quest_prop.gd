class_name QuestProp
extends Area2D
## A quest prop on the ground (Slice 4 plan section 2): Interact picks up
## [member item_id] as a key item (a COLLECT event, saved). Tied to a quest
## stage, it shows only while that stage runs. Guarded by a cluster
## ([member guard_cluster]), it lies at the cluster's spot and can be
## picked up only while that cluster is cleared since the last rest;
## before that Interact stamps [constant GUARDED_TEXT]. Rules: [PropRules].

const GUARDED_TEXT: String = "GUARDED"
const TAKEN_TEXT: String = "GOT IT"
const RADIUS: float = 24.0

@export var item_id: StringName = &""
## The quest whose stage this prop belongs to; empty for none.
@export var quest_id: StringName = &""
## The stage index it shows at; below 0 for any stage of the active quest.
@export var stage: int = -1
## The cluster guarding it, in this region; empty for none.
@export var guard_cluster: StringName = &""
@export var label: String = "?"

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	refresh()


func _process(_delta: float) -> void:
	refresh()


## True while the prop is on the ground (item not held, its stage runs).
func is_showing() -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return true
	var data: SaveData = gs.get(&"data") as SaveData
	var qs := QuestState.new(data.quests)
	return PropRules.shows(data.key_items.has(item_id), quest_id != &"",
		qs.stage(quest_id), qs.is_done(quest_id), stage)


## True when its guard is cleared since the last rest (or it has none).
func is_free() -> bool:
	return PropRules.is_free(guard_cluster, _guard_cleared())


## Shows or hides it and keeps it in the interactables group only while
## it shows.
func refresh() -> void:
	var on: bool = is_showing()
	visible = on
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	queue_redraw()


## Called by a player's interact sensor. Returns the outcome.
func interact(player: Player) -> PropRules.Pick:
	var outcome: PropRules.Pick = PropRules.pick(is_showing(), guard_cluster, _guard_cleared())
	var gs: Node = _game_state()
	match outcome:
		PropRules.Pick.GUARDED:
			_stamp(GUARDED_TEXT, WorldStamp.COLOR_RED, player)
		PropRules.Pick.TAKEN:
			if gs != null:
				gs.give_key_item(item_id)
			_stamp(TAKEN_TEXT, WorldStamp.COLOR_GREEN, player)
	refresh()
	return outcome


func _guard_cleared() -> bool:
	if guard_cluster == &"":
		return true
	var gs: Node = _game_state()
	var region: Region = Region.of(self)
	if gs == null or region == null:
		return false
	return bool(gs.is_cluster_cleared(region.region_id, guard_cluster))


func _stamp(text: String, color: Color, player: Player) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	var at: Vector2 = (player.global_position if player != null else global_position) \
			+ Vector2(0, -48)
	last_stamp = WorldStamp.create(text, at, 1.2, color)
	region.add_child(last_stamp)


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	draw_rect(Rect2(-10, -10, 20, 20), Color(0.8, 0.7, 0.3))
	draw_rect(Rect2(-10, -10, 20, 20), Color(0.3, 0.2, 0.1), false, 1.5)
	draw_string(ThemeDB.fallback_font, Vector2(-30, -16), label,
		HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color(0.95, 0.9, 0.7))
