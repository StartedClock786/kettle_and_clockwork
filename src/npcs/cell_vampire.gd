class_name CellVampire
extends Talkable
## The Vampire in her cell in the Water Gaol (Vampire Rescue Quest doc 4.7):
## a perfectly dressed lady by her tiny round table and a teacup empty
## for two hundred years. Speaks as "Countess" (a placeholder until the naming
## session).
##
## Talking to her is stage 7's TALK: the quest's data recruits her
## ([code]recruit_hero[/code], paid by QuestRules only, section 3 rule 2).
## When that talk is what recruited her, the party changes (locked 4a):
## - **1P:** she takes the inactive hero's slot and becomes the active hero;
##   the hero who was active becomes her tag partner; the other is benched.
## - **2P:** she replaces player 1's active hero; player 2 keeps theirs.
## - **Starved:** she starts at [constant STARVED_HP] of 100, her signature
##   ready. Only this first time: a later rest or wipe heals her as usual.
## She stays in the party until it is changed at a Campfire. If she was already
## recruited (F1), the talk changes nothing but the quest.
##
## She is in the cell until stage 7 is done; afterwards the cell is empty but
## for its calendar ([GaolCellDecor]).

const NPC_ID: StringName = &"vampire_cell"
const QUEST: StringName = &"quest_vampire_rescue"
const DIALOGUE: String = "res://dialogue/vampire_rescue.dialogue"
const VAMPIRE: StringName = &"vampire"
## The HP she starts with, the first time only.
const STARVED_HP: float = 25.0
## The last stage index at which she is in the cell (stage 7).
const LAST_STAGE: int = 6

## The party change after her recruiting talk was applied (player 1's rig).
signal joined_party(player: Player)

var _was_recruited: bool = false


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Countess"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	start_title = "cell"
	draw_body = false
	super._ready()
	add_to_group(&"cell_vampires")
	talk_started.connect(_on_talk_started)
	talked.connect(_on_talked)


## True while she is in the cell (until stage 7 is done).
func is_present() -> bool:
	var data: SaveData = _data()
	if data == null:
		return true
	var qs := QuestState.new(data.quests)
	return not qs.is_done(QUEST) and qs.stage(QUEST) <= LAST_STAGE


func interact(player: Player) -> DialogueBox:
	if not is_present():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not is_present():
		_prompt.visible = false
		return
	super.update_prompt()


func _process(delta: float) -> void:
	super._process(delta)
	var present: bool = is_present()
	if present != visible:
		visible = present


## Puts her in player 1's party as the doc's rule 4a says and starves her
## (the caller checks that this talk recruited her).
func join_party() -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	var p1: Player = region.player(1)
	if p1 == null or p1.party == null:
		return
	var gs: Node = region.game_state
	var count: int = int(gs.get(&"player_count")) if gs != null else 1
	var ids: Array[StringName] = p1.party_ids()
	var active: StringName = p1.active_hero_id()
	var keep: StringName = &""
	if count <= 1:
		keep = active
	else:
		for id: StringName in ids:
			if id != active:
				keep = id
	var lineup: Array[StringName] = [VAMPIRE]
	if keep != &"" and keep != VAMPIRE:
		lineup.append(keep)
	p1.slot_for(VAMPIRE).health.current = STARVED_HP
	p1.change_party(lineup)
	if gs != null:
		gs.call(&"set_party", 1, lineup)
	joined_party.emit(p1)


func _on_talk_started(_player: Player) -> void:
	var data: SaveData = _data()
	_was_recruited = data != null and data.roster.has(VAMPIRE)


func _on_talked(_npc_id: StringName, _player: Player) -> void:
	# The region's QuestDirector hears this talk after us; look once it has.
	_after_talk.call_deferred()


func _after_talk() -> void:
	var data: SaveData = _data()
	if data == null or _was_recruited or not data.roster.has(VAMPIRE):
		return
	_was_recruited = true
	join_party()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Her tiny round table and the empty teacup; she stands beside it.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(30, -4), 14.0, Color(0.45, 0.32, 0.2))
	draw_rect(Rect2(27, -4, 6, 14), Color(0.35, 0.24, 0.15))
	draw_rect(Rect2(26, -14, 8, 6), Color(0.95, 0.95, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(-11, -26), Vector2(11, -26),
		Vector2(14, 2), Vector2(-14, 2)]), Color(0.5, 0.15, 0.35))
	draw_circle(Vector2(0, -34), 9.0, Color(0.9, 0.88, 0.85))
	draw_rect(Rect2(-4, -26, 8, 5), Color(0.98, 0.98, 0.98))
