class_name Enemy
extends CharacterBody2D
## Base class for enemies. Chases the nearest node in group "players", telegraphs
## melee with a red wind-up, and takes damage through its Hurtbox with the
## hero-vs-enemy matchup multiplier. Subclasses set [member enemy_id].
##
## All per-tick logic is in [method step], so tests can drive it with an
## injected delta.

## Emitted once when health reaches 0.
signal died(enemy: Enemy)
## Emitted for every hit that landed, with the resolved damage.
signal damaged(result: DamageResult)
## Emitted when it gives up a chase (leash, Slice 3 section 4.6) and starts
## walking home.
signal leashed(enemy: Enemy)
## Emitted when a leashed walk ends at home (healed, dormant again).
signal returned_home(enemy: Enemy)
## Slice 4 (*Death and Taxes*): it reached 0 HP inside a [PendingZone] and
## slumped "Pending" instead of dying.
signal went_pending(enemy: Enemy)
## A pending slump ended and it stood up again ([member
## QuestMinigameTuning.pending_stand_hp] of its HP).
signal stood_up(enemy: Enemy)

## The grumble puff over a leashed enemy (placeholder).
const LEASH_TEXT: String = "Hmph."
const LEASH_COLOR: Color = Color(0.75, 0.75, 0.75)


## Shown instead of a damage number when a charged Shockwave shatters a
## shield on its front arc (the shield soaks the whole hit).
const BREAK_TEXT: String = "BREAK"
const BREAK_COLOR: Color = Color(1.0, 0.75, 0.3)
## The Zealot Militia's scarf (Slice 4, *Kill #34*).
const MILITIA_SCARF: Color = Color(0.7, 0.12, 0.12)
## Bleed tick numbers and the stack drops over the head.
const BLEED_COLOR: Color = Color(0.85, 0.1, 0.2)
## A pending enemy's grumble and its slumped body (Slice 4, *Death and
## Taxes*).
const PENDING_TEXT: String = "PENDING"
## The militia's complaint (Side Quests doc, Side Quest 4, stage 2).
const MILITIA_PENDING_TEXT: String = "Ow. Ow. I'm pending."
const STAND_TEXT: String = "Ow."
const PENDING_COLOR: Color = Color(0.62, 0.62, 0.66)

## The wind-up warning over a sprite, and how much of it at most (Slice 5): all
## red would hide the drawing.
const WINDUP_COLOR: Color = Color(1.0, 0.1, 0.1)
const WINDUP_FLASH: float = 0.75

## Every quest enemy (Slice 4) is in this group.
const QUEST_ENEMY_GROUP: StringName = &"quest_enemies"

@export var enemy_id: StringName = &"walker"
## Whether killing it counts toward its region's kill count and drops loot
## (Slice 2 section 3). The Loot Runner and later bosses, mini-bosses and
## challenge-spawned targets set it to false.
@export var counts_for_loot: bool = true
## Slice 4 (plan section 2): an enemy a quest spawns. It never counts toward
## the kill count or the loot curve, drops nothing, never becomes Tobin, and
## is gone after a rest unless its stage ([member quest_id] at
## [member quest_stage], below 0 for any stage) still runs ([PropRules]).
@export var quest_enemy: bool = false
@export var quest_id: StringName = &""
@export var quest_stage: int = -1
## The garlic this enemy carries (Slice 3 section 4.5): a ring (garlic
## chasers, Heavies), yellow bullets (garlic Shooters) or a censer cloud
## (Garlic-Censer Monks). Any base can carry it: [method _ready] adds a
## [GarlicSource] child for it.
@export var garlic: GarlicRules.Kind = GarlicRules.Kind.NONE

