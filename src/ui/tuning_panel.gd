class_name TuningPanel
extends CanvasLayer
## The F1 tuning panel (plan section 4.6): a debug overlay with one slider per
## value in [TuningParams] and a "Print values" button that writes the current
## values to the Output log, ready to paste into the .tres files.
##
## Sliders write straight into the live Tuning autoload resources, which every
## gameplay system reads at use time, so changes apply on the next tick.
## Changes are runtime only and never saved. Hidden by default; it is global
## debug tooling, not part of any player's HUD.
##
## Slice 2 (plan section 4.9) adds sliders for the basic attack, every loot,
## pickup, cap and challenge value, the challenge time limit and every Loot
## Runner value, and debug buttons: Set kill count (current region; also sets
## the Shard tally to the rounded expected value), +1 Core, +5 Gear Scrap,
## +1 Wax Seal (each saves) and Reset save (deletes the save and goes back to
## the title screen). Print values covers the new resources too.
## Slice 3 (plan section 4.15) adds Go to Lab and Recruit Vampire; the other Slice 3 sliders and
## buttons arrive with the chunks that add their values (chunk 5: the garlic
## sliders and Spawn Garlic Group; chunk 10: the shortcut ride times, Unlock
## all carriage stops and Unlock all shortcuts; chunk 13: the Tax Collector
## sliders and Give Seal).
## Slice 4 (plan section 4.11) adds the day and night sliders and Set Day /
## Set Night (chunk 1); later chunks add theirs.

## Emitted with the text written by [method print_values].
signal values_printed(text: String)

const BRASS_SCRAP_STEP: int = 5
const COIN_STEP: int = 50

const PANEL_WIDTH: float = 420.0
const LABEL_WIDTH: float = 170.0
const VALUE_WIDTH: float = 56.0
const FONT_SIZE: int = 12

## Panel key -> HSlider.
var sliders: Dictionary = {}
## Panel key -> Label showing the current value.
var value_labels: Dictionary = {}
var print_button: Button
var kill_count_field: SpinBox
var placeholders_button: Button
var set_kill_count_button: Button
var add_core_button: Button
var add_brass_scrap_button: Button
var add_wax_seal_button: Button
## Slice 4.5 (section 4.8).
var add_coins_button: Button
var raise_stall_button: Button
var raise_campfire_button: Button
var add_tonic_button: Button
var own_gags_button: Button
## Eel Lady Plan.
var raise_eel_lady_button: Button
## Mud Kid Plan.
var raise_mud_kid_button: Button
## Slice 4.5 chunk 4: until the shops sell them (chunk 5).
var give_certificate_button: Button
var eat_soup_button: Button
var reset_save_button: Button
## Slice 3 (plan section 4.15): jumps to the Lab test bed.
var go_to_lab_button: Button
var go_to_test_field_button: Button
## Slice 3 (plan section 4.15): adds the Vampire to the roster (saved).
var recruit_vampire_button: Button
## Slice 3 chunk 12 (section 4.15): +1 Stamp from a debug source.
var add_stamp_button: Button
## Slice 3 chunk 13 (section 4.15).
var give_seal_button: Button
## Slice 4 (section 4.11): Beat the boss.
var beat_boss_button: Button
## Slice 4 (section 4.11): Tag Tobin now (*Kill #34*).
var tag_tobin_button: Button
## Slice 4 (section 4.11): First poop (*Over Quota*).
var first_poop_button: Button
## Start quest... (the Slice 4 quests) and Complete current stage, for the
## quest picked in the list.
var quest_list: OptionButton
var start_quest_button: Button
var complete_stage_button: Button
## Slice 4 (section 4.11): Give Lamplighter's Formula, Buy all Gunsmith upgrades.
var give_formula_button: Button
var buy_gunsmith_button: Button
## Slice 3 chunk 3: drops an awake Shooter next to player 1 (Lab testing).
var spawn_shooter_button: Button
## The same with the wealthy one ([member Shooter.rich]).
var spawn_rich_shooter_button: Button
## Slice 3 chunk 4: drops an awake Heavy next to player 1 (Lab testing).
var spawn_heavy_button: Button
## The same with the wealthy one ([member Heavy.rich]).
var spawn_rich_heavy_button: Button
## Slice 3 chunk 5: drops an awake mixed garlic group next to player 1 (a
## ring Walker, a garlic Shooter and a Garlic-Censer Monk).
var spawn_garlic_group_button: Button
## Slice 3 chunk 6: drops a dormant patrol of two Walkers on a north-south
## path at the Lab's far spawn, for dragging it until it leashes.
var spawn_patrol_button: Button
## Chunk 10 (section 4.15): every carriage stop and every shortcut unlocked.
var unlock_stops_button: Button
var unlock_shortcuts_button: Button
var visit_districts_button: Button
## Slice 4 chunk 1 (section 4.11): the phase, without a rest (saved).
var set_day_button: Button
var set_night_button: Button
## Slice 4 chunk 2 (section 4.11): every hidden cache opened (saved).
var open_caches_button: Button
## Slice 4 chunk 3 (section 2, 4.11): later heroes as stand-ins (saved
## flags QuestGate reads as recruited; never in the roster), and Pretend
## active (session only), which cycles none / duelist / engineer /
## necromancer.
var standin_buttons: Dictionary = {}
var pretend_button: Button

