class_name Talkable
extends Area2D
## An NPC you can talk to (Slice 3 plan section 4.7). On the [code]npcs[/code]
## layer, in the [code]interactables[/code] group, so the player's
## nearest-interactable rule picks it like a Campfire. Interact opens the
## dialogue box on the rig that pressed it (2P-readiness), running
## [member dialogue_file] from [member start_title] against a
## [DialogueContext] for that rig.
##
## A "Talk" prompt shows over it while a player is within
## [member prompt_radius]; a "…" bubble shows while its own lines are typed.
## A brass "?" ([QuestMark]) bobs over it while it has a quest to give.
## It is drawn as a placeholder unless [member draw_body] is off (when the
## owning NPC draws itself).
##
## People are solid for heroes ([PersonBody]); things you read are not
## ([method is_person]).

## A conversation started with [param player].
signal talk_started(player: Player)
## A conversation with [param player] ended. The region's QuestDirector
## turns it into a TALK objective event.
signal talked(npc_id: StringName, player: Player)

const PROMPT: String = "Talk"

## Id used by quests (TALK objectives) and the save.
@export var npc_id: StringName = &""
## The name in dialogue lines ("Miller: ...") that this NPC speaks as.
@export var speaker_name: String = ""
@export_file("*.dialogue") var dialogue_file: String = ""
@export var start_title: String = "start"
## Slice 4 (plan section 3 rule 2): the quest this NPC gives. While it has
## not started and its start conditions do not hold, Interact runs
## [member not_now_title] instead of [member start_title]. Empty for none.
@export var gated_quest: StringName = &""
@export var not_now_title: String = "not_now"
@export var prompt_radius: float = 56.0
@export var draw_body: bool = true
@export var body_color: Color = Color(0.55, 0.6, 0.45)

## Slice 5: its [ArtCatalog] id; empty for a placeholder.
@export var art_id: StringName = &""

## A compiled dialogue to run instead of loading [member dialogue_file]
## (tests and NPCs built in code).
var dialogue_resource: DialogueResource = null
## Slice 4 (chunk 12): an object that may run another quest's lines for a
## while (a [LightTaxHandover]): its [code]override_talk(ctx)[/code] returns
## [code][dialogue_file, title][/code] to run instead, or an empty Array for
## this NPC's own. Null for none.
var talk_override: Object = null
## True when the last talk ran [member talk_override]'s lines, not this NPC's.
var talk_was_overridden: bool = false
## The box running this NPC's conversation now, or null.
var box: DialogueBox = null
var talk_bubble: TalkBubble
var quest_mark: QuestMark
## The [QuestMark]'s height without art; a tall placeholder raises it.
var quest_mark_height: float = QuestMark.HEIGHT
var body_sprite: ActorSprite
var _prompt: Label
## Where it looked before it turned to a player; empty when it has not turned.
var _looked: StringName = &""
var _walked: bool = false


func _ready() -> void:
	collision_layer = CollisionLayers.NPCS
	collision_mask = 0
	add_to_group(&"interactables")
	add_to_group(&"talkables")
	add_to_group(&"poi")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = 20.0
		shape.shape = circle
		add_child(shape)
	body_sprite = ActorSprite.new()
	body_sprite.name = "BodySprite"
	add_child(body_sprite)
	talk_bubble = TalkBubble.new()
	add_child(talk_bubble)
	quest_mark = QuestMark.new()
	add_child(quest_mark)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = PROMPT
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(60, 0)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	body_sprite.art_changed.connect(_place_marks)
	body_sprite.set_art(art_id)
	_place_marks()
	if is_person():
		PersonBody.attach(self, func() -> Vector2:
			return Vector2.ZERO if is_solid() else PersonBody.NOWHERE)


## False for things you read or use (and ghosts): heroes walk through them.
func is_person() -> bool:
	return true


## True while the person stands here in a hero's way: shown, and there to be
## talked to.
func is_solid() -> bool:
	return is_visible_in_tree() and is_in_group(&"interactables")


## How high over the feet something floats ([method ArtCatalog.mark_height]).
func mark_height(today: float, gap: float) -> float:
	return ArtCatalog.mark_height(art_id, today, gap)


func _place_marks() -> void:
	_prompt.position = Vector2(-30.0, -mark_height(44.0, 22.0))
	talk_bubble.position.y = -mark_height(-TalkBubble.OFFSET.y, 18.0)
	quest_mark.height = mark_height(quest_mark_height, QuestMark.HEAD_GAP)
	queue_redraw()


## Puts a speech bubble of its own over its head (or where it always was).
func place_bubble(b: SpeechBubble) -> void:
	if b != null:
		b.position.y = -mark_height(-SpeechBubble.OFFSET.y, 16.0)


## True while a conversation with this NPC runs.
func is_talking() -> bool:
	return box != null and is_instance_valid(box) and box.is_open()


func is_prompt_showing() -> bool:
	return _prompt.visible


