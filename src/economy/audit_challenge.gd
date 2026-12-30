class_name AuditChallenge
extends Node2D
## A mini challenge on one encounter cluster, and the Audit Notice post that
## stands at the cluster's edge (Slice 2 plan section 4.5).
##
## - The notice: when a player comes within [member LootTuning.notice_radius]
##   (320 px) of the nearest living member of the cluster and the challenge
##   is not completed, failed or running, the notice card shows for
##   [member LootTuning.notice_time] seconds at the top centre of that
##   player's screen; any other player gets a small marker. It shows again
##   only after every player has been more than
##   [member LootTuning.notice_rearm_radius] (400 px) from every living
##   member and someone comes back ([NoticeLatch]).
## - Aggro starts the challenge ([ChallengeRules]); a TIME_LIMIT countdown
##   shows small under the notice area on every screen while it runs.
## - Success: an APPROVED stamp slams onto the post, the post keeps
##   "APPROVED" for good, and [member LootTuning.challenge_shards] Shards plus
##   1 Wax Seal are paid once per save ([method GameState.complete_challenge]).
## - Failure (time out, wrong hero, damage, wipe, leaving the region): a VOID
##   stamp, nothing paid; the post shows "VOID" until a rest in the region
##   re-arms it.
##
## The challenge's data is the [ChallengeDef] named by [member challenge_id]
## (from [code]Tuning.challenges[/code]); the cluster is the region's cluster
## with the def's [member ChallengeDef.cluster_name]. Time is injected
## through [method step]; [member auto_step] lets play feed it from
## [method Node._physics_process].

## The notice showed, triggered by [param player].
signal notice_shown(player: Player)
## The challenge was won (and paid, the first time ever).
signal challenge_succeeded(challenge: AuditChallenge)
## The challenge was lost.
signal challenge_failed(challenge: AuditChallenge)
## An APPROVED or VOID stamp went down.
signal stamped(stamp: WorldStamp)

const APPROVED: String = "APPROVED"
const VOID: String = "VOID"
const POST_HEIGHT: float = 34.0
const SIGN_SIZE := Vector2(30, 22)
const COLOR_WOOD := Color(0.45, 0.3, 0.18)
const COLOR_PAPER := Color(0.93, 0.89, 0.76)
const MARK_FONT_SIZE: int = 8
const ART: StringName = &"notice_post"
## The middle of the painted paper, over the ground.
const PAPER_HEIGHT: float = 44.0

@export var challenge_id: StringName = &""

var def: ChallengeDef = null
var rules: ChallengeRules = null
var latch: NoticeLatch = NoticeLatch.new()
var cluster: EncounterCluster = null
var game_state: Node = null
## The loot values; null = the region's LootDirector's (normally the live
## Tuning.loot).
var loot: LootTuning = null
## False makes the notice, the timer and the stamps wait for [method step].
var auto_step: bool = true

var _region: Region = null
var _players: Array[Player] = []
var _stamps: Array[WorldStamp] = []
var _countdown_up: bool = false


func _ready() -> void:
	add_to_group(&"audit_challenges")
	ArtProp.standing(self, ART)
	_region = Region.of(self)
	if game_state == null and _region != null:
		game_state = _region.game_state
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	if def == null:
		def = Tuning.challenge(challenge_id)
	if def == null:
		push_error("AuditChallenge: no ChallengeDef '%s'." % challenge_id)
		return
	rules = def.to_rules()
	rules.state_changed.connect(_on_state_changed)
	rules.succeeded.connect(_on_succeeded)
	rules.failed.connect(_on_failed)
	if _region != null:
		cluster = _region.cluster(def.cluster_name)
	if cluster != null and cluster.is_patrol():
		# Patrol groups carry no Audit Notices (Slice 3 section 4.6).
		push_error("AuditChallenge '%s': cluster '%s' is a patrol." % [challenge_id, def.cluster_name])
		cluster = null
		rules = null
		return
	if cluster == null:
		push_error("AuditChallenge '%s': no cluster '%s'." % [challenge_id, def.cluster_name])
	else:
		cluster.cluster_aggroed.connect(_on_cluster_aggroed.unbind(1))
		cluster.cluster_cleared.connect(_on_cluster_cleared.unbind(1))
		cluster.cluster_slept.connect(_on_cluster_slept.unbind(1))
	restore()


