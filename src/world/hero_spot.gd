class_name HeroSpot
extends Area2D
## A hero spot (Slice 4 plan sections 3 rule 7 and 4.7): a small obstacle
## one of a hero's moves clears, leading to a Core, a shortcut or a gag. An
## Area2D on the triggers layer; a point of interest (never on the main
## path).
##
## Its data is the hero spot catalog's ([member Tuning.hero_spots]) for a
## catalogued [member spot_id], else its own exports (the Lab's spots).
## [HeroSpotRules] says when it is open to its hero.
##
## Two kinds of obstacle:
##
## - **Flare spots** (the Gunslinger's Flare Round): [member flammables]
##   names the braziers in the way. The obstacle is cleared once every one is
##   lit by a flare (their own saved flags); Interact then claims the reward
##   (with the Flare Round owned: the spot is open to its hero and move).
## - **Stand-in spots** (the later heroes, tagged [code]hero_standin[/code]):
##   until the hero's slice brings the real move, Interact with that hero
##   active (or F1 Pretend active) and the spot open clears the obstacle and
##   claims the reward at once.
##
## The reward is paid once, through [method GameState.claim_hero_spot] (its
## flag [code]spot_<id>[/code] is saved). A claimed spot draws open and is no
## longer an interactable.

signal claimed(spot: HeroSpot)

const RADIUS: float = 28.0
const NOT_YET_TEXT: String = "NOT YET"
const CORE_TEXT: String = "+1 CORE"
const SHORTCUT_TEXT: String = "SHORTCUT OPEN"

@export var spot_id: StringName = &""
## The data of a spot the catalog does not know (the Lab's).
@export var hero: StringName = &""
@export var move: StringName = &""
@export var base_move: bool = false
@export var reward: HeroSpotDef.Reward = HeroSpotDef.Reward.CORE
@export var shortcut_flag: StringName = &""
@export var reward_text: String = ""
@export var obstacle: String = ""
## Flare spots: the props a flare must light (every one) to clear the way.
@export var flammables: Array[NodePath] = []

## The last stamp it showed (tests).
var last_stamp: WorldStamp = null
var _claimed_local: bool = false


func _enter_tree() -> void:
	add_to_group(&"hero_spots")
	add_to_group(&"poi")


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	_apply_def()
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Reads the catalog's row for [member spot_id] over the exports.
func _apply_def() -> void:
	var def: HeroSpotDef = catalog_def()
	if def == null:
		return
	hero = def.hero
	move = def.move
	base_move = def.base_move
	reward = def.reward
	shortcut_flag = def.shortcut_flag
	reward_text = def.reward_text
	obstacle = def.obstacle


## The catalog's row, or null for a spot of its own.
func catalog_def() -> HeroSpotDef:
	var t: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var cat: HeroSpotCatalog = t.get(&"hero_spots") as HeroSpotCatalog if t != null else null
	return cat.get_def(spot_id) if cat != null else null


## True for a flare spot (its obstacle is braziers).
func is_flare_spot() -> bool:
	return not flammables.is_empty()


## True when its hero is recruited (or a stand-in) and owns the move.
func is_open() -> bool:
	return HeroSpotRules.open_on(_data(), hero, move, base_move)


## True once every brazier of a flare spot is lit (a stand-in spot's way is
## cleared by its Interact).
func is_cleared() -> bool:
	if is_claimed():
		return true
	if not is_flare_spot():
		return false
	for path: NodePath in flammables:
		var f: Flammable = get_node_or_null(path) as Flammable
		if f == null or not f.is_lit():
			return false
	return true


func is_claimed() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return bool(gs.call(&"is_hero_spot_claimed", spot_id))
	return _claimed_local


## Keeps it in the interactables group only while it is not claimed.
func refresh() -> void:
	var want: bool = not is_claimed()
	if want and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not want and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	queue_redraw()


## Called by a player's interact sensor. True when the reward was claimed.
func interact(player: Player) -> bool:
	if is_claimed():
		return false
	if is_flare_spot():
		if is_cleared() and is_open():
			return _claim()
		_stamp(NOT_YET_TEXT, WorldStamp.COLOR_RED)
		return false
	# A stand-in spot: its hero, active (or pretended), and the move.
	var active: StringName = _active_hero(player)
	if active == hero and is_open():
		return _claim()
	_stamp(NOT_YET_TEXT, WorldStamp.COLOR_RED)
	return false


func _claim() -> bool:
	var gs: Node = _game_state()
	var ok: bool = false
	if gs != null:
		ok = bool(gs.call(&"claim_hero_spot", spot_id, reward, shortcut_flag))
	elif not _claimed_local:
		_claimed_local = true
		ok = true
	if not ok:
		return false
	match reward:
		HeroSpotDef.Reward.CORE:
			_stamp(CORE_TEXT, WorldStamp.COLOR_GREEN)
		HeroSpotDef.Reward.SHORTCUT:
			_stamp(SHORTCUT_TEXT, WorldStamp.COLOR_GREEN)
		HeroSpotDef.Reward.GAG:
			_stamp(reward_text, WorldStamp.COLOR_GREEN)
	refresh()
	claimed.emit(self)
	return true


func _active_hero(player: Player) -> StringName:
	var gs: Node = _game_state()
	if gs != null and gs.has_method(&"active_hero_for"):
		return gs.call(&"active_hero_for", player) as StringName
	return player.active_hero_id() if player != null else &""


func _stamp(text: String, color: Color) -> void:
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -48), 1.6, color)
	add_sibling(last_stamp)


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: a plaque in the hero's colour; open once claimed.
	var c: Color = Color.from_hsv(float(absi(hash(String(hero))) % 360) / 360.0, 0.5, 0.8)
	if is_claimed():
		draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, c, 2.0)
		return
	draw_rect(Rect2(-14, -20, 28, 20), c.darkened(0.3))
	draw_rect(Rect2(-14, -20, 28, 20), c, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-40, 14), String(hero).capitalize(),
		HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color(1, 1, 1))
