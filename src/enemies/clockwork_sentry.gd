class_name ClockworkSentry
extends Shielded
## The Clockwork Sentry (Slice 4 plan section 4.9): a quest enemy on the
## Shielded base. Its twist: it stands dormant at its station until a player
## comes within [member wake_radius] of the station (reaching for a gear or
## a prop there), or until it is hit. Then it says "STATION. GUARDED." (a
## red world stamp) and fights like any Shielded. It never leashes: it has
## no cluster home, so it never walks back to its station.
##
## *Off With His Head* winds the scaffold's trapdoor key into one's back;
## *Overtime* and *Over Quota* wake theirs the same way. The quest's
## [QuestEnemySpawner] places it, marks it a quest enemy and hands over
## what it carried when it falls.

const WAKE_TEXT: String = "STATION. GUARDED."

## A player this close to the station wakes it.
@export var wake_radius: float = 200.0
## Off: only a hit or [method wake] wakes it, not a player coming close
## (*Overtime*'s bell train: its Sentries wake when a gear is touched).
@export var wake_on_approach: bool = true

## Where it stands guard (its position when it enters the scene, unless
## set before).
var station: Vector2 = Vector2.INF
## The wake stamp, once shown (tests read its text).
var wake_stamp: WorldStamp = null


func _ready() -> void:
	super._ready()
	if station == Vector2.INF:
		station = global_position
	dormant = true
	has_home = false


## True while some player is within [member wake_radius] of the station.
func player_near_station() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null and p.global_position.distance_to(station) <= wake_radius:
			return true
	return false


## Wakes it (once): the stamp, then it fights. Returns true when it woke now.
func wake() -> bool:
	if not dormant or not alive:
		return false
	dormant = false
	var region: Region = Region.of(self)
	if region != null:
		wake_stamp = WorldStamp.create(WAKE_TEXT, global_position + Vector2(0, -40), 1.6,
			WorldStamp.COLOR_RED)
		region.add_child(wake_stamp)
	queue_redraw()
	return true


func step(delta: float) -> void:
	if dormant and alive and wake_on_approach and player_near_station():
		wake()
	super.step(delta)


func receive_hit(hitbox: Hitbox) -> void:
	if alive and dormant:
		wake()
	super.receive_hit(hitbox)


## It never leashes (no home), whatever a cluster would do.
func check_leash() -> bool:
	return false


func _body_color() -> Color:
	return Color(0.62, 0.52, 0.3)


func _draw() -> void:
	super._draw()
	if not alive:
		return
	# Placeholder: a brass cog on its back and a wind-up key in it; "zz"
	# over its head while dormant.
	var back: Vector2 = _body_offset() - facing * 9.0
	draw_circle(back, 6.0, Color(0.78, 0.66, 0.3))
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		draw_line(back + Vector2(cos(a), sin(a)) * 5.0, back + Vector2(cos(a), sin(a)) * 8.0,
			Color(0.78, 0.66, 0.3), 2.0)
	draw_line(back - facing * 6.0 + Vector2(-4, 0), back - facing * 6.0 + Vector2(4, 0),
		Color(0.9, 0.85, 0.6), 2.0)
	if dormant:
		draw_string(ThemeDB.fallback_font, _body_offset() + Vector2(-8, -18), "zz",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9, 0.9, 1.0, 0.8))
