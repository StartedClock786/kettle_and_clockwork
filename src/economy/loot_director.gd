class_name LootDirector
extends Node2D
## Turns kills into drops for one region. Slice 2 plan sections 4.2 and 4.3.
##
## Every enemy that enters the region is watched. When one with
## [member Enemy.counts_for_loot] dies, the region's kill count goes up by
## exactly 1, [method LootCurve.decide] picks the one primary drop from the
## region's Shard tally (luck smoothing), the tally goes up for a Shard, an
## independent roll may add a Gear Scrap, and the pickups hop out of the
## death position. Enemies that do not count (the Loot Runner, later bosses)
## change nothing here.
##
## A counted kill may also drop Brass Coins ([CoinRules], Slice 4.5 plan
## section 4.1), at the same odds for ever, also after the cap. They roll on
## GameState's own coin generator, so no other drop depends on them. Coins
## past the purse's limit stay on the ground until the next sweep.
##
## Collected pickups go into GameState's shared wallet (or heal the toucher)
## and flash the wallet on the toucher's screen only. [method sweep] puts
## every Shard, Core and material still on the ground into the wallet (rest,
## wipe, leaving the region, quitting), so dropped loot is never lost.
##
## [member game_state] and [member loot] default to the autoloads; tests
## inject their own. The loot RNG is GameState's (plan section 3, rule 5).

## A counted kill was recorded: its kill number, primary drop and whether a
## Gear Scrap dropped too. [member last_killer] holds the player credited
## with it while this is emitted ([CapBeats] barks from that player).
signal kill_recorded(k: int, drop: LootCurve.Drop, material: bool)
## A counted enemy died and its kill was recorded as kill number [param k],
## credited to [param killer] (null = nobody; Slice 4: [MilitiaWatch] reads
## it for *Kill #34*). Emitted after [signal kill_recorded].
signal enemy_counted(enemy: Enemy, k: int, killer: Player)
## A pickup was put on the ground.
signal pickup_spawned(pickup: Pickup)
## A pickup was taken by [param player].
signal pickup_collected(pickup: Pickup, player: Player)

## Spread between two drops of one kill.
const GOLDEN_ANGLE: float = 2.399963

## Region id in the save. Empty = the id of the [Region] this is in.
@export var region_id: StringName = &""

var game_state: Node = null
## The loot values; null = the live [code]Tuning.loot[/code].
var loot: LootTuning = null
## The economy values; null = the live [code]Tuning.economy[/code].
var economy: EconomyTuning = null
var curve: LootCurve = LootCurve.new()
var rules: PickupRules = PickupRules.new()
var coin_rules: CoinRules = CoinRules.new()
## False makes new pickups wait for [method step] (tests drive time).
var auto_step: bool = true

## The player credited with the kill being recorded (the one whose attack
## landed last, else the nearest player), or null. Set before
## [signal kill_recorded] is emitted.
var last_killer: Player = null

var _region: Region = null


func _ready() -> void:
	y_sort_enabled = true
	_region = Region.of(self)
	if region_id == &"" and _region != null:
		region_id = _region.region_id
	if game_state == null and _region != null:
		game_state = _region.game_state
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	_refresh_tuning()
	get_tree().node_added.connect(_on_node_added)
	var root: Node = _watch_root()
	if root != null:
		_watch_tree(root)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _notification(what: int) -> void:
	# Quitting saves (GameState) before this sweep runs, so save again. The
	# close request reaches this node through the tree's propagation, while
	# its children are locked, so the pickups are not detached here.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if sweep(false) and game_state != null:
			game_state.save()


## The live loot values.
func loot_tuning() -> LootTuning:
	if loot != null:
		return loot
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	return tuning.get(&"loot") as LootTuning if tuning != null else LootTuning.new()


## The live economy values.
func economy_tuning() -> EconomyTuning:
	if economy != null:
		return economy
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	return tuning.get(&"economy") as EconomyTuning if tuning != null else EconomyTuning.new()


## The region's saved state (kill count, Shard tally).
func region_state() -> RegionState:
	return game_state.region(region_id) if game_state != null else null


## Starts watching [param enemy] for its death (safe to call twice).
func watch(enemy: Enemy) -> void:
	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)


# --- kills ---

## Records a kill of a counted enemy at [param at] and drops its loot.
## [param killer] is the player credited (null = the nearest player).
## [param coin_size] is what its enemy pays in Brass Coins.
## Returns the kill number, or 0 if nothing was recorded.
func record_kill(at: Vector2, killer: Player = null,
		coin_size: CoinRules.Size = CoinRules.Size.SMALL) -> int:
	var state: RegionState = region_state()
	if state == null:
		return 0
	_refresh_tuning()
	var k: int = state.record_kill()
	var drop: LootCurve.Drop = curve.decide(k, state.shards_dropped, game_state.rng)
	if drop == LootCurve.Drop.SHARD:
		state.record_shard_drop()
	var material: bool = curve.material_roll(k, game_state.rng)
	var angle: float = GOLDEN_ANGLE * k
	spawn(_kind_of(drop), at, Vector2.from_angle(angle) * rules.hop_distance)
	if material:
		spawn(PickupRules.Kind.BRASS_SCRAP, at,
			Vector2.from_angle(angle + PI) * rules.hop_distance)
	var coins: int = coin_rules.roll(coin_size, game_state.coin_rng)
	if coins > 0:
		spawn_coins(coins, at, Vector2.from_angle(angle + PI / 2.0) * rules.hop_distance)
	last_killer = killer if killer != null else nearest_player(at)
	kill_recorded.emit(k, drop, material)
	return k


