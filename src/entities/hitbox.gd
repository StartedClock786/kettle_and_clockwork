class_name Hitbox
extends Area2D
## An attack's damage area. Off until [method activate]. While active, each
## Hurtbox it overlaps is hit exactly once per activation. Which side it can
## hit is decided only by its layer and mask (enemy attacks: layer
## enemy_attacks, mask players; player attacks: layer player_attacks, mask
## enemies).

## Emitted when this hitbox hits a hurtbox.
signal hit(hurtbox: Hurtbox)

## Raw damage before matchup and shield.
var damage: float = 0.0
## Who is attacking: a hero id for player attacks, an enemy id for enemy
## attacks. Used to look up matchup multipliers.
var source_id: StringName = &""
## The attacker (for hit direction and knockback).
var source: Node2D
## Push speed in px/s given to what is hit, away from [member source]. 0 = none.
var knockback: float = 0.0
## True for attacks that break shields (the Brute's charged Shockwave).
var breaks_shield: bool = false
## How long a shield broken by this hit stays broken, in seconds.
var shield_break_duration: float = 0.0

## Optional arc filter: a hurtbox is hit only when its center lies inside this
## arc (see ArcUtil.contains), measured from the hitbox position. The defaults
## (360 degrees, infinite reach) accept everything the shape overlaps.
var arc_dir: Vector2 = Vector2.RIGHT
var arc_deg: float = 360.0
var arc_radius: float = INF

var _active: bool = false
var _hit_ids: Dictionary = {}


func _ready() -> void:
	monitorable = false
	if not _active:
		monitoring = false
		set_physics_process(false)


func is_active() -> bool:
	return _active


## Starts a new attack window. Everything overlapping can be hit once again.
func activate() -> void:
	_hit_ids.clear()
	_active = true
	monitoring = true
	set_physics_process(true)


func deactivate() -> void:
	_active = false
	monitoring = false
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if _active:
		poll()


## Direction from [param target_pos] toward where this hit comes from (for
## shields: ShieldState.absorbs takes exactly this). Melee and waves come from
## their [member source]; [Projectile] overrides this with its flight path.
func incoming_dir(target_pos: Vector2) -> Vector2:
	var from: Vector2 = source.global_position if is_instance_valid(source) else global_position
	return (from - target_pos).normalized()


## True when [param hurtbox]'s center is inside this hitbox's arc filter.
func in_arc(hurtbox: Hurtbox) -> bool:
	return ArcUtil.contains(global_position, arc_dir, hurtbox.global_position, arc_deg, arc_radius)


## Hits every overlapping hurtbox that has not been hit in this activation.
## Hurtboxes outside the arc filter are skipped (they can still be hit later
## in the same activation if they move into the arc).
func poll() -> void:
	for area: Area2D in get_overlapping_areas():
		var hurtbox: Hurtbox = area as Hurtbox
		if hurtbox == null:
			continue
		var id: int = hurtbox.get_instance_id()
		if _hit_ids.has(id) or not in_arc(hurtbox):
			continue
		_hit_ids[id] = true
		hit.emit(hurtbox)
		hurtbox.receive(self)
