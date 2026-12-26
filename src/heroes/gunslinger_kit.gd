class_name GunslingerKit
extends HeroKit
## The Gunslinger: a basic shot and the Fan Volley skill. Plan section 4.2.
##
## Shot: one press = one shot (Slice 2 section 4.10); holding does not
## repeat. Fires at once (no wind-up), aim-assisted, at most one per attack
## interval (0.30 s, start to start); a press in the interval's last
## [member GlobalTuning.attack_buffer] seconds is buffered ([AttackTrigger]).
## Bullets fly at 420 px/s for up to 360 px and ricochet (see [Projectile]).
##
## Fan Volley: press skill (hold is ignored). Five bullets across a 60 degree
## fan centred on the aim-assisted direction, 8 damage each, each can
## ricochet on its own chain. Cooldown 7.0 s from the press.
##
## Slice 2 (plan section 4.6): shot damage, max bounces, volley count and
## volley fan are read through [method resolver] (base from Tuning plus the
## Gunsmith upgrades owned), never from Tuning directly.
##
## Slice 4 (plan sections 2 and 4.6): once the Flare Round is owned
## ([constant UpgradeStats.FLARE_ROUND]), E is split by [FlareRules]: a tap
## fires Fan Volley on release, a hold of [member FlareTuning.flare_hold] or
## more fires a [FlareShot] on release. Both share the signature cooldown.
## Before it is owned, E fires Fan Volley on the press as before.
##
## *Light Tax*'s prototype flares (plan sections 2 and 4.6): while a
## prototype zone arms the Gunslinger where he stands ([BakersRowLamps]:
## on Baker's Row while the bench or lamps stage runs), E is split as if the
## Flare Round were owned, even when it is not; a hold fires a prototype
## flare (the same numbers) on its own [member FlareTuning.prototype_cooldown]
## (1.0 s, [member prototype_cd]), never the shared signature cooldown, and
## they never run out. A tap still fires Fan Volley on its cooldown. Off the
## row, or once the stage is over, they are gone.

## How far from belt height the drawn revolver's muzzle is in each pose, in
## world px.
const MUZZLES: Dictionary = {&"right": 58.0, &"left": 58.0, &"down": 14.0, &"up": 74.0}
const PROJECTILE_SCENE: String = "res://scenes/projectile.tscn"

## A bullet was fired (basic shot or one bullet of a volley).
signal shot_fired(projectile: Projectile)
## A Fan Volley was fired, centred on [param dir].
signal volley_fired(dir: Vector2)
## A Flare Round was fired.
signal flare_fired(shot: FlareShot)

## Direction of the last shot (or the last volley's centre).
var shot_dir: Vector2 = Vector2.RIGHT

var trigger: AttackTrigger = AttackTrigger.new()
## The prototype flares' own cooldown (Light Tax).
var prototype_cd: Cooldown = Cooldown.new()
## The hold-E split (Slice 4).
var hold: FlareRules = FlareRules.new()
## Owned upgrades to apply. Null = the GameState of the player's region (or
## the GameState autoload); tests inject their own.
var upgrades: UpgradeState = null
var _skill_was_held: bool = false
var _flash: float = 0.0
var _pose_left: float = 0.0
static var _scene: PackedScene


func step(delta: float, aim: Vector2, attack_held: bool, skill_held: bool) -> void:
	_skill_was_held = skill_held
	prototype_cd.tick(delta)
	_pose_left = maxf(_pose_left - delta, 0.0)
	var owned: bool = owns_flare()
	var proto: bool = not owned and prototype_armed()
	var fire: FlareRules.Fire = hold.update(skill_held, delta, owned or proto, _flare().flare_hold)
	if fire == FlareRules.Fire.FLARE and proto:
		if prototype_cd.is_ready():
			fire_prototype(aim)
	elif fire != FlareRules.Fire.NONE and slot.skill_cd.is_ready():
		if fire == FlareRules.Fire.FLARE:
			fire_flare(aim)
		else:
			fire_volley(aim)
	if trigger.update(attack_held, slot.attack_cd.remaining, Tuning.globals.attack_buffer):
		fire_shot(aim)
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		queue_redraw()


## Fires one basic shot toward [param aim] (bent by aim-assist) and starts the
## attack interval. Does not check readiness; [method step] does.
func fire_shot(aim: Vector2) -> Projectile:
	var s: HeroStats = stats()
	shot_dir = assisted(aim) if not aim.is_zero_approx() else shot_dir
	slot.attack_cd.duration = s.attack_interval
	slot.attack_cd.start()
	return _spawn(shot_dir, resolver().value(UpgradeStats.SHOT_DAMAGE))


