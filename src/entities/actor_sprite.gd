class_name ActorSprite
extends AnimatedSprite2D
## The picture of a hero, an enemy, a person or a prop (Slice 5 plan
## section 3 item 1), from its [ArtCatalog] entry. Art is high-res (several
## picture px to a world px), so the node is scaled down and filtered smoothly.
## Its origin is the feet, which is where bodies sit
## and what Y-sorting uses.
##
## It only shows state, it never holds any. Something without art keeps this
## node hidden, and its owner draws the placeholder instead.

## The art appeared, disappeared or became another figure's: the owner redraws
## and moves what floats over the head.
signal art_changed

## Below this speed (world px/s) a figure counts as standing still.
const MOVING_SPEED: float = 5.0
## A side view turns round only when the sideways share of the direction is
## more than this, so walking straight up or down never flickers.
const FLIP_SHARE: float = 0.1
const DIRECTIONS: Dictionary[StringName, Vector2] = {
	&"down": Vector2.DOWN, &"up": Vector2.UP, &"right": Vector2.RIGHT, &"left": Vector2.LEFT,
}
const FLASH_SHADER: Shader = preload("res://src/entities/flash.gdshader")

## The catalog id shown now; empty for none.
var art_id: StringName = &""
## The direction shown: &"down", &"up", &"right" or &"left" (a side view only
## uses the last two).
var facing: StringName = &"down"

var _seen: int = 0
## The last sideways direction shown, for a figure whose front or back is not
## drawn yet.
var _side: StringName = &"right"


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	scale = Vector2.ONE * ArtCatalog.draw_scale(&"")
	centered = true
	offset = _offset_for(&"")
	visible = false


func _process(_delta: float) -> void:
	# The F1 Placeholders switch.
	if _seen != ArtCatalog.revision:
		set_art(art_id)


## Shows [param id], or hides the node when it has no art.
func set_art(id: StringName) -> void:
	if id == art_id and _seen == ArtCatalog.revision:
		return
	art_id = id
	_seen = ArtCatalog.revision
	visible = ArtCatalog.shown(id)
	if visible:
		if is_side_view() and facing != &"left":
			facing = &"right"
		sprite_frames = ArtCatalog.frames_for(id)
		scale = Vector2.ONE * ArtCatalog.draw_scale(id)
		offset = _offset_for(id)
		_play_walk(false)
	else:
		sprite_frames = null
	art_changed.emit()


## True while the art is shown (whether or not its owner is hidden).
func is_shown() -> bool:
	return visible and sprite_frames != null


func is_side_view() -> bool:
	return ArtCatalog.entry(art_id).get("view", ArtCatalog.FOUR) == ArtCatalog.SIDE


## Which of the 4 drawn directions [param dir] is closest to.
static func facing_for(dir: Vector2, fallback: StringName = &"down") -> StringName:
	if dir.is_zero_approx():
		return fallback
	if absf(dir.x) > absf(dir.y):
		return &"right" if dir.x > 0.0 else &"left"
	return &"down" if dir.y > 0.0 else &"up"


## The direction this figure shows when it looks along [param dir].
func turned(dir: Vector2) -> StringName:
	if not is_side_view():
		return facing_for(dir, facing)
	if absf(dir.x) <= dir.length() * FLIP_SHARE:
		return facing
	return &"right" if dir.x > 0.0 else &"left"


## Picks the animation for this tick from the body's motion. [param velocity]
## is in px/s. [param pose] names a held action pose (&"punch", &"claw",
## &"dash") shown while it lasts, facing [param pose_dir]; empty means walk or
## stand. A pose without art falls back to walking.
func update_pose(velocity: Vector2, pose: StringName = &"", pose_dir: Vector2 = Vector2.ZERO) -> void:
	if not is_shown():
		return
	var moving: bool = velocity.length() > MOVING_SPEED
	if moving:
		facing = turned(velocity)
	speed_scale = 1.0
	if pose != &"" and show_pose(pose, pose_dir):
		return
	_play_walk(moving)
	if moving:
		speed_scale = ArtCatalog.walk_pace(art_id, animation, velocity.length())


## Plays the walk as fast as [param speed] (px/s) needs, for a figure with a
## "stride"; anything else at its own speed.
func keep_pace(speed: float) -> void:
	if not is_shown():
		return
	var walks: bool = is_playing() and String(animation).begins_with("walk")
	speed_scale = ArtCatalog.walk_pace(art_id, animation, speed) if walks else 1.0