var stats: EnemyStats
var health: Health
var cycle: MeleeCycle
## The player currently chased (nearest), or null.
var target: Node2D
## Direction of the current attack, locked when the wind-up starts.
var facing: Vector2 = Vector2.RIGHT
var alive: bool = true
## A directional shield, or null. The Shielded enemy owns one; any enemy with
## a shield gets it ticked here, absorbs front-arc hits with it, and has it
## broken by a shield-breaking hit.
var shield: ShieldState
## A dormant enemy stands still and does not attack: it has not noticed a
## player yet. Its [EncounterCluster] sets this and clears it on aggro.
## Enemies placed outside a cluster are awake from the start.
var dormant: bool = false
## The node behind the last hit that reached this enemy (a player rig for
## hero attacks), so a kill can be credited to its player (Slice 2 rule 8:
## the kill-90 bark comes from the triggering player). Null if never hit.
var last_hit_source: Node2D = null
## The hero id behind that last hit ([member Hitbox.source_id] for an
## attack, the bleeding hero for a bleed tick), so a kill can be credited to
## a hero (Slice 4, *Kill #34*: Tobin's killer). Empty if never hit by one.
var last_hit_hero: StringName = &""
## Slice 4 chunk 13 (the Applause Meter): the last hit was a finisher
## ([member Hitbox.finisher]); a bleed tick clears it.
var last_hit_finisher: bool = false
## Slice 4 chunk 13: enemies the last hit's ricochet chain has hit so far
## (1 for a bullet's first hit; 0 for anything but a bullet, or a bleed
## tick).
var last_hit_chain: int = 0
## Slice 4 (*Kill #34*): Zealot Militia ([MilitiaLog]), set by the region's
## [MilitiaWatch]; drawn with a scarf. Not exported, so a respawn starts
## untagged and is tagged again.
var militia: bool = false
## Where its [EncounterCluster] placed it (global; the same after every
## respawn), so one member can be told from another (Slice 4: Mara Ashe).
## [constant Vector2.INF] outside a cluster.
var placed_at: Vector2 = Vector2.INF
## A name drawn over the head (Mara Ashe's "M. ASHE"), or empty.
var nameplate: String = ""
## Slice 4 (*Death and Taxes*): drawn with the militia's scarf whatever
## [member militia] says (the Pending Militia are quest enemies, so never
## militia for [MilitiaLog]).
var scarf: bool = false
## Slice 4 (*Death and Taxes*, [PendingState]): its slump while pending,
## or null; and the [PendingZone] that caught it.
var pending: PendingState = null
var pending_zone: PendingZone = null
## The Vampire's bleed on this enemy (Slice 3 section 4.2), or null until
## the first stack. Ticks in [method tick_bleed], bypasses shields, and is
## credited to the hero that applied it.
var bleed: BleedState = null
## The garlic component (a child), or null when [member garlic] is NONE.
var garlic_source: GarlicSource = null
## Slice 3 section 4.6. An enemy with a home leashes: its
## [EncounterCluster] gives it one (where it was placed, or its patrol
## path). Enemies placed outside a cluster have none and never leash.
var has_home: bool = false
var home_position: Vector2 = Vector2.ZERO
## The patrol path it walks while dormant (a patrol group's member), or null.
var patrol: PatrolPath = null
var patrol_cursor: PatrolPath.Cursor = null
var leash: LeashRule = LeashRule.new()
## True while no player is within [member GlobalTuning.sim_radius]: it does
## not move, attack or tick any timer (section 2).
var sleeping: bool = false

var _bleed_stats: HeroStats = null
var _bleed_source: Node2D = null
var _bleed_source_id: StringName = &""
var _drawn_bleed: int = 0

## Slice 4 (plan section 4.6): seconds left of a flare's scare; while above
## 0 it runs from [member scare_from] and cannot attack.
var scare_left: float = 0.0
var scare_from: Vector2 = Vector2.ZERO
var _knockback_velocity: Vector2 = Vector2.ZERO
var _knockback_remaining: float = 0.0

var _to_target: Vector2 = Vector2.ZERO
var _drawn_state: int = -1

## Its art, or null when this type has none ([method art_id]).
var body_sprite: ActorSprite = null
var overhead: EnemyOverhead = null

@onready var _hitbox: Hitbox = $Hitbox
@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = CollisionLayers.ENEMIES
	collision_mask = CollisionLayers.WORLD | CollisionLayers.LOW_RAIL | CollisionLayers.ENEMIES
	add_to_group(&"enemies")
	if quest_enemy:
		counts_for_loot = false
		add_to_group(QUEST_ENEMY_GROUP)
	stats = _load_stats()
	health = Health.new(stats.max_hp)
	cycle = MeleeCycle.new(stats.windup, stats.attack_active, stats.attack_interval)
	cycle.windup_started.connect(_on_windup_started)
	cycle.strike_started.connect(_on_strike_started)
	cycle.strike_ended.connect(_on_strike_ended)

	_hitbox.source_id = enemy_id
	_hitbox.source = self
	_hitbox.damage = stats.damage
	# Each enemy needs its own shape, because scene sub-resources are shared.
	var hit_shape: CollisionShape2D = _hitbox.get_node("CollisionShape2D") as CollisionShape2D
	var circle: CircleShape2D = (hit_shape.shape as CircleShape2D).duplicate() as CircleShape2D
	circle.radius = stats.hitbox_radius
	hit_shape.shape = circle
	_hurtbox.hit_received.connect(receive_hit)
	if garlic != GarlicRules.Kind.NONE and garlic_source == null:
		garlic_source = GarlicSource.new(garlic)
		garlic_source.carrier = self
		add_child(garlic_source)
	_add_art()


