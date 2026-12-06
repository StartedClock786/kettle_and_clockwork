class_name DamageNumber
extends Node2D
## A floating damage number. Tinted green when the matchup helped the
## attacker, grey when it hurt, white when neutral. Time is injected through
## [method advance]; [method _process] just forwards the frame delta.

const LIFETIME: float = 0.8
const RISE_SPEED: float = 40.0
const FONT_SIZE: int = 16

var text: String = ""
var tint: Color = Color.WHITE
var age: float = 0.0


## Whole numbers, never "0" for a hit that did damage.
static func format_amount(amount: float) -> String:
	if amount <= 0.0:
		return "0"
	return str(maxi(1, roundi(amount)))


## Adds a number to [param host]'s parent (so it sorts with the world) at
## [param world_position]. Returns null when the host has no parent.
static func spawn(host: Node, world_position: Vector2, amount: float, tint_color: Color) -> DamageNumber:
	var parent: Node = host.get_parent()
	if parent == null:
		return null
	var number := DamageNumber.new()
	number.text = format_amount(amount)
	number.tint = tint_color
	number.z_index = 100
	parent.add_child(number)
	number.global_position = world_position
	return number


## Like [method spawn], but shows [param label] (for example "BREAK")
## instead of an amount.
static func spawn_text(host: Node, world_position: Vector2, label: String, tint_color: Color) -> DamageNumber:
	var parent: Node = host.get_parent()
	if parent == null:
		return null
	var number := DamageNumber.new()
	number.text = label
	number.tint = tint_color
	number.z_index = 100
	parent.add_child(number)
	number.global_position = world_position
	return number


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	age += delta
	position.y -= RISE_SPEED * delta
	# Fully visible for the first half, then fades out.
	modulate.a = 1.0 - clampf((age / LIFETIME - 0.5) * 2.0, 0.0, 1.0)
	if age >= LIFETIME and not is_queued_for_deletion():
		queue_free()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var at := Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x / 2.0, 0.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, tint)
