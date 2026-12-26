class_name PlayerHud
extends Control
## One player's tiny HUD (plan chunk 10), top-left of that player's screen:
## the active hero's HP bar, the partner portrait with its own HP, ready pips
## for the active hero's skill (E) and dash (Shift), the shared Quick-Swap
## cooldown (Q), the tonics carried (R, only while there are any; Slice 4.5),
## and the opportunity-cue flash on the partner portrait.
##
## Lives in its player's HUD CanvasLayer, so each rig has its own (rule 8).
## All rules are in the pure [HudModel]; this node only draws it. The player
## calls [method refresh] whenever the party may have changed and
## [method step] with injected time for the flash pulse.

## The partner portrait flash toggles this often while the cue is on.
const FLASH_PERIOD: float = 0.25

const MARGIN := Vector2(12, 12)
const HP_BAR_SIZE := Vector2(160, 12)
const PORTRAIT_SIZE := Vector2(28, 28)
const PIP_RADIUS: float = 8.0
const FONT_SIZE: int = 10

const COLOR_BACK := Color(0, 0, 0, 0.55)
const COLOR_HP_LOW := Color(0.85, 0.2, 0.2)
const COLOR_DOWN := Color(0.25, 0.25, 0.25)
const COLOR_PIP_READY := Color(0.95, 0.85, 0.3)
const COLOR_PIP_WAIT := Color(0.35, 0.35, 0.35)
const COLOR_FLASH := Color(1, 1, 1)

var model: HudModel = HudModel.new()
## True while the opportunity cue is on (set from the player's signal).
var cue_flashing: bool = false

var _flash_time: float = 0.0


func _ready() -> void:
	name = "PlayerHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = MARGIN * 2.0 + Vector2(HP_BAR_SIZE.x, HP_BAR_SIZE.y + PORTRAIT_SIZE.y + 24.0)


## Follows [param player]'s opportunity cue signal.
func bind(player: Node) -> void:
	if player.has_signal("opportunity_cue_changed"):
		player.connect("opportunity_cue_changed", _on_cue_changed)


## Rebuilds the snapshot from [param party], the [param tonics] carried and
## this player's [param belt], and redraws.
func refresh(party: PartyState, tonics: int = 0, belt: TonicBelt = null) -> void:
	model = HudModel.from_party(party, cue_flashing, tonics, belt)
	queue_redraw()


## Advances the flash pulse.
func step(delta: float) -> void:
	if not cue_flashing:
		return
	var was_lit: bool = flash_lit()
	_flash_time += delta
	if flash_lit() != was_lit:
		queue_redraw()


## True when the partner portrait outline is drawn lit this frame: the cue is
## on and the pulse is in its lit half (it starts lit).
func flash_lit() -> bool:
	return cue_flashing and fmod(_flash_time, FLASH_PERIOD * 2.0) < FLASH_PERIOD


func _on_cue_changed(active: bool) -> void:
	cue_flashing = active
	model.cue = active
	_flash_time = 0.0
	queue_redraw()


# --- drawing ---