func _physics_process(delta: float) -> void:
	process_tick(delta)


## One whole frame (tests drive it with an injected delta): asleep beyond
## the sim radius; else the bleed, then the walk home while leashed, the
## patrol walk while a dormant patrol member, or the normal [method step],
## and finally the leash check.
func process_tick(delta: float) -> void:
	sleeping = not SimRadius.awake(global_position, _player_positions(), Tuning.globals.sim_radius)
	if sleeping:
		return
	tick_bleed(delta)
	if not alive:
		return
	if is_pending():
		_step_pending(delta)
		return
	if is_returning():
		_step_return(delta)
		return
	if is_scared():
		_step_scared(delta)
		return
	if dormant and patrol != null:
		_step_patrol(delta)
		return
	step(delta)
	check_leash()


# --- home, patrol and leash (Slice 3 section 4.6) ---

## Gives it a home: [param at] (world space), or with [param path] the
## nearest point on that patrol path, which it then walks while dormant.
func set_home(at: Vector2, path: PatrolPath = null) -> void:
	has_home = true
	home_position = at
	patrol = path
	patrol_cursor = PatrolPath.Cursor.new(path.project(at)) if path != null else null


## Where it would walk back to now: its placed position, or the nearest
## point on its patrol path.
func home_point() -> Vector2:
	return patrol.nearest_point(global_position) if patrol != null else home_position


func is_returning() -> bool:
	return leash.returning


## An awake enemy with a home that is farther than
## [member GlobalTuning.leash_radius] from it gives up. Returns true when
## it leashed now.
func check_leash() -> bool:
	if not alive or not has_home or dormant or is_returning():
		return false
	if not LeashRule.is_beyond(global_position, home_point(), Tuning.globals.leash_radius):
		return false
	start_leash()
	return true


## Gives up: a grumble puff, every attack in progress dropped, the bleed
## cleared, untargetable (and unhittable) until home.
func start_leash() -> void:
	if not alive or is_returning():
		return
	leash.start(home_point())
	target = null
	_knockback_remaining = 0.0
	if bleed != null:
		bleed.clear()
		queue_redraw()
	_cancel_actions()
	_hurtbox.set_deferred("monitorable", false)
	DamageNumber.spawn_text(self, number_at(), LEASH_TEXT, LEASH_COLOR)
	leashed.emit(self)


# --- the Flare Round's scare (Slice 4 section 4.6) ---

## True while a flare's scare runs.
func is_scared() -> bool:
	return scare_left > 0.0


## Bosses and mini-bosses ignore a flare's scare (they override this).
func scare_immune() -> bool:
	return false


## A flare burst at [param from] scares it for [param seconds]: any wind-up
## or strike stops, and it runs straight away at its own speed, unable to
## attack, until the time is up. False (nothing happens) for a dead, homing
## or immune enemy.
func scare(from: Vector2, seconds: float) -> bool:
	if not FlareRules.scares(alive and not is_returning() and not is_pending(), scare_immune()) \
			or seconds <= 0.0:
		return false
	scare_left = maxf(scare_left, seconds)
	scare_from = from
	_cancel_actions()
	return true


## One tick of a scare: away from the burst at its own speed (a hit's
## knockback still pushes it).
func _step_scared(delta: float) -> void:
	scare_left = maxf(scare_left - delta, 0.0)
	var dir: Vector2 = FlareRules.flee_dir(scare_from, global_position)
	facing = dir
	var motion: Vector2 = dir * stats.move_speed * delta + _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()


## Drops whatever attack is in progress (a leash). Subclasses with their own
## attack logic (the Shooter's brain, the Heavy's cycle) extend it.
func _cancel_actions() -> void:
	cycle.reset()
	_hitbox.deactivate()
	queue_redraw()


## One tick of the walk home at [member GlobalTuning.leash_return_speed_mult]
## times its speed. Home: full HP, targetable again, dormant (a patrol
## member resumes its path from the nearest point).
func _step_return(delta: float) -> void:
	var speed: float = stats.move_speed * Tuning.globals.leash_return_speed_mult
	var motion: Vector2 = leash.step(global_position, speed, delta)
	if not motion.is_zero_approx():
		facing = motion.normalized()
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()
	# Blocked by a wall for a second: put home (no pathfinding).
	if leash.report(global_position, delta):
		global_position = leash.home
	if not leash.returning:
		_arrive_home()


