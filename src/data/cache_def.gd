class_name CacheDef
extends Resource
## One hidden cache. Slice 4 plan section 4.2: a cache holds one Lost
## Receipt (the collectible set) or, for a few, an Upgrade Core. Opened
## caches are saved in SaveData.caches_opened.

enum Phase { DAY, NIGHT, BOTH }
enum Contents { RECEIPT, CORE }

## Saved in caches_opened, so it must be unique and stable. Matches the
## CacheSpot's cache_id in the scene.
@export var cache_id: StringName = &""
## The district id (area doc section 2) it counts toward on the Ledger.
@export var district: StringName = &""
## A night cache shows and opens only at night; a day cache only by day.
@export var phase: Phase = Phase.DAY
@export var contents: Contents = Contents.RECEIPT
## The gag shop it is inside (an interior name), or empty when outdoors.
@export var interior: String = ""
## True for the spots Slice 3 did not reserve (placed in Slice 4 chunk 17).
@export var new_spot: bool = false


func is_receipt() -> bool:
	return contents == Contents.RECEIPT
