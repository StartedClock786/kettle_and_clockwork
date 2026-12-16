class_name NoticePost
extends Node2D
## Camp's notice post (Slice 4 plan section 4.3): where the framed cheque of
## The Refund hangs. A placeholder post; the [RefundClerk] draws the cheque.


func _ready() -> void:
	add_to_group(&"notice_posts")


func _draw() -> void:
	draw_rect(Rect2(-3, -50, 6, 56), Color(0.4, 0.28, 0.16))
	draw_rect(Rect2(-24, -56, 48, 6), Color(0.45, 0.32, 0.2))
