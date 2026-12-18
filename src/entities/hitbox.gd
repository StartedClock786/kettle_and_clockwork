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
## True for attacks that stagger (Slice 3 section 4.4: the Brute's charged
## Shockwave). An enemy that can be staggered (the Heavy) is staggered when
## this hit lands and it survives; every other enemy ignores it.
var staggers: bool = false
## Slice 4 chunk 13 (the Tax Arena's Applause Meter): true for a stylish
## finishing blow, the Brute's charged Shockwave and the Vampire's
## dash-strike. A kill by such a hit is worth more to the crowd.
var finisher: bool = false

## Optional arc filter: a hurtbox is hit only when its center lies inside this
## arc (see ArcUtil.contains), measured from the hitbox position. The defaults
## (360 degrees, infinite reach) accept everything the shape overlaps.
var arc_dir: Vector2 = Vector2.RIGHT
var arc_deg: float = 360.0
var arc_radius: float = INF

## Shield cover (plan section 4.4, Brute shockwaves only): when true, a target
## sheltered behind an intact shield that faces this hit's source is skipped
## for the whole activation (no damage, no knockback, no number). The shields
## are captured when the hitbox activates, so a shield this same hit breaks
## still shelters what is behind it.
var shield_cover: bool = false
## Line half-width for shield cover, in px (taken from tuning at activation).
var cover_half_width: float = 24.0

## Optional target filter (the Brute's single-target punch): when
## [member filter_targets] is on, only hurtboxes whose owner's instance id is
## a key of [member target_ids] can be hit.
var filter_targets: bool = false
var target_ids: Dictionary = {}

## Bleed (Slice 3 section 4.2, the Vampire's claw and dash-strike): an enemy
## this hit lands on (and survives) gets this many bleed stacks, ticking on
## [member bleed_stats]' bleed values. 0 = no bleed.
var bleed_stacks: int = 0
var bleed_stats: HeroStats = null

## An enemy bullet (Slice 3 section 4.3): a dashing hero takes
## [member GlobalTuning.dash_bullet_mult] of it instead of dodging it. Every
## other hit (melee, waves) is still fully dodged by the dash.
var enemy_bullet: bool = false
## A garlic bullet (Slice 3 section 4.5, a garlic Shooter's shot): when it
## hits the Vampire, his bleed cannot be applied for a while.
var garlic: bool = false

var _active: bool = false
var _cover_shields: Array[ShieldInfo] = []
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
	_cover_shields.clear()
	if shield_cover:
		_cover_shields = _capture_shields()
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
		if _hit_ids.has(id) or not in_arc(hurtbox) or not is_allowed(hurtbox):
			continue
		_hit_ids[id] = true
		if is_covered(hurtbox):
			continue
		hit.emit(hurtbox)
		hurtbox.receive(self)


## True when the target filter lets [param hurtbox] be hit.
func is_allowed(hurtbox: Hurtbox) -> bool:
	if not filter_targets:
		return true
	var owner_node: Node = hurtbox.get_parent()
	return owner_node != null and target_ids.has(owner_node.get_instance_id())


## True when shield cover shelters [param hurtbox]'s owner from this hit.
func is_covered(hurtbox: Hurtbox) -> bool:
	if not shield_cover or _cover_shields.is_empty():
		return false
	var owner_node: Node = hurtbox.get_parent()
	var target_id: int = owner_node.get_instance_id() if owner_node != null else 0
	return ShieldCover.covered(_cover_origin(), hurtbox.global_position, target_id,
		_cover_shields, cover_half_width)


## The shields this activation checks for cover (empty unless [member
## shield_cover] is on).
func cover_shields() -> Array[ShieldInfo]:
	return _cover_shields


func _cover_origin() -> Vector2:
	return source.global_position if is_instance_valid(source) else global_position


func _capture_shields() -> Array[ShieldInfo]:
	var out: Array[ShieldInfo] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node.has_method("shield_info"):
			var info: ShieldInfo = node.call("shield_info") as ShieldInfo
			if info != null and info.intact:
				out.append(info)
	return out
