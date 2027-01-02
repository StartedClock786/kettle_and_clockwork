class_name CitizenDig
extends Node2D
## A [Citizen] who digs in the mud at some stops of his round ([member
## RoundStop.digs]): the mud kid. It ties [MudDig] to the round and draws what
## belongs to it: the mud over his feet, what drips from his sieve, and what he
## holds up. Looks only: nothing here is solid, gives anything or is saved.
##
## There is one sieve ([member MudDig.sieve_at]): it leans against the boat
## ([MudlarkBoat]) until he fetches it, is on his back while he walks and in his
## hands while he digs. He sells without it.
##
## At his stage 2 ([MudKid]) he comes home from the Leaky Ledger with a bottle of
## tonic in his hand.

const DIG: StringName = &"mudlark_dig"
## Taking the sieve off his back, 3 pictures; backwards for putting it on.
const OFF: StringName = &"mudlark_sieve"
const BARE: StringName = &"mudlark_bare"
const OFF_STEPS: int = 3
const SHAKES_PER_SECOND: float = 5.0
const MUD := Color(0.20, 0.155, 0.115)
const NAIL_COLOR := Color(0.62, 0.60, 0.58)
const BUTTON_COLOR := Color(0.86, 0.82, 0.70)
const BRASS_COLOR := Color(0.95, 0.74, 0.28)
const EDGE := Color(0.13, 0.10, 0.08)

# Picture px: 2 to a world px, from his feet, facing right.
## Between his thumb and finger as he holds something up.
const FINGERS := Vector2(33, -135)
## Under the sieve, where the mud drips from it.
const DRIPS_FROM := Vector2(40, -66)
const DRIP_HALF: float = 18.0
const DRIPS: int = 7
## How wide the mud closes round his feet, and where its middle is.
const PUDDLE := Vector2(40, 10)
const PUDDLE_AT := Vector2(-2, -3)
## The hand that holds the tonic, for each picture of his walk: his right one, but
## the near one when he walks left. From behind, the bottle is before him.
const HAND: Dictionary[StringName, Array] = {
	&"walk_down": [Vector2(-23, -62), Vector2(-25, -62), Vector2(-23, -62), Vector2(-15, -64)],
	&"walk_right": [Vector2(-1, -62), Vector2(-29, -61), Vector2(-1, -62), Vector2(24, -69)],
	&"walk_left": [Vector2(2, -62), Vector2(29, -61), Vector2(2, -62), Vector2(-23, -69)],
}
## From the bottle's neck, which he holds, down to its foot.
const NECK: float = 23.0

var citizen: Citizen
var stops: Array[int] = []
## The stops at the boat where he fetches his sieve and leaves it, or none.
var sieve_stops: Array[int] = []
var rules := MudDig.new()
## He buys the tonic each time he sells, and has one in his hand now.
var buys_tonic: bool = false
var has_tonic: bool = false

var _mud: Node2D
var _top: Node2D
## The stop he digs at, or dug at last; -1 on the way.
var _stop: int = -1


static func create(p_citizen: Citizen, p_stops: Array[int],
		p_sieves: Array[int] = []) -> CitizenDig:
	var out := CitizenDig.new()
	out.name = "Dig"
	out.citizen = p_citizen
	out.stops = p_stops
	out.sieve_stops = p_sieves
	if p_sieves.size() == 2:
		out.rules.sieve_at = MudDig.Sieve.BOAT
	return out


func _ready() -> void:
	var region: Region = Region.of(citizen)
	if region != null and region.game_state != null:
		buys_tonic = (region.game_state.get(&"data") as SaveData).mud_kid.stage == MudKid.TONIC
	# Children of his picture, so they share its px and its fading.
	_mud = _layer("Mud", _draw_mud)
	_top = _layer("Finds", _draw_finds)


