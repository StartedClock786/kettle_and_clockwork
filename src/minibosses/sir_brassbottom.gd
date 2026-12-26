class_name SirBrassbottom
extends Enemy
## Sir Brassbottom, the Tax Arena's champion (Slice 4 plan section 4.9;
## Side Quests doc, Side Quest 7, bout 3): a huge knight in armour of
## melted-down tax coins. *En Garde, En Gaol*'s third bout and the Duel
## route's only one. The numbers are the live [BrassbottomStats]
## ([code]Tuning.brassbottom[/code], read every tick); the rhythm is the
## pure [BrassbottomCycle]: chop, cleave, cleave, repeat.
##
## - **Overhead chop:** a red line [member BrassbottomStats.chop_length]
##   long ahead of him for [member BrassbottomStats.chop_telegraph] (his
##   facing locked), then [member BrassbottomStats.chop_damage] to every
##   player on the line. The blade sticks in the sand for
##   [member BrassbottomStats.stuck_time]: he stands still and takes
##   [member BrassbottomStats.stuck_damage_taken_mult] damage.
## - **Cleave:** a [member BrassbottomStats.cleave_arc_deg] arc of
##   [member BrassbottomStats.cleave_radius], telegraphed for
##   [member BrassbottomStats.cleave_telegraph], then
##   [member BrassbottomStats.cleave_damage] to every player in it.
## - **Heavy:** immune to normal knockback; the Brute's charged Shockwave
##   staggers him for [member BrassbottomStats.stagger_time].
## - **Duel route** ([member duel]): he salutes before every attack,
##   adding [member BrassbottomStats.salute_time] to each telegraph.
##
## Matchups are 1.00 both ways (no rows). He ignores a flare's scare and
## never goes pending (a mini-boss). A quest enemy: no kill count, no loot.

## A strike landed: [param attack] ([enum BrassbottomCycle.Attack]) and the
## players it hit.
signal struck(attack: int, hit: Array[Player])
## A stagger began; [param interrupted] when it cancelled a wind-up.
signal staggered(interrupted: bool)

const ENEMY_ID: StringName = &"brassbottom"
const DISPLAY_NAME: String = "Sir Brassbottom"
const BODY_RADIUS: float = 20.0
## A player this close to the chop's line is on it.
const CHOP_HALF_WIDTH: float = 24.0
const SALUTE_TEXT: String = "*salutes*"
const STAGGER_TEXT: String = "STAGGER"
const STUCK_TEXT: String = "STUCK!"
const BODY_COLOR: Color = Color(0.78, 0.62, 0.28)
const TELEGRAPH_COLOR: Color = Color(1.0, 0.12, 0.1)

var bb: BrassbottomStats
var rhythm: BrassbottomCycle = BrassbottomCycle.new()
## The Duel route: he salutes before every attack.
var duel: bool = false
## The attack's direction, locked when its telegraph starts.
var strike_dir: Vector2 = Vector2.DOWN
## The last world stamp it showed (tests read its text).
var last_stamp: WorldStamp = null


func _init() -> void:
	enemy_id = ENEMY_ID
	counts_for_loot = false


func _enter_tree() -> void:
	add_to_group(&"bosses")
	add_to_group(&"brassbottom")


func _ready() -> void:
	super._ready()
	facing = Vector2.DOWN
	rhythm.configure(bb)
	rhythm.duel = duel


## Its [EnemyStats] view for the base class, built from [BrassbottomStats].
func _load_stats() -> EnemyStats:
	bb = Tuning.brassbottom
	var s := EnemyStats.new()
	s.enemy_id = ENEMY_ID
	_sync_stats(s)
	return s


func _sync_stats(s: EnemyStats) -> void:
	s.max_hp = bb.max_hp
	s.move_speed = bb.move_speed
	s.damage = bb.chop_damage
	s.hitbox_radius = bb.cleave_radius
	s.hitbox_reach = 0.0
	s.attack_range = bb.chop_length
	s.knockback_immune = true


func step(delta: float) -> void:
	if not alive:
		return
	bb = Tuning.brassbottom
	_sync_stats(stats)
	rhythm.configure(bb)
	rhythm.duel = duel
	target = _pick_target()
	var to: Vector2 = target.global_position - global_position if target != null else Vector2.ZERO
	var reach: float = BrassbottomCycle.reach(rhythm.next_attack(), bb.chop_length, bb.cleave_radius)
	var in_reach: bool = target != null and to.length() <= reach
	if rhythm.state == BrassbottomCycle.State.CHASE and not to.is_zero_approx():
		facing = to.normalized()
	match rhythm.tick(delta, in_reach):
		BrassbottomCycle.Event.TELEGRAPH_STARTED:
			strike_dir = facing
			if duel:
				_show(SALUTE_TEXT, global_position + Vector2(0, -52), WorldStamp.COLOR_GREEN)
		BrassbottomCycle.Event.STRUCK:
			strike(rhythm.attack)
			if rhythm.is_stuck():
				_show(STUCK_TEXT, global_position + Vector2(0, -52), WorldStamp.COLOR_GREEN)
	var motion := Vector2.ZERO
	if rhythm.state == BrassbottomCycle.State.CHASE and target != null and not in_reach:
		motion = facing * minf(bb.move_speed * delta, to.length())
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()


