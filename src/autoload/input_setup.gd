extends Node
## Registers every per-player input action in code so bindings are testable.
##
## Action names follow "<prefix>_<action>", e.g. "p1_move_left". Gameplay code
## must always build names from a player's prefix string (see [method action]),
## never hardcode "p1_". The "p2_*" names are reserved but NOT bound in Slice 1.

const P1_PREFIX: String = "p1"
const P2_PREFIX: String = "p2"

## Every action a player has, without the prefix.
const ACTION_SUFFIXES: Array[String] = [
	"move_left", "move_right", "move_up", "move_down",
	"aim_left", "aim_right", "aim_up", "aim_down",
	"attack", "skill", "dash", "interact", "swap", "tonic",
	"quest_log", "guide",
]

## Default 1P keyboard bindings (suffix -> physical keycode). Plan section 4.1.
const P1_KEYS: Dictionary = {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_up": KEY_W,
	"move_down": KEY_S,
	"aim_left": KEY_J,
	"aim_right": KEY_L,
	"aim_up": KEY_I,
	"aim_down": KEY_K,
	"attack": KEY_SPACE,
	"skill": KEY_E,
	"dash": KEY_SHIFT,
	"interact": KEY_F,
	"swap": KEY_Q,
	"tonic": KEY_R,
	"quest_log": KEY_TAB,
	"guide": KEY_G,
}

## Debug actions: not per player, never part of normal play.
## F1 toggles the tuning panel (plan section 4.6); F2 the debug overlay
## (Slice 2 plan section 4.9).
const DEBUG_TUNING_PANEL: StringName = &"debug_tuning_panel"
const DEBUG_OVERLAY: StringName = &"debug_overlay"
const DEBUG_KEYS: Dictionary = {
	DEBUG_TUNING_PANEL: KEY_F1,
	DEBUG_OVERLAY: KEY_F2,
}


func _ready() -> void:
	register_all()


## Registers all bound actions. Safe to call more than once.
func register_all() -> void:
	register_player(P1_PREFIX, P1_KEYS)
	# Reserved for 2P: the names exist (so code can read them) but stay unbound.
	register_player(P2_PREFIX, {})
	register_debug()


## Registers the debug actions (F1 tuning panel, F2 overlay). Safe to call more than once.
func register_debug() -> void:
	for action_name: StringName in DEBUG_KEYS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		else:
			InputMap.action_erase_events(action_name)
		var event := InputEventKey.new()
		event.physical_keycode = DEBUG_KEYS[action_name] as Key
		InputMap.action_add_event(action_name, event)


## Registers one player's actions. Every action name is created even if a key
## is missing from [param keys], so the name exists but stays unbound.
func register_player(prefix: String, keys: Dictionary) -> void:
	for suffix: String in ACTION_SUFFIXES:
		var action_name: StringName = action(prefix, suffix)
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		else:
			InputMap.action_erase_events(action_name)
		if keys.has(suffix):
			var event := InputEventKey.new()
			event.physical_keycode = keys[suffix] as Key
			InputMap.action_add_event(action_name, event)


## Builds a full action name from a player prefix and an action suffix.
static func action(prefix: String, suffix: String) -> StringName:
	return StringName("%s_%s" % [prefix, suffix])


## Every full action name for a prefix, e.g. all "p1_*" names.
static func action_names(prefix: String) -> Array[StringName]:
	var names: Array[StringName] = []
	for suffix: String in ACTION_SUFFIXES:
		names.append(action(prefix, suffix))
	return names