func _layer(p_name: String, draws: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = p_name
	node.draw.connect(draws)
	citizen.body_sprite.add_child(node)
	return node


## Tells [param brain] about the work, before its step.
func tell(brain: CitizenBrain) -> void:
	if not _at_stop():
		_stop = -1
		rules.leave()
	elif brain.target_index != _stop:
		_stop = brain.target_index
		rules.leave()
	brain.busy = rules.is_working() or not rules.done and _has_work()
	brain.work_stop = stops.back()
	brain.work_done = rules.trip_done
	brain.errand = sieve_stops[int(rules.trip_done)] \
		if sieve_stops.size() == 2 and rules.wants_boat() else -1


## After the brain's step: digs, runs or sells.
func process_tick(delta: float) -> void:
	var brain: CitizenBrain = citizen.brain
	if brain.work_done:
		rules.trip_done = true  # he could not get to the last place and gave it up
	if brain.is_scattering():
		startle()
	elif citizen.is_indoors():
		rules.sell()
		has_tonic = buys_tonic and brain.target_index != 0
		if brain.target_index == 0:
			rules.trip_done = false
	elif _at_stop() and brain.target_index == _stop and not rules.done:
		if rules.is_working():
			rules.step(delta, Tuning.citizens)
		elif stops.has(_stop):
			rules.begin()
		else:
			rules.begin_at_boat()
		if rules.done and _stop == stops.back():
			rules.trip_done = true
	_tell_boat()


func startle() -> void:
	rules.startle()


## He digs no more today: his sieve leans at home, and nothing of this is left.
func put_away() -> void:
	rules.sieve_at = MudDig.Sieve.BOAT
	rules.trip_done = false
	_tell_boat()
	_mud.queue_free()
	_top.queue_free()
	queue_free()


func is_working() -> bool:
	return rules.is_working()


## Drawn with the sieve in his hands.
func is_shown() -> bool:
	return citizen.body_sprite.art_id in [DIG, OFF] and citizen.body_sprite.is_shown()


func art(plain: StringName) -> StringName:
	var wanted: StringName = plain
	if rules.phase in [MudDig.Phase.TAKE_OFF, MudDig.Phase.PUT_ON]:
		wanted = OFF
	elif rules.is_working():
		wanted = DIG
	elif rules.sieve_at == MudDig.Sieve.BOAT:
		wanted = BARE
	return wanted if ArtCatalog.shown(wanted) else plain


func update_view() -> void:
	citizen.body_sprite.set_art(citizen.art())
	_tell_boat()
	_mud.queue_redraw()
	_top.queue_redraw()


## His pose while he works. In a talk he straightens up and turns to the nearer
## side: there is no picture of his front or back with the sieve in his hands.
func update_pose(partner: Node2D) -> void:
	var look: Vector2 = Vector2.RIGHT
	if partner != null:
		var dx: float = partner.global_position.x - citizen.global_position.x
		if absf(dx) > 1.0:
			look = Vector2(signf(dx), 0.0)
	citizen.body_sprite.update_pose(Vector2.ZERO, pose(), look)


func pose() -> StringName:
	match rules.phase:
		MudDig.Phase.TAKE_OFF, MudDig.Phase.PUT_ON:
			var i: int = mini(int(rules.progress() * OFF_STEPS), OFF_STEPS - 1)
			return StringName("off_%d" % (i + 1 if rules.phase == MudDig.Phase.TAKE_OFF else OFF_STEPS - i))
		MudDig.Phase.SCOOP:
			return &"ready" if citizen.is_talking() else &"scoop"
		MudDig.Phase.LIFT:
			return &"shake_1" if citizen.is_talking() else &"lift"
		MudDig.Phase.SHAKE:
			var turn: int = int(rules.progress() * MudDig.TIMES[MudDig.Phase.SHAKE] * SHAKES_PER_SECOND)
			return &"shake_1" if citizen.is_talking() or turn % 2 == 0 else &"shake_2"
		MudDig.Phase.FIND:
			return &"find"
	return &"ready"


func _at_stop() -> bool:
	return citizen.brain.is_pausing() \
		and (stops.has(citizen.brain.target_index) or sieve_stops.has(citizen.brain.target_index))


## He can do something at the stop he is at.
func _has_work() -> bool:
	if not _at_stop():
		return false
	if stops.has(citizen.brain.target_index):
		return rules.sieve_at == MudDig.Sieve.BACK
	return rules.wants_boat()


func _tell_boat() -> void:
	var region: Region = Region.of(citizen)
	for node: Node in get_tree().get_nodes_in_group(MudlarkBoat.GROUP):
		if region != null and region.is_ancestor_of(node):
			(node as MudlarkBoat).sieve_leans = rules.sieve_at == MudDig.Sieve.BOAT
			(node as MudlarkBoat).tonic_left = not rules.trip_done


# --- drawing ---

func _side() -> float:
	return -1.0 if citizen.body_sprite.facing == &"left" else 1.0


## Mud that is thick in the middle and gone at its rim: he stands in it up to
## his ankles.
func _draw_mud() -> void:
	if not is_shown() or rules.at_boat:
		return
	const N: int = 24
	var thick := Color(MUD, 0.96)
	var none := Color(MUD, 0.0)
	var mid := Vector2(PUDDLE_AT.x * _side(), PUDDLE_AT.y)
	for i: int in N:
		var a: Vector2 = Vector2.from_angle(TAU * i / N) * PUDDLE
		var b: Vector2 = Vector2.from_angle(TAU * (i + 1) / N) * PUDDLE
		_mud.draw_primitive(PackedVector2Array([mid, mid + a * 0.7, mid + b * 0.7]),
			PackedColorArray([thick, thick, thick]), PackedVector2Array())
		_mud.draw_primitive(PackedVector2Array([mid + a * 0.7, mid + a, mid + b]),
			PackedColorArray([thick, none, none]), PackedVector2Array())
		_mud.draw_primitive(PackedVector2Array([mid + a * 0.7, mid + b, mid + b * 0.7]),
			PackedColorArray([thick, none, thick]), PackedVector2Array())


## The bottle hangs from his hand.
func _draw_tonic() -> void:
	var body: ActorSprite = citizen.body_sprite
	if not has_tonic or body.art_id != BARE or not body.is_shown() \
			or not HAND.has(body.animation) or not ArtCatalog.shown(MudlarkBoat.THINGS):
		return
	var hands: Array = HAND[body.animation]
	var tex: Texture2D = ArtCatalog.frames_for(MudlarkBoat.THINGS).get_frame_texture(&"tonic", 0)
	var foot := Vector2(tex.get_width() / 2.0,
		ArtCatalog.feet(MudlarkBoat.THINGS) * ArtCatalog.detail(MudlarkBoat.THINGS))
	_top.draw_texture(tex, (hands[body.frame % hands.size()] as Vector2) + Vector2(0, NECK) - foot)


func _draw_finds() -> void:
	_draw_tonic()
	if not is_shown():
		return
	match rules.phase:
		MudDig.Phase.SHAKE:
			if not citizen.is_talking():
				_draw_drips()
		MudDig.Phase.FIND:
			_draw_find(Vector2(FINGERS.x * _side(), FINGERS.y))


## Mud falls out of the sieve, less and less of it.
func _draw_drips() -> void:
	var time: float = rules.progress() * MudDig.TIMES[MudDig.Phase.SHAKE]
	for i: int in DRIPS:
		var fall: float = fposmod(time * 1.7 + i * 0.37, 1.0)
		var x: float = DRIPS_FROM.x + DRIP_HALF * sin(i * 2.4)
		var at := Vector2(x * _side(), DRIPS_FROM.y * (1.0 - fall * fall))
		_top.draw_circle(at, 3.6 * (1.0 - 0.6 * rules.progress()), Color(MUD, 1.0 - fall * 0.4), true, -1.0, true)


func _draw_find(at: Vector2) -> void:
	match rules.in_sieve:
		MudDig.NAIL:
			var nail := PackedVector2Array([at + Vector2(0, 5), at + Vector2(0, -6), at + Vector2(5, -13)])
			_top.draw_polyline(nail, EDGE, 5.0, true)
			_top.draw_polyline(nail, NAIL_COLOR, 2.4, true)
		MudDig.BUTTON:
			_top.draw_circle(at + Vector2(0, -6), 6.5, EDGE, true, -1.0, true)
			_top.draw_circle(at + Vector2(0, -6), 5.0, BUTTON_COLOR, true, -1.0, true)
			for x: float in [-1.8, 1.8]:
				_top.draw_circle(at + Vector2(x, -6), 1.0, EDGE, true, -1.0, true)
		MudDig.BRASS:
			var mid: Vector2 = at + Vector2(0, -7)
			_top.draw_circle(mid, 7.5, EDGE, true, -1.0, true)
			_top.draw_circle(mid, 6.0, BRASS_COLOR, true, -1.0, true)
			_top.draw_circle(mid, 2.0, EDGE, true, -1.0, true)
			var shine: float = 9.0 * absf(sin(rules.progress() * TAU))
			var star: Vector2 = mid + Vector2(5, -5)
			for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				_top.draw_line(star - way * shine, star + way * shine, Color(1.0, 0.97, 0.8), 1.8, true)
