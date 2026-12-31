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
## here while the player saw them out there: there is a bell ([CounterBell]). She
## serves without the basket on her head: it stands on a barrel beside the
## counter, with her catch in it, or a few eels when she was at home all along.

const DIALOGUE: String = "res://dialogue/citadel_interiors.dialogue"
## The counter in front of the keeper (placeholder), px.
const COUNTER := Rect2(-34, 4, 68, 14)
## How far a painted keeper stands down behind the counter, px.
const BEHIND_COUNTER: float = 8.0
const RING_PROMPT: String = "Ring"
const BARREL: StringName = &"goods_barrel"
## The basket on the barrel, from the keeper's spot: where the last picture of
## setting it down leaves it ([constant CitizenCatch.BASKET_AT]); and the
## barrel's foot, behind the counter's end.
const BASKET_AT := CitizenCatch.BASKET_AT + Vector2(0, BEHIND_COUNTER)
const BARREL_AT := Vector2(CitizenCatch.BASKET_AT.x, BEHIND_COUNTER + CitizenCatch.BARREL_NEARER)
## What lies in it when she was not out.
const AT_HOME: Array[StringName] = [FishCatch.EEL, FishCatch.EEL, FishCatch.EEL]
const AT_HOME_SIZES: Array[float] = [1.0, 0.85, 1.1]

## The [Citizen] this keeper is when out in the city; empty for none.
@export var citizen_id: StringName = &""

## The bell on the counter; null for a keeper who never leaves.
var bell: CounterBell = null
## [member art_id] as placed; that one is empty while nobody is here.
var painted_as: StringName = &""
## The barrel and the basket on it; null for a keeper without them.
var barrel: ActorSprite = null
var basket: Node2D = null


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	painted_as = art_id
	var trip: CatchTrip = _trip()
	if trip != null:
		art_id = &""
	elif serves_bare():
		art_id = CitizenCatch.BARE
	super._ready()
	if serves_bare():
		_place_barrel()
		if trip == null:
			show_basket(AT_HOME, AT_HOME_SIZES)
	if citizen_id != &"":
		bell = CounterBell.create(self, trip)
		add_child(bell)
	body_sprite.show_behind_parent = true
	body_sprite.position.y = BEHIND_COUNTER
	add_to_group(&"shop_keepers")
	queue_redraw()


## Her pictures without the basket on her head are here: only the Eel-Monger has
## any.
func serves_bare() -> bool:
	return citizen_id != &"" and painted_as != &"" and ArtCatalog.shown(CitizenCatch.BARE) \
		and ArtCatalog.shown(CitizenCatch.SET)


func _place_barrel() -> void:
	barrel = ActorSprite.new()
	barrel.name = "Barrel"
	barrel.position = BARREL_AT
	barrel.show_behind_parent = true  # the counter's end is in front of it
	add_child(barrel)
	barrel.set_art(BARREL)
	basket = Node2D.new()
	basket.name = "Basket"
	basket.position = BASKET_AT
	basket.show_behind_parent = true
	basket.scale = Vector2.ONE * ArtCatalog.draw_scale(CitizenCatch.BASKET)
	basket.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	basket.visible = false
	add_child(basket)


## The basket stands on the barrel now, with [param fish] in it.
func show_basket(fish: Array[StringName], sizes: Array[float]) -> void:
	basket.draw.connect(func() -> void: CitizenCatch.draw_basket(basket, fish, sizes))
	basket.visible = true
	basket.queue_redraw()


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


## Behind the counter now, with [param fish] in the basket: on the barrel, or,
## without the pictures for that, on her head.
func arrive(art: StringName, fish: Array[StringName], sizes: Array[float]) -> void:
	art_id = art
	body_sprite.set_art(art)
	if basket == null:
		CounterBell.add_load(body_sprite, fish, sizes)
	elif not basket.visible:
		show_basket(fish, sizes)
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


## What this keeper sells: his interior's goods, or nothing. The Barber-Dentist has
## only the mud kid's IOU, so he opens no shop unless it is there to be paid.
func goods() -> Array[StringName]:
	var out: Array[StringName] = BrassGoods.for_shop(_shop_id())
	var gs: Node = _game_state()
	if gs != null and not (gs.get(&"data") as SaveData).mud_kid.owes():
		out.erase(BrassGoods.MUD_IOU)
	return out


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
