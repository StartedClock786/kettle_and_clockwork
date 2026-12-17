class_name LampWarden
extends Walker
## The Lamp Warden (Slice 4 plan section 4.9): a quest enemy of *Light Tax*
## on the Walker base (Walker stats and matchups), with a long brass
## snuffer. Its twist:
##
## - it **walks to the nearest lit lamp** of the row ([LampRow]) and, once
##   beside it, **snuffs it** after
##   [member QuestMinigameTuning.warden_snuff_time] (1.5 s) there; moving
##   off, a player's approach or a flare's scare start the snuff over;
## - it **attacks only players within**
##   [member QuestMinigameTuning.warden_attack_radius] (60 px): it never
##   chases anyone farther off.
##
## With no lamp lit it stands where it is. Its row is the [BakersRowLamps]
## above it (its spawner's parent).

## It snuffs a lamp from this close (px).
const SNUFF_REACH: float = 28.0

## Seconds spent snuffing [member snuff_lamp] so far.
var snuff_progress: float = 0.0
## The lamp being snuffed, or -1.
var snuff_lamp: int = -1
## The row, found above it (tests may set it).
var row: BakersRowLamps = null


func _ready() -> void:
	super._ready()
	if row == null:
		var n: Node = get_parent()
		while n != null and not n is BakersRowLamps:
			n = n.get_parent()
		row = n as BakersRowLamps


func step(delta: float) -> void:
	super.step(delta)
	if alive:
		_step_snuff(delta)


## A scare starts the snuff over.
func scare(from: Vector2, seconds: float) -> bool:
	var scared: bool = super.scare(from, seconds)
	if scared:
		_reset_snuff()
	return scared


## The lamp it makes for now: the nearest lit one, or -1.
func goal_lamp() -> int:
	if row == null:
		return -1
	var m: int = 0
	for i: int in row.lamps.size():
		if row.is_lamp_lit(i):
			m = LampRow.light(m, i)
	return LampRow.nearest_lit(global_position, row.lamp_positions(), m)


## Only a player within the attack radius is a target.
func _pick_target() -> Node2D:
	var p: Node2D = super._pick_target()
	if p == null:
		return null
	var radius: float = Tuning.quest_minigames.warden_attack_radius
	return p if p.global_position.distance_to(global_position) <= radius else null


func _walk_motion(delta: float, can_attack: bool) -> Vector2:
	if target != null:
		return super._walk_motion(delta, can_attack)
	var i: int = goal_lamp()
	if i < 0:
		return Vector2.ZERO
	var to: Vector2 = row.lamps[i].global_position - global_position
	var d: float = to.length()
	if d <= SNUFF_REACH:
		return Vector2.ZERO
	var stepped: float = minf(stats.move_speed * delta, d - SNUFF_REACH * 0.5)
	return to / d * maxf(stepped, 0.0)


func _step_snuff(delta: float) -> void:
	if target != null or cycle.state != MeleeCycle.State.CHASE:
		_reset_snuff()
		return
	var i: int = goal_lamp()
	if i < 0 or row.lamps[i].global_position.distance_to(global_position) > SNUFF_REACH:
		_reset_snuff()
		return
	if i != snuff_lamp:
		snuff_lamp = i
		snuff_progress = 0.0
	snuff_progress += delta
	queue_redraw()
	if LampRow.snuff_done(snuff_progress, Tuning.quest_minigames.warden_snuff_time):
		row.lamps[i].snuff_by(row.wardens_left())
		_reset_snuff()


func _reset_snuff() -> void:
	if snuff_lamp >= 0 or snuff_progress > 0.0:
		queue_redraw()
	snuff_lamp = -1
	snuff_progress = 0.0


func _body_color() -> Color:
	return Color(0.32, 0.3, 0.42)


func _draw() -> void:
	super._draw()
	if not alive:
		return
	# Placeholder: a tall hat and a long brass snuffer on a pole.
	var b: Vector2 = _body_offset()
	draw_rect(Rect2(b.x - 5, b.y - 24, 10, 8), Color(0.15, 0.15, 0.18))
	draw_line(b + Vector2(8, 4), b + Vector2(14, -30), Color(0.85, 0.7, 0.3), 2.0)
	draw_colored_polygon(PackedVector2Array([b + Vector2(10, -30), b + Vector2(18, -30),
		b + Vector2(14, -36)]), Color(0.85, 0.7, 0.3))
	if snuff_lamp >= 0:
		var t: float = clampf(snuff_progress / maxf(Tuning.quest_minigames.warden_snuff_time, 0.01),
			0.0, 1.0)
		draw_arc(b + Vector2(0, -36), 7.0, -PI / 2.0, -PI / 2.0 + TAU * t, 16,
			Color(0.9, 0.3, 0.2), 2.0)
