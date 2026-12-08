class_name HeroSprite
extends AnimatedSprite2D
## The pixel-art body of a hero. Art is drawn at half the world scale (a 16 px
## art tile = one 32 px world tile), so the node is scaled 2x with Nearest
## filtering. Every frame has the hero's feet at art pixel (w/2, 60), so with
## the offset below the node's origin is the feet, which is where the player
## body sits and what Y-sorting uses.
##
## The art is one-row strips in res://assets/heroes/<id>/<id>_<anim>.png made
## by tools/sprite_cleanup.py (see the Art Spec doc). A hero without art keeps
## this node hidden, and the player draws its placeholder circle instead.

const ART_SCALE: float = 2.0
## Art pixels from a frame's centre down to the feet (frame height 64, feet at 60).
const FEET_FROM_CENTRE: float = 28.0
const WALK_FPS: float = 8.0
## Below this speed (world px/s) the hero counts as standing still.
const MOVING_SPEED: float = 5.0

## Per hero: animation name -> [frame count, frame width, fps, loops].
## Frame height is always 64.
const ART: Dictionary = {
	&"brute": {
		&"walk_down": [3, 64, WALK_FPS, true],
		&"walk_up": [3, 64, WALK_FPS, true],
		&"walk_right": [3, 64, WALK_FPS, true],
		&"walk_left": [3, 64, WALK_FPS, true],
		&"idle_down": [1, 64, 1.0, true],
		&"attack_windup": [1, 96, 1.0, false],
		&"attack_punch_right": [1, 96, 1.0, false],
	},
	&"vampire": {
		&"walk_down": [3, 64, WALK_FPS, true],
		&"walk_up": [3, 64, WALK_FPS, true],
		&"walk_right": [3, 64, WALK_FPS, true],
		&"walk_left": [3, 64, WALK_FPS, true],
		&"dash_right": [3, 96, 12.0, false],
		&"claw_right": [2, 96, 10.0, false],
	},
}

## The hero shown now; empty when none has art.
var hero_id: StringName = &""
## Last facing as one of &"down", &"up", &"right", &"left".
var facing: StringName = &"down"


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(ART_SCALE, ART_SCALE)
	centered = true
	offset = Vector2(0.0, -FEET_FROM_CENTRE)
	visible = false


static func has_art(id: StringName) -> bool:
	return ART.has(id)


## Path of one animation strip.
static func strip_path(id: StringName, anim: StringName) -> String:
	return "res://assets/heroes/%s/%s_%s.png" % [id, id, anim]


## Builds the SpriteFrames for [param id] from its strips.
static func build_frames(id: StringName) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var anims: Dictionary = ART[id]
	for anim: StringName in anims:
		var spec: Array = anims[anim]
		var sheet: Texture2D = load(strip_path(id, anim)) as Texture2D
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(spec[2]))
		frames.set_animation_loop(anim, bool(spec[3]))
		for i: int in int(spec[0]):
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(i * int(spec[1]), 0, int(spec[1]), 64)
			frames.add_frame(anim, atlas)
	return frames


## Shows [param id], or hides the node when that hero has no art.
func set_hero(id: StringName) -> void:
	if id == hero_id:
		return
	hero_id = id
	if not has_art(id):
		visible = false
		sprite_frames = null
		return
	sprite_frames = build_frames(id)
	visible = true
	_play_walk(false)


## Which of the 4 drawn directions [param dir] is closest to.
static func facing_for(dir: Vector2, fallback: StringName = &"down") -> StringName:
	if dir.is_zero_approx():
		return fallback
	if absf(dir.x) > absf(dir.y):
		return &"right" if dir.x > 0.0 else &"left"
	return &"down" if dir.y > 0.0 else &"up"


## Picks the animation for this tick. [param velocity] is the body's motion in
## px/s; [param attack_dir] is non-zero while a melee attack shows (the Brute's
## punch), pointing where it goes.
func update_pose(velocity: Vector2, attack_dir: Vector2 = Vector2.ZERO) -> void:
	if not visible or sprite_frames == null:
		return
	var moving: bool = velocity.length() > MOVING_SPEED
	if moving:
		facing = facing_for(velocity, facing)
	if not attack_dir.is_zero_approx() and _show_attack(attack_dir):
		return
	_play_walk(moving)


## The attack pose: the sideways punch when it goes left or right (mirrored for
## left), the wind-up pose otherwise. Returns false when the hero has neither.
func _show_attack(dir: Vector2) -> bool:
	var side: bool = absf(dir.x) >= absf(dir.y)
	var anim: StringName = &"attack_punch_right" if side else &"attack_windup"
	if not sprite_frames.has_animation(anim):
		return false
	flip_h = side and dir.x < 0.0
	if animation != anim:
		play(anim)
	return true


func _play_walk(moving: bool) -> void:
	flip_h = false
	var anim: StringName = StringName("walk_%s" % facing)
	if not moving and facing == &"down" and sprite_frames.has_animation(&"idle_down"):
		anim = &"idle_down"
	if not sprite_frames.has_animation(anim):
		return
	if moving:
		if animation != anim or not is_playing():
			play(anim)
	else:
		# Standing: the first walk frame, held.
		if animation != anim:
			animation = anim
		stop()
		frame = 0
