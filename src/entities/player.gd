class_name Player
extends CharacterBody2D
## The player body. This node is the root of the PlayerRig scene: the rig's
## Camera2D, interact sensor and HUD CanvasLayer are its children, so every
## player owns its own camera and HUD, and Y-sorting uses the body's position.
##
## All input is read through this player's prefix ("p1", "p2", ...). Per-tick
## logic lives in [method step], which takes its inputs as arguments so tests
## can drive it without real input or real time. The party (two heroes, swap,
## damage) is the pure [PartyState].

## The active hero changed (Quick-Swap or auto-tag).
signal swapped(index: int)
## Both heroes fell. The player has already been reset to its spawn point and
## its screen fades back in from black; the arena resets the encounter
## clusters from this signal.
signal wiped
## The opportunity cue turned on or off (plan section 4.4): the partner's
## skill is ready and an intact shield is within range. The HUD flashes the
## partner portrait from this.
signal opportunity_cue_changed(active: bool)
## The party took [param amount] damage (only damage actually applied: hits
## absorbed by invulnerability never emit). The NoDamage challenge listens.
signal hurt(amount: float)

const HERO_COLORS: Dictionary = {
	&"brute": Color(0.90, 0.45, 0.25),
	&"gunslinger": Color(0.30, 0.75, 0.80),
}
const FALLBACK_COLOR: Color = Color(0.7, 0.7, 0.7)

@export var player_index: int = 1
## The two party heroes: first is active at the start.
@export var hero_ids: Array[StringName] = [&"brute", &"gunslinger"]

var party: PartyState
## One kit per party slot (same index as party.slots); null for a hero that has
## no kit yet.
var kits: Array[HeroKit] = []
var aim_state := AimState.new()
## Where a wipe sends the player. Captured when the player enters the scene.
var spawn_position: Vector2 = Vector2.ZERO
## True while the opportunity cue applies. Updated every [method step].
var opportunity_cue: bool = false
## Black fade over this player's screen after a wipe (null without a HUD).
var wipe_fade: WipeFade
## This player's own HUD: HP, partner portrait, pips (null without a HUD).
var hud_view: PlayerHud
## The wallet counter that fades in at the top corner of this player's
## screen when this player changed the wallet (null without a HUD).
var wallet_flash: WalletFlash
## The world-space bubble for this player's barks and quips (section 4.4).
var speech_bubble: SpeechBubble
## The Audit Notice card, marker and countdown at the top centre of this
## player's screen (section 4.5; null without a HUD).
var notice_card: AuditNoticeCard
## The active hero's pixel-art body (hidden for a hero without art yet, who
## keeps the placeholder circle).
var hero_sprite: HeroSprite
## An open menu (such as the Campfire menu). While set, the player stands
## still, attacks nothing, and the menu reads this player's input through
## its [code]handle_input(prefix)[/code].
var modal: Node = null

var _drawn_aim: Vector2 = Vector2.ZERO
var _drawn_invulnerable: bool = false
var _drawn_active: int = -1

@onready var _sensor: Area2D = $InteractSensor
@onready var _hurtbox: Hurtbox = $Hurtbox


## Input prefix for this player, e.g. "p1".
func input_prefix() -> String:
	return "p%d" % player_index


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = CollisionLayers.PLAYERS
	collision_mask = CollisionLayers.WORLD
	add_to_group(&"players")
	spawn_position = global_position
	_hurtbox.hit_received.connect(receive_hit)
	# The sprite goes in before the speech bubble so the bubble draws on top.
	hero_sprite = HeroSprite.new()
	hero_sprite.name = "HeroSprite"
	add_child(hero_sprite)
	speech_bubble = SpeechBubble.new()
	add_child(speech_bubble)
	var hud: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		# The HUD goes in first so the wipe fade draws over it.
		hud_view = PlayerHud.new()
		hud.add_child(hud_view)
		hud_view.bind(self)
		wallet_flash = WalletFlash.new()
		hud.add_child(wallet_flash)
		notice_card = AuditNoticeCard.new()
		hud.add_child(notice_card)
		wipe_fade = WipeFade.new()
		wipe_fade.name = "WipeFade"
		hud.add_child(wipe_fade)
	if party == null:
		setup_party(hero_ids)


