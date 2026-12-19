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

signal rested(player: Player)

## The id in the save and in [WorldMap] (&"camp", &"field"). Empty = stub.
@export var campfire_id: StringName = &""


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")
	# Slice 4 (Over Quota): Horace waits here once he has arrived.
	_sync_horace.call_deferred()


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
	# Placeholder: log ring and flame.
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color(0.45, 0.3, 0.18), 5.0)
	draw_circle(Vector2(0, -4), 8.0, Color(1.0, 0.55, 0.15))
	draw_circle(Vector2(0, -6), 4.0, Color(1.0, 0.85, 0.35))
