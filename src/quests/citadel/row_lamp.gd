class_name RowLamp
extends Flammable
## One of the 8 lamp-posts of Baker's Row (*Light Tax*, Slice 4 plan section
## 4.8 quest 7): a [Flammable] lamp whose state is the row's
## ([BakersRowLamps], saved through [LightTax]): lit for good once the row
## is lit, by the saved mask while the lamps stage runs, out otherwise.
## A (prototype) flare lights it only while the lamps stage runs; only a
## Lamp Warden snuffs it.
##
## Until the row is lit it wears the red **LIGHT TAX UNPAID** seal. It is
## drawn over the dark street (z 51, above a [DarkZone]), so a lit lamp
## shows in the dark.

## Its place in the row (0 to 7, west to east).
@export var index: int = 0

## The row (its parent), set by [BakersRowLamps].
var row: BakersRowLamps = null


func _ready() -> void:
	kind = Kind.LAMP
	z_index = 51
	z_as_relative = false
	add_to_group(&"row_lamps")


func is_lit() -> bool:
	return row != null and row.is_lamp_lit(index)


func can_ignite() -> bool:
	return row != null and row.can_light(index)


func ignite() -> bool:
	if row == null or not row.light(index):
		return false
	queue_redraw()
	lit_up.emit(self)
	return true


## A Lamp Warden snuffs it ([param wardens_left] Wardens standing).
func snuff() -> bool:
	return snuff_by(row.wardens_left() if row != null else 0)


func snuff_by(wardens_left: int) -> bool:
	if row == null or not row.snuff(index, wardens_left):
		return false
	queue_redraw()
	snuffed.emit(self)
	return true


func _draw() -> void:
	super._draw()
	if row != null and row.shows_seal():
		# The red seal capping the lamp: LIGHT TAX UNPAID.
		draw_rect(Rect2(-8, -56, 16, 6), Color(0.75, 0.1, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(-34, -60), "LIGHT TAX UNPAID",
			HORIZONTAL_ALIGNMENT_CENTER, 68, 7, Color(0.85, 0.15, 0.15))
