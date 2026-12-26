class_name EnemyOverhead
extends Node2D
## What floats over an [Enemy] (Slice 5 plan section 3 item 4): scarf,
## nameplate, bleed drops, stagger stars, "Pending". A child after the body
## sprite, so the sprite never covers it. The enemy decides what to draw
## ([method Enemy._draw_overhead]) and this redraws whenever the enemy does.


func _init() -> void:
	name = "Overhead"


func _ready() -> void:
	(get_parent() as Enemy).draw.connect(queue_redraw)


func _draw() -> void:
	(get_parent() as Enemy)._draw_overhead(self)
