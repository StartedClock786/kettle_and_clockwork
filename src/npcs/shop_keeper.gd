class_name ShopKeeper
extends Talkable
## The person behind the counter of a Citadel gag shop (Slice 3 plan chunk 19,
## Citadel Area Design doc section 7.2): one per shell interior, saying the
## shop's gag in a few placeholder lines, with an answer from the active hero.
## Every keeper runs its own title (the interior id) of
## [constant DIALOGUE]. The talk gives and takes nothing (section 3 rule 2);
## it is only a TALK event for [member npc_id], which no quest listens to.
##
## Slice 4.5 (plan section 4.6): twelve of them sell something for Brass
## Coins ([BrassGoods]). Their shop opens when their own talk has run to its
## end, not after a quest's lines (the Chandler's in *Light Tax*).
##
## A keeper who also walks the city ([member citizen_id]: the Eel-Monger) is not
## here while the player saw them out there: there is a bell ([CounterBell]).

const DIALOGUE: String = "res://dialogue/citadel_interiors.dialogue"
## The counter in front of the keeper (placeholder), px.
const COUNTER := Rect2(-34, 4, 68, 14)
## How far a painted keeper stands down behind the counter, px.
const BEHIND_COUNTER: float = 8.0
const RING_PROMPT: String = "Ring"

## The [Citizen] this keeper is when out in the city; empty for none.
@export var citizen_id: StringName = &""

## The bell on the counter; null for a keeper who never leaves.
var bell: CounterBell = null
## [member art_id] as placed; that one is empty while nobody is here.
var painted_as: StringName = &""


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	painted_as = art_id
	var trip: CatchTrip = _trip()
	if trip != null:
		art_id = &""
	super._ready()
	if citizen_id != &"":
		bell = CounterBell.create(self, trip)
		add_child(bell)
	body_sprite.show_behind_parent = true
	body_sprite.position.y = BEHIND_COUNTER
	add_to_group(&"shop_keepers")
	queue_redraw()


## Out in the city, or on the way in.
func is_out() -> bool:
	return bell != null and bell.is_out()


## The trip this keeper is on in the city, or null.
func _trip() -> CatchTrip:
	var gs: Node = _game_state()
	if citizen_id == &"" or gs == null:
		return null
	return (gs.get(&"trips") as Dictionary).get(citizen_id) as CatchTrip


## Through the door, called by the bell: no longer out in the city.
func came_home() -> void:
	(_game_state().get(&"trips") as Dictionary).erase(citizen_id)


## Behind the counter now, with [param fish] in the basket.
func arrive(art: StringName, fish: Array[StringName], sizes: Array[float]) -> void:
	art_id = art
	body_sprite.set_art(art)
	CounterBell.add_load(body_sprite, fish, sizes)
	add_to_group(&"interactables")
	_place_marks()


## "Ring" is as high as "Talk", so a hero at the counter does not hide it.
func mark_height(today: float, gap: float) -> float:
	return ArtCatalog.mark_height(painted_as if art_id == &"" else art_id, today, gap)


func prompt_text() -> String:
	return RING_PROMPT if is_out() else super.prompt_text()


func update_prompt() -> void:
	super.update_prompt()
	if not is_in_group(&"interactables"):
		_prompt.hide()


func is_solid() -> bool:
	return super.is_solid() and not is_out()


## Nobody here: rings. Nothing answers until she stands behind the counter.
func interact(player: Player) -> DialogueBox:
	if is_out():
		bell.ring()
		remove_from_group(&"interactables")
		_prompt.hide()
		return null
	return super.interact(player)


## What this keeper sells: his interior's goods, or nothing.
func goods() -> Array[StringName]:
	return BrassGoods.for_shop(_shop_id())


## Opens this keeper's shop on [param player]; null when he sells nothing.
func open_shop(player: Player) -> BrassShop:
	var gs: Node = _game_state()
	var list: Array[StringName] = goods()
	if gs == null or list.is_empty():
		return null
	return BrassShop.open_for(player, WorldMap.scene_name(_shop_id()), list,
		BrassGoods.region_of(_shop_id()), gs)


func _on_finished(player: Player) -> void:
	var to_the_end: bool = box != null and box.ran_out
	super._on_finished(player)
	if to_the_end and not talk_was_overridden and is_instance_valid(player) \
			and player.is_inside_tree():
		open_shop(player)


func _shop_id() -> StringName:
	var region: Region = Region.of(self)
	return region.region_id if region != null else &""


func _draw() -> void:
	# Placeholder: a figure in the shop's colour behind a plain counter.
	# With art only the counter is drawn, in front of the picture.
	if not body_sprite.is_shown() and not is_out():
		draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
		draw_circle(Vector2(0, -10), 10.0, body_color)
		draw_rect(Rect2(-9, -26, 18, 6), body_color.darkened(0.4))
	draw_rect(COUNTER, Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(COUNTER.position, Vector2(COUNTER.size.x, 3)), Color(0.55, 0.4, 0.25))
