class_name HeroKit
extends Node2D
## Base class for a hero's attack and skill kit. One kit per hero, a child of
## the Player. Only the active hero's kit is stepped; the stowed hero's
## cooldowns live in its HeroSlot and keep ticking there.
##
## Kits are thin: timing and geometry live in the pure classes in src/core.

var player: Node2D
var slot: HeroSlot


## Links the kit to its player and its hero's slot. Call before stepping.
func setup(p_player: Node2D, p_slot: HeroSlot) -> void:
	player = p_player
	slot = p_slot


func stats() -> HeroStats:
	return slot.stats


## One tick of the kit for the active hero. [param aim] is the player's
## snapped aim direction (unit length). [param attack_held] and
## [param skill_held] are the button levels this tick; kits find the edges.
func step(_delta: float, _aim: Vector2, _attack_held: bool, _skill_held: bool) -> void:
	pass


## Multiplier on the hero's move speed this tick (for example while charging).
func move_mult() -> float:
	return 1.0


## True while the kit moves the player itself (the Vampire's dash-strike):
## the player then ignores move and dash input and moves by
## [method forced_motion] instead.
func controls_motion() -> bool:
	return false


## This tick's displacement while [method controls_motion] is true.
func forced_motion(_delta: float) -> Vector2:
	return Vector2.ZERO


## True while a kit move makes the hero invulnerable (the dash-strike).
func is_invulnerable() -> bool:
	return false


## Stops whatever the kit is doing, without starting any cooldown that has not
## started yet. Called when the hero is swapped out, falls, or the party rests.
func cancel() -> void:
	pass


## Snapshot of every enemy for aim-assist (dead ones are left out).
func enemy_targets() -> Array[TargetInfo]:
	var out: Array[TargetInfo] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node.has_method("target_info"):
			var info: TargetInfo = node.call("target_info") as TargetInfo
			if info != null and info.alive:
				out.append(info)
	return out


## [param dir] bent toward the best enemy in the aim-assist cone, from the
## live tuning values (plan section 4.1).
func assisted(dir: Vector2) -> Vector2:
	var origin: Vector2 = global_position
	return AimUtil.assist(origin, dir, enemy_targets(),
		Tuning.globals.aim_cone_half_angle, Tuning.globals.aim_assist_range)


## A player-attack hitbox with a circle shape, on the layers from section 2.
static func make_hitbox(hitbox_name: String) -> Hitbox:
	var hitbox := Hitbox.new()
	hitbox.name = hitbox_name
	hitbox.collision_layer = CollisionLayers.PLAYER_ATTACKS
	hitbox.collision_mask = CollisionLayers.ENEMIES
	hitbox.monitoring = false
	hitbox.monitorable = false
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	hitbox.add_child(shape)
	return hitbox


static func set_hitbox_radius(hitbox: Hitbox, radius: float) -> void:
	var shape: CollisionShape2D = hitbox.get_child(0) as CollisionShape2D
	(shape.shape as CircleShape2D).radius = maxf(radius, 0.5)
