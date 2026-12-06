class_name HeroSlot
extends RefCounted
## Everything one hero owns inside a party: HP and its own cooldowns.
## Cooldowns keep ticking while the hero is stowed.

var stats: HeroStats
var health: Health
var skill_cd: Cooldown
var attack_cd: Cooldown
var dash: DashState


func _init(p_stats: HeroStats) -> void:
	stats = p_stats
	health = Health.new(stats.max_hp)
	skill_cd = Cooldown.new(stats.skill_cooldown)
	attack_cd = Cooldown.new(stats.attack_interval)
	dash = DashState.new(stats.dash_distance, stats.dash_duration, stats.dash_cooldown)


func hero_id() -> StringName:
	return stats.hero_id


func is_dead() -> bool:
	return health.is_dead()


## Ticks every cooldown. Does not move the dash (see DashState.advance).
func tick(delta: float) -> void:
	skill_cd.tick(delta)
	attack_cd.tick(delta)
	dash.cooldown.tick(delta)


## Full heal, revive and cooldown reset.
func rest() -> void:
	health.heal_full()
	skill_cd.reset()
	attack_cd.reset()
	dash.cooldown.reset()
	dash.cancel()
