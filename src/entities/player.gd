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
## Slice 4 (plan section 4.8 quest 3): the skill button (E) went down this
## tick, whatever the kit then does with it. The scaffold's stage gag listens.
signal skill_pressed

const HERO_COLORS: Dictionary = {
	&"brute": Color(0.90, 0.45, 0.25),
	&"gunslinger": Color(0.30, 0.75, 0.80),
	&"vampire": Color(0.60, 0.20, 0.45),
}
## Stamped over a hero the Smelling Salts lift.
const SALTS_STAMP: String = "REVIVED. FEE PENDING."
const FALLBACK_COLOR: Color = Color(0.7, 0.7, 0.7)

@export var player_index: int = 1
## The party heroes (1 or 2): first is active at the start. A region with a
## GameState replaces them with the save's roster and party
## ([method set_lineup]).
@export var hero_ids: Array[StringName] = [&"brute", &"gunslinger"]

var party: PartyState
## Hero id -> HeroSlot for every roster hero this player has used, benched
## ones included (Slice 3 section 4.1): a hero keeps its HP and cooldowns
## while out of the party, until a rest.
var roster_slots: Dictionary = {}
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
## The skill button's level on the last tick (for [signal skill_pressed]).
var _skill_was_held: bool = false
## The Audit Notice card, marker and countdown at the top centre of this
## player's screen (section 4.5; null without a HUD).
var notice_card: AuditNoticeCard
## The followed quest's new step, at the top of this player's screen (Slice 5.5
## section 4.2; null without a HUD).
var step_text: StepText
## This player's ribbon of steam in the world, or null (Slice 5.5 section 4.3).
var guide_trail: GuideTrail
## What the last press of the Guide found, or null (F2 shows it).
var last_lead: Guide.Lead
## The active hero's pixel-art body (hidden for a hero without art yet, who
## keeps the placeholder circle).
var hero_sprite: HeroSprite
## An open menu (such as the Campfire menu). While set, the player stands
## still, attacks nothing, and the menu reads this player's input through
## its [code]handle_input(prefix)[/code].
var modal: Node = null
## This rig's garlic state (Slice 3 section 4.5): rings and clouds it stands
## in, and the bleed block from a garlic bullet. Only the Vampire is affected.
var garlic := GarlicRules.new()
## The small yellow icons over the head, one per garlic effect on the
## Vampire (world space, no HUD).
var garlic_icons: GarlicIcons
## The "…" over the head while the active hero's line shows in a dialogue
## box (Slice 3 section 4.7).
var talk_bubble: TalkBubble
## Slice 4 chunk 14: what this rig carries (Mortimer's wardrobe), or null.
## While it carries, it walks at [member carry_mult] of its speed and cannot
## dash, attack or use its skill.
var carrying: Node = null
var carry_mult: float = 1.0
## Slice 4.5 (plan section 4.6): this player's gap between two tonics. The
## tonics themselves are one save-wide stack in the GameState.
var tonic_belt := TonicBelt.new()
## The Vampire has said why not, here at the falls ([RunningWater]).
var falls_told: bool = false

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
	# People are solid for heroes ([PersonBody], [Citizen]).
	collision_mask = CollisionLayers.WORLD | CollisionLayers.LOW_RAIL | CollisionLayers.NPCS
	add_to_group(&"players")
	spawn_position = global_position
	_hurtbox.hit_received.connect(receive_hit)
	# The sprite goes in before the speech bubble so the bubble draws on top.
	hero_sprite = HeroSprite.new()
	hero_sprite.name = "HeroSprite"
	add_child(hero_sprite)
	garlic_icons = GarlicIcons.new()
	add_child(garlic_icons)
	speech_bubble = SpeechBubble.new()
	add_child(speech_bubble)
	talk_bubble = TalkBubble.new()
	add_child(talk_bubble)
	hero_sprite.art_changed.connect(_place_marks)
	_place_marks()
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
		step_text = StepText.new()
		hud.add_child(step_text)
		wipe_fade = WipeFade.new()
		wipe_fade.name = "WipeFade"
		hud.add_child(wipe_fade)
	if party == null:
		setup_party(hero_ids)


