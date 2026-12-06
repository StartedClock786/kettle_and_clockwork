class_name OpportunityCue
extends RefCounted
## The opportunity cue (plan section 4.4): when the swap partner's skill is
## ready and an intact shield is within range of the active player, the
## partner's HUD portrait flashes and that shield glows. Pure: callers pass
## plain data and get plain answers.


## The ids of the intact shields that light up for a player at
## [param origin]: none unless [param partner_ready]; otherwise every intact
## shield within [param cue_range] px (the boundary counts as inside).
static func glowing(partner_ready: bool, origin: Vector2, shields: Array[ShieldInfo],
		cue_range: float) -> Array[int]:
	var out: Array[int] = []
	if not partner_ready:
		return out
	var range_sq: float = cue_range * cue_range
	for shield: ShieldInfo in shields:
		if shield != null and shield.intact and origin.distance_squared_to(shield.position) <= range_sq:
			out.append(shield.id)
	return out


## True when the cue applies for a player at [param origin].
static func applies(partner_ready: bool, origin: Vector2, shields: Array[ShieldInfo],
		cue_range: float) -> bool:
	return not glowing(partner_ready, origin, shields, cue_range).is_empty()
