class_name DayPhase
extends RefCounted
## Day and night (Slice 4 plan sections 2 and 4.1). Pure rules: which phase
## comes next, what the Rest menu's "Wake at" offers, what shows in which
## phase and how dark a place is.
##
## There are two phases, [constant SaveData.PHASE_DAY] and
## [constant SaveData.PHASE_NIGHT], saved as [member SaveData.time_phase]. The
## phase changes only through a Campfire rest (the player picks it) or the F1
## panel; nothing here changes it.
##
## Brightness is a multiply colour. Outdoors at night the whole region is
## multiplied by [member DayNightTuning.night_tint] (the ambient); indoors the
## ambient is always white. A dark place (a [DarkZone]) has an absolute target
## colour; [method zone_multiply] gives the extra multiply it needs on top of
## the ambient, so the place ends up at its target whatever the phase.

## When a phase-only node shows ([PhaseOnly], caches).
enum Show { DAY, NIGHT, BOTH }

const DAY: StringName = SaveData.PHASE_DAY
const NIGHT: StringName = SaveData.PHASE_NIGHT


## True for a phase the save may hold.
static func is_valid(phase: StringName) -> bool:
	return SaveData.PHASES.has(phase)


static func is_night(phase: StringName) -> bool:
	return phase == NIGHT


## The other phase (an unknown phase counts as day, so the other is night).
static func other(phase: StringName) -> StringName:
	return DAY if phase == NIGHT else NIGHT


## The Rest menu's "Wake at" rows: the current phase first, so Interact twice
## is a normal rest (section 2), then the other.
static func wake_options(current: StringName) -> Array[StringName]:
	var now: StringName = current if is_valid(current) else DAY
	return [now, other(now)]


## The row text of a phase ("Day", "Night").
static func label(phase: StringName) -> String:
	return String(phase).capitalize()


## The phase a row text names, or an empty id.
static func from_label(text: String) -> StringName:
	for p: StringName in SaveData.PHASES:
		if label(p) == text:
			return p
	return &""


## True when something marked [param show] is there in [param phase].
static func shows(show: Show, phase: StringName) -> bool:
	match show:
		Show.DAY:
			return not is_night(phase)
		Show.NIGHT:
			return is_night(phase)
	return true


## The [enum Show] of a [enum CacheDef.Phase] (the same three values).
static func show_of_cache(cache_phase: CacheDef.Phase) -> Show:
	match cache_phase:
		CacheDef.Phase.DAY:
			return Show.DAY
		CacheDef.Phase.NIGHT:
			return Show.NIGHT
	return Show.BOTH


## The colour the whole of a region is multiplied by: the night tint outdoors
## at night, white otherwise (interiors never change, section 2).
static func ambient(phase: StringName, outdoor: bool, night_tint: Color) -> Color:
	if outdoor and is_night(phase):
		return Color(night_tint.r, night_tint.g, night_tint.b, 1.0)
	return Color.WHITE


## True when the heroes carry their soft light: outdoors at night.
static func hero_light_on(phase: StringName, outdoor: bool) -> bool:
	return outdoor and is_night(phase)


## The extra multiply that brings a place under [param ambient] to
## [param target]: target / ambient per channel, never brighter than the
## ambient (each channel at most 1). Alpha is 1.
static func zone_multiply(target: Color, p_ambient: Color) -> Color:
	return Color(_ratio(target.r, p_ambient.r), _ratio(target.g, p_ambient.g),
		_ratio(target.b, p_ambient.b), 1.0)


## Whether a dark place is dark now, and how: an empty colour (alpha 0) when
## it is not dark, else the absolute target colour.
## - [param lit]: its brazier is lit (or its street is lit): never dark again.
## - [param night_only]: dark only at night (a dark street); otherwise dark
##   day and night (a dark room, the Baker's Row alley).
static func zone_target(phase: StringName, lit: bool, night_only: bool,
		target: Color) -> Color:
	if lit or (night_only and not is_night(phase)):
		return Color(0, 0, 0, 0)
	return Color(target.r, target.g, target.b, 1.0)


static func _ratio(target: float, base: float) -> float:
	if base <= 0.0:
		return 1.0
	return clampf(target / base, 0.0, 1.0)