## Fires the Fan Volley toward [param aim] and starts the skill cooldown.
## Returns the bullets.
func fire_volley(aim: Vector2) -> Array[Projectile]:
	var s: HeroStats = stats()
	shot_dir = assisted(aim) if not aim.is_zero_approx() else shot_dir
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	var out: Array[Projectile] = []
	var stats_now: StatResolver = resolver()
	var count: int = stats_now.int_value(UpgradeStats.VOLLEY_COUNT)
	var spread: float = stats_now.value(UpgradeStats.VOLLEY_FAN)
	for dir: Vector2 in FanUtil.directions(shot_dir, count, spread):
		out.append(_spawn(dir, s.fan_damage))
	volley_fired.emit(shot_dir)
	return out


## True while the shooting pose is held, toward [member shot_dir]: after a
## shot, a Fan Volley or a flare (Slice 5 plan section 4.1). Only a picture.
func is_shooting() -> bool:
	return _pose_left > 0.0


## The muzzle flash and the pose start.
func _show_shot() -> void:
	_flash = 0.06
	_pose_left = Tuning.art.shoot_pose_time
	queue_redraw()


## True once the Flare Round is owned (hold E fires it).
func owns_flare() -> bool:
	return resolver().int_value(UpgradeStats.FLARE_ROUND) >= 1


## Fires the Flare Round toward [param aim] (bent by aim-assist) and starts
## the shared signature cooldown. Does not check readiness; [method step]
## does.
func fire_flare(aim: Vector2) -> FlareShot:
	var s: HeroStats = stats()
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	return _launch_flare(aim, _flare())


func _launch_flare(aim: Vector2, t: FlareTuning) -> FlareShot:
	shot_dir = assisted(aim) if not aim.is_zero_approx() else shot_dir
	var shot := FlareShot.new()
	shot.name = "FlareShot"
	_world().add_child(shot)
	shot.launch(global_position, shot_dir, player, slot.hero_id(), t)
	_show_shot()
	flare_fired.emit(shot)
	return shot


## True while a prototype zone arms this Gunslinger where he stands
## (*Light Tax*: Baker's Row, the bench or lamps stage).
func prototype_armed() -> bool:
	if not is_inside_tree() or player == null:
		return false
	for zone: Node in get_tree().get_nodes_in_group(&"prototype_flare_zones"):
		if zone.has_method(&"arms") and bool(zone.call(&"arms", player.global_position)):
			return true
	return false


## Fires a prototype flare toward [param aim]: a Flare Round with the same
## numbers on the prototypes' own cooldown (the signature cooldown is left
## alone). Does not check readiness; [method step] does.
func fire_prototype(aim: Vector2) -> FlareShot:
	var t: FlareTuning = _flare()
	prototype_cd.duration = t.prototype_cooldown
	prototype_cd.start()
	return _launch_flare(aim, t)


func _flare() -> FlareTuning:
	var t: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var f: FlareTuning = t.get(&"flare") as FlareTuning if t != null else null
	return f if f != null else FlareTuning.new()


## Bullets already in the air keep flying; only the press edge is forgotten,
## so a held skill button does not fire the moment this hero is back.
func cancel() -> void:
	trigger.clear()
	hold.cancel()
	_skill_was_held = true
	_flash = 0.0
	_pose_left = 0.0
	queue_redraw()


func _spawn(dir: Vector2, raw_damage: float) -> Projectile:
	var s: HeroStats = stats()
	if _scene == null:
		_scene = load(PROJECTILE_SCENE) as PackedScene
	var bullet: Projectile = _scene.instantiate() as Projectile
	bullet.launch(global_position, dir, s.projectile_speed, s.attack_range,
		raw_damage, player, slot.hero_id(), Tuning.globals,
		resolver().int_value(UpgradeStats.MAX_BOUNCES))
	_world().add_child(bullet)
	_show_shot()
	shot_fired.emit(bullet)
	return bullet


## The upgradeable Gunslinger stats as they are now: this hero's live stats
## and [member Tuning.globals] as the base, plus the owned upgrades.
func resolver() -> StatResolver:
	return UpgradeStats.resolver(stats(), Tuning.globals, owned_upgrades())


## [member upgrades] if injected, else the owning GameState's.
func owned_upgrades() -> UpgradeState:
	if upgrades != null:
		return upgrades
	var gs: Node = null
	var region: Region = Region.of(self)
	if region != null:
		gs = region.game_state
	if gs == null and is_inside_tree():
		gs = get_node_or_null(^"/root/GameState")
	return gs.get(&"upgrades") as UpgradeState if gs != null else null


## Bullets live in the player's parent (the arena), so they do not move with
## the player and they Y-sort with the world.
func _world() -> Node:
	var parent: Node = player.get_parent() if player != null else null
	return parent if parent != null else self


## How far along [member shot_dir] the muzzle flash is drawn.
func muzzle() -> float:
	if player == null or not player.hero_sprite.is_shown():
		return 14.0
	return MUZZLES[ActorSprite.facing_for(shot_dir)]


func _draw() -> void:
	if _flash > 0.0:
		draw_circle(shot_dir * muzzle() + BulletLook.lift(), 5.0, Color(1.0, 0.95, 0.6, 0.9))
