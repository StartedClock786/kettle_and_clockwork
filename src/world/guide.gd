class_name Guide
extends RefCounted
## What one press of G finds (Slice 5.5 plan sections 4.3 and 4.4): it asks
## [GuideRules] where the followed quest leads, looks up the people and doors
## where they stand now, and takes the nearest by the real way on foot
## ([GuideGrid]). [method Player.ask_guide] shows the result. It only reads:
## nothing in the quests or in play changes.

const CARRIAGE: String = "Carriage: %s"
## Nodes that stand for goals which are nobody to talk to (the scaffold, the
## lamps, a soldier to be chased by). Their [code]guide_place(id)[/code]
## returns the [Node2D] to go to now, or null when [code]id[/code] is not
## theirs or there is nothing to do there.
const PLACES: StringName = &"guide_places"


## The answer to one press.
class Lead:
	var quest: StringName = &""
	## The step, and under it why it leads to camp, what to say on arrival, or
	## the carriage.
	var text: String = ""
	## The ribbon, from the hero; empty when there is none.
	var ribbon: PackedVector2Array = PackedVector2Array()
	## Where the puff of steam rises instead of a ribbon ([member near]).
	var puff: Vector2 = Vector2.ZERO
	var near: bool = false
	## The whole way on foot, in px; below 0 without a way.
	var length: float = -1.0
	## How long finding it took, in ms (F2).
	var msec: float = 0.0


## Somewhere the route may end.
class Spot:
	var at: Vector2
	## An AREA goal's district: the route stops at its edge.
	var area: District = null
	var stage: QuestStageDef = null
	## The way from the hero, filled in by [method Guide._nearest].
	var way: PackedVector2Array
	var length: float = 0.0

	func _init(p_at: Vector2, p_stage: QuestStageDef = null, p_area: District = null) -> void:
		at = p_at
		stage = p_stage
		area = p_area


## Where the followed quest leads [param player] now. Null when no quest is
## followed.
static func lead(player: Player, rules: QuestRules) -> Lead:
	var began: int = Time.get_ticks_usec()
	var stage: QuestStageDef = rules.current_stage(rules.followed())
	if stage == null:
		return null
	var out := Lead.new()
	out.quest = rules.followed()
	var lines: PackedStringArray = [stage.short_text]
	var region: Region = Region.of(player)
	if region != null:
		_find(out, lines, player, region, rules)
	out.text = "\n".join(lines)
	out.msec = float(Time.get_ticks_usec() - began) / 1000.0
	return out


static func _find(out: Lead, lines: PackedStringArray, player: Player, region: Region,
		rules: QuestRules) -> void:
	var from: Vector2 = player.global_position
	var here: District = region.district_at(from)
	# The Vampire is led round the rivers.
	var dry: bool = RunningWater.stops(player.active_hero_id())
	var answer: GuideRules.Answer = GuideRules.answer(rules, player.party_ids(),
			region.region_id, here.district_id if here != null else &"")
	if answer.text != "":
		lines.append(answer.text)
	var spot: Spot = null
	match answer.kind:
		GuideRules.Kind.GOAL:
			spot = _nearest(region, from, _goals(region, answer.targets), dry)
		GuideRules.Kind.DOOR:
			# A kettle before the camp gate; the gate only where no kettle can
			# be reached.
			spot = _nearest(region, from, _doors(region, answer.doors, true), dry)
			if spot == null:
				spot = _nearest(region, from, _doors(region, answer.doors, false), dry)
		GuideRules.Kind.BONFIRE:
			var fires: Array[Spot] = []
			for fire: Campfire in region.campfires():
				fires.append(Spot.new(fire.global_position))
			spot = _nearest(region, from, fires, dry)
	if spot == null:
		return
	out.length = spot.length
	out.near = spot.length < Tuning.guide.near_distance
	if out.near:
		out.puff = spot.way[spot.way.size() - 1]
		if spot.stage != null and spot.area == null \
				and spot.stage.guide_mode == QuestStageDef.GuideMode.PLACE:
			lines.append(GuideRules.arrival_text(spot.stage))
	else:
		out.ribbon = region.guide_grid(dry).straighten(
				GuideGrid.cut(spot.way, Tuning.guide.trail_length))
	if not answer.doors.has(WorldMap.CAMP) and spot.length > Tuning.guide.carriage_hint_distance:
		var stop: CarriageStop = _stop_near(region, spot.at)
		if stop != null:
			lines.append(CARRIAGE % stop.display_name())


## The person or thing with [param id] in [param region] that is there now, or
## null.
static func find_goal(region: Region, id: StringName) -> Node2D:
	return find_goals(region, [id] as Array[StringName]).get(id) as Node2D


## [method find_goal] for several ids at once (id -> node; an id that is not
## there now is left out): the region is searched once, however many there are.
static func find_goals(region: Region, ids: Array[StringName]) -> Dictionary:
	var out: Dictionary = {}
	var left: Array[StringName] = []
	for id: StringName in ids:
		if id == &"" or left.has(id):
			continue
		var place: Node2D = _place(region, id)
		if place != null:
			out[id] = place
		else:
			left.append(id)
	if left.is_empty():
		return out
	for node: Node in region.find_children("*", "Area2D", true, false):
		var id: StringName = &""
		if node is Talkable:
			# Whoever has left (Ivy) is no longer one to talk to.
			if node.is_in_group(&"interactables"):
				id = (node as Talkable).npc_id
		elif node is QuestArea:
			id = (node as QuestArea).area_id
		elif node is QuestProp:
			id = (node as QuestProp).item_id
		if left.has(id) and not out.has(id) and _is_there(node as Node2D):
			out[id] = node
	for id: StringName in left:
		if not out.has(id):
			var c: EncounterCluster = region.cluster(id)
			if c != null:
				out[id] = c
	return out