func _arrive_home() -> void:
	health.heal_full()
	_hurtbox.set_deferred("monitorable", true)
	dormant = true
	if patrol != null:
		patrol_cursor.s = patrol.project(global_position)
	returned_home.emit(self)


## One tick of a dormant patrol member: along its path at
## [member GlobalTuning.patrol_speed_mult] times its speed (a hit's
## knockback still pushes it).
func _step_patrol(delta: float) -> void:
	var step_len: float = stats.move_speed * Tuning.globals.patrol_speed_mult * delta
	patrol.advance(patrol_cursor, step_len)
	var to_point: Vector2 = patrol.point_at(patrol_cursor.s) - global_position
	# Off the path (placed beside it, or pushed): catch up a little faster.
	var motion: Vector2 = to_point.limit_length(step_len * 1.5)
	if not motion.is_zero_approx():
		facing = motion.normalized()
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()


func _player_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player != null:
			out.append(player.global_position)
	return out


## Adds [param stacks] bleed stacks from the hero [param source_id] (stats
## [param hero_stats], rig [param source]). Nothing on a dead enemy, and
## nothing while a garlic bullet blocks that hero's bleed (Slice 3 section
## 4.5: the rig answers [code]garlic_bleed_blocked(hero_id)[/code]).
func add_bleed(stacks: int, hero_stats: HeroStats, source: Node2D,
		source_id: StringName) -> void:
	if not alive or stacks <= 0 or hero_stats == null:
		return
	if is_instance_valid(source) and source.has_method(&"garlic_bleed_blocked") \
			and bool(source.call(&"garlic_bleed_blocked", source_id)):
		return
	if bleed == null:
		bleed = BleedState.new()
	_bleed_stats = hero_stats
	_bleed_source = source
	_bleed_source_id = source_id
	_sync_bleed()
	bleed.add(stacks)
	queue_redraw()


## Bleed stacks on this enemy now.
func bleed_stacks() -> int:
	return bleed.stacks if bleed != null else 0


## One tick of the bleed. Its damage takes the bleeding hero's "dealt"
## matchup and the bleed multiplier (the Heavy's x1.5), ignores shields (it is
## internal), shows a bleed-red number, and is credited to the bleeding hero
## ([member last_hit_source]), so a bleed kill is that hero's kill.
func tick_bleed(delta: float) -> void:
	if bleed == null or not alive or not bleed.is_active():
		return
	_sync_bleed()
	var raw: float = bleed.tick(delta)
	if bleed.stacks != _drawn_bleed:
		queue_redraw()
	if raw <= 0.0:
		return
	var mult: float = Tuning.matchups.get_dealt(_bleed_source_id, enemy_id) \
			* Tuning.matchups.get_bleed(_bleed_source_id, enemy_id)
	var result: DamageResult = DamageCalc.resolve(raw, mult)
	if is_instance_valid(_bleed_source):
		last_hit_source = _bleed_source
		last_hit_hero = _bleed_source_id
	last_hit_finisher = false
	last_hit_chain = 0
	health.damage(result.final_damage)
	DamageNumber.spawn(self, number_at(), result.final_damage, BLEED_COLOR)
	damaged.emit(result)
	if health.is_dead():
		_reach_zero()


func _sync_bleed() -> void:
	var s: HeroStats = _bleed_stats
	if s != null:
		bleed.configure(s.bleed_dps_per_stack, s.bleed_duration, s.bleed_max_stacks, s.bleed_tick)


## One tick: pick the nearest player, advance the attack cycle, then chase.
func step(delta: float) -> void:
	if not alive:
		return
	if shield != null:
		shield.tick(delta)
	target = _pick_target()
	var can_attack: bool = false
	_to_target = Vector2.ZERO
	if target != null:
		_to_target = target.global_position - global_position
		can_attack = _to_target.length() <= stats.attack_range
	cycle.tick(delta, can_attack)

	var motion := Vector2.ZERO
	if cycle.state == MeleeCycle.State.CHASE:
		motion = _walk_motion(delta, can_attack)
	motion += _knockback_motion(delta)
	BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO

	if int(cycle.state) != _drawn_state or cycle.is_planted():
		queue_redraw()


## This tick's walk while chasing (no wind-up or strike running): straight
## at the target until in attack range. The Brass Shield-Guard walks to its
## plaque instead.
func _walk_motion(delta: float, can_attack: bool) -> Vector2:
	if can_attack or _to_target.is_zero_approx():
		return Vector2.ZERO
	return _to_target.normalized() * stats.move_speed * delta


## This tick's share of a knockback push (zero when none is running).
func _knockback_motion(delta: float) -> Vector2:
	if _knockback_remaining <= 0.0:
		return Vector2.ZERO
	var push_time: float = minf(delta, _knockback_remaining)
	_knockback_remaining -= push_time
	return _knockback_velocity * push_time


