class_name EelShack
extends ArtProp
## The front of the Eel-Monger's Shack. From stage 3 on ([EelLady]) its roof is
## mended, and at stage 5 it is a proper little house (Eel Lady Plan, parts 3 and 4):
## only the picture changes, never its solid ground or its doorway.
##
## It looks once, when the region is loaded, so it never changes in front of
## anybody: she moves up only in a rest, and nobody rests here.

const MENDED: StringName = &"mended"
const NICE: StringName = &"nice"


func _ready() -> void:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		var her: EelLady = (region.game_state.get(&"data") as SaveData).eel_lady
		if her.is_boss():
			state = NICE
		elif her.is_known():
			state = MENDED
	super._ready()
