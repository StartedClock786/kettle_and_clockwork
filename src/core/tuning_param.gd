class_name TuningParam
extends RefCounted
## One value the F1 tuning panel can change: its key, slider range and step,
## and where it lives: a [GlobalTuning] field by default; a matchup multiplier
## when [member matchup_side] is "dealt" or "taken" (then [member field] is the
## matchup key such as "brute/walker"); or a [HeroStats] field of the hero
## [member hero_id] when that is set.

var key: String = ""
var field: String = ""
var matchup_side: String = ""
var min_value: float = 0.0
var max_value: float = 1.0
var step: float = 0.01
var is_int: bool = false
var hero_id: String = ""


func _init(p_key: String, p_field: String, p_min: float, p_max: float, p_step: float,
		p_matchup_side: String = "", p_is_int: bool = false) -> void:
	key = p_key
	field = p_field
	min_value = p_min
	max_value = p_max
	step = p_step
	matchup_side = p_matchup_side
	is_int = p_is_int


func is_matchup() -> bool:
	return not matchup_side.is_empty()


func is_hero() -> bool:
	return not hero_id.is_empty()


## A parameter for a [HeroStats] field of [param p_hero_id].
static func hero(p_key: String, p_hero_id: String, p_field: String, p_min: float,
		p_max: float, p_step: float) -> TuningParam:
	var p := TuningParam.new(p_key, p_field, p_min, p_max, p_step)
	p.hero_id = p_hero_id
	return p