## The GameState and SceneRouter the debug buttons use; null = the region's,
## else the autoloads. Tests inject their own.
var game_state: Node = null
var router: Node = null

var _root: PanelContainer

const SHOOTER_SCENE: String = "res://scenes/shooter.tscn"
const HEAVY_SCENE: String = "res://scenes/heavy.tscn"
const WALKER_SCENE: String = "res://scenes/walker.tscn"
const MONK_SCENE: String = "res://scenes/garlic_censer_monk.tscn"


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	close()


func is_open() -> bool:
	return visible


func open() -> void:
	refresh()
	var gs: Node = _game_state()
	if pretend_button != null and gs != null:
		pretend_button.text = pretend_text(gs.get(&"pretend_hero"))
	visible = true


func close() -> void:
	visible = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.DEBUG_TUNING_PANEL) and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


## Moves every slider to the live value without writing anything back.
func refresh() -> void:
	for p: TuningParam in TuningParams.all():
		var slider: HSlider = sliders.get(p.key) as HSlider
		if slider == null:
			continue
		var v: float = TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes,
			_extra())
		slider.set_value_no_signal(v)
		_show_value(p, v)


## Sets one value as if its slider were moved. Returns false for an unknown key.
func set_value(key: String, value: float) -> bool:
	var slider: HSlider = sliders.get(key) as HSlider
	if slider == null:
		return false
	# Writes even when the slider already shows [param value]: before the
	# panel is first opened the sliders sit at their minimum, not the live
	# value, so a plain slider.value change would not always signal.
	slider.set_value_no_signal(value)
	_on_slider_changed(slider.value, TuningParams.find(key))
	return true


## Writes every panel value to the Output log and returns the text.
func print_values() -> String:
	var text: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes,
		_extra())
	print(text)
	values_printed.emit(text)
	return text


func _on_slider_changed(value: float, param: TuningParam) -> void:
	# Always the current Tuning resources: Tuning.load_all() replaces them.
	TuningParams.write(param, Tuning.globals, Tuning.matchups, value, Tuning.heroes, _extra())
	_show_value(param, TuningParams.read(param, Tuning.globals, Tuning.matchups, Tuning.heroes,
		_extra()))


## The live Slice 2 resources (loot, Runner, challenges).
func _extra() -> Dictionary:
	return TuningParams.extra_from(Tuning)


## Slice 5: shows the placeholder shapes again, or the art.
func toggle_placeholders() -> bool:
	ArtCatalog.set_placeholders(not ArtCatalog.placeholders)
	placeholders_button.text = placeholders_text()
	return ArtCatalog.placeholders


