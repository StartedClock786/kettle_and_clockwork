class_name TitleScreen
extends Control
## Title screen: Continue (only if the save loads) and New Game (asks to
## confirm if a save exists, then deletes it). Slice 2 plan section 4.1.
## Built in code so it can be tested without a scene file; keyboard and
## ui_accept work through normal Button focus.

signal game_started

const MSG_TOO_NEW: String = "This save was made by a newer version of the game " \
		+ "and can't be loaded here. It has not been changed."
const MSG_CORRUPT: String = "The save file was damaged and couldn't be loaded. " \
		+ "It was kept as save_slot_1.corrupt.json."
const MSG_CONFIRM: String = "Start a new game? Your saved progress will be deleted."

## The scene play starts in. Chunk 3 replaces this with SceneRouter and the
## Camp Hub; until then the test arena (with its Campfire) is "camp".
@export_file("*.tscn") var start_scene: String = "res://scenes/main.tscn"
## Tests turn this off and listen to [signal game_started] instead.
@export var change_scene_on_start: bool = true

## The GameState to use; defaults to the autoload. Tests inject their own.
var game_state: Node = null

var continue_button: Button
var new_game_button: Button
var message_label: Label
var confirm_box: Control
var confirm_yes: Button
var confirm_no: Button


func _ready() -> void:
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	_build()
	refresh()


## Re-reads the save and updates what is shown.
func refresh() -> void:
	var status: SaveDecodeResult.Status = game_state.probe()
	continue_button.visible = status == SaveDecodeResult.Status.OK
	match status:
		SaveDecodeResult.Status.TOO_NEW:
			message_label.text = MSG_TOO_NEW
		SaveDecodeResult.Status.CORRUPT:
			message_label.text = MSG_CORRUPT
		_:
			message_label.text = ""
	message_label.visible = message_label.text != ""
	_show_confirm(false)


func press_continue() -> void:
	if not continue_button.visible:
		return
	if game_state.continue_game():
		_start()
	else:
		refresh()


func press_new_game() -> void:
	if game_state.has_save():
		_show_confirm(true)
	else:
		_new_game()


func confirm_new_game() -> void:
	if confirm_box.visible:
		_new_game()


func cancel_new_game() -> void:
	_show_confirm(false)


func is_confirming() -> bool:
	return confirm_box.visible


func _new_game() -> void:
	_show_confirm(false)
	game_state.new_game()
	_start()


func _start() -> void:
	game_started.emit()
	if change_scene_on_start and is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(start_scene)


func _show_confirm(on: bool) -> void:
	confirm_box.visible = on
	continue_button.disabled = on
	new_game_button.disabled = on
	if not is_inside_tree():
		return
	if on:
		confirm_no.grab_focus.call_deferred()
	elif continue_button.visible:
		continue_button.grab_focus.call_deferred()
	else:
		new_game_button.grab_focus.call_deferred()


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -120)
	box.add_theme_constant_override(&"separation", 12)
	add_child(box)

	var title := Label.new()
	title.text = "Kettle & Clockwork"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 36)
	box.add_child(title)

	continue_button = _button(box, "Continue", press_continue)
	new_game_button = _button(box, "New Game", press_new_game)

	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.modulate = Color(1.0, 0.75, 0.5)
	box.add_child(message_label)

	confirm_box = VBoxContainer.new()
	box.add_child(confirm_box)
	var ask := Label.new()
	ask.text = MSG_CONFIRM
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_box.add_child(ask)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_box.add_child(row)
	confirm_yes = _button(row, "Delete and start", confirm_new_game)
	confirm_no = _button(row, "Keep my save", cancel_new_game)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b
