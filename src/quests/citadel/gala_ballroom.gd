class_name GalaBallroom
extends Node2D
## The Pompington Gala in the manor's ballroom (Slice 4 plan section 4.8
## quest 9): scenery only (a placeholder), drawn at the interior's origin.
## A chandelier, the punch bowl Mortimer bought, a harpsichord and couples
## waltzing round the floor. The people who talk (Mortimer, Lord
## Pompington, the Duchess) are their own nodes.

## The interior's floor size (16 x 10 tiles).
@export var room: Vector2 = Vector2(512, 320)

var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = Vector2(room.x * 0.5, 140)
	# The dance floor and the chandelier over it.
	draw_rect(Rect2(c + Vector2(-150, -60), Vector2(300, 120)), Color(0.75, 0.62, 0.42, 0.35))
	draw_circle(c + Vector2(0, -90), 14.0, Color(0.98, 0.9, 0.55, 0.8))
	# The punch bowl (older than Lord Pompington), the harpsichord.
	draw_rect(Rect2(40, 200, 50, 8), Color(0.6, 0.45, 0.3))
	draw_circle(Vector2(65, 196), 10.0, Color(0.85, 0.3, 0.35))
	draw_rect(Rect2(420, 196, 56, 18), Color(0.25, 0.15, 0.1))
	# Four couples waltzing round the floor (placeholders).
	for i: int in 4:
		var a: float = _t * 0.6 + TAU * float(i) / 4.0
		var at: Vector2 = c + Vector2(cos(a) * 120.0, sin(a) * 45.0)
		draw_circle(at + Vector2(-5, -12), 6.0, Color(0.6, 0.35, 0.55))
		draw_circle(at + Vector2(5, -12), 6.0, Color(0.3, 0.32, 0.5))
