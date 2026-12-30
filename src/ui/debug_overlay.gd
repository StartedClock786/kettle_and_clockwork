class_name DebugOverlay
extends CanvasLayer
## The F2 debug overlay (Slice 2 plan section 4.9): the raw kill count of the
## current region, the next kill's Shard chance, the luck smoothing tally
## against its expected value, and the wallet ([DebugReadout]). Hidden by
## default and never part of normal play; F2 toggles it. While shown it
## re-reads the live values every frame.

const FONT_SIZE: int = 12

## The GameState to read; null = the region's, else the autoload.
var game_state: Node = null

var label: Label


func _ready() -> void:
	layer = 101
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = Vector2(8, 8)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.05, 0.05, 0.08, 0.85)
	background.set_content_margin_all(6.0)
	panel.add_theme_stylebox_override("panel", background)
	add_child(panel)
	label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	panel.add_child(label)
	close()


func is_open() -> bool:
	return visible


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	visible = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.DEBUG_OVERLAY) and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		refresh()


## Re-reads the live values into the label.
func refresh() -> void:
	label.text = "\n".join(lines())


## The lines shown, from the live values.
func lines() -> Array[String]:
	var gs: Node = _game_state()
	var wallet: Wallet = gs.wallet() if gs != null else Wallet.new()
	var tonics: int = gs.data.tonics if gs != null else 0
	var region: Region = Region.of(self)
	var curve: LootCurve = _loot().apply_to()
	if region == null:
		return DebugReadout.lines("test arena", null, curve, wallet, tonics)
	var state: RegionState = null
	if region.is_combat_region and gs != null:
		state = gs.region(region.region_id)
	var out: Array[String] = DebugReadout.lines(region.display_name(), state, curve, wallet,
		tonics)
	# Slice 3 (section 4.15): garlic effects on each player's Vampire, for
	# players who have her in their party.
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Player = node as Player
		if player != null and region.is_ancestor_of(player) and player.party != null \
				and player.party_ids().has(GarlicRules.AFFECTED_HERO):
			out.append(DebugReadout.garlic_line(player.player_index, player.garlic_effects()))
	# Slice 3 (section 4.15): enemies asleep beyond the sim radius (only
	# where there are enemies).
	var total: int = 0
	var asleep: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy: Enemy = node as Enemy
		if enemy != null and enemy.alive and region.is_ancestor_of(enemy):
			total += 1
			if enemy.sleeping:
				asleep += 1
	if total > 0:
		out.append(DebugReadout.sleeping_line(asleep, total))
	# Slice 4 (section 4.11): the phase.
	out.append(DebugReadout.phase_line(region.phase()))
	# Slice 4 (section 4.11): the Lost Receipts (only once one is found).
	if gs != null and gs.has_method(&"receipts"):
		var receipt_line: String = DebugReadout.receipts_line(gs.call(&"receipts") as ReceiptSet)
		if receipt_line != "":
			out.append(receipt_line)
	# Slice 4 (section 4.11): Tobin's kill number (only once tagged).
	if gs != null:
		var tobin: String = DebugReadout.tobin_line(MilitiaLog.tobin_kill(gs.get(&"data") as SaveData))
		if tobin != "":
			out.append(tobin)
	# Slice 4 (section 4.11): AME-1's DUE holder (only while its fight runs).
	for node: Node in get_tree().get_nodes_in_group(&"ame1"):
		var ame: Ame1 = node as Ame1
		if ame != null and ame.alive and not ame.dormant and region.is_ancestor_of(ame):
			out.append(DebugReadout.due_line(ame.due))
			break
	# Slice 4 (section 4.11): the Applause Meter (only while a bout runs).
	for node: Node in get_tree().get_nodes_in_group(&"en_garde_arenas"):
		var arena: EnGardeArena = node as EnGardeArena
		if arena != null and arena.is_fighting() and region.is_ancestor_of(arena):
			out.append(DebugReadout.applause_line(arena.meter))
			break
	# Slice 3 (section 4.15): active quest stages (only while one is active).
	if gs != null:
		var quest_line: String = DebugReadout.quests_line(gs.get(&"quests") as QuestRules)
		if quest_line != "":
			out.append(quest_line)
		# Slice 5.5 (section 4.7): the followed quest, its goal and the way there.
		for p: Player in region.players():
			var asked: Guide.Lead = p.last_lead
			var guide_line: String = DebugReadout.guide_line(p.player_index,
				gs.get(&"quests") as QuestRules, asked.length if asked != null else -1.0,
				asked.msec if asked != null else -1.0)
			if guide_line != "":
				out.append(guide_line)
		# Slice 3 (section 4.15): the Appointment Slip's stamps (only once
		# it has one).
		var stamp_line: String = DebugReadout.stamps_line(StampBook.new(gs.get(&"data") as SaveData))
		if stamp_line != "":
			out.append(stamp_line)
	return out


func _game_state() -> Node:
	if game_state != null:
		return game_state
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return get_node_or_null(^"/root/GameState")


func _loot() -> LootTuning:
	var tuning: Node = get_node_or_null(^"/root/Tuning")
	return tuning.get(&"loot") as LootTuning if tuning != null else LootTuning.new()
