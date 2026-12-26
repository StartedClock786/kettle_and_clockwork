class_name PartyState
extends RefCounted
## One player's party of two heroes: who is active, the shared Quick-Swap
## cooldown, damage with auto-tag, and wipe detection. Plan section 4.3.
##
## Slice 3 (section 4.1): a party may also hold a single hero (no partner:
## no swap, no auto-tag, its death is a wipe), and [method from_slots]
## builds a party around [HeroSlot]s the player keeps for its whole roster,
## so HP and cooldowns follow a hero in and out of the party.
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


func _init(stats_a: HeroStats = null, stats_b: HeroStats = null,
		p_swap_cooldown: float = 2.0, p_swap_invulnerability: float = 0.15) -> void:
	for stats: HeroStats in [stats_a, stats_b]:
		if stats != null:
			slots.append(HeroSlot.new(stats))
	swap_cooldown_time = p_swap_cooldown
	swap_invulnerability_time = p_swap_invulnerability
	swap_cd = Cooldown.new(swap_cooldown_time)


## A party around existing slots (1 or 2, active first). The slots are
## shared, not copied: their HP and cooldowns are the caller's.
static func from_slots(p_slots: Array[HeroSlot],
		p_swap_cooldown: float = 2.0, p_swap_invulnerability: float = 0.15) -> PartyState:
	var party := PartyState.new(null, null, p_swap_cooldown, p_swap_invulnerability)
	party.slots = p_slots.duplicate()
	return party


func active_slot() -> HeroSlot:
	return slots[active]


func has_partner() -> bool:
	return slots.size() > 1


## The stowed hero's index, or -1 in a party of one.
func stowed_index() -> int:
	return 1 - active if has_partner() else -1


## The stowed hero, or null in a party of one.
func stowed_slot() -> HeroSlot:
	return slots[stowed_index()] if has_partner() else null


func is_wiped() -> bool:
	for slot: HeroSlot in slots:
		if not slot.is_dead():
			return false
	return true


## Invulnerable right after a swap, and for the whole dash.
func is_invulnerable() -> bool:
	return _swap_invulnerable_remaining > 0.0 or active_slot().dash.is_invulnerable()


## True while the only protection is the active hero's dash (no swap-in
## invulnerability).
func is_dash_only_invulnerable() -> bool:
	return _swap_invulnerable_remaining <= 0.0 and active_slot().dash.is_invulnerable()


## A Quick-Swap needs the shared cooldown ready and a living partner. There is
## no panic button: a low-HP active hero cannot swap early.
func can_swap() -> bool:
	return has_partner() and not is_wiped() and swap_cd.is_ready() \
			and not stowed_slot().is_dead()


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
## [param through_dash] lets the hit land during a dash (an enemy bullet,
## Slice 3 section 4.3, already reduced by the caller); the swap-in
## invulnerability still blocks it.
func apply_damage(amount: float, through_dash: bool = false) -> float:
	if amount <= 0.0 or is_wiped():
		return 0.0
	if is_invulnerable() and not (through_dash and is_dash_only_invulnerable()):
		return 0.0
	var index: int = active
	var applied: float = slots[index].health.damage(amount)
	if slots[index].is_dead():
		hero_downed.emit(index)
		if has_partner() and not stowed_slot().is_dead():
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


## Smelling Salts (Slice 4.5 plan section 4.6): the active hero, just down,
## gets up at [param fraction] of max HP, untouchable for [param safety]
## seconds. The partner stays down.
func revive_active(fraction: float, safety: float) -> void:
	var slot: HeroSlot = active_slot()
	slot.dash.cancel()
	slot.health.heal(slot.health.max_hp * fraction)
	_swap_invulnerable_remaining = maxf(_swap_invulnerable_remaining, safety)


## Heroes of the party still standing.
func standing_count() -> int:
	var count: int = 0
	for slot: HeroSlot in slots:
		if not slot.is_dead():
			count += 1
	return count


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
