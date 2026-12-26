class_name HeroLight
extends PointLight2D
## The soft light around a hero at night (Slice 4 plan section 4.1), radius
## [member DayNightTuning.hero_light_radius]. Its [Region] adds one to every
## player rig; it is on only outdoors at night ([method DayPhase.hero_light_on]).

## Texture size in pixels; scaled to the radius.
const TEXTURE_SIZE: int = 256

static var _texture: GradientTexture2D = null


func _ready() -> void:
	texture = shared_texture()
	energy = 0.9
	refresh()


func _process(_delta: float) -> void:
	refresh()


## The radius in pixels now.
func radius() -> float:
	return texture_scale * TEXTURE_SIZE / 2.0


func refresh() -> void:
	var region: Region = Region.of(self)
	enabled = region != null and DayPhase.hero_light_on(region.phase(), region.is_outdoor())
	var tuning: Node = get_node_or_null(^"/root/Tuning")
	var t: DayNightTuning = tuning.get(&"day_night") as DayNightTuning if tuning != null else null
	var r: float = t.hero_light_radius if t != null else 220.0
	if _candle_lit(region):
		r = Tuning.economy.candle_radius
	texture_scale = maxf(r, 1.0) * 2.0 / TEXTURE_SIZE


## True while an Untaxed Candle burns (Slice 4.5 plan section 4.6): until the
## next rest, for every player.
func _candle_lit(region: Region) -> bool:
	return region != null and region.game_state != null \
			and (region.game_state.data as SaveData).until_rest.has(ConsumableRules.CANDLE)


## A soft radial falloff, white in the middle, gone at the edge.
static func shared_texture() -> GradientTexture2D:
	if _texture != null:
		return _texture
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	_texture = GradientTexture2D.new()
	_texture.gradient = gradient
	_texture.width = TEXTURE_SIZE
	_texture.height = TEXTURE_SIZE
	_texture.fill = GradientTexture2D.FILL_RADIAL
	_texture.fill_from = Vector2(0.5, 0.5)
	_texture.fill_to = Vector2(1.0, 0.5)
	return _texture
