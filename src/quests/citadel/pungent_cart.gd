class_name PungentCart
extends Node2D
## Brother Pungent's cart (Slice 4 plan section 4.9: "on a cart pushed by 2
## acolyte Walkers in a 160 px circle; his cloud moves with the cart; the
## cart stops when both acolytes are down"). The cart's centre is this
## node's position; it rolls round a circle of [member radius] (160 px
## across) at the acolytes' walking speed while either acolyte stands,
## carrying [BrotherPungent] (and his garlic cloud, his child) on it and
## keeping the acolytes behind it. Bout 2 of *En Garde, En Gaol* (its
## [EnGardeArena] builds it).

const MONK_SCENE: String = "res://scenes/brother_pungent.tscn"
const ACOLYTE_SCENE: String = "res://scenes/pungent_acolyte.tscn"
## The acolytes push this far behind the cart, side by side.
const PUSH_BEHIND: float = 34.0
const PUSH_SIDE: float = 14.0
const CART_COLOR: Color = Color(0.45, 0.3, 0.16)

## The circle's radius (160 px across).
@export var radius: float = 80.0

var monk: BrotherPungent = null
var acolytes: Array[PungentAcolyte] = []
## Where on the circle the cart is (radians).
var angle: float = 0.0


## Builds the cart's three riders as quest enemies of [param quest_id] /
## [param quest_stage] under [param parent] (the region) and places them.
## Returns them (the monk first).
func build(parent: Node, quest_id: StringName, quest_stage: int) -> Array[Enemy]:
	var out: Array[Enemy] = []
	monk = (load(MONK_SCENE) as PackedScene).instantiate() as BrotherPungent
	monk.name = "BrotherPungent"
	_mark(monk, quest_id, quest_stage)
	parent.add_child(monk, true)
	out.append(monk)
	for i: int in 2:
		var a: PungentAcolyte = (load(ACOLYTE_SCENE) as PackedScene).instantiate() as PungentAcolyte
		a.name = "Acolyte%d" % (i + 1)
		_mark(a, quest_id, quest_stage)
		parent.add_child(a, true)
		acolytes.append(a)
		out.append(a)
	place()
	return out


## True while either acolyte stands: the cart rolls.
func rolling() -> bool:
	for a: PungentAcolyte in acolytes:
		if is_instance_valid(a) and a.alive:
			return true
	return false


## Where the cart is now (world).
func cart_position() -> Vector2:
	return global_position + Vector2.from_angle(angle) * radius


## The acolytes' walking speed (their Walker stats).
func push_speed() -> float:
	for a: PungentAcolyte in acolytes:
		if is_instance_valid(a) and a.stats != null:
			return a.stats.move_speed
	return Tuning.enemy(&"walker").move_speed


## One tick: round the circle while pushed, then everyone in place.
func tick(delta: float) -> void:
	if rolling() and radius > 0.0:
		angle = fmod(angle + push_speed() * delta / radius, TAU)
	place()


## Puts the monk on the cart and the standing acolytes behind it.
func place() -> void:
	var at: Vector2 = cart_position()
	var tangent: Vector2 = Vector2.from_angle(angle + PI / 2.0)
	var out: Vector2 = Vector2.from_angle(angle)
	if monk != null and is_instance_valid(monk) and monk.alive:
		monk.global_position = at
	for i: int in acolytes.size():
		var a: PungentAcolyte = acolytes[i]
		if not is_instance_valid(a) or not a.alive:
			continue
		var side: float = -PUSH_SIDE if i == 0 else PUSH_SIDE
		a.global_position = at - tangent * PUSH_BEHIND + out * side
		a.facing = tangent
	queue_redraw()


## Everyone gone (the bout is over or reset).
func clear() -> void:
	if monk != null and is_instance_valid(monk):
		monk.queue_free()
	for a: PungentAcolyte in acolytes:
		if is_instance_valid(a):
			a.queue_free()
	monk = null
	acolytes.clear()


func _physics_process(delta: float) -> void:
	tick(delta)


func _mark(e: Enemy, quest_id: StringName, quest_stage: int) -> void:
	e.quest_enemy = true
	e.quest_id = quest_id
	e.quest_stage = quest_stage


func _draw() -> void:
	# Placeholder: the cart under the monk, its wheel ruts round the circle.
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.5, 0.42, 0.3, 0.35), 2.0)
	var at: Vector2 = cart_position() - global_position
	draw_rect(Rect2(at + Vector2(-20, -2), Vector2(40, 16)), CART_COLOR)
	draw_circle(at + Vector2(-14, 14), 5.0, Color(0.25, 0.18, 0.1))
	draw_circle(at + Vector2(14, 14), 5.0, Color(0.25, 0.18, 0.1))
