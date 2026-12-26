class_name BulletLook
extends RefCounted
## Where a bullet is drawn (Slice 5 plan section 2 row 12): gun height over
## its real path, with a small shadow on the path itself. Only the drawing
## moves; hits, speed and range use the path.

const SHADOW_COLOR: Color = Color(0, 0, 0, 0.35)
const SHADOW_RADII: Vector2 = Vector2(5.0, 2.5)


## The drawing's offset from the path.
static func lift() -> Vector2:
	if ArtCatalog.placeholders:
		return Vector2.ZERO
	return Vector2(0.0, -Tuning.art.bullet_lift)


## The shadow on the path (none when the bullet is drawn on it).
static func draw_shadow(on: CanvasItem) -> void:
	if lift().is_zero_approx():
		return
	on.draw_colored_polygon(ellipse(Vector2.ZERO, SHADOW_RADII), SHADOW_COLOR)


static func ellipse(at: Vector2, radii: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		out.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return out
