class_name Shielded
extends Enemy
## The Shielded enemy: walks at the nearest player behind a shield that turns
## toward them at a limited rate (180 degrees/s). Hits on the shield's front
## arc lose 60% of their damage and stop Gunslinger ricochets; hits from the
## side or back, or on a broken shield, land in full. The Brute's charged
## Shockwave breaks the shield for 6 s. Plan section 4.4.
##
## While any player's opportunity cue covers it (that player's partner skill
## ready, this shield intact and in range), the shield glows.

## Where the shield faces when the enemy is created.
@export var initial_facing: Vector2 = Vector2.LEFT

## True while the opportunity cue makes this shield glow.
var cue_glow: bool = false

var _pulse: float = 0.0


func _init() -> void:
	enemy_id = &"shielded"


func _ready() -> void:
	super._ready()
	shield = ShieldState.new(initial_facing, Tuning.globals.shield_arc_half_angle_deg)


func step(delta: float) -> void:
	super.step(delta)
	if not alive:
		cue_glow = false
		return
	shield.arc_half_angle_deg = Tuning.globals.shield_arc_half_angle_deg
	if target != null:
		shield.turn_toward(target.global_position - global_position,
			stats.shield_turn_rate_deg * delta)
	cue_glow = _cue_applies()
	_pulse = fmod(_pulse + delta, 1.0) if cue_glow else 0.0
	queue_redraw()


## True when some player's opportunity cue covers this shield.
func _cue_applies() -> bool:
	var mine: Array[ShieldInfo] = [shield_info()]
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player == null or not player.has_method("partner_skill_ready"):
			continue
		if OpportunityCue.applies(bool(player.call("partner_skill_ready")),
				player.global_position, mine, Tuning.globals.opportunity_cue_range):
			return true
	return false


func _body_color() -> Color:
	return Color(0.45, 0.5, 0.75)


func _draw() -> void:
	super._draw()
	if shield == null or not alive:
		return
	var half: float = deg_to_rad(shield.arc_half_angle_deg)
	var a: float = shield.facing.angle()
	if shield.is_broken():
		# Broken: a thin, dim, gapped arc.
		for i: int in 3:
			var from: float = a - half + 2.0 * half * float(i) / 3.0
			draw_arc(Vector2.ZERO, 15.0, from, from + 2.0 * half / 3.0 * 0.6, 4,
				Color(0.5, 0.5, 0.5, 0.6), 2.0)
		return
	if cue_glow:
		var pulse: float = 0.5 + 0.5 * sin(_pulse * TAU)
		draw_arc(Vector2.ZERO, 18.0, a - half, a + half, 20,
			Color(1.0, 0.95, 0.35, 0.35 + 0.55 * pulse), 3.0 + 2.0 * pulse)
	draw_arc(Vector2.ZERO, 15.0, a - half, a + half, 20, Color(0.7, 0.82, 1.0), 4.0)
