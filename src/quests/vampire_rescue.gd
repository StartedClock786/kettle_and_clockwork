class_name VampireRescue
extends Node2D
## The Citadel's outdoor choreography for the Vampire rescue quest, "Is It
## Tuesday?" (Slice 3 plan chunk 18; Vampire Rescue Quest doc sections 4 to
## 7). The quest itself is data ([code]quest_vampire_rescue.tres[/code], run
## by QuestRules); the NPCs are [FallsVoice], [Miller], [CustomsClerk] and
## [CellVampire]; the falls are a [FallsCurtain]. This node does what belongs
## to no single NPC. It sits at the quay spot (its position).
##
## - **The bell (4.6):** when the falls stop, the Customs Clerk rings the
##   alarm because Form 9 says so: a "DING! DING!" over every player.
## - **The Garlic Keepers arrive (section 6):** the cluster [constant KEEPERS]
##   is withheld until [constant ARRIVED_FLAG]. Once the alarm is raised and
##   the cell has been opened (stage 8 current or later), the first time the
##   Citadel runs (the player stepping out of the gaol) the flag is set
##   (saved), the cluster comes in at its home and wakes at once. From then on
##   it is a normal cluster that respawns on rest.
## - **Barks while she fights them (4.8, stage 8):** first time inside a
##   garlic ring (her partner), first time under 30% HP with the bite ready
##   (her), first bite (her partner), first garlic bullet (her). Once each
##   per player per visit, and only with her in that player's party.
## - **The quay (4.9, stage 9):** when the last Keeper falls with her in a
##   party, that player walks out to the quay spot ([ScriptedWalk]) and a
##   dialogue box plays the scene, which sets [code]vampire_quay_seen[/code]
##   (stage 9's FLAG: the wheel restarts, the falls come back and the ledge
##   stays open). If she is not in a party then, it waits for the first player
##   with her in the party within [constant QUAY_RADIUS] of the spot.

const QUEST: StringName = &"quest_vampire_rescue"
const DIALOGUE: String = "res://dialogue/vampire_rescue.dialogue"
const VAMPIRE: StringName = &"vampire"
const KEEPERS: StringName = &"wharf_c2"
const ALARM_FLAG: StringName = &"gaol_alarm_raised"
const ARRIVED_FLAG: StringName = &"garlic_keepers_arrived"
## Stage indices of the quest.
const CELL_STAGE: int = 6
const KEEPERS_STAGE: int = 7
const QUAY_STAGE: int = 8
## How near the quay spot a player must be for a scene that waited, in px.
const QUAY_RADIUS: float = 300.0
## The walk out to the quay, in px/s.
const WALK_SPEED: float = 120.0
const BELL_TEXT: String = "DING! DING!"
const BELL_OFFSET := Vector2(60, -96)
const BARK_TIME: float = 3.0
## Under this share of her max HP, with the bite ready, she says "Ah. Lunch."
const LUNCH_FRACTION: float = 0.3
const BARK_RING: StringName = &"ring"
const BARK_LUNCH: StringName = &"lunch"
const BARK_BITE: StringName = &"bite"
const BARK_BULLET: StringName = &"bullet"
## Partner lines (the hero who is not the Vampire says them).
const PARTNER_LINES: Dictionary = {
	BARK_RING: {&"brute": "Brute: Yellow circle bad for you!",
		&"gunslinger": "Gunslinger: Get out of the yellow, Countess!"},
	BARK_BITE: {&"brute": "Brute: ...Okay.",
		&"gunslinger": "Gunslinger: Gonna pretend I didn't see that."},
}
## Her own lines.
const VAMPIRE_LINES: Dictionary = {
	BARK_LUNCH: "Ah. Lunch.",
	BARK_BULLET: "Garlic? Bullets? Who raised these people?",
}

## The quay scene's walk, while it runs.
var quay_walk: ScriptedWalk = null
## The quay scene's dialogue box, while it runs.
var quay_box: DialogueBox = null
## The bell stamps shown (tests read the last one).
var last_bell: WorldStamp = null

var _keepers_cleared_now: bool = false
var _alarm_seen: bool = false
## Player index -> Array of barks said this visit.
var _barks: Dictionary = {}
## Player index -> the bleed block seen last tick (a new garlic bullet).
var _block_before: Dictionary = {}
var _wired: bool = false


func _ready() -> void:
	add_to_group(&"vampire_rescues")
	_alarm_seen = _flag(ALARM_FLAG)
	_wire()


## The quest's current stage index (-1 before it starts; the stage count
## once done).
func stage() -> int:
	var data: SaveData = _data()
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


func quest_done() -> bool:
	var data: SaveData = _data()
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## The Garlic Keepers' cluster, or null.
func keepers() -> EncounterCluster:
	var region: Region = Region.of(self)
	return region.cluster(KEEPERS) if region != null else null


## True while the quay scene runs.
func is_quay_playing() -> bool:
	return (quay_walk != null and is_instance_valid(quay_walk)) \
			or (quay_box != null and is_instance_valid(quay_box) and quay_box.is_open())