## The attack lands now along [member strike_dir]: the chop on its line or
## the cleave in its arc. Returns the players hit.
func strike(attack: BrassbottomCycle.Attack) -> Array[Player]:
	var hit: Array[Player] = []
	_hitbox.source = self
	_hitbox.source_id = ENEMY_ID
	_hitbox.damage = bb.chop_damage if attack == BrassbottomCycle.Attack.CHOP else bb.cleave_damage
	for p: Player in _players():
		if hits(attack, p.global_position):
			p.receive_hit(_hitbox)
			hit.append(p)
	struck.emit(int(attack), hit)
	queue_redraw()
	return hit


## True when [param point] (world) is inside [param attack]'s area now.
func hits(attack: BrassbottomCycle.Attack, point: Vector2) -> bool:
	if attack == BrassbottomCycle.Attack.CHOP:
		var end: Vector2 = global_position + strike_dir * bb.chop_length
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(point, global_position, end)
		return near.distance_to(point) <= CHOP_HALF_WIDTH
	return ArcUtil.contains(global_position, strike_dir, point, bb.cleave_arc_deg, bb.cleave_radius)


## The charged Shockwave landed and he survived: dazed for
## [member BrassbottomStats.stagger_time].
func stagger() -> void:
	if not alive:
		return
	rhythm.configure(bb)
	var interrupted: bool = rhythm.stagger()
	_show(STAGGER_TEXT, global_position + Vector2(0, -52), WorldStamp.COLOR_GREEN)
	staggered.emit(interrupted)
	queue_redraw()


func is_stuck() -> bool:
	return rhythm.is_stuck()


func is_staggered() -> bool:
	return rhythm.is_staggered()


func is_saluting() -> bool:
	return rhythm.is_saluting()


## Sir Brassbottom ignores a flare's scare (a mini-boss, plan section 4.6).
func scare_immune() -> bool:
	return true


func _damage_taken_mult() -> float:
	return rhythm.damage_mult(bb.stuck_damage_taken_mult) if bb != null else 1.0


func _cancel_actions() -> void:
	rhythm.reset()
	super._cancel_actions()


func _show(text: String, at: Vector2, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, at, 1.0, color)
	parent.add_child(last_stamp)


func _players() -> Array[Player]:
	var out: Array[Player] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if node is Player:
			out.append(node as Player)
	return out


func _draw() -> void:
	if bb == null:
		return
	# The telegraph on the sand: the chop's red line or the cleave's arc,
	# filling up (after the salute on the Duel route).
	if rhythm.is_winding_up():
		var t: float = rhythm.progress()
		if rhythm.attack == BrassbottomCycle.Attack.CHOP:
			var end: Vector2 = strike_dir * bb.chop_length
			draw_line(Vector2.ZERO, end, Color(1.0, 0.1, 0.1, 0.25 + 0.35 * t), CHOP_HALF_WIDTH * 2.0)
			draw_line(Vector2.ZERO, end * t, TELEGRAPH_COLOR, 3.0)
		else:
			var half: float = deg_to_rad(bb.cleave_arc_deg) / 2.0
			var a: float = strike_dir.angle()
			var fan := PackedVector2Array([Vector2.ZERO])
			for i: int in 17:
				fan.append(Vector2.from_angle(a - half + 2.0 * half * float(i) / 16.0)
					* bb.cleave_radius * (0.3 + 0.7 * t))
			draw_colored_polygon(fan, Color(1.0, 0.1, 0.1, 0.15 + 0.25 * t))
			draw_arc(Vector2.ZERO, bb.cleave_radius, a - half, a + half, 24, TELEGRAPH_COLOR, 2.0)
	# Placeholder: a big coin-armoured knight with a greatsword; the blade
	# in the sand while stuck.
	draw_colored_polygon(Talkable._ellipse(Vector2(0, 14), Vector2(24, 8)), Color(0, 0, 0, 0.35))
	var body: Color = BODY_COLOR
	if rhythm.is_staggered():
		body = body.lerp(Color(0.6, 0.7, 0.9), 0.5)
	elif rhythm.is_winding_up():
		body = body.lerp(Color(1.0, 0.2, 0.1), 0.3 * rhythm.progress())
	draw_circle(Vector2(0, -6), BODY_RADIUS, body)
	for i: int in 5:
		draw_circle(Vector2(-12 + 6 * i, -2), 2.5, Color(0.95, 0.85, 0.45))
	draw_rect(Rect2(-8, -30, 16, 8), Color(0.55, 0.42, 0.18))
	if rhythm.is_stuck():
		var tip: Vector2 = strike_dir * bb.chop_length * 0.6
		draw_line(Vector2.ZERO, tip, Color(0.82, 0.84, 0.88), 4.0)
		draw_circle(tip, 6.0, Color(0.85, 0.78, 0.55, 0.7))
	else:
		draw_line(Vector2.ZERO, facing * 34.0, Color(0.82, 0.84, 0.88), 4.0)
	if rhythm.is_saluting():
		draw_line(Vector2(6, -14), Vector2(6, -48), Color(0.82, 0.84, 0.88), 3.0)
	if rhythm.is_staggered():
		var spin: float = rhythm.left * 6.0
		for i: int in 3:
			var p: Vector2 = Vector2(0, -34) + Vector2.from_angle(spin + TAU * i / 3.0) * Vector2(14, 4)
			draw_circle(p, 2.5, Color(1.0, 0.95, 0.4))


func _draw_overhead(on: CanvasItem) -> void:
	_draw_bleed(on, Vector2(0, -46))
