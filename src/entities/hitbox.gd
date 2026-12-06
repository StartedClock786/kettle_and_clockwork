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
## The attacker (for hit direction, later chunks).
var source: Node2D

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


## Hits every overlapping hurtbox that has not been hit in this activation.
func poll() -> void:
	for area: Area2D in get_overlapping_areas():
		var hurtbox: Hurtbox = area as Hurtbox
		if hurtbox == null:
			continue
		var id: int = hurtbox.get_instance_id()
		if _hit_ids.has(id):
			continue
		_hit_ids[id] = true
		hit.emit(hurtbox)
		hurtbox.receive(self)