## Turns a standing figure to look along [param dir].
func look_along(dir: Vector2) -> void:
	if not is_shown():
		return
	facing = turned(dir)
	_play_walk(false)


## Like [method update_pose] for a figure that knows where it looks: it does
## not turn round when it is knocked back.
func show_state(look: Vector2, moving: bool, pose: StringName = &"") -> void:
	if not is_shown():
		return
	facing = turned(look)
	if pose != &"" and show_pose(pose, look):
		return
	_play_walk(moving)


## Shows [param pose] facing [param dir]. Returns false when there is no art
## for it.
func show_pose(pose: StringName, dir: Vector2) -> bool:
	if not is_shown():
		return false
	var to: StringName = turned(dir)
	var anim: StringName = _strip_for(pose, to)
	if anim == &"":
		return false
	facing = to
	_set_flip(anim)
	if animation != anim or (not is_playing() and sprite_frames.get_animation_loop(anim)):
		play(anim)
	return true


## Mixes the picture toward [param color] by [param amount] (0 to 1): the red
## wind-up warning, which still reads on a dark sprite.
func set_flash(color: Color, amount: float) -> void:
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat == null:
		if amount <= 0.0:
			return
		mat = ShaderMaterial.new()
		mat.shader = FLASH_SHADER
		material = mat
	mat.set_shader_parameter(&"flash_color", color)
	mat.set_shader_parameter(&"flash_amount", clampf(amount, 0.0, 1.0))


func flash_amount() -> float:
	var mat: ShaderMaterial = material as ShaderMaterial
	return float(mat.get_shader_parameter(&"flash_amount")) if mat != null else 0.0


static func _offset_for(id: StringName) -> Vector2:
	return Vector2(0.0, (ArtCatalog.frame_height(id) / 2.0 - ArtCatalog.feet(id))
		* ArtCatalog.detail(id))


## The strip for [param pose] facing [param to], or empty. A pose without a
## direction in its name (the Digger's mound) is the same from everywhere.
func _strip_for(pose: StringName, to: StringName) -> StringName:
	if is_side_view():
		return pose if sprite_frames.has_animation(pose) else &""
	var anim: StringName = StringName("%s_%s" % [pose, to])
	if sprite_frames.has_animation(anim):
		return anim
	if to == &"left":
		anim = StringName("%s_right" % pose)
		if sprite_frames.has_animation(anim):
			return anim
	return pose if sprite_frames.has_animation(pose) else &""


## Mirrors a strip that is drawn facing right only.
func _set_flip(anim: StringName) -> void:
	flip_h = facing == &"left" and (is_side_view() or String(anim).ends_with("_right"))


## Walks or stands. Where walking is not drawn, it stands; where neither is
## (the Heavy from the front), it is seen from the side it last showed.
func _play_walk(moving: bool) -> void:
	if facing == &"left" or facing == &"right":
		_side = facing
	var anim: StringName = _strip_for(&"walk", facing)
	if not moving or anim == &"":
		var idle: StringName = _strip_for(&"idle", facing)
		if idle != &"":
			anim = idle
	if anim == &"":
		anim = _strip_for(&"walk", _side)
		if anim == &"":
			return
		flip_h = _side == &"left" and String(anim).ends_with("_right")
	else:
		_set_flip(anim)
	if moving:
		if animation != anim or not is_playing():
			_start_walk(anim)
	else:
		# Standing: one frame, held.
		if animation != anim:
			animation = anim
		stop()
		frame = 0


## Starts the walk [param anim]. Where its first picture is the standing one,
## it sets off with the step after it, so the feet do not drag, and a turn
## while walking goes on where the last direction was.
func _start_walk(anim: StringName) -> void:
	var step: int = 1 if ArtCatalog.walk_starts_standing(art_id) else 0
	var progress: float = 0.0
	if is_playing() and String(animation).begins_with("walk"):
		# The same moment of the round, also when that walk has more pictures.
		step = frame * sprite_frames.get_frame_count(anim) / sprite_frames.get_frame_count(animation)
		progress = frame_progress
	play(anim)
	if ArtCatalog.has_stride(art_id, anim):
		set_frame_and_progress(step, progress)
