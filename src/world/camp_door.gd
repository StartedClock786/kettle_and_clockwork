class_name CampDoor
extends RegionGate
## A kettle pad: a flat, round pad with a kettle on it that leads to the one Camp
## Hub (user, 28 Dec 2026; a giant kettle before, which stood out too much). The
## bonfire is only in camp; out in a region a kettle pad is the way in. It lies on
## the ground: heroes walk over it from every side, and its middle takes them.
##
## The way out of camp, by its kettle ([member door_id] empty) or its gate, is
## always where the party came in: a kettle, the front gate or a carriage stop.
## That is kept in the save as a flag; at first it is [constant
## WorldMap.FIRST_CAMP_EXIT]. A wipe counts as going in by the kettle of the
## district the party was in.

const ART: StringName = &"camp_pad"
const FLAG_PREFIX: String = "camp_exit_"
## From the middle of the pad up to its name, in world px.
const LABEL_UP: float = 36.0
const LIGHT_RADIUS: float = 130.0

## Its id in [constant WorldMap.CAMP_DOORS]; empty for the one in camp.
@export var door_id: StringName = &""

var pad: ArtProp
var light: PointLight2D


func _ready() -> void:
	y_sort_enabled = true
	size = Vector2(56, 24)
	front_art = ART
	if door_id != &"":
		target_scene = WorldMap.CAMP
		target_spawn = WorldMap.CAMP_DOOR_SPAWN
		label = "To Camp"
	super._ready()
	pad = ArtProp.new()
	pad.name = "Pad"
	pad.art_id = ART
	pad.z_index = -1  # on the ground, under everyone's feet
	add_child(pad)
	light = PointLight2D.new()
	light.name = "Light"
	light.texture = HeroLight.shared_texture()
	light.texture_scale = LIGHT_RADIUS * 2.0 / HeroLight.TEXTURE_SIZE
	light.color = Campfire.LIGHT_COLOR
	light.energy = 0.6
	light.enabled = false
	add_child(light)


func label_height() -> float:
	return LABEL_UP if ArtCatalog.shown(front_art) else super.label_height()


func _process(delta: float) -> void:
	super._process(delta)
	var region: Region = Region.of(self)
	light.enabled = region != null \
			and DayPhase.hero_light_on(region.phase(), region.is_outdoor())


## Every way out of camp leads to where the party came in: points
## [param gate] there.
static func aim(gate: RegionGate, data: SaveData) -> void:
	var spawn: StringName = way_back(data)
	var exits: Dictionary = WorldMap.camp_exits()
	gate.target_scene = exits[spawn][0]
	gate.target_spawn = spawn
	if gate is CampDoor:
		gate.label = exits[spawn][1]
	elif spawn != WorldMap.FIRST_CAMP_EXIT:
		gate.label = "Exit"
	gate.queue_redraw()


## The spawn marker where the party last went into camp.
static func way_back(data: SaveData) -> StringName:
	if data != null:
		for spawn: StringName in WorldMap.camp_exits():
			if data.flag(StringName(FLAG_PREFIX + String(spawn))):
				return spawn
	return WorldMap.FIRST_CAMP_EXIT


## Keeps [param spawn] as where the party went into camp.
static func remember(data: SaveData, spawn: StringName) -> void:
	var exits: Dictionary = WorldMap.camp_exits()
	if data == null or not exits.has(spawn):
		return
	for other: StringName in exits:
		var f := StringName(FLAG_PREFIX + String(other))
		if other == spawn or data.flag(f):
			data.set_flag(f, other == spawn)