static func placeholders_text() -> String:
	return "Placeholders: %s" % ("on" if ArtCatalog.placeholders else "off")


# --- debug buttons (Slice 2 plan section 4.9) ---

## The combat region this panel is in, or null (Camp Hub, test arena).
func combat_region_id() -> StringName:
	var region: Region = Region.of(self)
	if region == null or not region.is_combat_region:
		return &""
	return region.region_id


## Sets the current region's kill count to [param k] and its Shard tally to
## the rounded expected value, and saves. False outside a combat region.
func set_kill_count(k: int) -> bool:
	var region_id: StringName = combat_region_id()
	var gs: Node = _game_state()
	if region_id == &"" or gs == null:
		return false
	gs.set_kill_count(region_id, k, Tuning.loot.apply_to(), Tuning.loot.bark_kill)
	return true


func add_core() -> void:
	_add(func(gs: Node) -> void: gs.add_cores(1))


func add_brass_scrap() -> void:
	_add(func(gs: Node) -> void: gs.add_material(Wallet.BRASS_SCRAP, BRASS_SCRAP_STEP))


func add_wax_seal() -> void:
	_add(func(gs: Node) -> void: gs.add_material(Wallet.WAX_SEAL, 1))


## Slice 4.5 (section 4.8) +50 Brass: as much of it as the purse takes.
func add_coins() -> void:
	_add(func(gs: Node) -> void: gs.add_coins(COIN_STEP))


## Slice 4.5: the Gunsmith's stall gains a level. False at the last one.
func raise_stall() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.raise_stall(&"gunsmith"))


## Slice 4.5: the shared Campfire level goes up. False at the last one.
func raise_campfire() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.raise_campfire())


## Slice 4.5: one more tonic. False when the belt is full.
func add_tonic() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.add_tonic())


## Slice 4.5: the next region's Certificate of Health, unpaid. False when
## every region's is owned.
func give_certificate() -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return false
	for id: StringName in SaveData.UPGRADE_REGIONS:
		if gs.give_certificate(id):
			return true
	return false


## Slice 4.5: a bowl of Regulation Soup, unpaid. False until the next rest
## once eaten.
func eat_soup() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.use_until_rest(ConsumableRules.SOUP))


## Eel Lady Plan: her next stage at once. False at the last one built.
func raise_eel_lady() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.raise_eel_lady())


## Mud Kid Plan: his next stage at once. False at the last one built. It shows when
## the region is loaded again.
func raise_mud_kid() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.raise_mud_kid())


## Slice 4.5: owns every gag item. Returns how many were new.
func own_all_gags() -> int:
	var gs: Node = _game_state()
	return int(gs.own_all_gags()) if gs != null else 0


## Deletes the save and goes back to the title screen (deferred, because the
## panel's own scene goes with it).
func reset_save() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.reset_save()
	close()
	var r: Node = _router()
	if r != null:
		r.go_to_title.call_deferred()


## Takes the party to the Lab (deferred, because the panel's own scene goes
## with it). HP carries as through a gate; nothing rests.
func go_to_lab() -> void:
	close()
	var r: Node = _router()
	if r != null:
		r.go_to.call_deferred(WorldMap.LAB, WorldMap.LAB_START_SPAWN)


## Takes the party to the Test Field's west entry (deferred). Since Slice 3
## chunk 16 camp's way out leads to the Citadel, so this is the only way
## there (section 4.15). HP carries as through a gate; nothing rests.
func go_to_test_field() -> void:
	close()
	var r: Node = _router()
	if r != null:
		r.go_to.call_deferred(WorldMap.TEST_FIELD, WorldMap.TEST_FIELD_ENTRY_SPAWN)


## Adds the Vampire to the roster and saves. She shows on every Campfire's
## Party page; the current party does not change.
func recruit_vampire() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.recruit_hero(&"vampire")