## Takes the saved and session state: completed (saved) or failed since the
## last rest (session).
func restore() -> void:
	if rules == null or game_state == null:
		return
	if game_state.is_challenge_completed(def.region_id, def.challenge_id):
		rules.mark_completed()
	elif game_state.is_challenge_failed(def.challenge_id):
		rules.mark_failed()
	queue_redraw()


## Connects the players' wipe, swap and damage signals (the Region calls
## this once its rigs exist). Safe to call again.
func wire_players(players: Array[Player]) -> void:
	for p: Player in players:
		if _players.has(p):
			continue
		_players.append(p)
		p.wiped.connect(_on_player_wiped)
		p.swapped.connect(_on_player_swapped.unbind(1))
		p.hurt.connect(_on_player_hurt)


func loot_tuning() -> LootTuning:
	if loot != null:
		return loot
	if _region != null and _region.loot_director() != null:
		return _region.loot_director().loot_tuning()
	return Tuning.loot


func state() -> ChallengeRules.State:
	return rules.state if rules != null else ChallengeRules.State.IDLE


func is_completed() -> bool:
	return rules != null and rules.state == ChallengeRules.State.SUCCEEDED


func is_failed() -> bool:
	return rules != null and rules.state == ChallengeRules.State.FAILED


## The APPROVED / VOID stamps still on screen.
func stamps() -> Array[WorldStamp]:
	var out: Array[WorldStamp] = []
	for s: WorldStamp in _stamps:
		if is_instance_valid(s) and not s.done:
			out.append(s)
	return out


## What the post shows: "APPROVED" once completed, "VOID" while failed,
## else "".
func post_mark() -> String:
	if is_completed():
		return APPROVED
	if is_failed():
		return VOID
	return ""


func step(delta: float) -> void:
	if rules == null:
		return
	var tuning: LootTuning = loot_tuning()
	latch.show_radius = tuning.notice_radius
	latch.rearm_radius = tuning.notice_rearm_radius
	if not rules.is_running():
		rules.seconds = def.seconds  # live tuning, read until the clock starts
	_check_notice()
	if rules.is_running():
		rules.tick(delta)
		rules.observe_heroes(active_heroes())
	_update_countdown()
	for s: WorldStamp in stamps():
		s.step(delta)


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


## The active hero of every player with a party.
func active_heroes() -> Array[StringName]:
	var out: Array[StringName] = []
	for p: Player in _live_players():
		if p.party != null:
			out.append(p.active_hero_id())
	return out


## The Region calls this before the party leaves: a running challenge is
## abandoned and fails.
func abandon() -> void:
	if rules != null:
		rules.on_abandon()


## The Region calls this after a rest here: a failed (or unfinished)
## challenge is armed again; a completed one stays completed.
func after_rest() -> void:
	if rules == null:
		return
	rules.reset()
	latch.reset()
	_update_countdown()
	queue_redraw()


# --- notice ---

func _check_notice() -> void:
	var players: Array[Player] = _live_players()
	var distances: Array[float] = []
	for p: Player in players:
		distances.append(cluster.distance_to_nearest_member(p.global_position) \
				if cluster != null else INF)
	var who: int = latch.update(distances, rules.notice_allowed())
	if who >= 0:
		_show_notice(players[who])


func _show_notice(trigger: Player) -> void:
	rules.arm()
	var seconds: float = loot_tuning().notice_time
	for p: Player in _live_players():
		if p.notice_card == null:
			continue
		if p == trigger:
			p.notice_card.show_card(def.notice_text, seconds)
		else:
			p.notice_card.show_marker(seconds)
	notice_shown.emit(trigger)


## The player nearest to the cluster's nearest living member, or null.
func _nearest_player() -> Player:
	var best: Player = null
	var best_d: float = INF
	for p: Player in _live_players():
		var d: float = cluster.distance_to_nearest_member(p.global_position) \
				if cluster != null else INF
		if best == null or d < best_d:
			best = p
			best_d = d
	return best


# --- events ---

