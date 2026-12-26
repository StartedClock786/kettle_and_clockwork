class_name Curiosity
extends Area2D
## One bought gag item on camp's [CuriositiesShelf] (Slice 4.5 plan section
## 4.6; [GagItems]). Interact plays its joke, which changes nothing but the
## lines read on Exhibit 14B's tag:
##
## - the eel slides out of its bucket, considers camp, and slides back;
## - the hat's evidence tag gains one more line (saved);
## - the shoe hops once;
## - the dent goes bonk;
## - the stamp stamps a random camp object REJECTED for a few seconds;
## - the wig sneezes powder.
##
## Time is injected through [method step].

const PROMPT_RADIUS: float = 40.0
## Seconds each joke's movement takes.
const PLAY_TIME: Dictionary = {
	GagItems.EEL: 3.0, GagItems.HAT: 0.0, GagItems.SHOE: 0.5,
	GagItems.DENT: 0.3, GagItems.STAMP: 0.3, GagItems.WIG: 0.9,
}
const SAY_TIME: float = 3.0
const REJECTED: String = "REJECTED"
const REJECTED_TIME: float = 3.0
const EEL_LINE: String = "..."
const DENT_LINE: String = "Bonk."
const WIG_LINE: String = "Ah... ah... ORDER!"

@export var item_id: StringName = &""

## Seconds of the joke's movement left; 0 = at rest.
var playing: float = 0.0
var bubble: SpeechBubble
## Picks what the stamp hits; tests seed it.
var rng := RandomNumberGenerator.new()
## The last REJECTED stamp and what it landed on (tests).
var last_stamp: WorldStamp = null
var last_target: Node2D = null
var _prompt: Label


func _ready() -> void:
	rng.randomize()
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")
	add_to_group(&"curiosities")
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	add_child(shape)
	bubble = SpeechBubble.new()
	add_child(bubble)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = "%s\n%s" % [BrassGoods.display_name(item_id), GagItems.prompt(item_id)]
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(180, 0)
	_prompt.position = Vector2(-90, -66)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.z_index = 20  # over the hero standing in front of it
	_prompt.hide()
	add_child(_prompt)


## Called by a player's interact sensor. Does nothing while the last joke is
## still moving. True when it played.
func interact(_player: Player) -> bool:
	if playing > 0.0:
		return false
	playing = float(PLAY_TIME.get(item_id, 0.0))
	match item_id:
		GagItems.EEL:
			bubble.say(EEL_LINE, playing)
		GagItems.HAT:
			bubble.say(_read_tag(), SAY_TIME)
		GagItems.DENT:
			bubble.say(DENT_LINE, 1.0)
		GagItems.STAMP:
			_stamp_something()
		GagItems.WIG:
			bubble.say(WIG_LINE, 1.5)
	queue_redraw()
	return true


func step(delta: float) -> void:
	if playing <= 0.0:
		return
	playing = maxf(playing - delta, 0.0)
	queue_redraw()


func _process(delta: float) -> void:
	step(delta)
	_prompt.visible = not bubble.is_showing() and playing <= 0.0 and _is_nearest_to_a_player()


## How far through the joke's movement it is: 0 at the start, 1 at rest.
func progress() -> float:
	var time: float = float(PLAY_TIME.get(item_id, 0.0))
	return 1.0 - playing / time if time > 0.0 else 1.0


## What at camp the stamp may land on: everything standing there but this
## shelf.
func stamp_targets() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var region: Region = Region.of(self)
	if region == null:
		return out
	for n: Node in region.get_children():
		if n is Campfire or n is GunsmithStall or n is KettleSpot or n is NoticePost \
				or n is CarriageStop:
			out.append(n as Node2D)
		elif n is CampResidents:
			for r: Node in n.get_children():
				if r is Node2D and (r as Node2D).visible:
					out.append(r as Node2D)
	return out


func _stamp_something() -> void:
	var targets: Array[Node2D] = stamp_targets()
	if targets.is_empty():
		return
	last_target = targets[rng.randi_range(0, targets.size() - 1)]
	last_stamp = WorldStamp.create(REJECTED, last_target.global_position + Vector2(0, -24),
		REJECTED_TIME)
	Region.of(self).add_child(last_stamp)


## One more line of the tag, and the tag so far.
func _read_tag() -> String:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return GagItems.tag_text(1)
	var data: SaveData = region.game_state.data
	var reads: int = mini(data.counter(GagItems.TAG_COUNTER) + 1, GagItems.TAG_LINES.size())
	if reads != data.counter(GagItems.TAG_COUNTER):
		data.set_counter(GagItems.TAG_COUNTER, reads)
		region.game_state.save()
	return GagItems.tag_text(reads)


## True when a free player is close and no other item is closer to them.
func _is_nearest_to_a_player() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p == null or p.has_modal():
			continue
		var mine: float = p.global_position.distance_to(global_position)
		if mine > PROMPT_RADIUS:
			continue
		var nearest: bool = true
		for other: Node in get_tree().get_nodes_in_group(&"curiosities"):
			if other != self and p.global_position.distance_to((other as Node2D).global_position) < mine:
				nearest = false
				break
		if nearest:
			return true
	return false


func _draw() -> void:
	# Placeholders, one shape per item, standing on the plank (y 0).
	var t: float = progress()
	var arc: float = sin(t * PI)
	match item_id:
		GagItems.EEL:
			draw_line(Vector2(0, -16), Vector2(0, -16 - 22 * arc), Color(0.3, 0.42, 0.3), 5.0)
			draw_circle(Vector2(0, -16 - 22 * arc), 3.0 if arc > 0.05 else 0.0, Color(0.3, 0.42, 0.3))
			draw_rect(Rect2(-9, -16, 18, 16), Color(0.5, 0.5, 0.55))
		GagItems.HAT:
			draw_rect(Rect2(-12, -4, 24, 3), Color(0.15, 0.13, 0.15))
			draw_rect(Rect2(-7, -18, 14, 15), Color(0.15, 0.13, 0.15))
			draw_rect(Rect2(7, -12, 9, 7), Color(0.9, 0.85, 0.65))
		GagItems.SHOE:
			var up: float = -14.0 * arc
			draw_rect(Rect2(-9, -6 + up, 18, 6), Color(0.45, 0.25, 0.15))
			draw_rect(Rect2(-9, -14 + up, 8, 9), Color(0.45, 0.25, 0.15))
		GagItems.DENT:
			var dent: float = 5.0 + 3.0 * arc
			draw_rect(Rect2(-11, -22, 22, 22), Color(0.65, 0.67, 0.72))
			draw_circle(Vector2(0, -11), dent, Color(0.42, 0.44, 0.5))
		GagItems.STAMP:
			var down: float = 0.0 if playing <= 0.0 else 4.0 * arc
			draw_circle(Vector2(0, -20 + down), 5.0, Color(0.5, 0.3, 0.15))
			draw_rect(Rect2(-2, -17 + down, 4, 10), Color(0.5, 0.3, 0.15))
			draw_rect(Rect2(-9, -7 + down, 18, 5), Color(0.7, 0.15, 0.12))
		GagItems.WIG:
			for i: int in 5:
				draw_circle(Vector2(-10 + i * 5, -9 - (i % 2) * 5), 5.0, Color(0.93, 0.93, 0.9))
			if playing > 0.0:
				for i: int in 6:
					var a: float = PI + PI * (i + 0.5) / 6.0
					draw_circle(Vector2(0, -12) + Vector2(cos(a), sin(a)) * 28.0 * t, 3.0,
						Color(1, 1, 1, 0.8 * (1.0 - t)))