## Builds the party from the tuning data. The hero stats are the live Tuning
## resources, so tuning edits apply immediately.
func setup_party(ids: Array[StringName]) -> void:
	assert(ids.size() == 2, "A party has exactly two heroes.")
	party = PartyState.new(Tuning.hero(ids[0]), Tuning.hero(ids[1]))
	_build_kits()
	_sync_tuning()
	party.swapped.connect(_on_party_swapped)
	party.wiped.connect(_on_party_wiped)
	refresh_hud()
	update_sprite()
	queue_redraw()


## Shows the active hero's art and picks its pose from the current motion and
## attack. No-op before the sprite exists.
func update_sprite() -> void:
	if hero_sprite == null or party == null:
		return
	hero_sprite.set_hero(active_hero_id())
	var attack_dir: Vector2 = Vector2.ZERO
	var kit: HeroKit = active_kit()
	if kit is BruteKit and (kit as BruteKit).is_punching():
		attack_dir = (kit as BruteKit).punch_dir
	hero_sprite.update_pose(velocity, attack_dir)
	if is_invulnerable():
		hero_sprite.modulate = Color(1.6, 1.6, 1.6, 0.7)
	else:
		hero_sprite.modulate = Color.WHITE


## Redraws this player's HUD from the party (no-op without a HUD).
func refresh_hud() -> void:
	if hud_view != null and party != null:
		hud_view.refresh(party)


## The active hero's kit, or null if that hero has none yet.
func active_kit() -> HeroKit:
	if party == null or party.active >= kits.size():
		return null
	return kits[party.active]


func active_stats() -> HeroStats:
	return party.active_slot().stats


func active_hero_id() -> StringName:
	return party.active_slot().hero_id()


func is_invulnerable() -> bool:
	return party != null and party.is_invulnerable()


## True when the swap partner could come in and use its skill right now: it is
## alive and its skill cooldown is ready.
func partner_skill_ready() -> bool:
	if party == null:
		return false
	var partner: HeroSlot = party.stowed_slot()
	return not partner.is_dead() and partner.skill_cd.is_ready()


## Recomputes the opportunity cue from the enemies' shields and emits
## [signal opportunity_cue_changed] when it flips.
func update_opportunity_cue() -> void:
	var shields: Array[ShieldInfo] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if node.has_method("shield_info"):
				var info: ShieldInfo = node.call("shield_info") as ShieldInfo
				if info != null:
					shields.append(info)
	var now: bool = OpportunityCue.applies(partner_skill_ready(), global_position,
		shields, Tuning.globals.opportunity_cue_range)
	if now != opportunity_cue:
		opportunity_cue = now
		opportunity_cue_changed.emit(now)


func aim_direction() -> Vector2:
	return aim_state.aim


## Damage to the active hero. Returns the HP actually removed.
func take_damage(amount: float) -> float:
	var applied: float = party.apply_damage(amount)
	refresh_hud()
	queue_redraw()
	if applied > 0.0:
		hurt.emit(applied)
	return applied


## A hit from an enemy Hitbox (connected to the Hurtbox). Applies the active
## hero's "taken" matchup multiplier and shows a tinted damage number. Nothing
## happens while the player is invulnerable (dashing, or just swapped in).
func receive_hit(hitbox: Hitbox) -> void:
	if is_invulnerable():
		return
	var mult: float = Tuning.matchups.get_taken(active_hero_id(), hitbox.source_id)
	var result: DamageResult = DamageCalc.resolve(hitbox.damage, mult)
	var number_at: Vector2 = global_position + Vector2(0, -24)
	take_damage(result.final_damage)
	DamageNumber.spawn(self, number_at, result.final_damage, result.tint)


## Whether this player may take a pickup of [param kind] now. Health only
## when the active hero is hurt (it stays on the ground for later).
func can_take_pickup(kind: PickupRules.Kind) -> bool:
	if party == null:
		return false
	if kind == PickupRules.Kind.HEALTH:
		var hp: Health = party.active_slot().health
		return PickupRules.can_take_health(hp.current, hp.max_hp)
	return true


## Heals the active hero by [param fraction] of its max HP. Returns the HP
## actually restored.
func heal_active_fraction(fraction: float) -> float:
	var hp: Health = party.active_slot().health
	if hp.is_dead():
		return 0.0
	var healed: float = hp.heal(hp.max_hp * fraction)
	refresh_hud()
	return healed


