class_name TrainingDummy
extends Enemy
## The training dummy in the arena's start area (plan chunk 9): a target to
## try attacks on. It never moves, never attacks, is not knocked back and
## never dies: when its health runs out it refills. It is targetable like any
## enemy (aim-assist, ricochets) and shows damage numbers. It has no matchup
## entries, so every hit lands at 1.0 (white numbers). It belongs to no
## cluster.

const MAX_HP: float = 1000.0


func _init() -> void:
	enemy_id = &"dummy"


## Its own fixed stats, so it needs no tuning file and no panel entry.
func _load_stats() -> EnemyStats:
	var s := EnemyStats.new()
	s.enemy_id = &"dummy"
	s.max_hp = MAX_HP
	s.move_speed = 0.0
	s.damage = 0.0
	return s


## Stands still: no target, no attack, no knockback.
func step(_delta: float) -> void:
	_knockback_remaining = 0.0


## Instead of dying, refills its health.
func _die() -> void:
	health.heal_full()
	queue_redraw()


func _body_color() -> Color:
	return Color(0.78, 0.66, 0.42)


## It shows no marks.
func _draw_overhead(_on: CanvasItem) -> void:
	pass


func _draw() -> void:
	# Placeholder: a straw post with a cross-bar.
	draw_colored_polygon(_ellipse(13.0, 6.0, Vector2(0, 7)), Color(0, 0, 0, 0.35))
	draw_line(Vector2(0, 8), Vector2(0, -18), Color(0.45, 0.3, 0.18), 4.0)
	draw_line(Vector2(-12, -8), Vector2(12, -8), Color(0.45, 0.3, 0.18), 3.0)
	draw_circle(Vector2(0, -6), 9.0, _body_color())
	draw_circle(Vector2(0, -20), 6.0, _body_color())


static func _ellipse(rx: float, ry: float, at: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in 20:
		var a: float = TAU * float(i) / 20.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