## Aim-assist and ricochet may pick this enemy: alive and not walking home
## after a leash. The Digger overrides this: it is targetable only while
## surfaced.
func is_targetable() -> bool:
	return alive and not is_returning() and not is_pending()


## True when a bullet that hit this enemy ends here instead of ricocheting
## on. [param hit_dir] points from this enemy toward where the hit came from.
## Only a hit on an intact shield's front arc stops a chain.
func stops_ricochet(hit_dir: Vector2) -> bool:
	return shield != null and shield.absorbs(hit_dir)


## Plain-data view of this enemy's shield for the opportunity cue, or null
## when it has none.
func shield_info() -> ShieldInfo:
	if shield == null:
		return null
	return ShieldInfo.new(get_instance_id(), global_position, alive and shield.is_up(),
		shield.facing, shield.arc_half_angle_deg)


## Plain-data view of this enemy for the pure aim and ricochet logic.
func target_info() -> TargetInfo:
	return TargetInfo.new(get_instance_id(), global_position, is_targetable(), alive)


## A hit from a Hitbox (connected to the Hurtbox). Applies the hero-vs-enemy
## "dealt" matchup multiplier, then the shield: a hit on an intact shield's
## front arc loses [member GlobalTuning.shield_absorb] of its damage. A
## shield-breaking hit (the charged Shockwave) breaks the shield; if it lands
## on the intact front arc the shield soaks all of it (0 damage, "BREAK"
## instead of a number), from the side or back it lands in full (plan chunk
## 9b). A hit with knockback pushes the enemy away from the attacker, unless
## its stats are [member EnemyStats.knockback_immune] (the Heavy). A
## staggering hit calls [method stagger] when the enemy survives. Shows a
## tinted damage number.
func receive_hit(hitbox: Hitbox) -> void:
	if not alive or is_returning():
		return
	if hitbox.source != null:
		last_hit_source = hitbox.source
		last_hit_hero = hitbox.source_id
	last_hit_finisher = hitbox.finisher
	var shot: Projectile = hitbox as Projectile
	last_hit_chain = shot.chain.hit_ids.size() if shot != null and shot.chain != null else 0
	if is_pending():
		_knock_pending(hitbox)
		return
	var hit_dir: Vector2 = hitbox.incoming_dir(global_position)
	var front_hit: bool = shield != null and shield.absorbs(hit_dir)
	var breaking: bool = hitbox.breaks_shield and shield != null
	if breaking:
		shield.break_shield(_shield_break_time(hitbox))
	if hitbox.knockback > 0.0 and hitbox.source != null and not stats.knockback_immune:
		var away: Vector2 = global_position - hitbox.source.global_position
		if not away.is_zero_approx():
			_knockback_velocity = away.normalized() * hitbox.knockback
			_knockback_remaining = Tuning.globals.knockback_duration
	var mult: float = Tuning.matchups.get_dealt(hitbox.source_id, enemy_id) \
			* _damage_taken_mult()
	var absorb: float = 0.0
	if front_hit:
		absorb = 1.0 if breaking else _shield_absorb()
	var result: DamageResult = DamageCalc.resolve(hitbox.damage, mult, absorb)
	health.damage(result.final_damage)
	if breaking and front_hit:
		DamageNumber.spawn_text(self, number_at(), BREAK_TEXT, BREAK_COLOR)
	else:
		DamageNumber.spawn(self, number_at(), result.final_damage, result.tint)
	damaged.emit(result)
	_alert_citizens()
	if health.is_dead():
		_reach_zero()
		return
	if hitbox.bleed_stacks > 0:
		add_bleed(hitbox.bleed_stacks, hitbox.bleed_stats, hitbox.source, hitbox.source_id)
	if hitbox.staggers:
		stagger()


## Share of a front-arc hit the shield absorbs: the global Shielded value.
## The Tax Collector's ledger uses his own (Slice 3 section 4.11).
func _shield_absorb() -> float:
	return Tuning.globals.shield_absorb


## Seconds a shield-breaking [param hitbox] breaks the shield for. The Tax
## Collector's ledger uses his own time.
func _shield_break_time(hitbox: Hitbox) -> float:
	return hitbox.shield_break_duration


## Extra multiplier on every hit's damage (1.0; the Tax Collector's filing
## window takes x1.5). Bleed ticks do not use it.
func _damage_taken_mult() -> float:
	return 1.0


