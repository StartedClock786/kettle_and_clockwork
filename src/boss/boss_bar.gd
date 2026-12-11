class_name BossBar
extends Control
## The boss's name and HP bar at the bottom centre of a player's screen
## while the fight runs (Slice 3 plan section 4.11: the one HUD exception).
## Its [BossArena] puts one in every player's HUD when the fight starts and
## takes it away when he dies or the fight resets.

const SIZE: Vector2 = Vector2(420, 40)
const BAR_HEIGHT: float = 12.0
const BOTTOM_MARGIN: float = 24.0
const BACK_COLOR: Color = Color(0.1, 0.08, 0.06, 0.85)
const FILL_COLOR: Color = Color(0.85, 0.65, 0.2)
const EMPTY_COLOR: Color = Color(0.3, 0.12, 0.1)
const TEXT_COLOR: Color = Color(0.95, 0.9, 0.75)

var boss: Enemy = null
var title: String = ""


## A bar for [param p_boss] named [param p_title].
static func create(p_boss: Enemy, p_title: String) -> BossBar:
	var bar := BossBar.new()
	bar.name = "BossBar"
	bar.boss = p_boss
	bar.title = p_title
	return bar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = -SIZE.y - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	add_to_group(&"boss_bars")


func _process(_delta: float) -> void:
	queue_redraw()


## HP shown, 0 to 1.
func fraction() -> float:
	if boss == null or not is_instance_valid(boss) or boss.health == null:
		return 0.0
	return boss.health.fraction()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, SIZE)
	draw_rect(rect, BACK_COLOR)
	draw_string(ThemeDB.fallback_font, Vector2(8, 16), title, HORIZONTAL_ALIGNMENT_CENTER,
		SIZE.x - 16, 14, TEXT_COLOR)
	var bar := Rect2(Vector2(8, SIZE.y - BAR_HEIGHT - 6), Vector2(SIZE.x - 16, BAR_HEIGHT))
	draw_rect(bar, EMPTY_COLOR)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction(), bar.size.y)), FILL_COLOR)
	draw_rect(bar, TEXT_COLOR, false, 1.0)