static func _kind_of(drop: LootCurve.Drop) -> PickupRules.Kind:
	match drop:
		LootCurve.Drop.SHARD:
			return PickupRules.Kind.SHARD
		LootCurve.Drop.POOP:
			return PickupRules.Kind.POOP
		_:
			return PickupRules.Kind.HEALTH


# --- pickups ---

## Puts a pickup of [param kind] on the ground at [param at] (global),
## landing at [param at] + [param landing]. Also used by the Loot Runner's
## Core (chunk 8).
func spawn(kind: PickupRules.Kind, at: Vector2, landing: Vector2 = Vector2.ZERO) -> Pickup:
	return _put(Pickup.create(kind, at, landing, rules))


## Puts one coin pickup worth [param amount] on the ground (see
## [method spawn]).
func spawn_coins(amount: int, at: Vector2, landing: Vector2 = Vector2.ZERO) -> Pickup:
	var pickup: Pickup = Pickup.create(PickupRules.Kind.COIN, at, landing, rules)
	pickup.amount = amount
	pickup.coin_room = _coin_room
	pickup.partly_collected.connect(_on_coins_partly_collected)
	pickup.refused.connect(_on_coins_refused)
	return _put(pickup)


func _put(pickup: Pickup) -> Pickup:
	pickup.auto_step = auto_step
	pickup.collected.connect(_on_pickup_collected)
	add_child(pickup, true)
	pickup.global_position = pickup.origin
	pickup_spawned.emit(pickup)
	return pickup


## Every pickup still on the ground.
func pickups() -> Array[Pickup]:
	var out: Array[Pickup] = []
	for child: Node in get_children():
		var p: Pickup = child as Pickup
		if p != null and not p.done:
			out.append(p)
	return out


## The player rig nearest to [param at] (global), or null if there is none.
func nearest_player(at: Vector2) -> Player:
	var best: Player = null
	var best_d: float = INF
	for p: Player in _players():
		var d: float = p.global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best


## Ticks every pickup (for tests with [member auto_step] off).
func step(delta: float) -> void:
	for p: Pickup in pickups():
		p.step(delta)


## Puts every Shard, Core, material and coin on the ground into the wallet and
## clears the ground (Health, Poop and coins past the purse's limit just go).
## Returns true if the wallet changed. Rest, wipe, leaving the region and quitting call this.
## [param detach] false (quitting) frees the pickups without detaching them
## first (see [method Pickup.remove]).
func sweep(detach: bool = true) -> bool:
	var changed: bool = false
	var purse_full: bool = false
	for p: Pickup in pickups():
		if p.kind == PickupRules.Kind.COIN and game_state != null:
			var taken: int = game_state.add_coins(p.amount)
			changed = changed or taken > 0
			purse_full = purse_full or taken < p.amount
		elif p.is_valuable() and game_state != null:
			_credit(p)
			changed = true
		p.remove(detach)
	if (changed or purse_full) and _region != null:
		for player: Player in _region.players():
			player.flash_wallet(game_state.wallet(), purse_full)
	return changed


func _on_pickup_collected(pickup: Pickup, player: Player) -> void:
	if pickup.kind == PickupRules.Kind.HEALTH:
		player.heal_active_fraction(rules.health_heal_percent)
	elif pickup.is_valuable() and game_state != null:
		_credit(pickup)
		player.flash_wallet(game_state.wallet())
	pickup_collected.emit(pickup, player)


func _on_coins_partly_collected(_pickup: Pickup, player: Player, taken: int) -> void:
	game_state.add_coins(taken)
	player.flash_wallet(game_state.wallet(), true)


func _on_coins_refused(_pickup: Pickup, player: Player) -> void:
	player.flash_wallet(game_state.wallet(), true)


## The coins the purse still takes, at its live limit.
func _coin_room() -> int:
	game_state.refresh_purse()
	return game_state.wallet().coin_room()


func _credit(pickup: Pickup) -> void:
	match pickup.kind:
		PickupRules.Kind.COIN:
			game_state.add_coins(pickup.amount)
		PickupRules.Kind.SHARD:
			game_state.add_shards(1)
		PickupRules.Kind.CORE:
			game_state.add_cores(1)
		PickupRules.Kind.BRASS_SCRAP:
			game_state.add_material(Wallet.BRASS_SCRAP, 1)


# --- internals ---

func _refresh_tuning() -> void:
	var l: LootTuning = loot_tuning()
	l.apply_to(curve)
	l.apply_pickups_to(rules)
	economy_tuning().apply_to_coins(coin_rules)


func _watch_root() -> Node:
	return _region if _region != null else get_parent()


func _watch_tree(node: Node) -> void:
	for child: Node in node.get_children():
		_on_node_added(child)
		_watch_tree(child)


func _on_node_added(node: Node) -> void:
	var enemy: Enemy = node as Enemy
	if enemy == null:
		return
	var root: Node = _watch_root()
	if root != null and root != enemy and not root.is_ancestor_of(enemy):
		return
	watch(enemy)


func _on_enemy_died(enemy: Enemy) -> void:
	if not PropRules.counts(enemy.quest_enemy, enemy.counts_for_loot):
		return
	var killer: Player = _killer_of(enemy)
	var size: CoinRules.Size = CoinRules.size_of(enemy.enemy_id,
		enemy.garlic == GarlicRules.Kind.CENSER)
	var k: int = record_kill(enemy.global_position, killer, size)
	if k > 0:
		enemy_counted.emit(enemy, k, killer)


## The player whose attack landed last on [param enemy] (a hitbox's source
## is the player rig), or null.
func _killer_of(enemy: Enemy) -> Player:
	var source: Node = enemy.last_hit_source
	if source == null or not is_instance_valid(source):
		return null
	return source as Player


func _players() -> Array[Player]:
	if _region != null:
		return _region.players()
	var out: Array[Player] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			if node is Player:
				out.append(node as Player)
	return out
