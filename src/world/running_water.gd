class_name RunningWater
extends RefCounted
## The Vampire cannot cross running water: it is what held the Vampire behind
## the great falls for two hundred years, so it holds as a playable hero too
## (user, 29 Dec 2026). The Vampire neither walks, dashes nor strikes into the
## Wharf's river and its pool, nor behind the running falls, and is not swapped
## in while the party stands there; the Stair Bridge and the drawbridge are
## dry. In the Water Gaol the hero may be swapped in, but cannot leave while the
## falls run ([GaolExit]). The other heroes wade as before.
##
## The canals of the upper districts are not part of this yet: they have no
## bridges.

const HERO: StringName = &"vampire"
const LINE_TIME: float = 2.5
## The Vampire, stopped by the falls.
const STOPPED_LINE: String = "Running water. I can't. Send somebody else."
## The Vampire, at the gaol's way out.
const SHUT_IN_LINE: String = "Not this again. Swap, please, before I sit down."
## The Vampire, stopped by the river for the first time in a game.
const RIVER_LINE: String = "I paid for this river. Nobody mentioned a bridge."
const RIVER_FLAG: StringName = &"vampire_river_line_seen"
## The active hero, asked to swap in the water.
const SWAP_LINES: Dictionary[StringName, String] = {
	&"brute": "Water bad for vampire. Swap on dry land.",
	&"gunslinger": "Not in here. Running water, remember?",
}
## Out of the gaol, or put out from behind the falls: the west bank of the pool,
## from where the whole Wharf can be reached on dry ground.
const WEST_BANK := Vector2(3050, 6550)
## How far around the alcove its water still counts as the falls, in px.
const FALLS_REACH: float = 70.0
## Longest stretch moved at once, so that no dash jumps the river, in px.
const STRIDE: float = 4.0
## How close to the alcove the Vampire speaks of the falls, in px.
const FALLS_NEAR: float = 110.0
const DRY: float = -1000.0
const HERO_RADIUS: float = 10.0


static func stops(hero_id: StringName) -> bool:
	return hero_id == HERO


## The rectangles of [param region] that hold running water.
static func areas(region: Region) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var river: RiverArt = _river(region)
	if river != null:
		out.append_array(river.areas)
	return out


## How deep [param at] lies in running water: above 0 in it, below on dry land.
static func depth(region: Region, at: Vector2) -> float:
	var out: float = DRY
	var river: RiverArt = _river(region)
	# East of the city only the drawbridge can be walked on.
	if river != null and at.x < RiverCourse.EAST.x and not RiverCourse.BRIDGE.has_point(at) \
			and river.areas.any(func(r: Rect2) -> bool: return r.has_point(at)):
		out = RiverCourse.inside(at) - RiverArt.WET
	var falls: FallsCurtain = _falls(region)
	if falls != null and not falls.is_dry():
		var box: Rect2 = falls.alcove()
		out = maxf(out, minf(minf(at.x - box.position.x, box.end.x - at.x),
			minf(at.y - box.position.y, box.end.y - at.y)))
	return out


static func is_in(player: Player) -> bool:
	return depth(Region.of(player), player.global_position) > 0.0


## [method BodyMotion.move] for a hero: the Vampire stops at running water and
## slides along it.
static func move(player: Player, motion: Vector2) -> void:
	var region: Region = Region.of(player)
	if not stops(player.active_hero_id()) or region == null or _river(region) == null:
		BodyMotion.move(player, motion)
		return
	if is_in(player) and not player.has_modal():
		put_out(player)
	var steps: int = maxi(ceili(motion.length() / STRIDE), 1)
	var stopped: bool = false
	for i: int in steps:
		var from: Vector2 = player.global_position
		var part: Vector2 = motion / float(steps)
		BodyMotion.move(player, part)
		if not is_in(player):
			continue
		stopped = true
		var out: Vector2 = _to_bank(region, from)
		player.global_position = from
		BodyMotion.move(player, part.slide(out) + out * 0.25)
		if is_in(player):
			player.global_position = from
	if stopped:
		_tell(player, region)
	elif player.falls_told and not _at_falls(region, player.global_position):
		player.falls_told = false


