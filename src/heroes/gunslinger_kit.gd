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

const PROJECTILE_SCENE: String = "res://scenes/projectile.tscn"

## A bullet was fired (basic shot or one bullet of a volley).
signal shot_fired(projectile: Projectile)
## A Fan Volley was fired, centred on [param dir].
signal volley_fired(dir: Vector2)

## Direction of the last shot (or the last volley's centre).
var shot_dir: Vector2 = Vector2.RIGHT

var trigger: AttackTrigger = AttackTrigger.new()
var _skill_was_held: bool = false
var _flash: float = 0.0
static var _scene: PackedScene


func step(delta: float, aim: Vector2, attack_held: bool, skill_held: bool) -> void:
	var skill_pressed: bool = skill_held and not _skill_was_held
	_skill_was_held = skill_held
	if skill_pressed and slot.skill_cd.is_ready():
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
	return _spawn(shot_dir, s.attack_damage)


## Fires the Fan Volley toward [param aim] and starts the skill cooldown.
## Returns the bullets.
func fire_volley(aim: Vector2) -> Array[Projectile]:
	var s: HeroStats = stats()
	shot_dir = assisted(aim) if not aim.is_zero_approx() else shot_dir
	slot.skill_cd.duration = s.skill_cooldown
	slot.skill_cd.start()
	var out: Array[Projectile] = []
	for dir: Vector2 in FanUtil.directions(shot_dir, s.fan_count, s.fan_spread_deg):
		out.append(_spawn(dir, s.fan_damage))
	volley_fired.emit(shot_dir)
	return out


## Bullets already in the air keep flying; only the press edge is forgotten,
## so a held skill button does not fire the moment this hero is back.
func cancel() -> void:
	trigger.clear()
	_skill_was_held = true
	_flash = 0.0
	queue_redraw()


func _spawn(dir: Vector2, raw_damage: float) -> Projectile:
	var s: HeroStats = stats()
	if _scene == null:
		_scene = load(PROJECTILE_SCENE) as PackedScene
	var bullet: Projectile = _scene.instantiate() as Projectile
	bullet.launch(global_position, dir, s.projectile_speed, s.attack_range,
		raw_damage, player, slot.hero_id(), Tuning.globals)
	_world().add_child(bullet)
	_flash = 0.06
	queue_redraw()
	shot_fired.emit(bullet)
	return bullet


## Bullets live in the player's parent (the arena), so they do not move with
## the player and they Y-sort with the world.
func _world() -> Node:
	var parent: Node = player.get_parent() if player != null else null
	return parent if parent != null else self


func _draw() -> void:
	if _flash > 0.0:
		draw_circle(shot_dir * 14.0, 5.0, Color(1.0, 0.95, 0.6, 0.9))
