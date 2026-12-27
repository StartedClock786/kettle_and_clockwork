class_name StepText
extends PanelContainer
## The next step of the followed quest, at the top centre of one player's
## screen for a few seconds when a step completes (Slice 5.5 plan section
## 4.2). The normal screen stays as empty as before.
##
## While the player is in a menu, a talk or a ride it waits, hidden: most
## steps complete in the middle of a conversation, and the text would be gone
## before the box closes. Time is injected through [method step].

const WIDTH: float = 420.0
## Under the Audit Notice card and its countdown.
const TOP: float = 68.0
const FONT_SIZE: int = 13
const FADE_IN: float = 0.15
const FADE_OUT: float = 0.5

var text: String = ""
## Seconds left on screen; 0 = nothing to show.
var remaining: float = 0.0
var duration: float = 0.0

var _label: Label


func _ready() -> void:
	name = "StepText"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = TOP
	offset_bottom = TOP
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.09, 0.11, 0.8)
	bg.set_content_margin_all(8.0)
	bg.set_corner_radius_all(4)
	add_theme_stylebox_override(&"panel", bg)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(WIDTH - 16.0, 0.0)
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.modulate = Color(1.0, 0.92, 0.7)
	add_child(_label)
	hide()


## Shows [param p_text] for [param seconds], replacing what is there. It
## appears on the next [method step] that does not wait.
func show_text(p_text: String, seconds: float) -> void:
	text = p_text
	duration = seconds
	remaining = seconds
	_label.text = p_text


func is_showing() -> bool:
	return visible


## [param waiting]: the player is in a menu, a talk or a ride.
func step(delta: float, waiting: bool = false) -> void:
	if waiting or remaining <= 0.0:
		hide()
		return
	show()
	modulate.a = clampf(minf((duration - remaining + delta) / FADE_IN,
		remaining / FADE_OUT), 0.0, 1.0)
	remaining = maxf(remaining - delta, 0.0)
	if remaining <= 1e-6:
		remaining = 0.0
