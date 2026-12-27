class_name QuestDirector
extends Node
## Turns what happens in a region into quest events (Slice 3 plan section
## 4.8). Every [Region] makes one and calls [method wire]. It listens for:
##
## - talk: a [Talkable]'s [signal Talkable.talked] -> TALK npc id;
## - area: a [QuestArea]'s [signal QuestArea.reached] -> REACH area id;
## - cluster: an [EncounterCluster]'s cluster_cleared -> CLEAR cluster id
##   (patrol groups too);
## - boss: any node in the [code]quest_bosses[/code] group with a
##   [code]defeated(boss_id)[/code] signal -> DEFEAT boss id (chunk 13);
## - item and flag: GameState raises COLLECT and FLAG itself
##   ([method GameState.give_key_item], [method GameState.set_flag], flags
##   set in dialogue).
##
## It never pays anything: GameState hands every event to QuestRules. It
## shows a green stamp over every player when a stage completes
## ([constant NOTED]) or a quest is done ([constant DONE]), and flashes the
## wallet when a stage paid. When the step was the followed quest's, the next
## step's text shows at the top of every player's screen (Slice 5.5 section 4.2).

const Objective := QuestStageDef.Objective
const BOSS_GROUP: StringName = &"quest_bosses"
const NOTED: String = "ERRAND NOTED"
const DONE: String = "ERRAND DONE"
const STAMP_TIME: float = 1.4
const STAMP_OFFSET: Vector2 = Vector2(0, -56)

var region: Region
var game_state: Node
## Stamps shown (tests read the last one's text).
var last_stamp: WorldStamp = null


## Connects every quest source in [param p_region] to [param p_game_state].
func wire(p_region: Region, p_game_state: Node) -> void:
	region = p_region
	game_state = p_game_state
	if game_state == null:
		return
	_wire_tree(region)
	var rules: QuestRules = game_state.get(&"quests") as QuestRules
	if rules != null:
		rules.stage_completed.connect(_on_stage_completed)
		rules.paid.connect(_on_paid)


## Sends an event to GameState (also used by tests and later chunks for
## sources not in the scene at wiring time). Returns the stages completed.
func report(objective: Objective, target_id: StringName) -> int:
	if game_state == null or target_id == &"":
		return 0
	return int(game_state.call(&"quest_event", objective, target_id))


## Wires a node added after the region was set up (and its children).
func wire_node(node: Node) -> void:
	_wire_one(node)
	_wire_tree(node)


func _wire_tree(node: Node) -> void:
	for child: Node in node.get_children():
		_wire_one(child)
		if not child is Player:
			_wire_tree(child)


func _wire_one(node: Node) -> void:
	if node is Talkable:
		_connect(node, &"talked", _on_talked)
	elif node is QuestArea:
		_connect(node, &"reached", _on_reached)
	elif node is EncounterCluster:
		_connect(node, &"cluster_cleared", _on_cluster_cleared)
	if node.is_in_group(BOSS_GROUP) and node.has_signal(&"defeated"):
		_connect(node, &"defeated", _on_boss_defeated)


func _connect(node: Node, sig: StringName, handler: Callable) -> void:
	if not node.is_connected(sig, handler):
		node.connect(sig, handler)


func _on_talked(npc_id: StringName, _player: Player) -> void:
	report(Objective.TALK, npc_id)


func _on_reached(area_id: StringName, _player: Player) -> void:
	report(Objective.REACH, area_id)


func _on_cluster_cleared(c: EncounterCluster) -> void:
	report(Objective.CLEAR, c.cluster_id())


func _on_boss_defeated(boss_id: StringName) -> void:
	report(Objective.DEFEAT, boss_id)


func _on_stage_completed(quest_id: StringName, _stage: int) -> void:
	if not is_inside_tree() or region == null:
		return
	var rules: QuestRules = game_state.get(&"quests") as QuestRules
	var done: bool = rules != null and rules.state.is_done(quest_id)
	for p: Player in region.players():
		last_stamp = WorldStamp.create(DONE if done else NOTED,
			p.global_position + STAMP_OFFSET, STAMP_TIME, WorldStamp.COLOR_GREEN)
		region.add_child(last_stamp)
	var next: QuestStageDef = rules.current_stage(quest_id) if rules != null else null
	if next != null and rules.followed() == quest_id:
		for p: Player in region.players():
			p.show_step(next.short_text)


func _on_paid(_cores: int, _shards: int) -> void:
	if not is_inside_tree() or region == null:
		return
	for p: Player in region.players():
		p.flash_wallet(game_state.call(&"wallet") as Wallet)