func _on_cluster_aggroed() -> void:
	if rules == null or not rules.notice_allowed():
		return
	# Woken before anyone saw the notice (from afar): show it now.
	if rules.state == ChallengeRules.State.IDLE and not latch.latched:
		var who: Player = _nearest_player()
		if who != null:
			latch.latched = true
			_show_notice(who)
	rules.seconds = def.seconds
	rules.start(active_heroes())
	_update_countdown()


func _on_cluster_cleared() -> void:
	if rules != null:
		rules.on_cleared()


## Every member leashed home (Slice 3 section 2): a running challenge fails.
func _on_cluster_slept() -> void:
	if rules != null:
		rules.on_cluster_slept()


func _on_player_wiped() -> void:
	if rules != null:
		rules.on_wipe()


func _on_player_swapped() -> void:
	if rules != null:
		rules.observe_heroes(active_heroes())


func _on_player_hurt(amount: float) -> void:
	if rules != null:
		rules.on_damage(amount)


func _on_succeeded() -> void:
	var paid: bool = false
	if game_state != null:
		paid = game_state.complete_challenge(def.region_id, def.challenge_id,
			loot_tuning().challenge_shards)
	if paid:
		_flash_wallet()
	_stamp(APPROVED, WorldStamp.COLOR_GREEN)
	challenge_succeeded.emit(self)


func _on_failed() -> void:
	if game_state != null:
		game_state.fail_challenge(def.challenge_id)
	_stamp(VOID, WorldStamp.COLOR_RED)
	challenge_failed.emit(self)


func _on_state_changed(_state: ChallengeRules.State) -> void:
	_update_countdown()
	queue_redraw()


# --- helpers ---

func _flash_wallet() -> void:
	var director: LootDirector = _region.loot_director() if _region != null else null
	var killer: Player = director.last_killer if director != null else null
	if killer != null and is_instance_valid(killer):
		killer.flash_wallet(game_state.wallet())
		return
	for p: Player in _live_players():
		p.flash_wallet(game_state.wallet())


func _stamp(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var stamp: WorldStamp = WorldStamp.create(text, global_position + Vector2(0, -POST_HEIGHT),
		loot_tuning().stamp_time, color)
	stamp.auto_step = false  # stepped by this node, on its clock
	_stamps.append(stamp)
	var parent: Node = _region if _region != null else get_parent()
	parent.add_child(stamp, true)
	stamp.global_position = global_position + Vector2(0, -POST_HEIGHT)
	stamped.emit(stamp)


## Shows this challenge's countdown while its time limit runs, and hides
## it once (only if this challenge put it up: another post's countdown on
## the same card is left alone).
func _update_countdown() -> void:
	var running: bool = rules != null and rules.is_running() \
			and rules.template == ChallengeRules.Template.TIME_LIMIT
	if not running and not _countdown_up:
		return
	for p: Player in _live_players():
		if p.notice_card == null:
			continue
		if running:
			p.notice_card.set_countdown(rules.remaining())
		else:
			p.notice_card.hide_countdown()
	_countdown_up = running


func _live_players() -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in _players:
		if is_instance_valid(p):
			out.append(p)
	return out


func _draw() -> void:
	var sign_rect := Rect2(Vector2(-SIGN_SIZE.x * 0.5, -POST_HEIGHT - SIGN_SIZE.y), SIGN_SIZE)
	if ArtCatalog.shown(ART):
		sign_rect.position.y = -PAPER_HEIGHT - SIGN_SIZE.y * 0.5
	else:
		draw_line(Vector2.ZERO, Vector2(0, -POST_HEIGHT), COLOR_WOOD, 3.0)
		draw_rect(sign_rect, COLOR_PAPER)
		draw_rect(sign_rect, COLOR_WOOD, false, 1.5)
	var mark: String = post_mark()
	if mark == "":
		return
	var color: Color = WorldStamp.COLOR_GREEN if mark == APPROVED else WorldStamp.COLOR_RED
	var font: Font = ThemeDB.fallback_font
	var size: Vector2 = font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT_SIZE)
	draw_string(font, Vector2(-size.x * 0.5,
			sign_rect.position.y + (SIGN_SIZE.y + font.get_ascent(MARK_FONT_SIZE)) * 0.5),
		mark, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT_SIZE, color)