## A player attack landed here: citizens and cats within their scatter radius run
## (Slice 3 section 4.9). Bleed ticks are not attacks and do not call it.
func _alert_citizens() -> void:
	if is_inside_tree():
		get_tree().call_group(&"citizens", &"notice_hit", global_position)
		get_tree().call_group(StreetCat.GROUP, &"notice_hit", global_position)


## A staggering hit landed and this enemy survived (Slice 3 section 4.4).
## Only the Heavy reacts; every other enemy ignores it.
func stagger() -> void:
	pass


# --- pending (Slice 4, *Death and Taxes*, [PendingState]) ---

## True while it lies slumped "Pending" (untargetable, knockable).
func is_pending() -> bool:
	return pending != null and pending.is_pending()


## Bosses and mini-bosses never go pending (they override nothing: the
## [code]bosses[/code] group is the rule).
func pending_exempt() -> bool:
	return is_in_group(&"bosses")


## Its HP reached 0: it goes pending when a [PendingZone] catches it, else
## it dies.
func _reach_zero() -> void:
	var zone: PendingZone = PendingZone.catching(self)
	if zone != null:
		go_pending(zone)
	else:
		_die()


## Slumps "Pending" for [member QuestMinigameTuning.pending_time] seconds
## at 0 HP: every attack dropped, the bleed and a scare cleared.
func go_pending(zone: PendingZone) -> void:
	if not alive:
		return
	if pending == null:
		pending = PendingState.new()
	pending.start(Tuning.quest_minigames.pending_time)
	pending_zone = zone
	if bleed != null:
		bleed.clear()
	scare_left = 0.0
	target = null
	_cancel_actions()
	DamageNumber.spawn_text(self, number_at(),
		MILITIA_PENDING_TEXT if (militia or scarf) else PENDING_TEXT, PENDING_COLOR)
	queue_redraw()
	went_pending.emit(self)


## A hit on a pending enemy does no damage, but it is knockable: any hit
## with knockback pushes it away from the attacker, even a Heavy that
## normally shrugs knockback off (a slumped body has no footing).
func _knock_pending(hitbox: Hitbox) -> void:
	if hitbox.knockback > 0.0 and hitbox.source != null:
		var away: Vector2 = global_position - hitbox.source.global_position
		if not away.is_zero_approx():
			_knockback_velocity = away.normalized() * hitbox.knockback
			_knockback_remaining = Tuning.globals.knockback_duration


## One tick of a slump: only a knockback moves it. Into a cart or over the
## ledge it is finished for good; when the zone's rule stops (the stage is
## over) it is finished too; when the time is up it stands with
## [member QuestMinigameTuning.pending_stand_hp] of its HP.
func _step_pending(delta: float) -> void:
	var motion: Vector2 = _knockback_motion(delta)
	if not motion.is_zero_approx():
		BodyMotion.move(self, motion)
	velocity = motion / delta if delta > 0.0 else Vector2.ZERO
	queue_redraw()
	var zone: PendingZone = pending_zone
	if zone == null or not is_instance_valid(zone) or not zone.is_active() \
			or zone.finishes(global_position):
		pending.cancel()
		_die()
		return
	if pending.tick(delta):
		stand_up()


## Up again from a slump: [member QuestMinigameTuning.pending_stand_hp] of
## its max HP, awake.
func stand_up() -> void:
	if pending != null:
		pending.cancel()
	health.current = PendingState.stand_hp(health.max_hp, Tuning.quest_minigames.pending_stand_hp)
	dormant = false
	DamageNumber.spawn_text(self, number_at(), STAND_TEXT, PENDING_COLOR)
	queue_redraw()
	stood_up.emit(self)


func _die() -> void:
	if pending != null:
		pending.cancel()
	if bleed != null:
		bleed.clear()
	alive = false
	leash.cancel()
	cycle.reset()
	_knockback_remaining = 0.0
	_hitbox.deactivate()
	collision_layer = 0
	_hurtbox.set_deferred("monitorable", false)
	hide()
	died.emit(self)


## The stats this enemy runs on. The training dummy overrides this.
func _load_stats() -> EnemyStats:
	return Tuning.enemy(enemy_id)


## The player to chase this tick: none while dormant, else the nearest.
func _pick_target() -> Node2D:
	return null if dormant else _nearest_player()


func _nearest_player() -> Node2D:
	var players: Array[Node2D] = []
	var positions: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player != null:
			players.append(player)
			positions.append(player.global_position)
	var index: int = NearestTarget.index_of(global_position, positions)
	return players[index] if index >= 0 else null


func _on_windup_started() -> void:
	if not _to_target.is_zero_approx():
		facing = _to_target.normalized()
	_hitbox.position = facing * stats.hitbox_reach
	queue_redraw()


