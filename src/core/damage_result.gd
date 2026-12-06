class_name DamageResult
extends RefCounted
## Outcome of one damage calculation. ("final" is spelled final_damage.)

## Damage that actually applies after matchup and shield.
var final_damage: float = 0.0
## Damage removed by the shield.
var absorbed: float = 0.0
## The matchup multiplier that was applied.
var matchup_mult: float = 1.0
## Damage number tint: green above 1.0, grey below, white at 1.0.
var tint: Color = Color.WHITE