## Stamps the Appointment Slip once from a debug source (section 4.15),
## through the quests like a stamp quest's stamp, and saves. Returns the source
## used ("debug_1", ...), or an empty id when the slip is full.
func add_stamp() -> StringName:
	var gs: Node = _game_state()
	if gs == null:
		return &""
	return gs.add_debug_stamp()


## Gives the Foreclosure Seal (section 4.15) as the Tax Collector's death
## does: a key item (a COLLECT quest event), saved. Nothing if it is held.
func give_seal() -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return false
	return bool(gs.give_key_item(BossArena.SEAL))


## Slice 4 (section 4.11) Give Lamplighter's Formula: the key item that
## puts the Flare Round on Gus's shelf. False when already held.
func give_formula() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.give_lamplighters_formula())


## Slice 4 (section 4.11) Buy all Gunsmith upgrades: owns the four Gunsmith
## upgrades (no Cores spent). Returns how many were new.
func buy_all_gunsmith() -> int:
	var gs: Node = _game_state()
	return int(gs.own_all_gunsmith_upgrades()) if gs != null else 0


## Slice 4 (section 4.11) Beat the boss: sets the Tax Collector's defeated
## flag (a FLAG event, saved) and gives the Foreclosure Seal, as winning the
## fight does; no Seal once the bridge is down (it was handed over). False
## when the boss was already beaten.
func beat_boss() -> bool:
	var gs: Node = _game_state()
	if gs == null or (gs.data as SaveData).flag(BossArena.DEFEATED_FLAG):
		return false
	if not (gs.data as SaveData).flag(Drawbridge.CITADEL_FLAG):
		gs.give_key_item(BossArena.SEAL)
	gs.set_flag(BossArena.DEFEATED_FLAG)
	return true


## Slice 4 (section 4.11) Tag Tobin now: the next Zealot Militia kill is
## Tobin, whatever its number (*Kill #34*). False when he is tagged already.
func tag_tobin() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool(gs.tag_tobin_now())


## Slice 4 (section 4.11) First poop: counts the save's first poop as
## dropped in the region the panel is in, as a real one would (Horace is due
## at that region's next rest, *Over Quota*). False when the save has seen
## its first poop already.
func first_poop() -> bool:
	var gs: Node = _game_state()
	if gs == null or (gs.data as SaveData).flag(SaveData.FLAG_FIRST_POOP_SEEN):
		return false
	var region: Region = Region.of(self)
	return bool(gs.record_poop(region.region_id if region != null else &""))


## Unlocks every carriage stop in [WorldMap] and saves (section 4.15).
func unlock_all_carriage_stops() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.unlock_all_carriage_stops()


## Sets every shortcut's flag and saves (section 4.15).
func unlock_all_shortcuts() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.unlock_all_shortcuts()


## Marks every district in [WorldMap] visited and saves (section 4.15).
func visit_all_districts() -> void:
	var gs: Node = _game_state()
	if gs != null:
		gs.visit_all_districts()


## Opens every catalogued hidden cache, whatever the phase, paying their
## Cores and completing the Lost Receipts (Slice 4 section 4.11), and
## redraws this panel's region's caches. Returns how many were opened.
func open_all_caches() -> int:
	var gs: Node = _game_state()
	if gs == null:
		return 0
	var count: int = int(gs.call(&"open_all_caches"))
	var region: Region = Region.of(self)
	if region != null:
		region.apply_phase()
	return count


## Sets the day/night phase (Slice 4 section 4.11) without a rest, through
## this panel's region (so it shows at once), and saves. False when it was
## already that phase.
func set_phase(phase: StringName) -> bool:
	var region: Region = Region.of(self)
	var changed: bool = false
	var gs: Node = _game_state()
	if region != null:
		changed = region.set_phase(phase)
	elif gs != null:
		changed = bool(gs.set_phase(phase))
	if gs != null:
		gs.save()
	return changed


func set_day() -> bool:
	return set_phase(DayPhase.DAY)


func set_night() -> bool:
	return set_phase(DayPhase.NIGHT)