## Puts [param player] on dry land: the west bank from in front of or behind the
## falls, else the nearest place.
static func put_out(player: Player) -> void:
	var region: Region = Region.of(player)
	var at: Vector2 = player.global_position
	var falls: FallsCurtain = _falls(region)
	if falls != null and falls.alcove().grow_side(SIDE_BOTTOM, FALLS_REACH).has_point(at):
		player.global_position = WEST_BANK
		return
	var grid: GuideGrid = region.guide_grid(true)
	for far: int in range(8, 600, 8):
		for i: int in 32:
			var to: Vector2 = at + Vector2.from_angle(TAU * i / 32.0) * float(far)
			if grid.is_open(grid.cell_of(to)) and depth(region, to) < 0.0:
				player.global_position = to
				return


## A party that arrives with the Vampire out never starts in the water.
static func settle(player: Player) -> void:
	if player.party == null or not stops(player.active_hero_id()) or not is_in(player):
		return
	put_out(player)
	var camera: Camera2D = player.get_node_or_null(^"Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()


## The way to [param to] round the water for a player who has the Vampire out;
## empty for anyone else.
static func dry_way(player: Player, to: Vector2) -> PackedVector2Array:
	var region: Region = Region.of(player)
	if region == null or not stops(player.active_hero_id()):
		return PackedVector2Array()
	var grid: GuideGrid = region.guide_grid(true)
	return grid.straighten(grid.route(player.global_position, to))


## The players in [param region] who have the Vampire out.
static func vampires(region: Region) -> Array[Player]:
	var out: Array[Player] = []
	if region != null:
		for p: Player in region.players():
			if p.party != null and stops(p.active_hero_id()):
				out.append(p)
	return out


## True when any player touches [param gate], open or shut.
static func someone_at(gate: RegionGate) -> bool:
	var mat: Rect2 = Rect2(gate.global_position - gate.size / 2.0, gate.size).grow(HERO_RADIUS)
	return Region.of(gate).players().any(
		func(p: Player) -> bool: return mat.has_point(p.global_position))


static func swap_line(player: Player) -> String:
	return SWAP_LINES.get(player.active_hero_id(), SWAP_LINES[&"gunslinger"])


## At the open ledge the Vampire says why not each time; the river is remarked
## on once in a game.
static func _tell(player: Player, region: Region) -> void:
	if player.has_modal() or player.speech_bubble.is_showing():
		return
	if _at_falls(region, player.global_position):
		if not player.falls_told:
			player.falls_told = true
			player.say(STOPPED_LINE, LINE_TIME)
		return
	if region.game_state == null or region.flag(RIVER_FLAG):
		return
	region.game_state.set_flag(RIVER_FLAG)
	player.say(RIVER_LINE, LINE_TIME + 1.0)


## By the falls while the ledge would let anyone else by.
static func _at_falls(region: Region, at: Vector2) -> bool:
	var falls: FallsCurtain = _falls(region)
	return falls != null and falls.ledge_open() and falls.alcove().grow(FALLS_NEAR).has_point(at)


## The direction out of the water at [param at].
static func _to_bank(region: Region, at: Vector2) -> Vector2:
	const E: float = 3.0
	var up := Vector2(
		depth(region, at + Vector2(E, 0)) - depth(region, at - Vector2(E, 0)),
		depth(region, at + Vector2(0, E)) - depth(region, at - Vector2(0, E)))
	return -up.normalized() if not up.is_zero_approx() else Vector2.ZERO


static func _river(region: Region) -> RiverArt:
	return region.get_node_or_null(^"Rivers") as RiverArt if region != null else null


static func _falls(region: Region) -> FallsCurtain:
	return region.get_node_or_null(^"FallsCurtain") as FallsCurtain if region != null else null
