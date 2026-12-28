class_name FlareBurst
extends Node2D
## A flare's burst (Slice 4 plan section 4.6), radius
## [member FlareTuning.burst_radius]. [method explode] does it all at once:
##
## - [member FlareTuning.burst_damage] to every targetable enemy inside,
##   through a [Hitbox] from the firing hero (matchups apply, the kill is
##   that hero's);
## - every non-boss enemy still alive inside is scared for
##   [member FlareTuning.scare_time] ([method Enemy.scare]);
## - a Garlic-Censer Monk inside loses its cloud for
##   [member FlareTuning.cloud_burn_time] ([method GarlicSource.burn]);
## - every [Flammable] within [member FlareTuning.ignite_radius] is lit.
##
## Then a light of [member FlareTuning.light_radius] stays for
## [member FlareTuning.light_time] and the burst goes.

var source: Node2D = null
var source_id: StringName = &"gunslinger"
## Enemies it damaged, scared, the sources it burnt and props it lit (tests).
var hit: Array[Enemy] = []
var scared: Array[Enemy] = []
var burnt: Array[GarlicSource] = []
var lit: Array[Flammable] = []
var light: PointLight2D = null
var light_left: float = 0.0
var auto_step: bool = true
var exploded: bool = false


func _tuning() -> FlareTuning:
	var t: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var f: FlareTuning = t.get(&"flare") as FlareTuning if t != null else null
	return f if f != null else FlareTuning.new()


## The burst: damage, scare, burn, light. Once.
func explode() -> void:
	if exploded or not is_inside_tree():
		return
	exploded = true
	var t: FlareTuning = _tuning()
	var center: Vector2 = global_position
	var hitbox := Hitbox.new()
	hitbox.name = "Hitbox"
	hitbox.damage = t.burst_damage
	hitbox.source = source if is_instance_valid(source) else null
	hitbox.source_id = source_id
	hitbox.collision_layer = 0
	hitbox.collision_mask = 0
	add_child(hitbox)
	var inside: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e != null and e.alive and e.is_targetable() \
				and FlareRules.in_burst(center, e.global_position, t.burst_radius):
			inside.append(e)
	for e: Enemy in inside:
		e.receive_hit(hitbox)
		hit.append(e)
		if e.alive and e.scare(center, t.scare_time):
			scared.append(e)
		if e.garlic_source != null and e.garlic_source.burn(t.cloud_burn_time):
			burnt.append(e.garlic_source)
	for node: Node in get_tree().get_nodes_in_group(&"flammables"):
		var f: Flammable = node as Flammable
		if f != null and FlareRules.in_burst(center, f.global_position, t.ignite_radius) \
				and f.ignite():
			lit.append(f)
	for node: Node in get_tree().get_nodes_in_group(RiverArt.GROUP):
		(node as RiverArt).blast(center, t.burst_radius)
	light = PointLight2D.new()
	light.name = "Light"
	light.texture = HeroLight.shared_texture()
	light.texture_scale = maxf(t.light_radius, 1.0) * 2.0 / HeroLight.TEXTURE_SIZE
	light.energy = 1.2
	light.color = Color(1.0, 0.75, 0.45)
	add_child(light)
	light_left = t.light_time
	queue_redraw()


## True while its light shines.
func is_lit() -> bool:
	return light_left > 0.0


func step(delta: float) -> void:
	if not exploded:
		return
	light_left = maxf(light_left - delta, 0.0)
	queue_redraw()
	if light_left <= 0.0:
		queue_free()


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func _draw() -> void:
	if not exploded:
		return
	var r: float = _tuning().burst_radius
	var a: float = clampf(light_left, 0.0, 1.0)
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.6, 0.2, 0.18 * a))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(1.0, 0.75, 0.3, 0.6 * a), 2.0)