func _on_strike_started() -> void:
	_hitbox.damage = stats.damage
	_hitbox.position = facing * stats.hitbox_reach
	_hitbox.activate()
	queue_redraw()


func _on_strike_ended() -> void:
	_hitbox.deactivate()
	queue_redraw()


## Where the body sprite is drawn relative to the node (the ground position).
## The Flyer lifts it above its shadow.
func _body_offset() -> Vector2:
	return Vector2.ZERO


## Size of the ground shadow; the Flyer shrinks it while hovering.
func _shadow_scale() -> float:
	return 1.0


## Placeholder body color; subclasses override.
func _body_color() -> Color:
	return Color(0.7, 0.7, 0.7)


# --- art (Slice 5 plan section 3) ---

## The [ArtCatalog] id of this enemy's sprite, or empty for a placeholder. A
## type with art returns [method _own_art]; a subclass of it stays a
## placeholder until it says otherwise.
func art_id() -> StringName:
	return &""


## [param id] for exactly the type [param type], empty for its subclasses.
func _own_art(type: Script, id: StringName) -> StringName:
	return id if get_script() == type else &""


## True while its art is shown instead of the placeholder.
func shows_art() -> bool:
	return body_sprite != null and body_sprite.is_shown()


## How high over its origin something floats: see [method
## ArtCatalog.mark_height].
func mark_height(today: float, gap: float) -> float:
	return ArtCatalog.mark_height(art_id(), today, gap)


## Where its damage numbers appear (world).
func number_at() -> Vector2:
	return global_position + Vector2(0.0, -mark_height(24.0, 26.0))


func _add_art() -> void:
	if art_id() != &"":
		body_sprite = ActorSprite.new()
		body_sprite.name = "BodySprite"
		add_child(body_sprite)
		body_sprite.art_changed.connect(queue_redraw)
		body_sprite.set_art(art_id())
	overhead = EnemyOverhead.new()
	add_child(overhead)
	set_process(body_sprite != null)


func _process(delta: float) -> void:
	if shows_art() and alive and not sleeping:
		update_sprite(delta)


## Shows this moment's pose. Reads the enemy's state and changes none of it.
func update_sprite(_delta: float = 0.0) -> void:
	if not shows_art():
		return
	if is_pending():
		# Slumped: the standing sprite on its side, greyed.
		body_sprite.show_state(facing, false)
		var side: float = -1.0 if body_sprite.facing == &"left" else 1.0
		if _slumps_over():
			body_sprite.rotation = side * PI / 2.0
			# Lying centred on its spot, where hits still find it.
			body_sprite.position.x = -side * mark_height(0.0, 0.0) / 2.0
		body_sprite.modulate = PENDING_COLOR
		body_sprite.set_flash(WINDUP_COLOR, 0.0)
		return
	body_sprite.rotation = 0.0
	body_sprite.position = Vector2.ZERO
	body_sprite.modulate = Color.WHITE
	body_sprite.show_state(facing, velocity.length() > ActorSprite.MOVING_SPEED, _sprite_pose())
	body_sprite.speed_scale = _walk_pace()
	body_sprite.set_flash(WINDUP_COLOR, _windup_share() * WINDUP_FLASH)


## How fast its walk plays: with its speed when the walk has a stride, and
## backwards while it backs off from what it looks at.
func _walk_pace() -> float:
	if not ArtCatalog.has_stride(body_sprite.art_id, body_sprite.animation):
		return 1.0
	var speed: float = velocity.length()
	var pace: float = ArtCatalog.walk_pace(body_sprite.art_id, body_sprite.animation, speed)
	return -pace if velocity.dot(facing) < -0.5 * speed else pace


## False for a figure that cannot lie on its side while "Pending".
func _slumps_over() -> bool:
	return true


## The held pose for its state now; empty to walk or stand.
func _sprite_pose() -> StringName:
	match cycle.state:
		MeleeCycle.State.WINDUP:
			return &"windup"
		MeleeCycle.State.STRIKE:
			return &"strike"
	return &""


## How red it is now: 0 outside a wind-up, up to 1 at its end.
func _windup_share() -> float:
	if cycle.state != MeleeCycle.State.WINDUP:
		return 0.0
	return 0.4 + 0.6 * cycle.windup_progress()


# --- drawing: ground (under the sprite), body (without art only), overhead
# (over the sprite, by [EnemyOverhead]) ---

func _draw() -> void:
	if cycle == null:
		return
	_drawn_state = int(cycle.state)
	_draw_ground()
	if not shows_art():
		_draw_body()