## What one of the [constant PLACES] in [param region] has for [param id] now,
## or null.
static func _place(region: Region, id: StringName) -> Node2D:
	for node: Node in region.get_tree().get_nodes_in_group(PLACES):
		if not region.is_ancestor_of(node):
			continue
		var found: Node2D = node.call(&"guide_place", id) as Node2D
		if found != null and _is_there(found):
			return found
	return null


## Where to stand for [param node]: its [code]guide_point()[/code] when it has
## one (the man behind the falls is met in front of them), else where it is.
static func point_of(node: Node2D) -> Vector2:
	if node.has_method(&"guide_point"):
		return node.call(&"guide_point") as Vector2
	return node.global_position


static func _goals(region: Region, targets: Array[GuideRules.Target]) -> Array[Spot]:
	var out: Array[Spot] = []
	var ids: Array[StringName] = []
	for t: GuideRules.Target in targets:
		if t.stage.guide_mode != QuestStageDef.GuideMode.AREA:
			ids.append(t.goal.node)
	var found: Dictionary = find_goals(region, ids)
	for t: GuideRules.Target in targets:
		if t.stage.guide_mode == QuestStageDef.GuideMode.AREA:
			for d: District in region.districts():
				if d.district_id == t.goal.district:
					out.append(Spot.new(_middle_of(region, d), t.stage, d))
			continue
		var node: Node2D = found.get(t.goal.node) as Node2D
		if node != null:
			out.append(Spot.new(point_of(node), t.stage))
	return out


## The open doors to one of [param scenes]. In camp every way out counts, as
## they all lead back to where the party came in. [param kettles]: where one
## leads to camp or out of it, only the kettles.
static func _doors(region: Region, scenes: Array[StringName], kettles: bool) -> Array[Spot]:
	var out: Array[Spot] = []
	var in_camp: bool = region.region_id == WorldMap.CAMP
	for node: Node in region.find_children("*", "Area2D", true, false):
		var gate: RegionGate = node as RegionGate
		if gate == null or not gate.monitoring or not _is_there(gate) \
				or not (in_camp or scenes.has(gate.target_scene)):
			continue
		if kettles and (in_camp or gate.target_scene == WorldMap.CAMP) and not gate is CampDoor:
			continue
		out.append(Spot.new(gate.global_position))
	return out


## The one of [param spots] with the shortest way there, or null. A way is
## never shorter than the straight line, so most are never looked for.
static func _nearest(region: Region, from: Vector2, spots: Array[Spot],
		dry: bool = false) -> Spot:
	if spots.is_empty():
		return null
	var grid: GuideGrid = region.guide_grid(dry)
	spots.sort_custom(func(a: Spot, b: Spot) -> bool:
		return _straight(from, a) < _straight(from, b))
	var best: Spot = null
	for s: Spot in spots:
		if best != null and _straight(from, s) >= best.length:
			break
		s.way = grid.route(from, s.at)
		if s.area != null:
			s.way = _to_edge(s.way, s.area)
		if s.way.is_empty():
			continue
		s.length = GuideGrid.length_of(s.way)
		if best == null or s.length < best.length:
			best = s
	return best


static func _straight(from: Vector2, s: Spot) -> float:
	if s.area == null:
		return from.distance_to(s.at)
	var r: Rect2 = s.area.world_rect()
	return from.distance_to(from.clamp(r.position, r.end))


## [param way] up to where it enters [param area].
static func _to_edge(way: PackedVector2Array, area: District) -> PackedVector2Array:
	for i: int in way.size():
		if area.contains(way[i]):
			return way.slice(0, i + 1)
	return way


## A place in [param d] a route can go to: its carriage stop, else the open
## tile nearest to its middle.
static func _middle_of(region: Region, d: District) -> Vector2:
	var stop: CarriageStop = _stop_in(region, d)
	if stop != null:
		# Where its travellers arrive: the carriage itself is solid.
		var arrival: SpawnMarker = stop.spawn_marker()
		return arrival.global_position if arrival != null else stop.global_position
	var grid: GuideGrid = region.guide_grid()
	var middle: Vector2i = grid.cell_of(d.world_rect().get_center())
	for ring: int in maxi(region.cols, region.rows):
		for y: int in range(middle.y - ring, middle.y + ring + 1):
			var edge: bool = absi(y - middle.y) == ring
			for x: int in range(middle.x - ring, middle.x + ring + 1, 1 if edge else maxi(ring * 2, 1)):
				var at: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * Region.TILE
				if d.contains(at) and grid.is_open(Vector2i(x, y)):
					return at
	return d.world_rect().get_center()


## The unlocked carriage stop in the district [param at] is in, or null.
static func _stop_near(region: Region, at: Vector2) -> CarriageStop:
	var d: District = region.district_at(at)
	var stop: CarriageStop = _stop_in(region, d) if d != null else null
	return stop if stop != null and stop.is_unlocked() else null


static func _stop_in(region: Region, d: District) -> CarriageStop:
	for s: CarriageStop in region.carriage_stops():
		if d.contains(s.global_position):
			return s
	return null


## Shown and running (a [PhaseOnly] that is away is neither).
static func _is_there(node: Node2D) -> bool:
	return node.is_visible_in_tree() and node.can_process()
