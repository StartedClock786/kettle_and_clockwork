class_name GarlicCenserMonk
extends Walker
## The Garlic-Censer Monk (Slice 3 plan section 4.5): a Walker base (its
## stats, matchups and melee swing) with its own look, carrying a censer: a
## yellow garlic cloud of 96 px around it. Inside the cloud the Vampire takes
## x1.2 damage. The cloud is its [GarlicSource] (kind CENSER).


func _init() -> void:
	super._init()
	garlic = GarlicRules.Kind.CENSER


func _body_color() -> Color:
	return Color(0.62, 0.5, 0.72)


func _draw() -> void:
	super._draw()
	if cycle == null:
		return
	# Placeholder hood: a dark cap over the body.
	draw_arc(Vector2(0, -2), 9.0, PI, TAU, 12, Color(0.3, 0.22, 0.38), 4.0)