## Recruits [param hero_id] (a later hero) as a stand-in (Slice 4 section
## 2): the only place the stand-in flags are set. Saved. False when it is
## not a later hero or is one already.
func recruit_standin(hero_id: StringName) -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return false
	return bool(gs.set_standin(hero_id))


## Cycles Pretend active and returns the new hero (empty for none).
func cycle_pretend() -> StringName:
	var gs: Node = _game_state()
	if gs == null:
		return &""
	var hero: StringName = gs.cycle_pretend_hero()
	if pretend_button != null:
		pretend_button.text = pretend_text(hero)
	return hero


static func pretend_text(hero: StringName) -> String:
	return "Pretend active: %s" % ("none" if hero == &"" else String(hero))


## The quests of the F1 list, in the plan's order (Slice 4 section 4.8).
const SLICE4_QUESTS: Array[StringName] = [
	&"quest_collateral", &"quest_pending_deceased", &"quest_off_with_his_head",
	&"quest_kill_34", &"quest_death_and_taxes", &"quest_heritage_tour", &"quest_light_tax",
	&"quest_en_garde", &"quest_skeleton_closet", &"quest_overtime",
	&"quest_small_favour_1", &"quest_over_quota",
	&"quest_structurally_unsound",
]


## The quest picked in the F1 list.
func picked_quest() -> StringName:
	return SLICE4_QUESTS[clampi(quest_list.selected, 0, SLICE4_QUESTS.size() - 1)]


func _quest_def(id: StringName) -> QuestDef:
	return load("res://src/data/%s.tres" % id) as QuestDef


## Puts [param id] on its first stage whatever its start conditions (its
## giver then talks as if they held). Saved. False when it has started.
func start_quest(id: StringName) -> bool:
	var gs: Node = _game_state()
	if gs == null or gs.quests.def(id) == null or not gs.quests.state.start(id):
		return false
	gs.save()
	return true


## Completes the running stage of [param id] as play would: its items,
## flags, stamp and Cores come once, through [QuestRules]; a COUNT stage's
## counter goes to its target. Saved. False when the quest is not running.
func complete_stage(id: StringName) -> bool:
	var gs: Node = _game_state()
	if gs == null or not gs.quests.state.is_active(id):
		return false
	var s: QuestStageDef = gs.quests.current_stage(id)
	if s.objective == QuestStageDef.Objective.COUNT:
		gs.set_count(s.target_id, s.target_count)
		return true
	return gs.advance_quest(id)


## Where [method spawn_shooter] and [method spawn_heavy] put the enemy, from
## player 1.
const SPAWN_OFFSET: Vector2 = Vector2(320, 0)


## Drops an awake Shooter [constant SPAWN_OFFSET] from the first player, in
## this panel's region (for trying it in the Lab). It counts for nothing (no
## kill, no loot). Returns it, or null when there is no region or player.
func spawn_shooter() -> Shooter:
	return _spawn_enemy(SHOOTER_SCENE) as Shooter


## Drops an awake wealthy Shooter ([member Shooter.rich]) there.
func spawn_rich_shooter() -> Shooter:
	var s: Shooter = spawn_shooter()
	if s != null:
		s.rich = true
	return s


## Drops an awake Heavy like [method spawn_shooter] does a Shooter.
func spawn_heavy() -> Heavy:
	return _spawn_enemy(HEAVY_SCENE) as Heavy


## Drops an awake wealthy Heavy ([member Heavy.rich]) there.
func spawn_rich_heavy() -> Heavy:
	var h: Heavy = spawn_heavy()
	if h != null:
		h.rich = true
	return h


