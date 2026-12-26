class_name Campfire
extends Area2D
## A Campfire. Slice 2 plan section 4.1.
##
## In a region ([Region] ancestor) with a [member campfire_id], Interact
## discovers it (saved) and opens this player's Campfire menu: Rest, Party,
## Ledger (Audit Ledger and Errands pages; Slice 3 section 4.1: Travel moved to the carriages). Rest heals and revives every player, resets their
## cooldowns and the region's clusters, records this Campfire as the respawn
## point and saves.
##
## Without a region or an id it is the Slice 1 stub (the test arena):
## Interact rests that player at once. Either way a rest emits
## [signal rested]: signals up, calls down.
##
## Slice 4 (*Over Quota*): once Horace has arrived at this Campfire
## ([method OverQuota.arrive], at a rest) he waits beside it, a
## [HoraceGiver] child ([method HoraceGiver.sync]) on load and after each
## rest.
##
## Slice 4.5 (plan section 4.4): the shared Campfire level draws every flame
## larger, and from level 2 a discovered Campfire heals the parties standing
## near it ([method warm], Banked Embers) without a rest.
##
## It is painted ([ArtCatalog] campfire_base and campfire_flame; without art
## the placeholder is drawn) and lights the ground round it outdoors at night.
## With [member camp] a tent, crates and barrels stand round it ([CampSite]).

signal rested(player: Player)

## The id in the save and in [WorldMap] (&"camp", &"field"). Empty = stub.
@export var campfire_id: StringName = &""
## True for a camp out in a region: tent, crates and barrels round the fire.
## The Camp Hub's fire has none, it stands among the hub's own things.
@export var camp: bool = false

## How much larger the flame is drawn per Campfire level above the first.
const FLAME_STEP: float = 0.35
## The flame's foot, on the logs.
const FLAME_FOOT: Vector2 = Vector2(0, 4)
## The stones' ground line, below the middle of the fire.
const BASE_FOOT: Vector2 = Vector2(0, 14)
const LIGHT_RADIUS: float = 300.0
const LIGHT_COLOR: Color = Color(1.0, 0.72, 0.42)

var base: ActorSprite
var flame: ActorSprite
var light: PointLight2D

var _drawn_level: int = CampLevels.FIRST


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")
	_make_pictures()
	if camp:
		# Each thing in the camp sorts by its own ground line.
		y_sort_enabled = true
		var site := CampSite.new()
		site.name = "CampSite"
		add_child(site)
	# Slice 4 (Over Quota): Horace waits here once he has arrived.
	_sync_horace.call_deferred()


func _physics_process(delta: float) -> void:
	if level() != _drawn_level:
		_show_level()
	warm(delta)


func _process(_delta: float) -> void:
	light.enabled = is_lighting()


## True while it lights the ground: outdoors at night.
func is_lighting() -> bool:
	var region: Region = Region.of(self)
	return region != null and DayPhase.hero_light_on(region.phase(), region.is_outdoor())


func _make_pictures() -> void:
	base = _picture("Base", &"campfire_base")
	flame = _picture("Flame", &"campfire_flame")
	light = PointLight2D.new()
	light.name = "Light"
	light.texture = HeroLight.shared_texture()
	light.color = LIGHT_COLOR
	light.energy = 0.9
	light.enabled = false
	add_child(light)
	_show_level()


func _picture(called: String, art: StringName) -> ActorSprite:
	var sprite := ActorSprite.new()
	sprite.name = called
	add_child(sprite)
	sprite.set_art(art)
	sprite.art_changed.connect(_show_level)
	return sprite


## Stands [param sprite]'s ground line [param foot] from this node. The node
## itself stays here, so the whole fire sorts by its middle.
func _stand(sprite: ActorSprite, foot: Vector2, size: float) -> void:
	if not sprite.is_shown():
		return
	var id: StringName = sprite.art_id
	sprite.scale = Vector2.ONE * ArtCatalog.draw_scale(id) * size
	sprite.offset = Vector2(0.0, (ArtCatalog.frame_height(id) / 2.0 - ArtCatalog.feet(id))
		* ArtCatalog.detail(id)) + foot / sprite.scale
	sprite.show_pose(&"idle", Vector2.ZERO)


## The flame, its light and the placeholder at the Campfire level's size.
func _show_level() -> void:
	_drawn_level = level()
	queue_redraw()
	_stand(base, BASE_FOOT, 1.0)
	_stand(flame, FLAME_FOOT, flame_scale())
	light.texture_scale = LIGHT_RADIUS * flame_scale() * 2.0 / HeroLight.TEXTURE_SIZE


## The shared Campfire level; the first for the stub and without a GameState.
func level() -> int:
	var gs: Node = _game_state()
	return (gs.data as SaveData).campfire_level if gs != null else CampLevels.FIRST


## How large the flame is drawn (1 = the first level).
func flame_scale() -> float:
	return 1.0 + FLAME_STEP * float(level() - CampLevels.FIRST)


## Banked Embers for one tick: from Campfire level 2, a discovered Campfire
## heals the party of every player standing within reach, a share of max HP
## in all until the next rest. It is not a rest: nothing respawns, nobody is
## revived and the respawn point stays.
func warm(delta: float) -> void:
	var gs: Node = _game_state()
	if gs == null or not CampLevels.has_embers(level()) \
			or not (gs.data as SaveData).campfires_discovered.has(campfire_id):
		return
	var e: EconomyTuning = gs.economy()
	for p: Player in Region.of(self).players():
		if global_position.distance_to(p.global_position) <= e.embers_radius:
			p.warm_party(gs.embers_for(campfire_id, p.player_index), delta,
				e.embers_heal, e.embers_time)


## The region's GameState, or null for the stub.
func _game_state() -> Node:
	if campfire_id == &"":
		return null
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _sync_horace() -> void:
	HoraceGiver.sync(self)


## True when this Campfire has the full menu (it is placed in a region).
func has_menu() -> bool:
	return campfire_id != &"" and Region.of(self) != null


func display_name() -> String:
	if WorldMap.has_campfire(campfire_id):
		return WorldMap.campfire_name(campfire_id)
	return "Campfire"


## Called by a player's interact sensor.
func interact(player: Player) -> void:
	if not has_menu():
		rest(player)
		return
	Region.of(self).discover(self)
	CampfireMenu.open_for(player, self)


## Rest here. [param player] is who chose it; [param wake] is the phase they
## picked ("Wake at", Slice 4 section 2), empty to keep the phase.
func rest(player: Player, wake: StringName = &"") -> void:
	var region: Region = Region.of(self) if campfire_id != &"" else null
	if region != null:
		region.rest_at(self, wake)
	else:
		player.rest()
	rested.emit(player)


func _draw() -> void:
	if flame.is_shown():
		return
	# Placeholder: log ring and flame (larger per Campfire level).
	var s: float = flame_scale()
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color(0.45, 0.3, 0.18), 5.0)
	draw_circle(Vector2(0, -4) * s, 8.0 * s, Color(1.0, 0.55, 0.15))
	draw_circle(Vector2(0, -6) * s, 4.0 * s, Color(1.0, 0.85, 0.35))