## Builds the party from the tuning data. The hero stats are the live Tuning
## resources, so tuning edits apply immediately. Heroes this player already
## has a slot for keep their HP and cooldowns; the first is active.
func setup_party(ids: Array[StringName]) -> void:
	assert(ids.size() >= 1 and ids.size() <= RosterState.PARTY_MAX,
		"A party has one or two heroes.")
	if party != null:
		_cancel_kits()
		party.swapped.disconnect(_on_party_swapped)
		party.wiped.disconnect(_on_party_wiped)
	var slots: Array[HeroSlot] = []
	for id: StringName in ids:
		slots.append(slot_for(id))
	party = PartyState.from_slots(slots)
	_build_kits()
	_sync_tuning()
	party.swapped.connect(_on_party_swapped)
	party.wiped.connect(_on_party_wiped)
	refresh_hud()
	update_sprite()
	queue_redraw()


## This player's slot for [param id], made at full HP the first time.
func slot_for(id: StringName) -> HeroSlot:
	if not roster_slots.has(id):
		roster_slots[id] = HeroSlot.new(Tuning.hero(id))
		sync_max_hp()
	return roster_slots[id] as HeroSlot


## The party's hero ids in slot order (the first was active on leaving the
## Campfire).
func party_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if party != null:
		for slot: HeroSlot in party.slots:
			out.append(slot.hero_id())
	return out


## Sets up the party from the save: a slot for every hero in
## [param roster] and the party [param ids] (a region calls this on arrival).
func set_lineup(roster: Array[StringName], ids: Array[StringName]) -> void:
	for id: StringName in roster:
		slot_for(id)
	setup_party(ids)


## The Campfire Party page's choice (Slice 3 section 4.1). Nothing heals; the
## first hero is active, or the next living one if the first is down.
func change_party(ids: Array[StringName]) -> void:
	setup_party(ids)
	if party.active_slot().is_dead():
		for i: int in party.slots.size():
			if not party.slots[i].is_dead():
				party.active = i
				break
	refresh_hud()
	update_sprite()
	queue_redraw()


## Ids of roster heroes at 0 HP.
func down_heroes() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in roster_slots:
		if (roster_slots[id] as HeroSlot).is_dead():
			out.append(id)
	return out


## How high over the feet something floats: over the drawn head, or
## [param today] for a hero without art ([method ArtCatalog.mark_height]).
func mark_height(today: float, gap: float) -> float:
	return ArtCatalog.mark_height(hero_sprite.art_id if hero_sprite != null else &"", today, gap)


## [method mark_height] as a point in the world.
func mark_at(today: float, gap: float) -> Vector2:
	return global_position + Vector2(0.0, -mark_height(today, gap))


## Puts what hangs over the head at the active hero's height.
func _place_marks() -> void:
	garlic_icons.position.y = -GarlicIcons.HEIGHT - mark_height(-GarlicIcons.HEIGHT, 10.0)
	speech_bubble.position.y = -mark_height(-SpeechBubble.OFFSET.y, 16.0)
	talk_bubble.position.y = -mark_height(-TalkBubble.OFFSET.y, 18.0)
	queue_redraw()


## Shows the active hero's art and picks its pose from the current motion and
## attack. No-op before the sprite exists.
func update_sprite() -> void:
	if hero_sprite == null or party == null:
		return
	hero_sprite.set_hero(active_hero_id())
	var pose: StringName = &""
	var pose_dir: Vector2 = Vector2.ZERO
	var kit: HeroKit = active_kit()
	if kit is BruteKit and (kit as BruteKit).is_punching():
		pose = &"punch"
		pose_dir = (kit as BruteKit).punch_dir
	elif kit is VampireKit and (kit as VampireKit).is_lunging():
		pose = &"dash"
		pose_dir = (kit as VampireKit).strike_dir
	elif kit is VampireKit and (kit as VampireKit).is_clawing():
		pose = &"claw"
		pose_dir = (kit as VampireKit).claw_dir
	elif kit is GunslingerKit and (kit as GunslingerKit).is_shooting():
		pose = &"shoot"
		pose_dir = (kit as GunslingerKit).shot_dir
	elif party.active_slot().dash.is_dashing():
		# Any hero with dash art shows it during the normal dash too.
		pose = &"dash"
		pose_dir = velocity
	hero_sprite.update_pose(velocity, pose, pose_dir)
	if is_invulnerable():
		hero_sprite.modulate = Color(1.6, 1.6, 1.6, 0.7)
	else:
		hero_sprite.modulate = Color.WHITE


## Redraws this player's HUD from the party (no-op without a HUD).
func refresh_hud() -> void:
	if hud_view != null and party != null:
		hud_view.refresh(party, tonics_carried(), tonic_belt)


## The active hero's kit, or null if that hero has none yet.
func active_kit() -> HeroKit:
	if party == null or party.active >= kits.size():
		return null
	return kits[party.active]


