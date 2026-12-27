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
## "" (a GlobalTuning field, a matchup or a hero field), "loot", "runner", "garlic",
## "citizens", "tax_collector", "day_night", "flare", "quest_minigames", "ame1", "brassbottom" (Slice 4), "economy" (Slice 4.5), "art" (Slice 5), "guide" (Slice 5.5),
## "challenge", "enemy" or "upgrade".
var source: String = ""
## The [EnemyStats] id when [member source] is "enemy" (Slice 3).
var enemy_id: String = ""
## The ChallengeDef id when [member source] is "challenge".
var challenge_id: String = ""
## The [UpgradeDef] id when [member source] is "upgrade" (Slice 4.5); the
## [member field] is then "cost:<wallet id>".
var upgrade_id: String = ""
## Panel heading; "" = the Slice 1 headings.
var group: String = ""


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


## True for a plain [GlobalTuning] field.
func is_global() -> bool:
	return not is_matchup() and not is_hero() and source.is_empty()


## Sets the panel heading. Returns self, for chaining.
func in_group(p_group: String) -> TuningParam:
	group = p_group
	return self


## A parameter for a field of the resource [param p_source] ("loot" or
## "runner"). Whole-number fields set [param p_is_int].
static func of(p_source: String, p_field: String, p_min: float, p_max: float,
		p_step: float, p_is_int: bool = false) -> TuningParam:
	var p := TuningParam.new("%s/%s" % [p_source, p_field], p_field, p_min, p_max, p_step,
		"", p_is_int)
	p.source = p_source
	return p


## A parameter for a field of the [ChallengeDef] [param p_challenge_id].
static func challenge(p_challenge_id: String, p_field: String, p_min: float, p_max: float,
		p_step: float) -> TuningParam:
	var p := TuningParam.new("challenge/%s/%s" % [p_challenge_id, p_field], p_field,
		p_min, p_max, p_step)
	p.source = "challenge"
	p.challenge_id = p_challenge_id
	return p


## A parameter for what the merchant upgrade [param p_upgrade_id] costs in
## [param p_resource] (a wallet id): a whole number, at least 1.
static func upgrade_cost(p_upgrade_id: String, p_resource: String, p_max: float) -> TuningParam:
	var p := TuningParam.new("upgrade/%s/cost:%s" % [p_upgrade_id, p_resource],
		"cost:" + p_resource, 1.0, p_max, 1.0, "", true)
	p.source = "upgrade"
	p.upgrade_id = p_upgrade_id
	return p


## A parameter for a [HeroStats] field of [param p_hero_id].
static func hero(p_key: String, p_hero_id: String, p_field: String, p_min: float,
		p_max: float, p_step: float, p_is_int: bool = false) -> TuningParam:
	var p := TuningParam.new(p_key, p_field, p_min, p_max, p_step, "", p_is_int)
	p.hero_id = p_hero_id
	return p


## A parameter for an [EnemyStats] field of [param p_enemy_id] (Slice 3).
## Its key is "<enemy>/<field>", like a hero's.
static func enemy(p_enemy_id: String, p_field: String, p_min: float, p_max: float,
		p_step: float, p_is_int: bool = false) -> TuningParam:
	var p := TuningParam.new("%s/%s" % [p_enemy_id, p_field], p_field, p_min, p_max, p_step,
		"", p_is_int)
	p.source = "enemy"
	p.enemy_id = p_enemy_id
	return p
