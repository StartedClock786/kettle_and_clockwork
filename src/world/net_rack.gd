class_name NetRack
extends ArtProp
## The eel lady's net, hung on a rack beside her shack from stage 2 on
## ([EelLady]; Eel Lady Plan, stage 2). Before that there is nothing here: no
## picture and no solid ground.
##
## It looks once, when the region is loaded, like [EelShack], so it never
## appears in front of anybody.


func _ready() -> void:
	var region: Region = Region.of(self)
	visible = region != null and region.game_state != null \
		and (region.game_state.get(&"data") as SaveData).eel_lady.has_net()
	if not visible:
		footprint = Rect2()
	super._ready()