func active_stats() -> HeroStats:
	return party.active_slot().stats


func active_hero_id() -> StringName:
	return party.active_slot().hero_id()


## Dashing, just swapped in, in an invulnerable kit move (the Vampire's
## dash-strike), or riding a shortcut (Slice 3 section 4.9).
func is_invulnerable() -> bool:
	if party == null:
		return false
	if is_riding():
		return true
	var kit: HeroKit = active_kit()
	return party.is_invulnerable() or (kit != null and kit.is_invulnerable())


## True while this rig rides a [TravelShortcut].
func is_riding() -> bool:
	return has_modal() and modal is ShortcutRide


## True when an enemy bullet hitting now would deal reduced damage instead of
## being dodged: the hero is dashing and nothing else protects it (no swap-in
## invulnerability, no invulnerable kit move such as the dash-strike).
func bullet_halved_by_dash() -> bool:
	if party == null or not party.is_dash_only_invulnerable():
		return false
	var kit: HeroKit = active_kit()
	return kit == null or not kit.is_invulnerable()


## True when the swap partner could come in and use its skill right now: it is
## alive and its skill cooldown is ready.
func partner_skill_ready() -> bool:
	if party == null:
		return false
	var partner: HeroSlot = party.stowed_slot()
	return partner != null and not partner.is_dead() and partner.skill_cd.is_ready()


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
## [param through_dash]: see [method PartyState.apply_damage].
func take_damage(amount: float, through_dash: bool = false) -> float:
	var applied: float = party.apply_damage(amount, through_dash)
	refresh_hud()
	queue_redraw()
	if applied > 0.0:
		hurt.emit(applied)
	return applied


## A hit from an enemy Hitbox (connected to the Hurtbox). Applies the active
## hero's "taken" matchup multiplier and shows a tinted damage number. Nothing
## happens while the player is invulnerable (dashing, just swapped in, or in
## an invulnerable kit move), with one exception (Slice 3 section 4.3): an
## enemy bullet that hits a hero whose only protection is the dash deals
## [member GlobalTuning.dash_bullet_mult] of its damage.
##
## Garlic (section 4.5, the Vampire only): inside a censer cloud the hit's
## damage is multiplied by [member GarlicTuning.censer_damage_taken_mult];
## a garlic bullet that lands blocks her bleed for a while.
func receive_hit(hitbox: Hitbox) -> void:
	var through_dash: bool = hitbox.enemy_bullet and bullet_halved_by_dash()
	if is_invulnerable() and not through_dash:
		return
	var hero: StringName = active_hero_id()
	refresh_garlic()
	var mult: float = Tuning.matchups.get_taken(hero, hitbox.source_id)
	var raw: float = hitbox.damage
	if through_dash:
		raw *= Tuning.globals.dash_bullet_mult
	raw *= garlic.damage_taken_mult(hero, Tuning.garlic)
	if hitbox.garlic:
		garlic.bullet_hit(hero, Tuning.garlic)
		_show_garlic()
	var result: DamageResult = DamageCalc.resolve(raw, mult)
	var number_at: Vector2 = mark_at(24.0, 8.0)
	take_damage(result.final_damage, through_dash)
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


## The save this player plays on: its region's GameState, else the autoload
## (null outside a tree).
func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return get_node_or_null(^"/root/GameState") if is_inside_tree() else null


## Tonics on the save-wide belt.
func tonics_carried() -> int:
	var gs: Node = _game_state()
	return (gs.data as SaveData).tonics if gs != null else 0


## Gives every hero of this player, benched ones too, the max HP of the save:
## the hero's own plus certificates and soup (Slice 4.5 plan section 4.6).
func sync_max_hp() -> void:
	var gs: Node = _game_state()
	if gs == null:
		return
	for id: StringName in roster_slots:
		var slot: HeroSlot = roster_slots[id] as HeroSlot
		slot.health.set_max(gs.max_hp_for(slot.stats.max_hp))


## Drinks a tonic (Slice 4.5 plan section 4.6): heals the active hero at
## once, whatever it is doing. Refused without a word, keeping the tonic, at
## full HP, within the gap after the last one, in a menu or a talk, while
## carrying something, and with none left. True when one was drunk.
func drink_tonic() -> bool:
	var gs: Node = _game_state()
	if gs == null or party == null or has_modal() or is_carrying():
		return false
	Tuning.economy.apply_to_belt(tonic_belt)
	var hp: Health = party.active_slot().health
	var amount: float = tonic_belt.drink(tonics_carried(), hp.current, hp.max_hp)
	if amount <= 0.0 or not gs.take_tonic():
		return false
	hp.heal(amount)
	DamageNumber.spawn_text(self, mark_at(24.0, 8.0),
		"+%d%%" % roundi(tonic_belt.heal * 100.0), DamageCalc.TINT_BUFF)
	refresh_hud()
	return true


