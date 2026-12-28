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

const DIALOGUE: String = "res://dialogue/citadel_interiors.dialogue"
## The counter in front of the keeper (placeholder), px.
const COUNTER := Rect2(-34, 4, 68, 14)
## How far a painted keeper stands down behind the counter, px.
const BEHIND_COUNTER: float = 8.0


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	super._ready()
	body_sprite.show_behind_parent = true
	body_sprite.position.y = BEHIND_COUNTER
	add_to_group(&"shop_keepers")
	queue_redraw()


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
	if not body_sprite.is_shown():
		draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
		draw_circle(Vector2(0, -10), 10.0, body_color)
		draw_rect(Rect2(-9, -26, 18, 6), body_color.darkened(0.4))
	draw_rect(COUNTER, Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(COUNTER.position, Vector2(COUNTER.size.x, 3)), Color(0.55, 0.4, 0.25))
