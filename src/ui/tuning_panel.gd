class_name TuningPanel
extends CanvasLayer
## The F1 tuning panel (plan section 4.6): a debug overlay with one slider per
## value in [TuningParams] and a "Print values" button that writes the current
## values to the Output log, ready to paste into the .tres files.
##
## Sliders write straight into the live Tuning autoload resources, which every
## gameplay system reads at use time, so changes apply on the next tick.
## Changes are runtime only and never saved. Hidden by default; it is global
## debug tooling, not part of any player's HUD.

## Emitted with the text written by [method print_values].
signal values_printed(text: String)

const PANEL_WIDTH: float = 420.0
const LABEL_WIDTH: float = 170.0
const VALUE_WIDTH: float = 56.0
const FONT_SIZE: int = 12

## Panel key -> HSlider.
var sliders: Dictionary = {}
## Panel key -> Label showing the current value.
var value_labels: Dictionary = {}
var print_button: Button

var _root: PanelContainer


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	close()


func is_open() -> bool:
	return visible


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	visible = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.DEBUG_TUNING_PANEL) and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


## Moves every slider to the live value without writing anything back.
func refresh() -> void:
	for p: TuningParam in TuningParams.all():
		var slider: HSlider = sliders.get(p.key) as HSlider
		if slider == null:
			continue
		var v: float = TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes)
		slider.set_value_no_signal(v)
		_show_value(p, v)


## Sets one value as if its slider were moved. Returns false for an unknown key.
func set_value(key: String, value: float) -> bool:
	var slider: HSlider = sliders.get(key) as HSlider
	if slider == null:
		return false
	slider.value = value
	return true


## Writes every panel value to the Output log and returns the text.
func print_values() -> String:
	var text: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes)
	print(text)
	values_printed.emit(text)
	return text


func _on_slider_changed(value: float, param: TuningParam) -> void:
	# Always the current Tuning resources: Tuning.load_all() replaces them.
	TuningParams.write(param, Tuning.globals, Tuning.matchups, value, Tuning.heroes)
	_show_value(param, TuningParams.read(param, Tuning.globals, Tuning.matchups, Tuning.heroes))


func _show_value(param: TuningParam, value: float) -> void:
	var label: Label = value_labels.get(param.key) as Label
	if label != null:
		label.text = str(roundi(value)) if param.is_int else "%.2f" % value


func _build() -> void:
	_root = PanelContainer.new()
	_root.name = "Panel"
	_root.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_root.offset_left = -PANEL_WIDTH
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.08, 0.1, 0.92)
	background.set_content_margin_all(8.0)
	_root.add_theme_stylebox_override("panel", background)
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	_root.theme = theme
	add_child(_root)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var title := Label.new()
	title.text = "Tuning (F1) - runtime only, not saved"
	list.add_child(title)

	var section: String = ""
	for p: TuningParam in TuningParams.all():
		var this_section: String = p.matchup_side if p.is_matchup() else "globals"
		if this_section != section:
			section = this_section
			var header := Label.new()
			header.text = {"globals": "Globals", "dealt": "Matchup: damage dealt",
				"taken": "Matchup: damage taken"}[section]
			header.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
			list.add_child(header)
		list.add_child(_build_row(p))

	print_button = Button.new()
	print_button.text = "Print values"
	print_button.pressed.connect(print_values)
	list.add_child(print_button)


func _build_row(p: TuningParam) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = p.field if not p.is_matchup() else p.field.replace("/", " vs ")
	if p.is_hero():
		label.text = "%s (%s)" % [p.field, p.hero_id]
	label.custom_minimum_size.x = LABEL_WIDTH
	label.clip_text = true
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = p.min_value
	slider.max_value = p.max_value
	slider.step = p.step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider_changed.bind(p))
	row.add_child(slider)
	sliders[p.key] = slider

	var value := Label.new()
	value.custom_minimum_size.x = VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	value_labels[p.key] = value
	return row