## Three eels, eaten at the Eel-Monger's counter (Eel Lady Plan section 4):
## heals the active hero a little. At full HP they are only supper.
func eat_eels() -> void:
	if heal_active_fraction(Tuning.economy.eels_heal) > 0.0:
		DamageNumber.spawn_text(self, mark_at(24.0, 8.0),
			"+%d%%" % roundi(Tuning.economy.eels_heal * 100.0), DamageCalc.TINT_BUFF)


## Smelling Salts (Slice 4.5 plan section 4.6): when the party's last
## standing hero has just gone down and a bottle is carried, it is used and
## that hero gets up instead of the party wiping. Nothing hears of a wipe, so
## no fight resets. True when it happened.
func use_salts() -> bool:
	var gs: Node = _game_state()
	if gs == null or not ConsumableRules.salts_trigger((gs.data as SaveData).salts,
			party.standing_count()) or not gs.take_salts():
		return false
	_cancel_kits()
	party.revive_active(Tuning.economy.salts_heal, Tuning.economy.salts_safety)
	var region: Region = Region.of(self)
	if region != null:
		region.add_child(WorldStamp.create(SALTS_STAMP, mark_at(64.0, 24.0),
			1.6, WorldStamp.COLOR_GREEN))
	refresh_hud()
	queue_redraw()
	return true


## Banked Embers (Slice 4.5 plan section 4.4): heals every standing hero of
## the party for one tick, [param fraction] of max HP in all over
## [param seconds]. [param given] (hero id -> HP already given) is updated
## with the HP actually restored, so a full hero uses nothing up. A downed
## hero stays down.
func warm_party(given: Dictionary, delta: float, fraction: float, seconds: float) -> void:
	for slot: HeroSlot in party.slots:
		if slot.is_dead():
			continue
		var id: StringName = slot.hero_id()
		var had: float = float(given.get(id, 0.0))
		given[id] = had + slot.health.heal(CampLevels.embers_heal(slot.health.max_hp, had,
			delta, fraction, seconds))
	refresh_hud()


## Shows the wallet counter on this player's screen for 2 s, with PURSE FULL
## under it when coins had to stay behind ([param purse_full]).
func flash_wallet(wallet: Wallet, purse_full: bool = false) -> void:
	if wallet_flash != null:
		wallet_flash.show_wallet(wallet, purse_full)


## Shows a quest step's text at the top of this player's screen.
func show_step(text: String) -> void:
	if step_text != null:
		step_text.show_text(text, Tuning.guide.step_text_time)


## Opens this player's Quest Log. Null during a talk, a ride or another menu.
func open_quest_log() -> QuestLogView:
	return QuestLogView.open_for(self, _game_state())


## The Guide (Slice 5.5 plan section 4.3): a ribbon of steam towards the
## followed quest's goal, and its step's text for the same time. Pressing again
## starts it anew from here. With no quest to follow it opens the log. Nothing
## happens during a talk, a ride or another menu. It never holds the hero.
func ask_guide() -> Guide.Lead:
	var gs: Node = _game_state()
	if gs == null or party == null or has_modal():
		return null
	var found: Guide.Lead = Guide.lead(self, gs.get(&"quests") as QuestRules)
	if found == null:
		open_quest_log()
		return null
	last_lead = found
	if is_instance_valid(guide_trail):
		guide_trail.queue_free()
	guide_trail = null
	var seconds: float = Tuning.guide.trail_time
	if found.near:
		guide_trail = GuideTrail.puff(found.puff, seconds)
	elif not found.ribbon.is_empty():
		guide_trail = GuideTrail.ribbon(found.ribbon, seconds)
	if guide_trail != null:
		Region.of(self).add_child(guide_trail)
	if step_text != null:
		step_text.show_text(found.text, seconds)
	return found


## The active hero says [param line] in this player's speech bubble for
## [param seconds] (a bark or a poop quip).
func say(line: String, seconds: float) -> void:
	if speech_bubble != null:
		speech_bubble.say(line, seconds)


