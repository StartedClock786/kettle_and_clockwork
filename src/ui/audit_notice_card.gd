class_name AuditNoticeCard
extends Control
## The Audit Notice at the top centre of one player's HUD (Slice 2 plan
## section 4.5), plus the small line under it:
##
## - the card: the notice text, shown for a few seconds on the screen of
##   the player who triggered it;
## - the marker: a small "Audit notice posted" line on the other players'
##   screens at the same moment (Design Decision Log, Thread 1 note: the
##   notice is shown once, the other player gets a small marker);
## - the countdown: a TIME_LIMIT challenge's seconds left, small, under the
##   notice area, while it runs.
##
## Time is injected through [method step] (the Player steps it).

const CARD_SIZE := Vector2(300, 34)
const TOP: float = 12.0
const FONT_SIZE: int = 13
const SMALL_FONT_SIZE: int = 11
const COLOR_PAPER := Color(0.93, 0.89, 0.76, 0.95)
const COLOR_INK := Color(0.2, 0.12, 0.08)
const COLOR_EDGE := Color(0.55, 0.12, 0.1)
const COLOR_SMALL := Color(1, 0.92, 0.7)
const MARKER_TEXT: String = "Audit notice posted"

## The card's text ("" when no card is showing).
var text: String = ""
## Seconds the card (or marker) stays.
var remaining: float = 0.0
## True when this screen shows the small marker instead of the card.
var marker: bool = false
## Seconds left on a running TIME_LIMIT challenge; negative = hidden.
var countdown: float = -1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the notice card with [param p_text] for [param seconds].
func show_card(p_text: String, seconds: float) -> void:
	text = p_text
	marker = false
	remaining = seconds
	queue_redraw()


## Shows the small "notice posted" marker for [param seconds].
func show_marker(seconds: float) -> void:
	text = ""
	marker = true
	remaining = seconds
	queue_redraw()


func is_card_showing() -> bool:
	return remaining > 0.0 and not marker


func is_marker_showing() -> bool:
	return remaining > 0.0 and marker


## Shows [param seconds_left] under the notice area (a running time limit).
func set_countdown(seconds_left: float) -> void:
	countdown = maxf(seconds_left, 0.0)
	queue_redraw()


func hide_countdown() -> void:
	countdown = -1.0
	queue_redraw()


func is_countdown_showing() -> bool:
	return countdown >= 0.0


## The countdown as shown: whole seconds, rounded up ("" when hidden).
func countdown_text() -> String:
	if countdown < 0.0:
		return ""
	return "AUDIT: %d s" % ceili(countdown - 1e-6)


func step(delta: float) -> void:
	if remaining <= 0.0:
		return
	remaining -= delta
	if remaining <= 1e-6:
		remaining = 0.0
		text = ""
		marker = false
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = get_viewport_rect().size.x
	var y: float = TOP
	if is_card_showing():
		var box := Rect2(Vector2((width - CARD_SIZE.x) * 0.5, y), CARD_SIZE)
		draw_rect(box, COLOR_PAPER)
		draw_rect(box, COLOR_EDGE, false, 2.0)
		var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		draw_string(font, Vector2((width - size.x) * 0.5,
				y + (CARD_SIZE.y + font.get_ascent(FONT_SIZE)) * 0.5 - 2.0),
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR_INK)
	elif is_marker_showing():
		_draw_small(font, width, y, MARKER_TEXT)
	y += CARD_SIZE.y + 4.0
	if is_countdown_showing():
		_draw_small(font, width, y, countdown_text())


func _draw_small(font: Font, width: float, y: float, line: String) -> void:
	var size: Vector2 = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT_SIZE)
	draw_string(font, Vector2((width - size.x) * 0.5, y + font.get_ascent(SMALL_FONT_SIZE)),
		line, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT_SIZE, COLOR_SMALL)
