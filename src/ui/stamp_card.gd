class_name StampCard
extends Control
## *Pending Deceased*'s Stamp Card (Slice 4 plan section 4.8 quest 2: the
## second HUD exception, locked): six boxes in the bottom-right corner of a
## player's screen, the ticket number over them. The [PendingHall] puts one
## in the HUD of every player inside the Hall while stage 1 runs and takes
## it away otherwise. It reads the saved card every frame ([method
## PendingDeceased.chain]), so both players' cards agree.

const SIZE: Vector2 = Vector2(228, 124)
const MARGIN: float = 16.0
const BOX: Vector2 = Vector2(64, 36)
const GAP: float = 8.0
const BACK_COLOR: Color = Color(0.93, 0.9, 0.8, 0.95)
const EDGE_COLOR: Color = Color(0.35, 0.28, 0.2)
const TEXT_COLOR: Color = Color(0.15, 0.12, 0.1)
const STAMP_COLOR: Color = Color(0.75, 0.15, 0.12)
## The boxes in reading order (the windows' numbers).
const LAYOUT: Array[int] = [1, 2, 3, 4, 5, 6]

var game_state: Node = null


static func create(p_game_state: Node) -> StampCard:
	var card := StampCard.new()
	card.name = "StampCard"
	card.game_state = p_game_state
	return card


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -SIZE.x - MARGIN
	offset_right = -MARGIN
	offset_top = -SIZE.y - MARGIN
	offset_bottom = -MARGIN
	add_to_group(&"stamp_cards")


func _process(_delta: float) -> void:
	queue_redraw()


## The card as saved.
func chain() -> StampChain:
	var data: SaveData = game_state.get(&"data") as SaveData if game_state != null else null
	return PendingDeceased.chain(data)


## "Ticket #9,812".
func ticket_text() -> String:
	return "Ticket #%s" % StampChain.format_number(chain().ticket)


func _draw() -> void:
	var c: StampChain = chain()
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK_COLOR)
	draw_rect(Rect2(Vector2.ZERO, SIZE), EDGE_COLOR, false, 2.0)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(8, 16), "STAMP CARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT_COLOR)
	draw_string(font, Vector2(8, 16), ticket_text(), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 16, 12, TEXT_COLOR)
	for i: int in LAYOUT.size():
		var w: int = LAYOUT[i]
		var at := Vector2(8 + (i % 3) * (BOX.x + GAP), 26 + (i / 3) * (BOX.y + GAP))
		var r := Rect2(at, BOX)
		draw_rect(r, EDGE_COLOR, false, 1.0)
		draw_string(font, at + Vector2(3, 11), str(w), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TEXT_COLOR)
		if c.has(w):
			draw_rect(r.grow(-6), STAMP_COLOR, false, 2.0)
			draw_string(font, at + Vector2(0, 26), String(StampChain.STAMP_NAMES[w]).split(" ")[0].to_upper(),
				HORIZONTAL_ALIGNMENT_CENTER, BOX.x, 9, STAMP_COLOR)
