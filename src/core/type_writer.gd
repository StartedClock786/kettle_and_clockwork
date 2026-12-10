class_name TypeWriter
extends RefCounted
## Types a line out character by character (Slice 3 plan section 4.7: the
## dialogue box types at 40 characters per second). Pure: time is injected
## through [method step].

## Characters per second.
const DEFAULT_RATE: float = 40.0

## Visible characters in the line (markup not counted).
var total: int = 0
var rate: float = DEFAULT_RATE
## Characters showing now.
var shown: int = 0
var _elapsed: float = 0.0


## Starts a new line of [param p_total] characters, none showing yet.
func start(p_total: int, p_rate: float = DEFAULT_RATE) -> void:
	total = maxi(p_total, 0)
	rate = p_rate
	shown = 0
	_elapsed = 0.0


## Advances time. Returns the characters showing.
func step(delta: float) -> int:
	if is_done():
		return shown
	_elapsed += maxf(delta, 0.0)
	shown = mini(total, int(floor(_elapsed * rate + 1e-6)))
	return shown


## Shows the whole line at once.
func complete() -> void:
	shown = total


func is_done() -> bool:
	return shown >= total


## [param text] without BBCode tags, as the player reads it.
static func plain_text(text: String) -> String:
	var tags := RegEx.create_from_string("\\[[^\\]]*\\]")
	return tags.sub(text, "", true)
