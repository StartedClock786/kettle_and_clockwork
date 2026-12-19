class_name CapBeats
extends Node
## The in-world cap-legibility beats of one combat region (Slice 2 plan
## section 4.4). Listens to the region's [LootDirector]:
##
## - Kill-90 bark: the kill that makes the region's kill count reach
##   [member LootTuning.bark_kill] makes the credited player's active hero
##   say its [member HeroStats.bark_line] for [member LootTuning.speech_time]
##   seconds. Once per region per save (RegionState.bark_fired, saved at once).
## - First poop of the save: an "OVER QUOTA" [WorldStamp] slams onto where
##   the poop lands, for [member LootTuning.stamp_time] seconds. Once per save,
##   whichever region (flag first_poop_seen, saved at once). Slice 4: every
##   poop is counted ([member SaveData.poops_dropped], saved) and the first
##   makes Horace due at that region's next rest (*Over Quota*).
## - Poop quip: stepping into a poop makes the toucher's active hero say one
##   of its [member HeroStats.poop_quips] (picked by the loot RNG), at most
##   one every [member LootTuning.quip_interval] seconds per player.
##
## Time is injected through [method step] (the quip clock and the stamps);
## [member auto_step] lets play feed it from [method Node._process].

## A hero barked ([param player] is the rig that spoke).
signal barked(player: Player, line: String)
## A poop quip was said.
signal quipped(player: Player, line: String)
## The OVER QUOTA stamp went down.
signal stamped(stamp: WorldStamp)

var director: LootDirector = null
var game_state: Node = null
## The loot values; null = the director's (normally the live Tuning.loot).
var loot: LootTuning = null
var rules: CapRules = CapRules.new()
## False makes the quip clock and new stamps wait for [method step].
var auto_step: bool = true
## Seconds since this region was entered (the quip throttle's clock).
var clock: float = 0.0

var _stamps: Array[WorldStamp] = []


func _ready() -> void:
	var region: Region = Region.of(self)
	if director == null and region != null:
		director = region.loot_director()
	if game_state == null and region != null:
		game_state = region.game_state
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	if director != null:
		director.kill_recorded.connect(_on_kill_recorded)
		director.pickup_spawned.connect(_on_pickup_spawned)
		director.pickup_collected.connect(_on_pickup_collected)


func loot_tuning() -> LootTuning:
	if loot != null:
		return loot
	if director != null:
		return director.loot_tuning()
	return LootTuning.new()


## The OVER QUOTA stamps still on screen.
func stamps() -> Array[WorldStamp]:
	var out: Array[WorldStamp] = []
	for s: WorldStamp in _stamps:
		if is_instance_valid(s) and not s.done:
			out.append(s)
	return out


func step(delta: float) -> void:
	clock += delta
	for s: WorldStamp in stamps():
		s.step(delta)


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


# --- bark ---

func _on_kill_recorded(k: int, _drop: LootCurve.Drop, _material: bool) -> void:
	if game_state == null or director == null:
		return
	var state: RegionState = director.region_state()
	if state == null:
		return
	if not CapRules.bark_due(k, loot_tuning().bark_kill, state.bark_fired):
		return
	state.bark_fired = true
	game_state.save()
	var speaker: Player = director.last_killer
	if speaker == null or speaker.party == null:
		return
	var line: String = speaker.active_stats().bark_line
	speaker.say(line, loot_tuning().speech_time)
	barked.emit(speaker, line)


# --- first poop ---

func _on_pickup_spawned(pickup: Pickup) -> void:
	if pickup.kind != PickupRules.Kind.POOP or game_state == null:
		return
	# Slice 4: every poop is counted (Over Quota's invoice); the first also
	# makes Horace due at this region's next rest.
	var region: Region = Region.of(self)
	var region_id: StringName = region.region_id if region != null else &""
	if not bool(game_state.record_poop(region_id)):
		return
	var stamp: WorldStamp = WorldStamp.create(WorldStamp.OVER_QUOTA,
		pickup.origin + pickup.landing, loot_tuning().stamp_time)
	stamp.auto_step = false  # stepped by this node, on its clock
	_stamps.append(stamp)
	var parent: Node = Region.of(self)
	if parent == null:
		parent = get_parent()
	parent.add_child(stamp, true)
	stamp.global_position = pickup.origin + pickup.landing
	stamped.emit(stamp)


# --- poop quip ---

func _on_pickup_collected(pickup: Pickup, player: Player) -> void:
	if pickup.kind != PickupRules.Kind.POOP or player == null or player.party == null:
		return
	rules.quip_interval = loot_tuning().quip_interval
	if not rules.try_quip(player.player_index, clock):
		return
	var rng: RandomNumberGenerator = game_state.rng if game_state != null \
			else RandomNumberGenerator.new()
	var line: String = CapRules.pick_line(player.active_stats().poop_quips, rng)
	if line == "":
		return
	player.say(line, loot_tuning().speech_time)
	quipped.emit(player, line)