## One tick (every physics tick; tests call it).
func tick(_delta: float) -> void:
	if not _wired:
		_wire()
	var gs: Node = _game_state()
	if gs == null:
		return
	if _flag(ALARM_FLAG) and not _alarm_seen:
		_alarm_seen = true
		_ring_bell()
	var s: int = stage()
	if not _flag(ARRIVED_FLAG) and _flag(ALARM_FLAG) and (s >= KEEPERS_STAGE or quest_done()):
		keepers_arrive()
	if s == KEEPERS_STAGE:
		_check_barks()
	if s == QUAY_STAGE and not quest_done() and not is_quay_playing():
		var p: Player = _quay_player()
		if p != null:
			play_quay(p)


## The Keepers come: the flag (saved), the cluster in at its home, awake.
func keepers_arrive() -> void:
	var gs: Node = _game_state()
	if gs != null and not _flag(ARRIVED_FLAG):
		gs.call(&"set_flag", ARRIVED_FLAG)
	var c: EncounterCluster = keepers()
	if c != null and c.withheld:
		c.release()
		if not c.is_cleared():
			c.aggro()


## Plays the quay scene with [param p]: the walk, then the dialogue.
func play_quay(p: Player) -> void:
	_keepers_cleared_now = false
	quay_walk = play_quay_walk(p)
	quay_walk.arrived.connect(_on_quay_arrived)


## The walk alone: round the river for the Vampire, straight for the others.
func play_quay_walk(p: Player) -> ScriptedWalk:
	var walk: ScriptedWalk = ScriptedWalk.start(p, global_position, WALK_SPEED, self)
	walk.way = RunningWater.dry_way(p, global_position)
	return walk


func _physics_process(delta: float) -> void:
	tick(delta)


func _wire() -> void:
	_wired = true
	var c: EncounterCluster = keepers()
	if c != null and not c.cluster_cleared.is_connected(_on_keepers_cleared):
		c.cluster_cleared.connect(_on_keepers_cleared)


func _on_keepers_cleared(_c: EncounterCluster) -> void:
	_keepers_cleared_now = true


## The player to play the quay scene with now, or null: the first with her
## in the party, right after the Keepers fall or once near the spot.
func _quay_player() -> Player:
	var region: Region = Region.of(self)
	if region == null:
		return null
	for p: Player in region.players():
		if not p.party_ids().has(VAMPIRE) or p.has_modal():
			continue
		if _keepers_cleared_now or p.global_position.distance_to(global_position) <= QUAY_RADIUS:
			return p
	return null


func _on_quay_arrived(p: Player) -> void:
	quay_walk = null
	var gs: Node = _game_state()
	if p == null or not is_instance_valid(p) or gs == null:
		return
	var ctx := DialogueContext.for_player(p, gs.get(&"data") as SaveData)
	gs.call(&"wire_dialogue", ctx)
	quay_box = DialogueBox.open_for(p, load(DIALOGUE) as DialogueResource, "quay", ctx)
	quay_box.finished.connect(_on_quay_finished, CONNECT_ONE_SHOT)


func _on_quay_finished() -> void:
	quay_box = null
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"save")


func _ring_bell() -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	for p: Player in region.players():
		last_bell = WorldStamp.create(BELL_TEXT, p.global_position + BELL_OFFSET, 2.0,
			WorldStamp.COLOR_RED)
		region.add_child(last_bell)


func _check_barks() -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	for p: Player in region.players():
		if not p.party_ids().has(VAMPIRE):
			continue
		var i: int = p.player_index
		var block: float = p.garlic.bleed_block_remaining
		var new_bullet: bool = block > float(_block_before.get(i, 0.0)) + 0.0001
		_block_before[i] = block
		if p.active_hero_id() != VAMPIRE:
			continue
		var slot: HeroSlot = p.party.active_slot()
		if p.garlic.in_ring:
			_bark(p, BARK_RING)
		if slot.health.current < slot.health.max_hp * LUNCH_FRACTION and slot.skill_cd.is_ready():
			_bark(p, BARK_LUNCH)
		if new_bullet:
			_bark(p, BARK_BULLET)
		var kit: VampireKit = p.active_kit() as VampireKit
		if kit != null and not kit.bit.is_connected(_on_bit):
			kit.bit.connect(_on_bit.bind(p))


func _on_bit(_target: Enemy, _dealt: float, _healed: float, p: Player) -> void:
	if is_instance_valid(p) and stage() == KEEPERS_STAGE:
		_bark(p, BARK_BITE)


## Says [param kind]'s line once per player per visit (the partner's for
## the ring and the bite, her own otherwise). True when it was said.
func _bark(p: Player, kind: StringName) -> bool:
	var said: Array = _barks.get(p.player_index, [])
	if said.has(kind):
		return false
	var line: String = ""
	if PARTNER_LINES.has(kind):
		var partner: StringName = &""
		for id: StringName in p.party_ids():
			if id != VAMPIRE:
				partner = id
		line = String((PARTNER_LINES[kind] as Dictionary).get(partner, ""))
	else:
		line = String(VAMPIRE_LINES.get(kind, ""))
	if line == "":
		return false
	said.append(kind)
	_barks[p.player_index] = said
	p.say(line, BARK_TIME)
	return true


## The barks [param p] has heard this visit.
func barks_said(p: Player) -> Array:
	return _barks.get(p.player_index, []) as Array


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _flag(id: StringName) -> bool:
	var data: SaveData = _data()
	return data != null and data.flag(id)