## Shows the wallet counter on this player's screen for 2 s.
func flash_wallet(wallet: Wallet) -> void:
	if wallet_flash != null:
		wallet_flash.show_wallet(wallet)


## The active hero says [param line] in this player's speech bubble for
## [param seconds] (a bark or a poop quip).
func say(line: String, seconds: float) -> void:
	if speech_bubble != null:
		speech_bubble.say(line, seconds)


## Campfire rest: heal, revive and reset cooldowns.
func rest() -> void:
	_cancel_kits()
	party.rest()
	refresh_hud()
	queue_redraw()


## Wipe recovery: full rest, first hero active, back to the spawn point.
func respawn() -> void:
	_cancel_kits()
	party.reset_to_start()
	global_position = spawn_position
	velocity = Vector2.ZERO
	refresh_hud()
	queue_redraw()


## This player's party for carrying across a scene change: HP per hero id
## and the active hero's index. See [method apply_party_snapshot].
func party_snapshot() -> Dictionary:
	var hp: Dictionary = {}
	for slot: HeroSlot in party.slots:
		hp[slot.hero_id()] = slot.health.current
	return {"hp": hp, "active": party.active}


## Restores [method party_snapshot]. Heroes missing from it keep their HP; HP
## is clamped to each hero's max. A dead active hero hands over to a living
## partner, as an auto-tag would.
func apply_party_snapshot(snapshot: Dictionary) -> void:
	var hp: Dictionary = snapshot.get("hp", {}) as Dictionary
	for slot: HeroSlot in party.slots:
		if hp.has(slot.hero_id()):
			slot.health.current = clampf(float(hp[slot.hero_id()]), 0.0, slot.health.max_hp)
	var active: int = clampi(int(snapshot.get("active", party.active)), 0, party.slots.size() - 1)
	if party.slots[active].is_dead() and not party.slots[1 - active].is_dead():
		active = 1 - active
	party.active = active
	refresh_hud()
	queue_redraw()


func open_modal(menu: Node) -> void:
	modal = menu
	_cancel_kits()


func close_modal(menu: Node) -> void:
	if modal == menu:
		modal = null


func has_modal() -> bool:
	return modal != null and is_instance_valid(modal)


## Uses the nearest interactable in range (such as a Campfire). Returns true
## when something was interacted with.
func try_interact() -> bool:
	var nearest: Area2D = null
	var nearest_dist: float = INF
	for area: Area2D in _sensor.get_overlapping_areas():
		if not area.is_in_group(&"interactables") or not area.has_method("interact"):
			continue
		var dist: float = global_position.distance_squared_to(area.global_position)
		if dist < nearest_dist:
			nearest = area
			nearest_dist = dist
	if nearest == null:
		return false
	nearest.call("interact", self)
	return true


func _physics_process(delta: float) -> void:
	var prefix: String = input_prefix()
	if has_modal():
		modal.call(&"handle_input", prefix)
		step(delta, Vector2.ZERO, Vector2.ZERO, false)
		return
	var move_input: Vector2 = Input.get_vector(
		InputSetup.action(prefix, "move_left"), InputSetup.action(prefix, "move_right"),
		InputSetup.action(prefix, "move_up"), InputSetup.action(prefix, "move_down"))
	var aim_input: Vector2 = Input.get_vector(
		InputSetup.action(prefix, "aim_left"), InputSetup.action(prefix, "aim_right"),
		InputSetup.action(prefix, "aim_up"), InputSetup.action(prefix, "aim_down"))
	var dash_pressed: bool = Input.is_action_just_pressed(InputSetup.action(prefix, "dash"))
	var swap_pressed: bool = Input.is_action_just_pressed(InputSetup.action(prefix, "swap"))
	var attack_held: bool = Input.is_action_pressed(InputSetup.action(prefix, "attack"))
	var skill_held: bool = Input.is_action_pressed(InputSetup.action(prefix, "skill"))
	if Input.is_action_just_pressed(InputSetup.action(prefix, "interact")):
		try_interact()
	step(delta, move_input, aim_input, dash_pressed, swap_pressed, attack_held, skill_held)


