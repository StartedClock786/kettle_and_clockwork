class_name BellRepair
extends Area2D
## One of the bell train's three repairs (Slice 4 plan sections 4.5 and 4.8
## quest 10, *Overtime* stage 2): the Drive Wheel, the Escapement or the
## Hammer Line ([member which], [constant Overtime.REPAIR_IDS]). Built as a
## **stand-in** (tagged [code]hero_standin[/code] in the scene) until the
## Engineer's slice, where his turret and spring trap replace it: while the
## repairs stage runs and it is not done, one Interact by the Engineer (the
## rig's active hero, or F1 Pretend active) makes it ([method
## Overtime.repair], saved), with a green stamp. Anyone else gets a red
## "ENGINEERS ONLY". Either way the hand was on a gear: the [BellTrain]
## wakes its Sentries ([method BellTrain.touch_gear]).

const RADIUS: float = 22.0
const REFUSED_TEXT: String = "ENGINEERS ONLY"
const DONE_TEXTS: Array[String] = ["DRIVE WHEEL TURNING", "ESCAPEMENT TICKING", "HAMMERS FREE"]

## Which repair ([constant Overtime.DRIVE_WHEEL] and so on).
@export var which: int = Overtime.DRIVE_WHEEL
@export var train_path: NodePath = ^"../BellTrain"

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
var _prompt: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"bell_repairs")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = prompt_text()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(160, 0)
	_prompt.position = Vector2(-80, 22)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	refresh()


func train() -> BellTrain:
	return get_node_or_null(train_path) as BellTrain


func repair_name() -> String:
	return Overtime.REPAIR_NAMES[which]


func prompt_text() -> String:
	return "Repair the " + repair_name()


## True while this repair can be made: the repairs stage runs and it is not
## done. Interact reaches it only then.
func is_open() -> bool:
	var data: SaveData = _data()
	return Overtime.repairs_run(data) and not Overtime.is_repaired(data, which)


func is_done() -> bool:
	return Overtime.is_repaired(_data(), which)


## True when [param player]'s hero reads as the Engineer (F1 Pretend active
## counts).
func is_engineer(player: Player) -> bool:
	var gs: Node = _game_state()
	var hero: StringName = gs.call(&"active_hero_for", player) as StringName \
		if gs != null and gs.has_method(&"active_hero_for") else player.active_hero_id()
	return Overtime.can_repair(hero)


func is_prompt_showing() -> bool:
	return _prompt.visible


func refresh() -> void:
	var on: bool = is_open()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	var near: bool = false
	if on and is_inside_tree():
		for p: Player in _players():
			if not p.has_modal() and p.global_position.distance_to(global_position) <= 56.0 \
					and is_engineer(p):
				near = true
				break
	_prompt.visible = near
	queue_redraw()


## Called by a player's interact sensor. Returns true when the repair was
## made now.
func interact(player: Player) -> bool:
	if not is_open():
		return false
	var t: BellTrain = train()
	if t != null:
		t.touch_gear()
	if not is_engineer(player):
		_stamp(REFUSED_TEXT, WorldStamp.COLOR_RED)
		return false
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	if not Overtime.repair(rules, which):
		return false
	gs.call(&"save")
	_stamp(DONE_TEXTS[which], WorldStamp.COLOR_GREEN)
	if t != null:
		t.on_repaired()
	refresh()
	return true


func _process(_delta: float) -> void:
	refresh()


func _stamp(text: String, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -44), 1.4, color)
	parent.add_child(last_stamp)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	return region.players() if region != null else []


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: a brass gear on a post; rusted (red-brown, a red X) until
	# repaired, bright brass after.
	var done: bool = is_done()
	var col: Color = Color(0.85, 0.7, 0.3) if done else Color(0.5, 0.3, 0.2)
	draw_rect(Rect2(-3, -6, 6, 10), Color(0.3, 0.28, 0.26))
	draw_circle(Vector2(0, -18), 11.0, col)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var d := Vector2(cos(a), sin(a))
		draw_line(Vector2(0, -18) + d * 10.0, Vector2(0, -18) + d * 15.0, col, 3.0)
	draw_circle(Vector2(0, -18), 4.0, Color(0.2, 0.18, 0.16))
	if not done:
		draw_line(Vector2(-8, -26), Vector2(8, -10), Color(0.9, 0.2, 0.15), 2.0)
		draw_line(Vector2(8, -26), Vector2(-8, -10), Color(0.9, 0.2, 0.15), 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-50, -38), repair_name().to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, 100, 8, Color(0.95, 0.85, 0.5))
