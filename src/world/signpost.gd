class_name Signpost
extends Node2D
## A signpost (Slice 3 plan section 4.10): a post with a short label, shown
## in the world while any player is within [constant SHOW_RADIUS] px
## (inclusive). Never on the HUD. A point of interest (section 3 rule 9).

const SHOW_RADIUS: float = 80.0
const ART: StringName = &"signpost"

## What the sign says ("Baker's Row", "Funicular ->").
@export var text: String = ""
## Which way its painted boards point: &"right", &"left", &"both", &"twin" (two to
## the right) or &"closed" (a blank board between two posts). Looks only.
@export var points: StringName = &"right"

## True while a player is close enough to read it.
var label_shown: bool = false
## Its picture (Slice 5 plan section 4.6).
var art: ArtProp


func _enter_tree() -> void:
	add_to_group(&"signposts")
	add_to_group(&"poi")


func _ready() -> void:
	art = ArtProp.standing(self, ART, points)
	queue_redraw()


## True when any of [param points] is within [param radius] of [param at].
static func in_reach(points: Array[Vector2], at: Vector2, radius: float = SHOW_RADIUS) -> bool:
	for p: Vector2 in points:
		if p.distance_to(at) <= radius:
			return true
	return false


## Re-checks the players (every frame; tests call it directly).
func refresh() -> void:
	var points: Array[Vector2] = []
	var region: Region = Region.of(self)
	if region != null:
		for p: Player in region.players():
			points.append(p.global_position)
	var shown: bool = in_reach(points, global_position)
	if shown != label_shown:
		label_shown = shown
		queue_redraw()


func _process(_delta: float) -> void:
	refresh()


func _draw() -> void:
	# Placeholder: a post with a plank; the label above it when in reach.
	if not ArtCatalog.shown(ART):
		draw_line(Vector2(0, 0), Vector2(0, -36), Color(0.4, 0.28, 0.16), 4.0)
		draw_rect(Rect2(-18, -40, 36, 12), Color(0.6, 0.45, 0.28))
	if label_shown:
		var font: Font = ThemeDB.fallback_font
		var w: float = maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0, 40.0)
		var up: float = ArtCatalog.mark_height(ART, 46.0, 4.0)
		draw_rect(Rect2(-w * 0.5, -up - 20.0, w, 20), Color(0.12, 0.1, 0.08, 0.85))
		draw_string(font, Vector2(-w * 0.5, -up - 5.0), text, HORIZONTAL_ALIGNMENT_CENTER,
			w, 12, Color(0.98, 0.9, 0.7))
