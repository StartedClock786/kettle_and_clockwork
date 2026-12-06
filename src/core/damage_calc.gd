class_name DamageCalc
extends RefCounted
## Pure damage math: matchup multiplier first, then shield absorption.

const TINT_BUFF: Color = Color(0.45, 1.0, 0.45)
const TINT_NERF: Color = Color(0.6, 0.6, 0.6)
const TINT_NEUTRAL: Color = Color.WHITE


## [param base_damage] is the raw hit. [param matchup_mult] is the dealt or
## taken multiplier from the matchup table. [param absorb_fraction] is 0..1
## (for example 0.6 when the hit lands on an intact shield front, else 0.0).
static func resolve(base_damage: float, matchup_mult: float = 1.0,
		absorb_fraction: float = 0.0) -> DamageResult:
	var result := DamageResult.new()
	var after_matchup: float = maxf(base_damage, 0.0) * matchup_mult
	var absorb: float = clampf(absorb_fraction, 0.0, 1.0)
	result.absorbed = after_matchup * absorb
	result.final_damage = after_matchup - result.absorbed
	result.matchup_mult = matchup_mult
	result.tint = tint_for(matchup_mult)
	return result


static func tint_for(matchup_mult: float) -> Color:
	if is_equal_approx(matchup_mult, 1.0):
		return TINT_NEUTRAL
	return TINT_BUFF if matchup_mult > 1.0 else TINT_NERF
