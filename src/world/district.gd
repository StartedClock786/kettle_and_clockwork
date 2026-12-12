class_name District
extends Node2D
## A district of a region (Slice 3 plan section 3 rule 6): an id, a name and a
## rect. Citizens wander inside theirs (chunk 9); the map and the visited
## districts use them from chunk 11. Districts do not load separately.

## Drawn faintly on the floor so a greybox district can be seen.
const TINT: Color = Color(0.85, 0.75, 0.45, 0.12)

@export var district_id: StringName = &""
@export var display_name: String = ""
## The district's area, in this node's local space (put the node at the
## origin to give it in region space).
@export var rect: Rect2 = Rect2()
## Its floor tint (greybox): the Citadel's tiers get richer as you climb.
@export var tint: Color = TINT


func _enter_tree() -> void:
	add_to_group(&"districts")


func _ready() -> void:
	z_index = -1
	queue_redraw()


## [member rect] in world space.
func world_rect() -> Rect2:
	return Rect2(global_position + rect.position, rect.size)


func contains(world_point: Vector2) -> bool:
	return world_rect().has_point(world_point)


## The district with [param id] in [param tree], or null.
static func find(tree: SceneTree, id: StringName) -> District:
	if tree == null or id == &"":
		return null
	for node: Node in tree.get_nodes_in_group(&"districts"):
		var d: District = node as District
		if d != null and d.district_id == id:
			return d
	return null


func _draw() -> void:
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		draw_rect(rect, tint)
