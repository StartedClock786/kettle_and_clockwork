class_name MapLandmark
extends Node2D
## A place the map always shows (Slice 3 plan section 4.10): the Tax Office
## (the Keep gate in the Citadel; a placeholder building in the Lab) or
## another landmark. A point of interest (section 3 rule 9).

enum Kind { TAX_OFFICE, LANDMARK }

@export var kind: Kind = Kind.LANDMARK
@export var landmark_id: StringName = &""
## The name on the map and over the placeholder.
@export var label: String = ""


func _enter_tree() -> void:
	add_to_group(&"map_landmarks")
	add_to_group(&"poi")


func _ready() -> void:
	queue_redraw()


## Its [enum MapModel.Kind].
func map_kind() -> int:
	return MapModel.Kind.TAX_OFFICE if kind == Kind.TAX_OFFICE else MapModel.Kind.LANDMARK


func _draw() -> void:
	# Placeholder: a grey building with a dark door and its name.
	draw_rect(Rect2(-40, -56, 80, 56), Color(0.5, 0.48, 0.45))
	draw_rect(Rect2(-40, -56, 80, 56), Color(0.3, 0.28, 0.26), false, 2.0)
	draw_rect(Rect2(-10, -28, 20, 28), Color(0.2, 0.15, 0.12))
	draw_string(ThemeDB.fallback_font, Vector2(-70, -62), label,
		HORIZONTAL_ALIGNMENT_CENTER, 140, 11, Color(0.95, 0.85, 0.6))
