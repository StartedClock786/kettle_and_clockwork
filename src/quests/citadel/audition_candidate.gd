class_name AuditionCandidate
extends Talkable
## One of Horace's three candidates (*Over Quota*, Slice 4 plan section 4.8
## quest 12): Woolsworth the Sheep, the Clockwork Mule or the Croquet
## Club's mole ([member kind], [constant OverQuota.CANDIDATE_IDS]). A child
## of its [AuditionPen], which shows it and frees it.
##
## Talkable only once freed (its guards down). The talk is its audition
## (title = its id in [constant OverQuota.DIALOGUE]); when it ends the
## audition counts ([method OverQuota.audition]), what it left behind is
## stamped ([constant OverQuota.AUDITION_STAMPS]) and it trots off to
## Horace: gone from then on.

const TROT_SPEED: float = 110.0
## The mule and the mole are not painted yet.
const SHEEP_ART: StringName = &"woolsworth"
const TROT_DISTANCE: float = 200.0

@export var kind: int = OverQuota.SHEEP

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
## True while it trots off after its audition.
var trotting: bool = false
var _trotted: float = 0.0


## Also while it is still tied up, but not on its trot.
func is_solid() -> bool:
	return is_visible_in_tree() and not trotting


func _ready() -> void:
	if npc_id == &"":
		npc_id = OverQuota.CANDIDATE_IDS[kind]
	if speaker_name == "":
		speaker_name = OverQuota.CANDIDATE_NAMES[kind]
	if dialogue_file == "":
		dialogue_file = OverQuota.DIALOGUE
	start_title = String(OverQuota.CANDIDATE_IDS[kind])
	draw_body = false
	if kind == OverQuota.SHEEP:
		art_id = SHEEP_ART
	super._ready()
	if kind == OverQuota.SHEEP:
		add_to_group(RiverArt.WALKERS)
	refresh()


## True when a talk would be its audition: freed, not auditioned, its
## stage running.
func is_free() -> bool:
	var data: SaveData = _data()
	return OverQuota.candidate_shows(data, kind) and OverQuota.is_freed(data, kind)


## Shows it while its stage runs and it has not auditioned (the sheep in
## its pen while guarded; the mule and the mole only once out of their
## Sentry or burrow); in the interactables only while free.
func refresh() -> void:
	var data: SaveData = _data()
	var shows: bool = trotting or (OverQuota.candidate_shows(data, kind) \
			and (kind == OverQuota.SHEEP or OverQuota.is_freed(data, kind)))
	visible = shows
	var talk: bool = shows and not trotting and is_free()
	for g: StringName in [&"interactables", &"poi"]:
		if talk and not is_in_group(g):
			add_to_group(g)
		elif not talk and is_in_group(g):
			remove_from_group(g)
	queue_redraw()


func motion() -> Vector2:
	return Vector2(-TROT_SPEED, 0.0) if trotting else Vector2.ZERO


func interact(player: Player) -> DialogueBox:
	if not is_free() or trotting:
		return null
	return super.interact(player)


func _on_finished(player: Player) -> void:
	var gs: Node = _game_state()
	if gs != null and OverQuota.audition(gs.get(&"quests") as QuestRules, kind):
		trotting = true
		_stamp(OverQuota.AUDITION_STAMPS[kind])
	super._on_finished(player)
	refresh()


func _process(delta: float) -> void:
	super._process(delta)
	if trotting:
		var d: float = TROT_SPEED * delta
		position.x -= d
		_trotted += d
		if _trotted >= TROT_DISTANCE:
			trotting = false
			_trotted = 0.0
			position = Vector2.ZERO
	refresh()


func _stamp(text: String) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -48), 1.6,
		WorldStamp.COLOR_GREEN)
	region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if draw_picture_shadow():
		_draw_rope(Vector2(-10, -26))
		return
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(14, 5)), Color(0, 0, 0, 0.3))
	match kind:
		OverQuota.SHEEP:
			# A woolly cloud on legs; tied to a post while guarded.
			for c: Vector2 in [Vector2(-7, -12), Vector2(5, -14), Vector2(0, -8), Vector2(8, -6)]:
				draw_circle(c, 8.0, Color(0.95, 0.95, 0.92))
			draw_circle(Vector2(14, -12), 5.0, Color(0.2, 0.2, 0.2))
			_draw_rope(Vector2(-8, -12))
		OverQuota.MULE:
			# A small brass mule.
			draw_rect(Rect2(-12, -18, 22, 12), Color(0.78, 0.6, 0.25))
			draw_rect(Rect2(8, -26, 8, 10), Color(0.78, 0.6, 0.25))
			draw_line(Vector2(10, -26), Vector2(9, -32), Color(0.6, 0.45, 0.2), 2.0)
			for x: float in [-10.0, -4.0, 2.0, 8.0]:
				draw_line(Vector2(x, -6), Vector2(x, 0), Color(0.55, 0.42, 0.2), 2.0)
		OverQuota.MOLE:
			# The Rich Digger in his top hat, out of his hole.
			draw_circle(Vector2(0, -10), 10.0, Color(0.35, 0.28, 0.24))
			draw_rect(Rect2(-7, -32, 14, 14), Color(0.08, 0.08, 0.08))
			draw_rect(Rect2(-11, -20, 22, 3), Color(0.08, 0.08, 0.08))
			draw_circle(Vector2(4, -12), 2.5, Color(0.9, 0.85, 0.6))


## The sheep's post, and the rope from it to [param neck], while it is guarded.
func _draw_rope(neck: Vector2) -> void:
	if kind == OverQuota.SHEEP and not OverQuota.is_freed(_data(), kind):
		draw_line(Vector2(-22, 0), Vector2(-22, -28), Color(0.45, 0.3, 0.18), 3.0)
		draw_line(Vector2(-22, -14), neck, Color(0.7, 0.6, 0.4), 1.5)
