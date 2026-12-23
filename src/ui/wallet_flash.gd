class_name WalletFlash
extends Control
## The wallet counter (Slice 2 plan section 4.3): on any wallet change made
## by its player, a small Shard / Core / material / Brass counter fades in at
## the top corner of that player's screen for 2 s. There is no permanent
## counter.
##
## Lives in its player's HUD CanvasLayer, so each rig has its own (rule 8).
## Time is injected through [method step].

## Seconds the counter stays up after the last change.
const DURATION: float = 2.0
const FADE_IN: float = 0.15
const FADE_OUT: float = 0.5

const MARGIN := Vector2(12, 12)
const LINE_HEIGHT: float = 14.0
const WIDTH: float = 150.0
const FONT_SIZE: int = 11
const COLOR_BACK := Color(0, 0, 0, 0.55)
const COLOR_SHARD := Color(0.3, 0.95, 1.0)
const COLOR_CORE := Color(0.95, 0.75, 0.2)
const COLOR_MATERIAL := Color(0.85, 0.6, 0.35)
const COLOR_COINS := Color(1.0, 0.82, 0.25)
const COLOR_FULL := Color(1.0, 0.45, 0.35)
## Shown when coins stay on the ground (Slice 4.5 plan section 4.1).
const PURSE_FULL: String = "PURSE FULL"

## Seconds left on screen; 0 = hidden.
var remaining: float = 0.0
## The lines shown, as [text, color] pairs.
var lines: Array = []


func _ready() -> void:
	name = "WalletFlash"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# Offsets, not position: position is measured from the screen's left edge
	# whatever the anchors say, which put the counter off-screen.
	offset_left = -WIDTH - MARGIN.x
	offset_right = -MARGIN.x
	offset_top = MARGIN.y
	offset_bottom = MARGIN.y + LINE_HEIGHT * 6.0 + 8.0
	modulate.a = 0.0


## The counter text, one line per entry: Shards toward the next Core, Cores,
## every material the wallet holds, and its Brass Coins if it has any.
static func lines_for(wallet: Wallet, purse_full: bool = false) -> Array:
	var out: Array = [
		["Shards %d / %d" % [wallet.shards, Wallet.SHARDS_PER_CORE], COLOR_SHARD],
		["Cores %d" % wallet.cores, COLOR_CORE],
	]
	for id: StringName in [Wallet.BRASS_SCRAP, Wallet.WAX_SEAL]:
		if wallet.material(id) > 0:
			out.append(["%s %d" % [ShopRules.COST_NAMES[id], wallet.material(id)], COLOR_MATERIAL])
	if wallet.coins > 0:
		out.append(["%s %d" % [ShopRules.COST_NAMES[Wallet.COINS], wallet.coins], COLOR_COINS])
	if purse_full:
		out.append([PURSE_FULL, COLOR_FULL])
	return out


## Shows [param wallet] and restarts the 2 s.
func show_wallet(wallet: Wallet, purse_full: bool = false) -> void:
	lines = lines_for(wallet, purse_full)
	remaining = DURATION
	_apply_alpha()
	queue_redraw()


func is_showing() -> bool:
	return remaining > 0.0


## The lines' text joined with " | " (for tests and debugging).
func text() -> String:
	var parts: PackedStringArray = []
	for line: Array in lines:
		parts.append(String(line[0]))
	return " | ".join(parts)


func step(delta: float) -> void:
	if remaining <= 0.0:
		return
	remaining = maxf(remaining - delta, 0.0)
	_apply_alpha()


## 0..1: fades in over the first 0.15 s and out over the last 0.5 s.
func alpha() -> float:
	if remaining <= 0.0:
		return 0.0
	var shown: float = DURATION - remaining
	return clampf(minf(shown / FADE_IN, remaining / FADE_OUT), 0.0, 1.0)


func _apply_alpha() -> void:
	modulate.a = alpha()


func _draw() -> void:
	if lines.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var box := Rect2(Vector2.ZERO, Vector2(WIDTH, LINE_HEIGHT * lines.size() + 8.0))
	draw_rect(box, COLOR_BACK)
	for i: int in lines.size():
		var line: Array = lines[i]
		draw_string(font, Vector2(6, 4 + LINE_HEIGHT * (i + 1) - 3), String(line[0]),
			HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12.0, FONT_SIZE, line[1] as Color)
