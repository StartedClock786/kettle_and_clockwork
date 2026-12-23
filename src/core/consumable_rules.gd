class_name ConsumableRules
extends RefCounted
## What lasts until the next rest, the Smelling Salts, and max HP. Slice 4.5
## plan section 4.6. Pure rules on the save's own values.

## A bowl of Regulation Soup: more max HP until the next rest.
const SOUP: StringName = &"soup"
## The Untaxed Candle: a wider light at night until the next rest.
const CANDLE: StringName = &"candle"
## Everything that ends on a rest.
const UNTIL_REST: Array[StringName] = [SOUP, CANDLE]
## The most Smelling Salts carried.
const SALTS_MAX: int = 1


## True if [param id] can be used now: it is known and not used since the
## last rest ([param active] is the save's list).
static func can_use(active: Array[StringName], id: StringName) -> bool:
	return UNTIL_REST.has(id) and not active.has(id)


## Uses [param id]. False (and nothing changes) when [method can_use] is.
static func use(active: Array[StringName], id: StringName) -> bool:
	if not can_use(active, id):
		return false
	active.append(id)
	return true


## True if the Smelling Salts lift a hero who has just gone down:
## [param salts] are carried and nobody else in that party stands.
static func salts_trigger(salts: int, others_standing: int) -> bool:
	return salts > 0 and others_standing <= 0


## Max HP from [param base] (any bought moves included): a share per
## Certificate of Health and one while soup lasts. The shares add up on the
## base, never on each other, and the result is a whole number.
static func max_hp(base: float, certificates: int, certificate_share: float,
		soup: bool, soup_share: float) -> float:
	var share: float = maxi(certificates, 0) * certificate_share
	if soup:
		share += soup_share
	return roundf(base * (1.0 + share))
