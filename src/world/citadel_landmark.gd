class_name CitadelLandmark
extends MapLandmark
## A district's signature landmark in the Citadel greybox (Slice 3 plan
## chunk 16, area doc section 4): one per district, drawn as a simple shape
## you can recognise from a distance. Cosmetic: no collision. The map shows
## it (a [MapLandmark]) and it is a point of interest.

enum Look { FALLS, WATERWHEEL, SCAFFOLD, FOUNTAIN, DOME, GATEHOUSE }

@export var look: Look = Look.FALLS


var wheel: MillWheel
var _seen: int = 0


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		_show_wheel()
		queue_redraw()


## True while someone else paints it: then only its name is drawn here.
func is_painted() -> bool:
	return (look == Look.FALLS and FallsArt.available()) \
		or (look == Look.WATERWHEEL and MillWheel.available())


## The painted mill wheel comes and goes with the art.
func _show_wheel() -> void:
	if look != Look.WATERWHEEL:
		return
	if is_painted() and wheel == null:
		wheel = MillWheel.new()
		wheel.name = "Wheel"
		wheel.show_behind_parent = true
		add_child(wheel)
	elif wheel != null:
		wheel.visible = is_painted()


func _draw() -> void:
	if not is_painted():
		_draw_shape()
	draw_string(ThemeDB.fallback_font, Vector2(-120, -200 if look == Look.GATEHOUSE else -140 - (18 if wheel != null and wheel.visible else 0)), label,
		HORIZONTAL_ALIGNMENT_CENTER, 240, 14, Color(0.98, 0.9, 0.65))


func _draw_shape() -> void:
	var water := Color(0.45, 0.65, 0.9, 0.85)
	match look:
		Look.FALLS:
			draw_rect(Rect2(-160, -120, 320, 160), Color(0.4, 0.42, 0.45))
			for i: int in 9:
				var x: float = -140.0 + 35.0 * i
				draw_line(Vector2(x, -120), Vector2(x + 6, 40), water, 10.0)
			draw_rect(Rect2(-180, 40, 360, 30), water)
		Look.WATERWHEEL:
			draw_circle(Vector2(0, -60), 64.0, Color(0.45, 0.3, 0.18))
			draw_circle(Vector2(0, -60), 50.0, Color(0.6, 0.42, 0.25))
			for i: int in 8:
				var a: float = TAU * i / 8.0
				draw_line(Vector2(0, -60), Vector2(0, -60) + Vector2.from_angle(a) * 64.0,
					Color(0.35, 0.22, 0.12), 5.0)
		Look.SCAFFOLD:
			draw_rect(Rect2(-70, -40, 140, 40), Color(0.45, 0.32, 0.2))
			draw_line(Vector2(-40, -40), Vector2(-40, -150), Color(0.35, 0.25, 0.15), 8.0)
			draw_line(Vector2(-44, -146), Vector2(30, -146), Color(0.35, 0.25, 0.15), 8.0)
			draw_line(Vector2(24, -146), Vector2(24, -110), Color(0.6, 0.55, 0.4), 2.0)
		Look.FOUNTAIN:
			draw_circle(Vector2.ZERO, 70.0, Color(0.85, 0.85, 0.8))
			draw_circle(Vector2.ZERO, 58.0, water)
			draw_rect(Rect2(-10, -60, 20, 60), Color(0.85, 0.85, 0.8))
			draw_circle(Vector2(0, -66), 14.0, Color(0.4, 0.6, 0.5))
		Look.DOME:
			draw_rect(Rect2(-150, -80, 300, 80), Color(0.9, 0.86, 0.72))
			draw_circle(Vector2(0, -80), 110.0, Color(0.85, 0.7, 0.3))
			draw_rect(Rect2(-150, -80, 300, 80), Color(0.9, 0.86, 0.72))
		Look.GATEHOUSE:
			draw_rect(Rect2(-130, -170, 70, 170), Color(0.3, 0.29, 0.31))
			draw_rect(Rect2(60, -170, 70, 170), Color(0.3, 0.29, 0.31))
			draw_rect(Rect2(-60, -140, 120, 60), Color(0.33, 0.32, 0.34))
			draw_rect(Rect2(-100, -200, 12, 40), Color(0.7, 0.15, 0.15))
			draw_rect(Rect2(88, -200, 12, 40), Color(0.7, 0.15, 0.15))