## Campfire rest: heal, revive and reset cooldowns of every roster hero,
## benched ones included (Slice 3 section 4.1).
func rest() -> void:
	_cancel_kits()
	garlic.reset()
	_show_garlic()
	_rest_bench()
	party.rest()
	refresh_hud()
	queue_redraw()


## Wipe recovery: full rest, first hero active, back to the spawn point.
func respawn() -> void:
	_cancel_kits()
	garlic.reset()
	_rest_bench()
	party.reset_to_start()
	global_position = spawn_position
	velocity = Vector2.ZERO
	refresh_hud()
	update_sprite()
	_show_garlic()
	queue_redraw()


## This player's party for carrying across a scene change: HP per hero id
## (every roster hero, benched ones included) and the active hero's index.
## See [method apply_party_snapshot].
func party_snapshot() -> Dictionary:
	var hp: Dictionary = {}
	for slot: HeroSlot in party.slots:
		slot_for(slot.hero_id())
	for id: StringName in roster_slots:
		hp[id] = (roster_slots[id] as HeroSlot).health.current
	return {"hp": hp, "active": party.active}


## Restores [method party_snapshot]. Heroes missing from it keep their HP; HP
## is clamped to each hero's max. A dead active hero hands over to a living
## partner, as an auto-tag would.
func apply_party_snapshot(snapshot: Dictionary) -> void:
	var hp: Dictionary = snapshot.get("hp", {}) as Dictionary
	for id: StringName in roster_slots:
		var slot: HeroSlot = roster_slots[id] as HeroSlot
		if hp.has(id):
			slot.health.current = clampf(float(hp[id]), 0.0, slot.health.max_hp)
	var active: int = clampi(int(snapshot.get("active", party.active)), 0, party.slots.size() - 1)
	if party.has_partner() and party.slots[active].is_dead() \
			and not party.slots[1 - active].is_dead():
		active = 1 - active
	party.active = active
	refresh_hud()
	update_sprite()  # now, not on the first tick: the scene may be drawn before it
	queue_redraw()


func open_modal(menu: Node) -> void:
	modal = menu
	_cancel_kits()


func close_modal(menu: Node) -> void:
	if modal == menu:
		modal = null


## True while this rig carries something (Mortimer's wardrobe).
func is_carrying() -> bool:
	return carrying != null and is_instance_valid(carrying) and carrying.is_inside_tree()


func has_modal() -> bool:
	return modal != null and is_instance_valid(modal)


## Uses the nearest interactable in range (a Campfire, or a [Talkable] NPC
## on the [code]npcs[/code] layer). A passing citizen comes last, however
## near. Returns true when something was interacted with.
func try_interact() -> bool:
	var nearest: Area2D = null
	var nearest_dist: float = INF
	for area: Area2D in _sensor.get_overlapping_areas():
		if not area.is_in_group(&"interactables") or not area.has_method("interact"):
			continue
		var dist: float = global_position.distance_squared_to(area.global_position)
		var passer_by: bool = area is CitizenTalk
		if nearest != null and passer_by != (nearest is CitizenTalk):
			if passer_by:
				continue
		elif dist >= nearest_dist:
			continue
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
	if Input.is_action_just_pressed(InputSetup.action(prefix, "quest_log")):
		open_quest_log()
	elif Input.is_action_just_pressed(InputSetup.action(prefix, "guide")):
		ask_guide()
	var tonic_pressed: bool = Input.is_action_just_pressed(InputSetup.action(prefix, "tonic"))
	step(delta, move_input, aim_input, dash_pressed, swap_pressed, attack_held, skill_held,
		tonic_pressed)