## The shadow and the danger zones.
func _draw_ground() -> void:
	_draw_shadow(Vector2(13.0, 6.0) * _shadow_scale(), 7.0 * _shadow_scale())
	var reach: Vector2 = facing * stats.hitbox_reach
	match cycle.state:
		MeleeCycle.State.WINDUP:
			# The danger zone, growing more opaque.
			draw_circle(reach, stats.hitbox_radius,
				Color(1.0, 0.1, 0.1, 0.2 + 0.25 * cycle.windup_progress()))
		MeleeCycle.State.STRIKE:
			draw_circle(reach, stats.hitbox_radius, Color(1.0, 0.9, 0.2, 0.6))


## A placeholder's shadow ([param radii], [param y] below the origin), or a
## sprite's under its feet.
func _draw_shadow(radii: Vector2, y: float) -> void:
	var at := Vector2(0.0, y)
	if shows_art():
		radii = ArtCatalog.shadow(art_id())
		at = Vector2.ZERO
	draw_colored_polygon(BulletLook.ellipse(at, radii), Color(0, 0, 0, 0.35))


## The placeholder body.
func _draw_body() -> void:
	var lift: Vector2 = _body_offset()
	if is_pending():
		draw_colored_polygon(_flat_body(lift + Vector2(0, 4)), PENDING_COLOR)
		return
	draw_circle(lift, 10.0, _body_color().lerp(WINDUP_COLOR, _windup_share()))
	draw_line(lift, lift + facing * 14.0, Color.WHITE, 2.0)


## Everything over the body, drawn on [param on] (the [EnemyOverhead]).
func _draw_overhead(on: CanvasItem) -> void:
	if cycle == null:
		return
	var lift: Vector2 = _body_offset()
	if is_pending():
		_draw_pending(on, lift)
		return
	if _needs_scarf():
		_draw_scarf(on, lift)
	if nameplate != "":
		on.draw_string(ThemeDB.fallback_font, lift + Vector2(-30, -mark_height(22.0, 14.0)),
			nameplate, HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.95, 0.9, 0.8))
	_draw_bleed(on, lift + Vector2(0.0, -mark_height(16.0, 6.0)))


## True for militia without art: the sprites wear a painted scarf.
func _needs_scarf() -> bool:
	return (militia or scarf) and not shows_art()


## The Zealot Militia's scarf (placeholder): a red band round the neck with
## a tail.
func _draw_scarf(on: CanvasItem, lift: Vector2) -> void:
	var neck: Vector2 = lift + Vector2(0.0, 4.0)
	on.draw_line(neck + Vector2(-8, 0), neck + Vector2(8, 0), MILITIA_SCARF, 3.0)
	on.draw_line(neck + Vector2(6, 0), neck + Vector2(9, 7), MILITIA_SCARF, 2.5)


## Over a "Pending" slump: its scarf, the word and how long until it stands.
func _draw_pending(on: CanvasItem, lift: Vector2) -> void:
	if _needs_scarf():
		on.draw_line(lift + Vector2(-2, 0), lift + Vector2(4, 8), MILITIA_SCARF, 3.0)
	# A sprite on its side is thicker than the flat placeholder.
	var up: Vector2 = lift + Vector2(0.0, -24.0 if shows_art() else 0.0)
	on.draw_string(ThemeDB.fallback_font, up + Vector2(-30, -14), "Pending",
		HORIZONTAL_ALIGNMENT_CENTER, 60, 9, Color(0.9, 0.9, 0.95))
	var total: float = maxf(Tuning.quest_minigames.pending_time, 0.01)
	var left: float = clampf(pending.time_left / total, 0.0, 1.0)
	on.draw_rect(Rect2(up + Vector2(-12, -8), Vector2(24.0 * left, 2)), Color(0.9, 0.9, 0.95, 0.8))


static func _flat_body(at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		out.append(at + Vector2(cos(a) * 13.0, sin(a) * 5.0))
	return out


## One red drop per bleed stack in a row at [param at] (placeholder).
func _draw_bleed(on: CanvasItem, at: Vector2) -> void:
	_drawn_bleed = bleed_stacks()
	for i: int in _drawn_bleed:
		on.draw_circle(at + Vector2(-6.0 + 6.0 * float(i), 0.0), 2.5, BLEED_COLOR)


## Three little stars circling at [param at], turned by [param spin].
func _draw_stars(on: CanvasItem, at: Vector2, spin: float) -> void:
	for i: int in 3:
		on.draw_circle(at + Vector2.from_angle(spin + TAU * i / 3.0) * Vector2(12, 4), 2.5,
			Color(1.0, 0.95, 0.4))
