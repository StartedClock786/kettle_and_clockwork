class_name Pickup
extends Area2D
## One dropped pickup: Shard, Core, Gear Scrap, Health, Poop or Brass Coins.
## Slice 2 plan section 4.3. On layer [code]pickups[/code], masking [code]players[/code].
##
## It hops out of the kill (0.2 s), then the nearest player within the
## magnet radius pulls it in; within the collect radius that player takes
## it and it emits [signal collected] (the [LootDirector] applies the
## effect). Health is never pulled toward or taken by a player whose active
## hero is at full HP. Poop is not pulled: you walk onto it. Health and Poop
## despawn on their timers (Health blinks first); Shards, Cores and
## materials never do. All rules are in the pure [PickupRules]; time is
## injected through [method step].
##
## Brass Coins (Slice 4.5 plan section 4.1) carry an [member amount] and are
## the one kind the wallet can be too full for: a purse with room for a part
## takes that part ([signal partly_collected]), and a full purse neither pulls
## nor takes them. Stepping onto coins that do not fit emits [signal refused]
## once per visit.

## A player took this pickup. It is already being freed.
signal collected(pickup: Pickup, player: Player)
## The pickup's timer ran out. It is already being freed.
signal expired(pickup: Pickup)
## The purse had room for only [param taken] of these coins. The rest stays
## on the ground ([member amount] is already lowered).
signal partly_collected(pickup: Pickup, player: Player, taken: int)
## A player stepped onto coins while the purse was full.
signal refused(pickup: Pickup, player: Player)

const COLLISION_RADIUS: float = 8.0

var kind: PickupRules.Kind = PickupRules.Kind.SHARD
var rules: PickupRules = PickupRules.new()
## How many coins this is worth (coins only; everything else is one item).
var amount: int = 1
## Returns how many coins the purse still takes. Unset = no limit. The
## [LootDirector] sets it on coins.
var coin_room: Callable = Callable()
## Where it dropped (the kill's position) and where it lands, relative.
var origin: Vector2 = Vector2.ZERO
var landing: Vector2 = Vector2.ZERO
## Seconds since it dropped.
var age: float = 0.0
## The player pulling it this tick, or null.
var pulled_by: Player = null
## True once taken, expired or swept: it does nothing more.
var done: bool = false
## True once the hop is over (from then on only the magnet moves it).
var landed: bool = false
## False lets a test drive [method step] alone.
var auto_step: bool = true

## Players standing on coins they were already told do not fit.
var _told_full: Array[Player] = []
var _drawn_visible: bool = true
var _drawn_lift: float = 0.0


## A pickup of [param p_kind] dropped at [param at] (global) that will land at
## [param at] + [param p_landing]. Add it to the tree afterwards.
static func create(p_kind: PickupRules.Kind, at: Vector2, p_landing: Vector2,
		p_rules: PickupRules) -> Pickup:
	var p := Pickup.new()
	p.kind = p_kind
	p.origin = at
	p.landing = p_landing
	p.rules = p_rules
	p.position = at
	p.name = PickupRules.kind_name(p_kind).replace(" ", "")
	return p


func _init() -> void:
	collision_layer = CollisionLayers.PICKUPS
	collision_mask = CollisionLayers.PLAYERS
	# Kills happen inside physics callbacks; switching monitoring on there
	# is refused, so it starts off and goes on deferred (rules use
	# distances, not overlaps, either way).
	monitoring = false
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = COLLISION_RADIUS
	shape.shape = circle
	add_child(shape)


func _ready() -> void:
	add_to_group(&"pickups")
	set_deferred(&"monitorable", true)
	set_physics_process(auto_step)


func _physics_process(delta: float) -> void:
	step(delta)


func is_valuable() -> bool:
	return PickupRules.is_valuable(kind)


## One tick: hop, then despawn timer, magnet and collecting.
func step(delta: float) -> void:
	if done:
		return
	age += delta
	if rules.is_expired(kind, age):
		_finish()
		expired.emit(self)
		return
	if rules.is_hopping(age):
		global_position = rules.hop_position(origin, landing, age)
		_redraw_if_changed()
		return
	if not landed:
		# The hop has just ended: settle on the landing spot once.
		global_position = rules.hop_position(origin, landing, age)
		landed = true
	var players: Array[Player] = _players()
	var room: int = _room()
	if room > 0:
		_told_full.clear()
	var positions: Array[Vector2] = []
	var eligible: Array[bool] = []
	for p: Player in players:
		positions.append(p.global_position)
		eligible.append(room > 0 and p.can_take_pickup(kind))
	var puller: int = rules.magnet_target(kind, global_position, positions, eligible)
	pulled_by = players[puller] if puller >= 0 else null
	if pulled_by != null:
		global_position = rules.pull(global_position, pulled_by.global_position, delta)
	var taker: int = rules.collector(global_position, positions, eligible)
	if taker >= 0 and room < amount:
		amount -= room
		_told_full.append(players[taker])
		partly_collected.emit(self, players[taker], room)
	elif taker >= 0:
		_finish()
		collected.emit(self, players[taker])
		return
	elif room <= 0:
		_refuse(players)
	_redraw_if_changed()


