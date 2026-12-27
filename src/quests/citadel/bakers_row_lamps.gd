class_name BakersRowLamps
extends Node2D
## The lamp row of *Light Tax* on Baker's Row (Slice 4 plan sections 4.6,
## 4.8 quest 7 and 4.9). Builds its children from its exports (by default
## the Citadel's, [LightTax]; the node sits at the scene origin):
##
## - the 8 [RowLamp]s, whose state it keeps through [LightTax] (the saved
##   mask while the lamps stage runs; all lit once the row is lit for good);
## - while the lamps stage runs, 4 **Lamp Wardens** and one Garlic-Censer
##   Monk, quest enemies of that stage ([QuestEnemySpawner]s);
## - the Light Tax notice on the last lamp ([LightTaxNotice]), readable once
##   the row is lit (the flavour choice).
##
## It is also the prototype flares' zone (group
## [code]prototype_flare_zones[/code]): [method arms] says whether a
## Gunslinger standing somewhere may fire one now (on Baker's Row, while the
## bench or lamps stage runs). When the eighth lamp catches, a green
## "BAKER'S ROW IS LIT" stamp shows over every player and the street comes
## out of its houses (placeholder figures by the lamps).

const LIT_TEXT: String = "BAKER'S ROW IS LIT"
const WARDEN_SCENE: String = "res://scenes/lamp_warden.tscn"
## What the Guide calls a lamp ("row_lamp_0" to "row_lamp_7").
const GUIDE_PREFIX: String = "row_lamp_"
const MONK_SCENE: String = "res://scenes/garlic_censer_monk.tscn"

## The lamps (node-local), west to east; empty = [constant LightTax.LAMP_SPOTS].
@export var lamp_spots: Array[Vector2] = []
## Where the Wardens come in; empty = [constant LightTax.WARDEN_SPOTS].
@export var warden_spots: Array[Vector2] = []
## Where the Monk comes in; [constant Vector2.INF] = [constant LightTax.MONK_SPOT];
## (-1, -1) for no Monk (tests).
@export var monk_spot: Vector2 = Vector2.INF
## Where the prototypes work (node-local); empty = [constant LightTax.BAKERS_ROW].
@export var armed_rect: Rect2 = Rect2()

var lamps: Array[RowLamp] = []
var warden_spawners: Array[QuestEnemySpawner] = []
var monk_spawner: QuestEnemySpawner = null
var notice: LightTaxNotice = null
## The last stamp shown (tests).
var last_stamp: WorldStamp = null


func _ready() -> void:
	add_to_group(&"prototype_flare_zones")
	add_to_group(Guide.PLACES)
	if lamp_spots.is_empty():
		lamp_spots = LightTax.LAMP_SPOTS.duplicate()
	if warden_spots.is_empty():
		warden_spots = LightTax.WARDEN_SPOTS.duplicate()
	if monk_spot == Vector2.INF:
		monk_spot = LightTax.MONK_SPOT
	if armed_rect.size == Vector2.ZERO:
		armed_rect = LightTax.BAKERS_ROW
	for i: int in mini(lamp_spots.size(), LampRow.COUNT):
		var lamp := RowLamp.new()
		lamp.name = "Lamp%d" % (i + 1)
		lamp.index = i
		lamp.row = self
		lamp.position = lamp_spots[i]
		add_child(lamp)
		lamps.append(lamp)
	for i: int in warden_spots.size():
		warden_spawners.append(_spawner("Warden%d" % (i + 1), WARDEN_SCENE, warden_spots[i]))
	if monk_spot != Vector2(-1, -1):
		monk_spawner = _spawner("Monk", MONK_SCENE, monk_spot)
	notice = LightTaxNotice.new()
	notice.name = "Notice"
	notice.position = lamp_spots[lamp_spots.size() - 1] + LightTax.NOTICE_OFFSET
	add_child(notice)


func _spawner(node_name: String, scene: String, at: Vector2) -> QuestEnemySpawner:
	var s := QuestEnemySpawner.new()
	s.name = node_name
	s.enemy_scene = scene
	s.quest_id = LightTax.QUEST
	s.stage = LightTax.LAMPS_STAGE
	s.position = at
	add_child(s)
	return s


func _process(_delta: float) -> void:
	queue_redraw()


## The Guide leads to a lamp that a flare would light now.
func guide_place(id: StringName) -> Node2D:
	for lamp: RowLamp in lamps:
		if id == StringName(GUIDE_PREFIX + str(lamp.index)) and can_light(lamp.index):
			return lamp
	return null


## True when lamp [param i] burns now.
func is_lamp_lit(i: int) -> bool:
	return LightTax.lamp_lit(_data(), i)


## True when a flare would light lamp [param i] now.
func can_light(i: int) -> bool:
	return LightTax.lamps_run(_data()) and not is_lamp_lit(i)


## True while the lamps wear the LIGHT TAX UNPAID seal (until the row is
## lit for good).
func shows_seal() -> bool:
	return not LightTax.row_lit(_data())


## A flare lit lamp [param i] (saved). The eighth completes the stage.
func light(i: int) -> bool:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	if not LightTax.light(rules, i):
		return false
	gs.call(&"save")
	if LightTax.row_lit(rules.data):
		_street_lit()
	return true


## A Lamp Warden snuffed lamp [param i] (saved).
func snuff(i: int, wardens_left: int) -> bool:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	if not LightTax.snuff(rules, i, wardens_left):
		return false
	gs.call(&"save")
	return true


## The Lamp Wardens standing now.
func wardens() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for s: QuestEnemySpawner in warden_spawners:
		var e: Enemy = s.enemy
		if e != null and is_instance_valid(e) and e.alive and not e.is_queued_for_deletion():
			out.append(e)
	return out


func wardens_left() -> int:
	return wardens().size()


## The lamps' world positions, by index.
func lamp_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for lamp: RowLamp in lamps:
		out.append(lamp.global_position)
	return out


## True when a prototype flare can be fired by a player at [param point]
## (world) now: the bench or lamps stage runs and the point is on the row.
func arms(point: Vector2) -> bool:
	return LightTax.prototype_runs(_data()) and armed_rect.has_point(to_local(point))


func _street_lit() -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	for p: Player in region.players():
		last_stamp = WorldStamp.create(LIT_TEXT, p.mark_at(64.0, 24.0), 2.0,
			WorldStamp.COLOR_GREEN)
		region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	if not LightTax.row_lit(_data()) or lamps.is_empty():
		return
	# Placeholder: the street out of its houses, two figures by every lamp.
	for lamp: RowLamp in lamps:
		for dx: float in [-22.0, 20.0]:
			var at: Vector2 = lamp.position + Vector2(dx, 14)
			draw_circle(at + Vector2(0, -10), 6.0, Color(0.8, 0.7, 0.55))
			draw_rect(Rect2(at.x - 5, at.y - 4, 10, 10), Color(0.5, 0.45, 0.5))
