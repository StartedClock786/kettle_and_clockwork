class_name CampGateArch
extends ArtProp
## The timber arch over the road to camp (Slice 5 plan section 4.6): the gate's
## name on its board, and two lanterns that shine at night. Looks only: its posts
## stand beside the road, where it is solid already; the way out is the
## [RegionGate] under it.

const LANTERNS: Array[Vector2] = [Vector2(-75, -65), Vector2(75, -65)]
const LIGHT_RADIUS: float = 110.0
## The middle of the board, and how wide its text may be.
const BOARD := Vector2(0, -50)
const BOARD_WIDE: float = 80.0
const TEXT_COLOR := Color(0.16, 0.1, 0.06)

@export var text: String = "Camp"

var lights: Array[PointLight2D] = []


func _ready() -> void:
	super._ready()
	var writing := Node2D.new()
	writing.name = "Writing"
	writing.draw.connect(func() -> void:
		if picture.is_shown():
			writing.draw_string(ThemeDB.fallback_font, BOARD + Vector2(-BOARD_WIDE / 2.0, 6.0), text,
				HORIZONTAL_ALIGNMENT_CENTER, BOARD_WIDE, 18, TEXT_COLOR))
	picture.art_changed.connect(writing.queue_redraw)
	add_child(writing)
	for at: Vector2 in LANTERNS:
		var light := PointLight2D.new()
		light.texture = HeroLight.shared_texture()
		light.texture_scale = LIGHT_RADIUS * 2.0 / HeroLight.TEXTURE_SIZE
		light.color = Campfire.LIGHT_COLOR
		light.energy = 0.6
		light.position = at
		add_child(light)
		lights.append(light)
	_light_up()


func _process(delta: float) -> void:
	super._process(delta)
	(get_node(^"Writing") as Node2D).modulate.a = picture.modulate.a
	_light_up()


func _light_up() -> void:
	var region: Region = Region.of(self)
	var on: bool = picture.is_shown() and region != null \
		and DayPhase.hero_light_on(region.phase(), region.is_outdoor())
	for light: PointLight2D in lights:
		light.enabled = on
