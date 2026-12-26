class_name HudModel
extends RefCounted
## Plain-data snapshot of what one player's HUD shows (plan chunk 10): the
## active hero's HP, the partner portrait with its HP, ready pips for the
## active hero's skill and dash, the shared swap cooldown and the opportunity
## cue. Built from a [PartyState] so the HUD drawing code holds no rules.
##
## Cooldown fractions are the fraction still remaining (1.0 just started,
## 0.0 ready), as [method Cooldown.fraction] gives them.

var active_hero: StringName = &""
var active_hp: float = 0.0
var active_max_hp: float = 0.0
var active_hp_fraction: float = 0.0

var partner_hero: StringName = &""
var partner_hp: float = 0.0
var partner_max_hp: float = 0.0
var partner_hp_fraction: float = 0.0
var partner_down: bool = false

var skill_ready: bool = true
var skill_fraction: float = 0.0
var dash_ready: bool = true
var dash_fraction: float = 0.0

## True when a Quick-Swap would succeed right now (cooldown ready and a living
## partner).
var swap_ready: bool = true
var swap_fraction: float = 0.0

## Tonics carried (Slice 4.5 plan section 2, row 14): the pip shows only
## while there is at least one. Its fraction is the gap between two drinks.
var tonics: int = 0
var tonic_ready: bool = true
var tonic_fraction: float = 0.0

## The opportunity cue: the partner portrait flashes while this is true.
var cue: bool = false


static func from_party(party: PartyState, p_cue: bool = false, p_tonics: int = 0,
		belt: TonicBelt = null) -> HudModel:
	var m := HudModel.new()
	m.tonics = maxi(p_tonics, 0)
	if belt != null:
		m.tonic_ready = belt.wait <= 0.0
		m.tonic_fraction = _fraction(belt.wait, belt.gap)
	if party == null:
		return m
	var active: HeroSlot = party.active_slot()
	var partner: HeroSlot = party.stowed_slot()

	m.active_hero = active.hero_id()
	m.active_hp = active.health.current
	m.active_max_hp = active.health.max_hp
	m.active_hp_fraction = _fraction(active.health.current, active.health.max_hp)

	if partner != null:
		m.partner_hero = partner.hero_id()
		m.partner_hp = partner.health.current
		m.partner_max_hp = partner.health.max_hp
		m.partner_hp_fraction = _fraction(partner.health.current, partner.health.max_hp)
		m.partner_down = partner.is_dead()

	m.skill_ready = active.skill_cd.is_ready()
	m.skill_fraction = active.skill_cd.fraction()
	m.dash_ready = active.dash.cooldown.is_ready()
	m.dash_fraction = active.dash.cooldown.fraction()

	m.swap_ready = party.can_swap()
	m.swap_fraction = party.swap_cd.fraction()

	m.cue = p_cue
	return m


## True while the tonic pip is drawn.
func shows_tonics() -> bool:
	return tonics > 0


static func _fraction(value: float, total: float) -> float:
	if total <= 0.0:
		return 0.0
	return clampf(value / total, 0.0, 1.0)
