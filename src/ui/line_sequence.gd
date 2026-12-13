class_name LineSequence
extends Node
## A few world-space lines said one after another in speech bubbles, each
## for its own time (Slice 3 chunk 18: the Tax Collector's exchange with the
## Vampire as the fight starts, Vampire Rescue Quest doc section 5). Nobody is
## held still: the lines are flavor over whatever happens. Each entry is a
## [SpeechBubble] and its line; [method add] queues one.
##
## Time is injected through [method step] (the node calls it every frame);
## tests may call it directly.

signal finished

## [[bubble, line, seconds], ...]
var entries: Array = []
## The entry showing now (its index), or -1 before the first.
var current: int = -1
var _left: float = 0.0


func add(bubble: SpeechBubble, line: String, seconds: float) -> void:
	entries.append([bubble, line, seconds])


## The line showing now, or "".
func current_line() -> String:
	return String(entries[current][1]) if current >= 0 and current < entries.size() else ""


func step(delta: float) -> void:
	if current >= entries.size():
		return
	_left -= delta
	if current >= 0 and _left > 0.0:
		return
	current += 1
	if current >= entries.size():
		finished.emit()
		queue_free()
		return
	var entry: Array = entries[current]
	var bubble: SpeechBubble = entry[0] as SpeechBubble
	_left = float(entry[2])
	if bubble != null and is_instance_valid(bubble):
		bubble.say(String(entry[1]), _left)


func _process(delta: float) -> void:
	step(delta)
