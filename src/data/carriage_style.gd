class_name CarriageStyle
extends Resource
## How a region's carriages look. Cosmetic only: travel never reads it
## (Slice 3 plan section 4.9). Placeholder colours until final art
## ([member art_id], Slice 5 chunk 5).

@export var style_id: StringName = &""
## Shown nowhere in play yet; for the editor and Print values.
@export var display_name: String = ""
@export var body_color: Color = Color(0.45, 0.3, 0.18)
@export var trim_color: Color = Color(0.8, 0.65, 0.3)
@export var wheel_color: Color = Color(0.2, 0.15, 0.1)
@export var horse_color: Color = Color(0.55, 0.4, 0.3)
## Its [ArtCatalog] id; empty for the placeholder.
@export var art_id: StringName = &""