## How much of this pickup the wallet takes now: all of it, but for coins.
func _room() -> int:
	if kind != PickupRules.Kind.COIN or not coin_room.is_valid():
		return amount
	return maxi(int(coin_room.call()), 0)


## The purse is full: tells every player who has just stepped onto the coins,
## and forgets those who stepped off.
func _refuse(players: Array[Player]) -> void:
	for p: Player in players:
		var on_it: bool = global_position.distance_to(p.global_position) <= rules.collect_radius
		if not on_it:
			_told_full.erase(p)
		elif not _told_full.has(p):
			_told_full.append(p)
			refused.emit(self, p)


## Takes it off the ground without any effect (a sweep or a scene reset).
## [param detach] false leaves it under its parent until it is freed at the
## end of the frame: the quit sweep runs while the engine is passing the
## close request down the tree, when the parent cannot drop children.
func remove(detach: bool = true) -> void:
	_finish(detach)


func _finish(detach: bool = true) -> void:
	done = true
	pulled_by = null
	if detach and is_inside_tree():
		get_parent().remove_child(self)
	queue_free()


func _players() -> Array[Player]:
	var out: Array[Player] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and p.party != null:
			out.append(p)
	return out


func _redraw_if_changed() -> void:
	var vis: bool = rules.blink_visible(kind, age)
	var lift: float = rules.hop_lift(age)
	if vis != _drawn_visible or not is_equal_approx(lift, _drawn_lift):
		queue_redraw()


# --- placeholder drawing (section 4.3 table) ---

func _draw() -> void:
	_drawn_visible = rules.blink_visible(kind, age)
	_drawn_lift = rules.hop_lift(age)
	draw_circle(Vector2(0, 3), 5.0, Color(0, 0, 0, 0.3))
	if not _drawn_visible:
		return
	var up := Vector2(0, -_drawn_lift)
	match kind:
		PickupRules.Kind.SHARD:
			draw_colored_polygon(PackedVector2Array([up + Vector2(0, -7), up + Vector2(5, 0),
				up + Vector2(0, 7), up + Vector2(-5, 0)]), Color(0.3, 0.95, 1.0))
		PickupRules.Kind.CORE:
			draw_circle(up, 10.0, Color(0.95, 0.75, 0.2))
			for i: int in 8:
				var a: float = TAU * float(i) / 8.0
				draw_line(up + Vector2(cos(a), sin(a)) * 8.0, up + Vector2(cos(a), sin(a)) * 13.0,
					Color(0.95, 0.75, 0.2), 3.0)
			draw_circle(up, 4.0, Color(0.55, 0.4, 0.1))
		PickupRules.Kind.BRASS_SCRAP:
			draw_rect(Rect2(up + Vector2(-2, -7), Vector2(4, 12)), Color(0.75, 0.5, 0.2))
			draw_rect(Rect2(up + Vector2(-5, -8), Vector2(10, 4)), Color(0.8, 0.55, 0.25))
		PickupRules.Kind.COIN:
			# A gold disc with a square hole.
			draw_circle(up, 6.0, Color(0.6, 0.42, 0.1))
			draw_circle(up, 5.0, Color(1.0, 0.82, 0.25))
			draw_rect(Rect2(up + Vector2(-1.5, -1.5), Vector2(3, 3)), Color(0.25, 0.17, 0.05))
		PickupRules.Kind.HEALTH:
			draw_rect(Rect2(up + Vector2(-7, -7), Vector2(14, 14)), Color.WHITE)
			draw_rect(Rect2(up + Vector2(-2, -6), Vector2(4, 12)), Color(0.85, 0.1, 0.1))
			draw_rect(Rect2(up + Vector2(-6, -2), Vector2(12, 4)), Color(0.85, 0.1, 0.1))
		PickupRules.Kind.POOP:
			var brown := Color(0.42, 0.26, 0.12)
			draw_circle(up + Vector2(0, 2), 7.0, brown)
			draw_circle(up + Vector2(0, -3), 5.0, brown.lightened(0.1))
			draw_circle(up + Vector2(0, -7), 3.0, brown.lightened(0.2))
			for x: float in [-4.0, 0.0, 4.0]:
				draw_line(up + Vector2(x, -12), up + Vector2(x + 1.5, -17), Color(0.8, 0.8, 0.8, 0.6), 1.0)
