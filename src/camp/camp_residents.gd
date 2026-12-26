class_name CampResidents
extends Node2D
## Spawns camp's residents and gags (Slice 4 plan section 4.3; section 3
## rule 5: residents are data). Every resident of the catalog
## ([member Tuning.camp_residents]) whose conditions hold
## ([method ResidentRules.conditions_hold]) gets a node at its spot; it is
## shown while the phase is one it keeps and hidden otherwise
## ([method CampResident.set_present]). The Refund is the [RefundClerk]
## scene at the notice post.
##
## [method refresh] runs every physics tick (a flag or a quest can change
## while the party is at camp, for example through F1) and on every phase
## change, which also reaches the bell hammer.

## Where each resident stands, in this node's space.
const SPOTS: Dictionary = {
	&"ivy": Vector2(552, 440),
	&"hero_34": Vector2(640, 400),
	&"mortimer": Vector2(724, 468),
	&"florian": Vector2(980, 580),
	&"ame1_intern": Vector2(640, 680),
	&"horace": Vector2(512, 352),
	&"gus_lantern": Vector2(864, 262),
	&"bell_hammer": Vector2(200, 300),
	&"the_refund": Vector2(320, 400),
	&"agnes": Vector2(780, 610),
}
const SCRIPTS: Dictionary = {
	&"ivy": preload("res://src/camp/ivy_resident.gd"),
	&"hero_34": preload("res://src/camp/hero34_resident.gd"),
	&"mortimer": preload("res://src/camp/mortimer_resident.gd"),
	&"florian": preload("res://src/camp/florian_resident.gd"),
	&"ame1_intern": preload("res://src/camp/ame_intern_resident.gd"),
	&"horace": preload("res://src/camp/horace_resident.gd"),
	&"gus_lantern": preload("res://src/camp/gus_lantern_resident.gd"),
	&"bell_hammer": preload("res://src/camp/bell_hammer_resident.gd"),
	&"agnes": preload("res://src/camp/agnes_resident.gd"),
}
const REFUND: StringName = &"the_refund"

## Resident id -> its node (a [CampResident], or the [RefundClerk]).
var spawned: Dictionary = {}
## Overrides the catalog (tests).
var catalog_override: CampResidentCatalog = null


func _ready() -> void:
	add_to_group(&"camp_residents_spawners")
	var gs: Node = _game_state()
	if gs != null and gs.has_signal(&"phase_changed"):
		gs.phase_changed.connect(_on_phase_changed)
	refresh()


func _physics_process(_delta: float) -> void:
	refresh()


func catalog() -> CampResidentCatalog:
	if catalog_override != null:
		return catalog_override
	return Tuning.camp_residents


## The resident's node, or null when it is not at camp.
func resident(id: StringName) -> Node2D:
	var n: Variant = spawned.get(id)
	return n as Node2D if n != null and is_instance_valid(n) else null


## Spawns a node for every resident whose conditions hold, removes the
## others, and shows each for the phase.
func refresh() -> void:
	var data: SaveData = _data()
	var phase: StringName = data.time_phase if data != null else DayPhase.DAY
	var cat: CampResidentCatalog = catalog()
	if cat == null:
		return
	for def: CampResidentDef in cat.residents:
		var id: StringName = def.resident_id
		var holds: bool = ResidentRules.conditions_hold(def, data)
		var node: Node2D = resident(id)
		if not holds:
			if node != null:
				node.queue_free()
				spawned.erase(id)
			continue
		if node == null:
			node = _spawn(id)
			if node == null:
				continue
		var cr: CampResident = node as CampResident
		if cr != null:
			cr.set_present(ResidentRules.keeps_phase(def, phase))
		else:
			node.visible = ResidentRules.keeps_phase(def, phase)


func _spawn(id: StringName) -> Node2D:
	var node: Node2D = null
	if id == REFUND:
		node = RefundClerk.new()
	elif SCRIPTS.has(id):
		node = (SCRIPTS[id] as GDScript).new() as Node2D
	else:
		node = CampResident.new()
		(node as CampResident).resident_id = id
	node.name = String(id).to_pascal_case()
	node.position = SPOTS.get(id, Vector2.ZERO) as Vector2
	add_child(node)
	spawned[id] = node
	return node


func _on_phase_changed(phase: StringName) -> void:
	refresh()
	var hammer: BellHammerResident = resident(&"bell_hammer") as BellHammerResident
	if hammer != null:
		hammer.on_phase_changed(phase)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null