## Drops an awake mixed garlic group around [constant SPAWN_OFFSET] from the
## first player: a ring Walker, a garlic Shooter and a Garlic-Censer Monk
## (for feeling garlic with the Vampire, then with a starter). They count for
## nothing. Returns them (empty when there is no region or player).
func spawn_garlic_group() -> Array[Enemy]:
	var out: Array[Enemy] = []
	var plan: Array = [
		[WALKER_SCENE, GarlicRules.Kind.RING, Vector2(0, -60)],
		[SHOOTER_SCENE, GarlicRules.Kind.BULLETS, Vector2(80, 0)],
		[MONK_SCENE, GarlicRules.Kind.CENSER, Vector2(0, 60)],
	]
	for entry: Array in plan:
		var enemy: Enemy = _spawn_enemy(entry[0] as String, entry[1] as GarlicRules.Kind,
			entry[2] as Vector2)
		if enemy == null:
			return out
		out.append(enemy)
	return out


## Where [method spawn_patrol] puts its path when the region has no
## EnemySpawns/Far marker: this far right of player 1.
const PATROL_FALLBACK_OFFSET: Vector2 = Vector2(1120, 0)
## Half the length of the spawned patrol's north-south path.
const PATROL_HALF_LENGTH: float = 240.0


## Drops a dormant patrol group (Slice 3 section 4.6) of two Walkers that
## walk back and forth on a 480 px north-south path centred on the region's
## EnemySpawns/Far marker (the Lab: 1600, 640), or
## [constant PATROL_FALLBACK_OFFSET] from player 1. Wake it, run west past
## the leash radius, and it gives up. The Walkers count for nothing. Returns
## the cluster, or null when there is no region.
func spawn_patrol() -> EncounterCluster:
	var region: Region = Region.of(self)
	if region == null:
		return null
	var at: Vector2
	var far: Node2D = region.get_node_or_null(^"EnemySpawns/Far") as Node2D
	if far != null:
		at = far.global_position
	else:
		var anchor: Player = region.player(1)
		if anchor == null:
			return null
		at = anchor.global_position + PATROL_FALLBACK_OFFSET
	var patrol := EncounterCluster.new()
	patrol.name = "SpawnedPatrol"
	patrol.cluster_name = &"spawned_patrol"
	patrol.position = at
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(0, -PATROL_HALF_LENGTH), Vector2(0, PATROL_HALF_LENGTH)])
	patrol.add_child(line)
	for offset: Vector2 in [Vector2(0, -PATROL_HALF_LENGTH), Vector2(0, -PATROL_HALF_LENGTH + 40.0)]:
		var enemy: Enemy = (load(WALKER_SCENE) as PackedScene).instantiate() as Enemy
		enemy.counts_for_loot = false
		enemy.position = offset
		patrol.add_child(enemy)
	region.add_child(patrol, true)
	return patrol


func _spawn_enemy(scene_path: String, garlic: GarlicRules.Kind = GarlicRules.Kind.NONE,
		offset: Vector2 = Vector2.ZERO) -> Enemy:
	var region: Region = Region.of(self)
	if region == null:
		return null
	var anchor: Node2D = null
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		if node is Node2D and region.is_ancestor_of(node):
			anchor = node as Node2D
			break
	if anchor == null:
		return null
	var enemy: Enemy = (load(scene_path) as PackedScene).instantiate() as Enemy
	enemy.counts_for_loot = false
	if garlic != GarlicRules.Kind.NONE:
		enemy.garlic = garlic
	region.add_child(enemy)
	enemy.global_position = anchor.global_position + SPAWN_OFFSET + offset
	return enemy


func _add(change: Callable) -> void:
	var gs: Node = _game_state()
	if gs == null:
		return
	change.call(gs)
	gs.save()


func _game_state() -> Node:
	if game_state != null:
		return game_state
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return get_node_or_null(^"/root/GameState")


func _router() -> Node:
	if router != null:
		return router
	var region: Region = Region.of(self)
	if region != null and region.router != null:
		return region.router
	return get_node_or_null(^"/root/SceneRouter")


func _show_value(param: TuningParam, value: float) -> void:
	var label: Label = value_labels.get(param.key) as Label
	if label != null:
		label.text = str(roundi(value)) if param.is_int else "%.2f" % value


