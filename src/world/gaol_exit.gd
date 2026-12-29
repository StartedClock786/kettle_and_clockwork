class_name GaolExit
extends Node2D
## Keeps the Vampire in the Water Gaol while water runs over the falls outside
## ([RunningWater]; user, 29 Dec 2026): the hero may be swapped in here, but the
## way out takes nobody while a player has the Vampire out, because a door
## takes the whole party along. Swapping back opens it again. During the rescue
## the falls are dry and it never shuts.

@export var gate_path: NodePath = NodePath("../ExitGate")

var gate: RegionGate
var _told: bool = false


func _ready() -> void:
	gate = get_node_or_null(gate_path) as RegionGate
	step()


## True while the way out is shut.
func is_shut() -> bool:
	var region: Region = Region.of(self)
	return region != null and region.game_state != null \
		and not region.flag(FallsCurtain.STOPPED_FLAG) \
		and not RunningWater.vampires(region).is_empty()


## One look (every physics tick).
func step() -> void:
	if gate == null:
		return
	var shut: bool = is_shut()
	if gate.monitoring == shut:
		gate.set_deferred(&"monitoring", not shut)
	var asked: bool = shut and RunningWater.someone_at(gate)
	if asked and not _told:
		for p: Player in RunningWater.vampires(Region.of(self)):
			p.say(RunningWater.SHUT_IN_LINE, RunningWater.LINE_TIME)
	_told = asked


func _physics_process(_delta: float) -> void:
	step()
