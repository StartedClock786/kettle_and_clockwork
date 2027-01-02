class_name PhaseOnly
extends Node
## Shows its parent (an NPC, a prop) only in some phases. Slice 4 plan
## section 3 rule 4. Add it as a child; its [Region] applies the phase when
## the region is ready and on every phase change, without a scene reload.
##
## Hidden means not drawn and not processed: the parent's process mode is
## disabled, which also takes a [CollisionObject2D] (a Talkable, a Citizen)
## out of physics, so nobody can talk to it or bump into it.

@export var when: DayPhase.Show = DayPhase.Show.BOTH

## True while the parent is shown (after the last [method apply]).
var shown: bool = true


func _enter_tree() -> void:
	add_to_group(&"phase_only")


## Shows or hides the parent for [param phase].
func apply(phase: StringName) -> void:
	shown = shows(phase)
	var target: Node = get_parent()
	if target == null:
		return
	if target is CanvasItem:
		(target as CanvasItem).visible = shown
	target.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	# This component keeps running so a later apply still reaches it.
	process_mode = Node.PROCESS_MODE_ALWAYS


## Whether the parent is there in [param phase].
func shows(phase: StringName) -> bool:
	return DayPhase.shows(when, phase)


## The PhaseOnly child of [param node], or null.
static func of(node: Node) -> PhaseOnly:
	for child: Node in node.get_children():
		if child is PhaseOnly:
			return child as PhaseOnly
	return null
