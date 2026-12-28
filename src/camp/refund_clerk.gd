class_name RefundClerk
extends Node2D
## "The Refund" (Slice 4 plan section 4.3): the camp gag for finding all 21
## Lost Receipts. A Citadel refund clerk walks in, reads the receipts, stamps
## REFUNDED, hands over a cheque for "0 coppers, less processing" and walks
## off; the framed cheque hangs on the camp's notice post from then on.
##
## Chunk 2 builds the scene; chunk 4's camp spawns it (as the resident
## "the_refund", whose condition is [constant ReceiptSet.COMPLETE_FLAG]) with
## its origin at the notice post. The scene plays once: the stamp sets
## [constant PAID_FLAG] (saved), and a clerk spawned with that flag already
## set skips straight to the framed cheque.
##
## Time is injected through [method step]; [member auto_step] lets play feed
## it from [method Node._process].

signal finished

enum Step { WALK_IN, READ, STAMP, HAND_OVER, LEAVE, DONE }

## Set when the cheque is handed over; the scene never plays again.
const PAID_FLAG: StringName = &"refund_paid"
const STAMP_TEXT: String = "REFUNDED"
const READ_LINE: String = "Twenty-one receipts. All in order. Remarkable."
const CHEQUE_LINE: String = "Your refund: 0 coppers, less processing. Good day."
## What the framed cheque says.
const CHEQUE_TEXT: String = "PAY: 0 coppers"

## The clerk's walking speed (px/s).
@export var walk_speed: float = 120.0
## Where the clerk walks in from and leaves to, from the notice post.
@export var entry_offset: Vector2 = Vector2(-480, 0)
## Where the clerk stands, from the notice post.
@export var stand_offset: Vector2 = Vector2(-40, 0)
@export var read_time: float = 2.0
@export var stamp_time: float = 1.2
@export var hand_over_time: float = 2.0
var auto_step: bool = true

var step_now: Step = Step.WALK_IN
## The clerk's position, from the notice post.
var clerk_pos: Vector2
## Seconds in the current step.
var timer: float = 0.0
## The line the clerk is saying ("" when silent).
var line: String = ""
## The REFUNDED stamp (tests).
var last_stamp: WorldStamp = null


func _ready() -> void:
	clerk_pos = entry_offset
	PersonBody.attach(self, func() -> Vector2:
		return clerk_pos if clerk_visible() and is_visible_in_tree() else PersonBody.NOWHERE)
	if _paid():
		_go(Step.DONE)
	queue_redraw()


func is_done() -> bool:
	return step_now == Step.DONE


## True while the clerk is on screen.
func clerk_visible() -> bool:
	return step_now != Step.DONE


## True once the framed cheque hangs on the post.
func cheque_hung() -> bool:
	return step_now in [Step.HAND_OVER, Step.LEAVE, Step.DONE]


func step(delta: float) -> void:
	if step_now == Step.DONE:
		return
	timer += delta
	match step_now:
		Step.WALK_IN:
			if _walk_to(stand_offset, delta):
				line = READ_LINE
				_go(Step.READ)
		Step.READ:
			if timer >= read_time:
				line = ""
				_stamp()
				_go(Step.STAMP)
		Step.STAMP:
			if timer >= stamp_time:
				line = CHEQUE_LINE
				_go(Step.HAND_OVER)
		Step.HAND_OVER:
			if timer >= hand_over_time:
				line = ""
				_go(Step.LEAVE)
		Step.LEAVE:
			if _walk_to(entry_offset, delta):
				_go(Step.DONE)
				finished.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


func _walk_to(target: Vector2, delta: float) -> bool:
	clerk_pos = clerk_pos.move_toward(target, walk_speed * delta)
	return clerk_pos.is_equal_approx(target)


func _go(next: Step) -> void:
	step_now = next
	timer = 0.0


func _stamp() -> void:
	last_stamp = WorldStamp.create(STAMP_TEXT, global_position + Vector2(0, -60), stamp_time + 0.4)
	var parent: Node = get_parent()
	if parent != null:
		parent.add_child(last_stamp)
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"set_flag", PAID_FLAG, true)


func _paid() -> bool:
	var gs: Node = _game_state()
	return gs != null and bool((gs.get(&"data") as SaveData).flag(PAID_FLAG))


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	if cheque_hung():
		# Placeholder: a framed cheque pinned to the notice post.
		draw_rect(Rect2(-18, -44, 36, 22), Color(0.95, 0.92, 0.8))
		draw_rect(Rect2(-18, -44, 36, 22), Color(0.45, 0.32, 0.15), false, 3.0)
		draw_line(Vector2(-12, -36), Vector2(12, -36), Color(0.3, 0.3, 0.3), 1.0)
		draw_line(Vector2(-12, -30), Vector2(4, -30), Color(0.3, 0.3, 0.3), 1.0)
	if clerk_visible():
		# Placeholder: a grey clerk with a ledger.
		draw_circle(clerk_pos + Vector2(0, -26), 8.0, Color(0.8, 0.72, 0.62))
		draw_rect(Rect2(clerk_pos + Vector2(-9, -18), Vector2(18, 26)), Color(0.4, 0.4, 0.45))
		draw_rect(Rect2(clerk_pos + Vector2(8, -10), Vector2(8, 10)), Color(0.55, 0.15, 0.12))
		if line != "":
			draw_string(ThemeDB.fallback_font, clerk_pos + Vector2(-120, -44), line,
				HORIZONTAL_ALIGNMENT_CENTER, 240, 11, Color(1, 1, 0.9))
