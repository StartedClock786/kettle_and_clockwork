class_name GarlicIcons
extends Node2D
## The small yellow icons over the Vampire's head, one per garlic effect
## active on him (Slice 3 plan section 4.5): world space, never the HUD.
## Placeholder art: a ring (ring), a crossed-out drop (bullets: his bleed is
## blocked), a little cloud (censer). The [Player] calls
## [method show_effects] whenever its garlic state may have changed.

const COLOR: Color = GarlicSource.COLOR
## Height of the icon row above the rig's origin, in px.
const HEIGHT: float = -52.0
const SPACING: float = 12.0

## The effects shown now, in order ([constant GarlicRules.EFFECT_RING] and
## friends). Empty = nothing drawn.
var shown: Array[StringName] = []


func _init() -> void:
	name = "GarlicIcons"
	z_index = 10
	visible = false


## Shows exactly [param effects] (an empty list clears the icons).
func show_effects(effects: Array[StringName]) -> void:
	if effects == shown:
		return
	shown = effects.duplicate()
	visible = not shown.is_empty()
	queue_redraw()


func _draw() -> void:
	var start: float = -SPACING * float(shown.size() - 1) / 2.0
	for i: int in shown.size():
		var at: Vector2 = Vector2(start + SPACING * float(i), HEIGHT)
		draw_circle(at, 5.5, Color(0, 0, 0, 0.5))
		match shown[i]:
			GarlicRules.EFFECT_RING:
				draw_arc(at, 3.5, 0.0, TAU, 12, COLOR, 1.5)
			GarlicRules.EFFECT_BULLETS:
				draw_circle(at, 2.5, Color(0.85, 0.1, 0.2))
				draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), COLOR, 1.5)
			GarlicRules.EFFECT_CENSER:
				draw_circle(at + Vector2(-2, 0.5), 2.5, COLOR)
				draw_circle(at + Vector2(2, 0.5), 2.5, COLOR)
				draw_circle(at + Vector2(0, -1.5), 2.5, COLOR)