## Called by a player's interact sensor. Returns the box (null without a
## dialogue file, or while this NPC is already talking).
func interact(player: Player) -> DialogueBox:
	if is_talking() or (dialogue_file == "" and dialogue_resource == null):
		return null
	var data: SaveData = null
	var gs: Node = _game_state()
	if gs != null:
		data = gs.data
	var ctx := DialogueContext.for_player(player, data)
	if gs != null and gs.has_method(&"wire_dialogue"):
		gs.call(&"wire_dialogue", ctx)
	var title: String = title_for(ctx)
	var resource: DialogueResource = dialogue_resource
	var swapped: Array = talk_override.call(&"override_talk", ctx) as Array \
			if talk_override != null else []
	talk_was_overridden = swapped.size() == 2
	if talk_was_overridden:
		resource = load(String(swapped[0])) as DialogueResource
		title = String(swapped[1])
	elif resource == null:
		resource = load(dialogue_file) as DialogueResource
	if resource == null:
		push_error("Talkable %s: no dialogue at %s" % [name, dialogue_file])
		return null
	box = DialogueBox.open_for(player, resource, title, ctx, self)
	box.finished.connect(_on_finished.bind(player), CONNECT_ONE_SHOT)
	_prompt.hide()
	talk_started.emit(player)
	return box


## The title a conversation starts at: [member not_now_title] while
## [member gated_quest] cannot start (not started, conditions unmet), else
## [member start_title].
func title_for(ctx: DialogueContext) -> String:
	if gated_quest != &"" and ctx != null and not ctx.can_start(String(gated_quest)):
		return not_now_title
	return start_title


## The dialogue box shows or hides the "…" over this NPC.
func show_talking(on: bool) -> void:
	if talk_bubble != null:
		talk_bubble.visible = on


## The prompt's text ("Talk"); an NPC with another use (a coachman's
## "Travel") overrides it.
func prompt_text() -> String:
	return PROMPT


## Shows the prompt while a player who is free to talk is within range.
func update_prompt() -> void:
	_prompt.text = prompt_text()
	var near: bool = false
	if not is_talking() and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			var p: Player = node as Player
			if p != null and not p.has_modal() \
					and p.global_position.distance_to(global_position) <= prompt_radius:
				near = true
				break
	_prompt.visible = near


## Shows the "?" while a talk would start a quest, unless a bubble needs the
## place over the head.
func update_quest_mark() -> void:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	quest_mark.visible = rules != null and rules.offers(npc_id) \
			and is_in_group(&"interactables") and not is_talking() and not _is_speaking()


func _is_speaking() -> bool:
	for child: Node in get_children():
		if child is SpeechBubble and (child as SpeechBubble).visible:
			return true
	return false


## The player it has to do with now: the one it talks to, or null. An NPC with
## another use (a coachman's travel menu) adds to it.
func partner() -> Player:
	return box.player if is_talking() else null


## How it moves now, in px/s: someone who walks for a quest says so, and its
## picture walks with it.
func motion() -> Vector2:
	return Vector2.ZERO


## Where it looks while it stands and nobody talks to it; zero leaves it as it is.
func resting_look() -> Vector2:
	return Vector2.ZERO


## With art, it turns to its [method partner] and, once that is over, back to
## where it looked before (Slice 5 plan section 2 row 29). Otherwise it walks
## with its [method motion].
func update_look() -> void:
	if not body_sprite.is_shown():
		return
	var with: Player = partner()
	if with != null:
		if _looked == &"":
			_looked = body_sprite.facing
		body_sprite.look_along(with.global_position - global_position)
		return
	if _looked != &"":
		body_sprite.look_along(ActorSprite.DIRECTIONS[_looked])
		_looked = &""
	var moves: bool = not motion().is_zero_approx()
	if moves or _walked:
		body_sprite.update_pose(motion())
	_walked = moves
	if not moves and not resting_look().is_zero_approx():
		body_sprite.look_along(resting_look())


func _process(_delta: float) -> void:
	update_prompt()
	update_quest_mark()
	update_look()


func _on_finished(player: Player) -> void:
	box = null
	show_talking(false)
	var gs: Node = _game_state()
	if gs != null and gs.has_method(&"save"):
		gs.call(&"save")
	talked.emit(talk_event_id(player), player)


## The id a finished talk with [param player] reports (a TALK event):
## [member npc_id]. Slice 4: an NPC whose talk counts only sometimes (Gus's
## bench needs the Gunslinger) returns empty for no event.
func talk_event_id(_player: Player) -> StringName:
	return npc_id


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	if not draw_body:
		return
	# Placeholder: a person-shaped blob with a hat.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	if not body_sprite.is_shown():
		draw_circle(Vector2(0, -10), 10.0, body_color)
		draw_rect(Rect2(-9, -26, 18, 6), body_color.darkened(0.4))


## Draws the shadow under its picture. False while it has none: then the caller
## draws the placeholder, shadow and all.
func draw_picture_shadow() -> bool:
	if not body_sprite.is_shown():
		return false
	draw_colored_polygon(_ellipse(Vector2.ZERO, ArtCatalog.shadow(art_id)), Color(0, 0, 0, 0.3))
	return true


static func _ellipse(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		out.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return out
