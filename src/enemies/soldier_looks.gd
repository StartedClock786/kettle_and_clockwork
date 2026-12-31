class_name SoldierLooks
extends RefCounted
## Who among the militia is drawn as a woman (Slice 5 plan section 2 row 21).
## Its own random numbers, so the game's stay as they are.

static var _rng: RandomNumberGenerator = _new_rng()


## Half of them are.
static func pick_female() -> bool:
	return _rng.randf() < 0.5


static func _new_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng
