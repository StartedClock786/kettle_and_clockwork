class_name CuriositiesShelf
extends Node2D
## Camp's Curiosities shelf (Slice 4.5 plan section 4.6): every gag item the
## save owns stands on it, in [constant GagItems.IDS] order, each at its own
## place, and does its joke on Interact ([Curiosity]). It shows exactly what
## is owned, from the moment it is.

const TITLE: String = "CURIOSITIES"
## Between two items: more than the interact sensor's reach needs, so the
## nearest one is always the one in front of the hero.
const SPACING: float = 48.0

## Gag item id -> its [Curiosity].
var items: Dictionary = {}


func _ready() -> void:
	add_to_group(&"curiosities_shelves")
	var sign := Label.new()
	sign.name = "Sign"
	sign.text = TITLE
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.custom_minimum_size = Vector2(160, 0)
	sign.position = Vector2(-80, 14)
	sign.add_theme_font_size_override(&"font_size", 12)
	add_child(sign)
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Where [param id] stands, in this node's space.
static func spot(id: StringName) -> Vector2:
	return Vector2((GagItems.IDS.find(id) - (GagItems.IDS.size() - 1) * 0.5) * SPACING, 0.0)


## Puts out what is owned and clears away what is not (New Game).
func refresh() -> void:
	var region: Region = Region.of(self)
	var owned: Array[StringName] = []
	if region != null and region.game_state != null:
		owned = (region.game_state.data as SaveData).gags_owned
	for id: StringName in GagItems.IDS:
		if owned.has(id) and not items.has(id):
			var item := Curiosity.new()
			item.item_id = id
			item.name = String(id).to_pascal_case()
			item.position = spot(id)
			add_child(item)
			items[id] = item
		elif items.has(id) and not owned.has(id):
			(items[id] as Node).queue_free()
			items.erase(id)


func _draw() -> void:
	# Placeholder: one long plank on trestles.
	var half: float = GagItems.IDS.size() * SPACING * 0.5
	draw_rect(Rect2(-half, 0, half * 2.0, 8), Color(0.45, 0.32, 0.2))
	draw_rect(Rect2(-half, 0, half * 2.0, 3), Color(0.58, 0.43, 0.27))
	for x: float in [-half + 12.0, half - 16.0]:
		draw_rect(Rect2(x, 8, 4, 12), Color(0.35, 0.25, 0.15))