func _hero_color(id: StringName) -> Color:
	return Player.HERO_COLORS.get(id, Player.FALLBACK_COLOR) as Color


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var origin: Vector2 = MARGIN

	# Active hero HP bar.
	var bar := Rect2(origin, HP_BAR_SIZE)
	draw_rect(bar.grow(1.0), COLOR_BACK)
	var fill_color: Color = _hero_color(model.active_hero)
	if model.active_hp_fraction <= 0.25:
		fill_color = COLOR_HP_LOW
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * model.active_hp_fraction, bar.size.y)), fill_color)
	draw_string(font, bar.position + Vector2(4, bar.size.y - 2),
		"%d / %d" % [ceili(model.active_hp), roundi(model.active_max_hp)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)

	# Partner portrait with its HP underneath (an empty frame in a party of one).
	var portrait := Rect2(origin + Vector2(0, HP_BAR_SIZE.y + 6), PORTRAIT_SIZE)
	if model.partner_hero == &"":
		draw_rect(portrait, COLOR_BACK)
		_draw_pips(font, portrait)
		return
	var portrait_color: Color = COLOR_DOWN if model.partner_down else _hero_color(model.partner_hero)
	draw_rect(portrait, portrait_color)
	var letter: String = String(model.partner_hero).substr(0, 1).to_upper()
	draw_string(font, portrait.position + Vector2(0, portrait.size.y * 0.7), letter,
		HORIZONTAL_ALIGNMENT_CENTER, portrait.size.x, FONT_SIZE + 4, Color.WHITE)
	if model.partner_down:
		draw_line(portrait.position, portrait.end, Color.BLACK, 2.0)
		draw_line(Vector2(portrait.end.x, portrait.position.y),
			Vector2(portrait.position.x, portrait.end.y), Color.BLACK, 2.0)
	var mini := Rect2(portrait.position + Vector2(0, portrait.size.y + 2), Vector2(portrait.size.x, 4))
	draw_rect(mini, COLOR_BACK)
	draw_rect(Rect2(mini.position, Vector2(mini.size.x * model.partner_hp_fraction, mini.size.y)),
		_hero_color(model.partner_hero))
	if flash_lit():
		draw_rect(portrait.grow(2.0), COLOR_FLASH, false, 2.0)

	_draw_pips(font, portrait)


## Pips beside the portrait: skill, dash, swap, and tonics while carried.
func _draw_pips(font: Font, portrait: Rect2) -> void:
	var pip_y: float = portrait.position.y + PORTRAIT_SIZE.y * 0.5
	var x: float = portrait.end.x + 8.0 + PIP_RADIUS
	_draw_pip(font, Vector2(x, pip_y), model.skill_ready, model.skill_fraction, "E")
	_draw_pip(font, Vector2(x + PIP_RADIUS * 2.5, pip_y), model.dash_ready, model.dash_fraction, "Sh")
	_draw_pip(font, Vector2(x + PIP_RADIUS * 5.0, pip_y), model.swap_ready, model.swap_fraction, "Q")
	if model.shows_tonics():
		var at := Vector2(x + PIP_RADIUS * 7.5, pip_y)
		_draw_pip(font, at, model.tonic_ready, model.tonic_fraction, "R")
		draw_string(font, at + Vector2(-PIP_RADIUS, FONT_SIZE * 0.4), str(model.tonics),
			HORIZONTAL_ALIGNMENT_CENTER, PIP_RADIUS * 2.0, FONT_SIZE, Color.BLACK)


## A round pip: full and bright when ready; otherwise grey with the elapsed
## part of the cooldown filled in clockwise from the top.
func _draw_pip(font: Font, center: Vector2, is_ready: bool, remaining: float, label: String) -> void:
	draw_circle(center, PIP_RADIUS + 1.0, COLOR_BACK)
	if is_ready:
		draw_circle(center, PIP_RADIUS, COLOR_PIP_READY)
	else:
		draw_circle(center, PIP_RADIUS, COLOR_PIP_WAIT)
		var done: float = 1.0 - remaining
		if done > 0.0:
			var points := PackedVector2Array([center])
			var segments: int = maxi(int(24.0 * done), 1)
			for i: int in segments + 1:
				var a: float = -PI / 2.0 + TAU * done * float(i) / float(segments)
				points.append(center + Vector2(cos(a), sin(a)) * PIP_RADIUS)
			draw_colored_polygon(points, COLOR_PIP_READY.darkened(0.45))
	draw_string(font, center + Vector2(-PIP_RADIUS, PIP_RADIUS + FONT_SIZE + 1), label,
		HORIZONTAL_ALIGNMENT_CENTER, PIP_RADIUS * 2.0, FONT_SIZE - 1, Color.WHITE)
