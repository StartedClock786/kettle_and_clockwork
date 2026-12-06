class_name WipeFade
extends ColorRect
## Full-screen black that covers a party wipe (plan section 4.3, "fade out,
## reset to arena start"). The reset itself is instant, so the screen goes
## black at once and fades back in over [member duration] seconds, hiding the
## jump back to the spawn point. Lives in its player's HUD layer, so each
## player gets its own (2P-readiness). Time is injected through [method step].

var duration: float = 0.6
var remaining: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.BLACK
	modulate.a = 0.0
	hide()


func play() -> void:
	remaining = duration
	modulate.a = 1.0
	show()


func step(delta: float) -> void:
	if remaining <= 0.0:
		return
	remaining = maxf(remaining - delta, 0.0)
	modulate.a = remaining / duration if duration > 0.0 else 0.0
	if remaining <= 0.0:
		hide()


func is_playing() -> bool:
	return remaining > 0.0
