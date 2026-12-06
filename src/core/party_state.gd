class_name PartyState
extends RefCounted
## One player's party of two heroes: who is active, the shared Quick-Swap
## cooldown, damage with auto-tag, and wipe detection. Plan section 4.3.
##
## Time is injected through [method tick]. Signals go up; nothing here knows
## about scenes.

## The active hero changed, from a Quick-Swap or an auto-tag.
signal swapped(from_index: int, to_index: int)
## A hero reached 0 HP.
signal hero_downed(index: int)
## Both heroes are at 0 HP.
signal wiped

var slots: Array[HeroSlot] = []
var active: int = 0

## Shared by the party. Read when a swap cooldown starts, so tuning edits apply.
var swap_cooldown_time: float = 2.0
## Invulnerability granted to the incoming hero on any swap or auto-tag.
var swap_invulnerability_time: float = 0.15
var swap_cd: Cooldown

var _swap_invulnerable_remaining: float = 0.0


func _init(stats_a: HeroStats, stats_b: HeroStats,
		p_swap_cooldown: float = 2.0, p_swap_invulnerability: float = 0.15) -> void:
	slots = [HeroSlot.new(stats_a), HeroSlot.new(stats_b)]
	swap_cooldown_time = p_swap_cooldown
	swap_invulnerability_time = p_swap_invulnerability
	swap_cd = Cooldown.new(swap_cooldown_time)


func active_slot() -> HeroSlot:
	return slots[active]


func stowed_index() -> int:
	return 1 - active


func stowed_slot() -> HeroSlot:
	return slots[stowed_index()]


func is_wiped() -> bool:
	return slots[0].is_dead() and slots[1].is_dead()


## Invulnerable right after a swap, and for the whole dash.
func is_invulnerable() -> bool:
	return _swap_invulnerable_remaining > 0.0 or active_slot().dash.is_invulnerable()


## A Quick-Swap needs the shared cooldown ready and a living partner. There is
## no panic button: a low-HP active hero cannot swap early.
func can_swap() -> bool:
	return not is_wiped() and swap_cd.is_ready() and not stowed_slot().is_dead()


## Quick-Swap. Returns false and changes nothing when [method can_swap] is false.
func request_swap() -> bool:
	if not can_swap():
		return false
	_switch_to(stowed_index())
	_start_swap_cooldown()
	return true


## Damages the active hero. Returns the HP actually removed (0 when the party
## is invulnerable or wiped). At 0 HP the partner auto-tags in, ignoring the
## swap cooldown, and the swap cooldown restarts at its full length.
func apply_damage(amount: float) -> float:
	if amount <= 0.0 or is_wiped() or is_invulnerable():
		return 0.0
	var index: int = active
	var applied: float = slots[index].health.damage(amount)
	if slots[index].is_dead():
		hero_downed.emit(index)
		if not stowed_slot().is_dead():
			_switch_to(stowed_index())
			_start_swap_cooldown()
		else:
			wiped.emit()
	return applied


## Advances the swap cooldown, the swap invulnerability and every hero's
## cooldowns (stowed heroes included).
func tick(delta: float) -> void:
	swap_cd.tick(delta)
	_swap_invulnerable_remaining = maxf(_swap_invulnerable_remaining - delta, 0.0)
	for slot: HeroSlot in slots:
		slot.tick(delta)


## Campfire: heals and revives everyone and resets every cooldown. The active
## hero stays active.
func rest() -> void:
	for slot: HeroSlot in slots:
		slot.rest()
	swap_cd.reset()
	_swap_invulnerable_remaining = 0.0


## Wipe recovery: a full rest, and the first hero is active again.
func reset_to_start() -> void:
	rest()
	active = 0


func _switch_to(to_index: int) -> void:
	var from_index: int = active
	slots[from_index].dash.cancel()
	active = to_index
	_swap_invulnerable_remaining = swap_invulnerability_time
	swapped.emit(from_index, to_index)


func _start_swap_cooldown() -> void:
	swap_cd.duration = swap_cooldown_time
	swap_cd.start()
