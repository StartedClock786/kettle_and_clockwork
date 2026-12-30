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

## The shield's own art, how far from the body it is held (px; less toward and
## away from the viewer, where the floor is seen at an angle), and how high.
const SHIELD_ART: StringName = &"shielded_shield"
const SHIELD_HOLD: Vector2 = Vector2(18.0, 6.0)
const SHIELD_LIFT: float = 8.0

## Where the shield faces when the enemy is created.
@export var initial_facing: Vector2 = Vector2.LEFT

## True while the opportunity cue makes this shield glow.
var cue_glow: bool = false

var _pulse: float = 0.0
var shield_sprite: ActorSprite = null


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


func art_id() -> StringName:
	return _own_art(Shielded, &"shielded")


func _body_color() -> Color:
	return Color(0.45, 0.5, 0.75)


## The shield is its own sprite: it can point another way than the body.
func _add_art() -> void:
	super._add_art()
	if art_id() == &"":
		return
	shield_sprite = ActorSprite.new()
	shield_sprite.name = "ShieldSprite"
	add_child(shield_sprite)
	shield_sprite.set_art(SHIELD_ART)
	move_child(overhead, -1)


func update_sprite(delta: float = 0.0) -> void:
	super.update_sprite(delta)
	if shield_sprite == null or shield == null:
		return
	shield_sprite.modulate.a = 0.0 if is_pending() else 1.0
	shield_sprite.show_state(shield.facing, false, &"broken" if shield.is_broken() else &"whole")
	shield_sprite.position = shield.facing * SHIELD_HOLD + Vector2.UP * SHIELD_LIFT
	# Held away from the viewer it is behind the body, else in front.
	var behind: bool = shield_sprite.facing == &"up"
	if (shield_sprite.get_index() < body_sprite.get_index()) != behind:
		move_child(shield_sprite, body_sprite.get_index())


func _draw() -> void:
	super._draw()
	if shield == null or not alive:
		return
	# The exact blocked angle; on the floor, wider, round a sprite.
	var r: float = Tuning.art.shield_arc_radius if shows_art() else 15.0
	var half: float = deg_to_rad(shield.arc_half_angle_deg)
	var a: float = shield.facing.angle()
	if shield.is_broken():
		# Broken: a thin, dim, gapped arc.
		for i: int in 3:
			var from: float = a - half + 2.0 * half * float(i) / 3.0
			draw_arc(Vector2.ZERO, r, from, from + 2.0 * half / 3.0 * 0.6, 4,
				Color(0.5, 0.5, 0.5, 0.6), 2.0)
		return
	if cue_glow:
		var pulse: float = 0.5 + 0.5 * sin(_pulse * TAU)
		draw_arc(Vector2.ZERO, r + 3.0, a - half, a + half, 20,
			Color(1.0, 0.95, 0.35, 0.35 + 0.55 * pulse), 3.0 + 2.0 * pulse)
	draw_arc(Vector2.ZERO, r, a - half, a + half, 20, Color(0.7, 0.82, 1.0), 4.0)