## One tick of player logic. [param move_input] and [param aim_input] are raw
## direction inputs (any length); [param dash_pressed] and [param swap_pressed]
## are true on the tick the button was pressed. [param attack_held] and
## [param skill_held] are button levels (held this tick); the kit finds the
## presses and releases itself.
func step(delta: float, move_input: Vector2, aim_input: Vector2,
		dash_pressed: bool, swap_pressed: bool = false,
		attack_held: bool = false, skill_held: bool = false) -> void:
	_sync_tuning()
	aim_state.update(move_input, aim_input)
	if swap_pressed:
		party.request_swap()

	var slot: HeroSlot = party.active_slot()
	var speed_mult: float = 1.0
	var kit: HeroKit = active_kit()
	if kit != null:
		kit.step(delta, aim_state.aim, attack_held, skill_held)
		speed_mult = kit.move_mult()
	if dash_pressed:
		var dash_dir: Vector2 = move_input if not move_input.is_zero_approx() else aim_state.last_move
		slot.dash.try_start(dash_dir)

	var was_dashing: bool = slot.dash.is_dashing()
	var motion: Vector2 = slot.dash.advance(delta)
	if not was_dashing:
		motion = MoveUtil.velocity(move_input, slot.stats.move_speed * speed_mult) * delta
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO

	party.tick(delta)
	update_opportunity_cue()
	if wipe_fade != null:
		wipe_fade.step(delta)
	if hud_view != null:
		hud_view.step(delta)
	if wallet_flash != null:
		wallet_flash.step(delta)
	if notice_card != null:
		notice_card.step(delta)
	refresh_hud()
	update_sprite()

	if aim_state.aim != _drawn_aim or is_invulnerable() != _drawn_invulnerable \
			or party.active != _drawn_active:
		queue_redraw()


## Party values that come from live tuning.
func _sync_tuning() -> void:
	party.swap_cooldown_time = Tuning.globals.swap_cooldown
	party.swap_invulnerability_time = Tuning.globals.swap_invulnerability


## One kit per hero, children of this player. Rebuilt with the party.
func _build_kits() -> void:
	for old: HeroKit in kits:
		if old != null:
			old.queue_free()
	kits.clear()
	for slot: HeroSlot in party.slots:
		var kit: HeroKit = HeroKits.create(slot.hero_id())
		if kit != null:
			kit.name = "%sKit" % String(slot.hero_id()).capitalize()
			add_child(kit)
			kit.setup(self, slot)
		kits.append(kit)


func _cancel_kits() -> void:
	for kit: HeroKit in kits:
		if kit != null:
			kit.cancel()


func _on_party_swapped(from_index: int, to_index: int) -> void:
	# The outgoing hero drops a punch or a charge in progress. Cooldowns that
	# already started keep ticking in the background (HeroSlot).
	if from_index < kits.size() and kits[from_index] != null:
		kits[from_index].cancel()
	refresh_hud()
	queue_redraw()
	swapped.emit(to_index)


func _on_party_wiped() -> void:
	respawn()
	if wipe_fade != null:
		wipe_fade.play()
	wiped.emit()


func _draw() -> void:
	_drawn_aim = aim_state.aim
	_drawn_invulnerable = is_invulnerable()
	_drawn_active = party.active if party != null else -1
	var has_sprite: bool = hero_sprite != null and hero_sprite.visible
	# Ground shadow: under the feet for a sprite, under the circle otherwise.
	var shadow := PackedVector2Array()
	var shadow_size: Vector2 = Vector2(24.0, 7.0) if has_sprite else Vector2(13.0, 6.0)
	var shadow_y: float = 0.0 if has_sprite else 7.0
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		shadow.append(Vector2(cos(a) * shadow_size.x, sin(a) * shadow_size.y + shadow_y))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	if has_sprite:
		# The sprite (a child) draws the body; keep only the aim line.
		draw_line(Vector2.ZERO, _drawn_aim * 28.0, Color(1, 1, 1, 0.6), 2.0)
		return
	# Body (colored per hero) and facing line.
	var color: Color = FALLBACK_COLOR
	if party != null:
		color = HERO_COLORS.get(active_hero_id(), FALLBACK_COLOR) as Color
	if _drawn_invulnerable:
		color = color.lerp(Color.WHITE, 0.6)
		color.a = 0.7
	draw_circle(Vector2.ZERO, 10.0, color)
	draw_line(Vector2.ZERO, _drawn_aim * 20.0, Color.WHITE, 2.0)