func _build() -> void:
	_root = PanelContainer.new()
	_root.name = "Panel"
	_root.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_root.offset_left = -PANEL_WIDTH
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.08, 0.1, 0.92)
	background.set_content_margin_all(8.0)
	_root.add_theme_stylebox_override("panel", background)
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	_root.theme = theme
	add_child(_root)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var title := Label.new()
	title.text = "Tuning (F1) - runtime only, not saved"
	list.add_child(title)

	var section: String = ""
	for p: TuningParam in TuningParams.all():
		var this_section: String = p.group
		if this_section.is_empty():
			this_section = {"": "Globals", "dealt": "Matchup: damage dealt",
				"taken": "Matchup: damage taken"}[p.matchup_side]
		if this_section != section:
			section = this_section
			list.add_child(_header(section))
		list.add_child(_build_row(p))

	placeholders_button = _button(placeholders_text(), func() -> void: toggle_placeholders())
	list.add_child(placeholders_button)

	list.add_child(_header("Debug"))
	var kill_row := HBoxContainer.new()
	kill_count_field = SpinBox.new()
	kill_count_field.min_value = 0
	kill_count_field.max_value = 999
	kill_count_field.step = 1
	kill_count_field.value = 99
	kill_row.add_child(kill_count_field)
	set_kill_count_button = _button("Set kill count", func() -> void:
		set_kill_count(roundi(kill_count_field.value)))
	kill_row.add_child(set_kill_count_button)
	list.add_child(kill_row)
	var wallet_row := HBoxContainer.new()
	add_core_button = _button("+1 Core", add_core)
	add_brass_scrap_button = _button("+%d Gear Scrap" % BRASS_SCRAP_STEP, add_brass_scrap)
	add_wax_seal_button = _button("+1 Wax Seal", add_wax_seal)
	for b: Button in [add_core_button, add_brass_scrap_button, add_wax_seal_button]:
		wallet_row.add_child(b)
	list.add_child(wallet_row)
	add_coins_button = _button("+%d Brass" % COIN_STEP, add_coins)
	raise_stall_button = _button("Stall level +1", func() -> void: raise_stall())
	raise_campfire_button = _button("Campfire level +1", func() -> void: raise_campfire())
	add_tonic_button = _button("+1 Tonic", func() -> void: add_tonic())
	own_gags_button = _button("Own all gags", func() -> void: own_all_gags())
	give_certificate_button = _button("+1 Certificate of Health", func() -> void:
		give_certificate())
	raise_eel_lady_button = _button("Eel lady stage +1", func() -> void: raise_eel_lady())
	raise_mud_kid_button = _button("Mud kid stage +1", func() -> void: raise_mud_kid())
	eat_soup_button = _button("Eat Regulation Soup", func() -> void: eat_soup())
	for b: Button in [add_coins_button, raise_stall_button, raise_campfire_button,
			add_tonic_button, give_certificate_button, eat_soup_button, own_gags_button,
			raise_eel_lady_button, raise_mud_kid_button]:
		list.add_child(b)
	go_to_lab_button = _button("Go to Lab", go_to_lab)
	list.add_child(go_to_lab_button)
	go_to_test_field_button = _button("Go to Test Field", go_to_test_field)
	list.add_child(go_to_test_field_button)
	recruit_vampire_button = _button("Recruit Vampire", recruit_vampire)
	list.add_child(recruit_vampire_button)
	add_stamp_button = _button("+1 Stamp", func() -> void: add_stamp())
	list.add_child(add_stamp_button)
	give_seal_button = _button("Give Seal", func() -> void: give_seal())
	list.add_child(give_seal_button)
	beat_boss_button = _button("Beat the boss", func() -> void: beat_boss())
	list.add_child(beat_boss_button)
	tag_tobin_button = _button("Tag Tobin now", func() -> void: tag_tobin())
	list.add_child(tag_tobin_button)
	first_poop_button = _button("First poop", func() -> void: first_poop())
	list.add_child(first_poop_button)
	quest_list = OptionButton.new()
	for id: StringName in SLICE4_QUESTS:
		var def: QuestDef = _quest_def(id)
		quest_list.add_item(def.display_name if def != null else String(id))
	list.add_child(quest_list)
	start_quest_button = _button("Start quest...", func() -> void: start_quest(picked_quest()))
	list.add_child(start_quest_button)
	complete_stage_button = _button("Complete current stage", func() -> void:
		complete_stage(picked_quest()))
	list.add_child(complete_stage_button)
	give_formula_button = _button("Give Lamplighter's Formula", func() -> void: give_formula())
	list.add_child(give_formula_button)
	buy_gunsmith_button = _button("Buy all Gunsmith upgrades", func() -> void:
		buy_all_gunsmith())
	list.add_child(buy_gunsmith_button)
	spawn_shooter_button = _button("Spawn Shooter", func() -> void: spawn_shooter())
	list.add_child(spawn_shooter_button)
	spawn_rich_shooter_button = _button("Spawn Rich Shooter", func() -> void: spawn_rich_shooter())
	list.add_child(spawn_rich_shooter_button)
	spawn_heavy_button = _button("Spawn Heavy", func() -> void: spawn_heavy())
	list.add_child(spawn_heavy_button)
	spawn_rich_heavy_button = _button("Spawn Rich Heavy", func() -> void: spawn_rich_heavy())
	list.add_child(spawn_rich_heavy_button)
	spawn_garlic_group_button = _button("Spawn Garlic Group", func() -> void:
		spawn_garlic_group())
	list.add_child(spawn_garlic_group_button)
	spawn_patrol_button = _button("Spawn Patrol", func() -> void: spawn_patrol())
	list.add_child(spawn_patrol_button)
	unlock_stops_button = _button("Unlock all carriage stops", unlock_all_carriage_stops)
	list.add_child(unlock_stops_button)
	unlock_shortcuts_button = _button("Unlock all shortcuts", unlock_all_shortcuts)
	list.add_child(unlock_shortcuts_button)
	visit_districts_button = _button("Visit all districts", visit_all_districts)
	list.add_child(visit_districts_button)
	var phase_row := HBoxContainer.new()
	set_day_button = _button("Set Day", func() -> void: set_day())
	set_night_button = _button("Set Night", func() -> void: set_night())
	phase_row.add_child(set_day_button)
	phase_row.add_child(set_night_button)
	list.add_child(phase_row)
	open_caches_button = _button("Open all caches", func() -> void: open_all_caches())
	list.add_child(open_caches_button)
	for hero: StringName in QuestGate.STANDIN_HEROES:
		var b: Button = _button("Recruit %s (stand-in)" % String(hero).capitalize(),
			func() -> void: recruit_standin(hero))
		standin_buttons[hero] = b
		list.add_child(b)
	pretend_button = _button(pretend_text(&""), func() -> void: cycle_pretend())
	list.add_child(pretend_button)
	reset_save_button = _button("Reset save", reset_save)
	list.add_child(reset_save_button)

	print_button = _button("Print values", print_values)
	list.add_child(print_button)


func _header(text: String) -> Label:
	var header := Label.new()
	header.text = text
	header.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
	return header


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: action.call())
	return b


func _build_row(p: TuningParam) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = p.field if not p.is_matchup() else p.field.replace("/", " vs ")
	if p.is_hero():
		label.text = "%s (%s)" % [p.field, p.hero_id]
	elif p.source == "challenge":
		label.text = "%s (%s)" % [p.field, p.challenge_id]
	elif p.source == "upgrade":
		label.text = "%s (%s)" % [p.field.get_slice(":", 1), p.upgrade_id]
	label.custom_minimum_size.x = LABEL_WIDTH
	label.clip_text = true
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = p.min_value
	slider.max_value = p.max_value
	slider.step = p.step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider_changed.bind(p))
	row.add_child(slider)
	sliders[p.key] = slider

	var value := Label.new()
	value.custom_minimum_size.x = VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	value_labels[p.key] = value
	return row
