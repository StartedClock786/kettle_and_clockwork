class_name NetRack
extends ArtProp
## The eel lady's rack beside her shack, and the barrel next to it on which she
## sets her basket down, from stage 2 on ([EelLady]; Eel Lady Plan, sections 2
## and 13). Before that there is nothing here: no picture and no solid ground.
##
## It looks once, when the region is loaded, like [EelShack], so it never
## appears in front of anybody.
##
## The net itself is a picture of its own. She takes it along when she goes
## fishing and hangs it up again when she comes home: [CitizenCatch] says when
## ([member net_hangs]). An empty rack means that she is out.

const GROUP: StringName = &"net_rack"
const RACK: StringName = &"net_rack"
## Where the net's knot hangs, from the rack's ground line.
const HOOK := Vector2(0, -78)

## The net is on the rack.
var net_hangs: bool = true:
	set(value):
		net_hangs = value
		if _net != null:
			_net.visible = value

var _net: Node2D = null


func _ready() -> void:
	var region: Region = Region.of(self)
	visible = region != null and region.game_state != null \
		and (region.game_state.get(&"data") as SaveData).eel_lady.has_net()
	if not visible:
		footprint = Rect2()
	super._ready()
	if art_id != RACK or not visible:
		return
	add_to_group(GROUP)
	_net = Node2D.new()
	_net.name = "Net"
	_net.position = HOOK
	_net.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_net.scale = Vector2.ONE * ArtCatalog.draw_scale(CitizenCatch.PARTS)
	_net.visible = net_hangs
	_net.draw.connect(func() -> void: CitizenCatch.draw_hanging(_net, Vector2.ZERO, 1.0, 1.0))
	add_child(_net)
	picture.art_changed.connect(_net.queue_redraw)