## One tick of player logic. [param move_input] and [param aim_input] are raw
## direction inputs (any length); [param dash_pressed] and [param swap_pressed]
## are true on the tick the button was pressed. [param attack_held] and
## [param skill_held] are button levels (held this tick); the kit finds the
## presses and releases itself. [param tonic_pressed] drinks a tonic (after a
## swap on the same tick).
func step(delta: float, move_input: Vector2, aim_input: Vector2,
		dash_pressed: bool, swap_pressed: bool = false,
		attack_held: bool = false, skill_held: bool = false,
		tonic_pressed: bool = false) -> void:
	_sync_tuning()
	tonic_belt.step(delta)
	var carries: bool = is_carrying()
	if carries:
		dash_pressed = false
		attack_held = false
		skill_held = false
	aim_state.update(move_input, aim_input)
	if swap_pressed:
		request_swap()
	if tonic_pressed:
		drink_tonic()
	if skill_held and not _skill_was_held:
		skill_pressed.emit()
	_skill_was_held = skill_held

	var slot: HeroSlot = party.active_slot()
	var speed_mult: float = 1.0
	var kit: HeroKit = active_kit()
	var kit_moves: bool = false
	if kit != null:
		kit.step(delta, aim_state.aim, attack_held, skill_held)
		speed_mult = kit.move_mult()
		kit_moves = kit.controls_motion()
	if carries:
		speed_mult *= carry_mult
	var motion: Vector2
	if kit_moves:
		# A kit move (the dash-strike) replaces walking and any dash.
		slot.dash.cancel()
		motion = kit.forced_motion(delta)
	else:
		if dash_pressed:
			var dash_dir: Vector2 = move_input if not move_input.is_zero_approx() else aim_state.last_move
			slot.dash.try_start(dash_dir)
		var was_dashing: bool = slot.dash.is_dashing()
		motion = slot.dash.advance(delta)
		if not was_dashing:
			motion = MoveUtil.velocity(move_input, slot.stats.move_speed * speed_mult) * delta
	RunningWater.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO

	party.tick(delta)
	garlic.tick(delta)
	refresh_garlic()
	update_opportunity_cue()
	if wipe_fade != null:
		wipe_fade.step(delta)
	if hud_view != null:
		hud_view.step(delta)
	if wallet_flash != null:
		wallet_flash.step(delta)
	if notice_card != null:
		notice_card.step(delta)
	if step_text != null:
		step_text.step(delta, has_modal())
	refresh_hud()
	update_sprite()

	if aim_state.aim != _drawn_aim or is_invulnerable() != _drawn_invulnerable \
			or party.active != _drawn_active:
		queue_redraw()


## Quick-Swap, unless it would bring the Vampire in standing in running water
## ([RunningWater]): then the active hero says so and nothing is used up.
func request_swap() -> bool:
	if party.can_swap() and RunningWater.stops(party.stowed_slot().hero_id()) \
			and RunningWater.is_in(self):
		say(RunningWater.swap_line(self), RunningWater.LINE_TIME)
		return false
	return party.request_swap()


## Re-reads which garlic rings and clouds this rig stands in now, and
## updates the icons over the head.
func refresh_garlic() -> void:
	var centers: Dictionary = GarlicSource.centers(get_tree() if is_inside_tree() else null)
	var rings: Array[Vector2] = centers.rings
	var clouds: Array[Vector2] = centers.clouds
	garlic.update(global_position, rings, clouds, Tuning.garlic)
	_show_garlic()


## The garlic effects on the active hero now (empty unless it is the
## Vampire): "ring", "bullets", "censer".
func garlic_effects() -> Array[StringName]:
	if party == null:
		return [] as Array[StringName]
	return garlic.effects(active_hero_id())


## The life-steal multiplier for [param hero_id] where the rig stands now
## (0 inside a garlic ring for the Vampire, else 1). The Vampire's bite
## asks this.
func garlic_lifesteal_mult(hero_id: StringName) -> float:
	refresh_garlic()
	return garlic.lifesteal_mult(hero_id, Tuning.garlic)


## True while a garlic bullet blocks [param hero_id]'s bleed. [method
## Enemy.add_bleed] asks this of the rig that applies the bleed.
func garlic_bleed_blocked(hero_id: StringName) -> bool:
	return garlic.bleed_blocked(hero_id)


func _show_garlic() -> void:
	if garlic_icons != null:
		garlic_icons.show_effects(garlic_effects())


## Party values that come from live tuning, and max HP from the save.
func _sync_tuning() -> void:
	sync_max_hp()
	party.swap_cooldown_time = Tuning.globals.swap_cooldown
	party.swap_invulnerability_time = Tuning.globals.swap_invulnerability
	# Dash values follow the live hero stats (F1 edits apply to the next dash).
	for slot: HeroSlot in party.slots:
		slot.dash.distance = slot.stats.dash_distance
		slot.dash.duration = slot.stats.dash_duration
		slot.dash.cooldown.duration = slot.stats.dash_cooldown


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


## Heals and revives the benched roster heroes and resets their cooldowns
## (the party's own heroes rest through [method PartyState.rest]).
func _rest_bench() -> void:
	for id: StringName in roster_slots:
		var slot: HeroSlot = roster_slots[id] as HeroSlot
		if not party.slots.has(slot):
			slot.rest()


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
	_show_garlic()
	queue_redraw()
	swapped.emit(to_index)


func _on_party_wiped() -> void:
	if use_salts():
		return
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
