class_name ArtCatalog
extends RefCounted
## Every picture the game can show (Slice 5 plan section 3 item 2). One table:
## art id -> where its strips are, its animations, how it is seen and how tall
## it is. No other script names an art file.
##
## An entry:
## - "path": the start of every strip's file name; the animation's name and
##   ".png" follow ("res://assets/heroes/brute/brute_" + "walk_up" + ".png").
## - "view": [constant SIDE] (one view facing right, flipped by the game; names
##   have no direction) or [constant FOUR] (names end in _down, _up, _right,
##   _left; without a _left strip the _right one is flipped).
## - "head": height of the head over the feet, in art px.
## - "base": the animation it cannot do without. If its file is missing the
##   thing has no art and draws its placeholder.
## - "anims": name -> [frame count, frame width, fps, loops].
## - optional "height" (64) and "feet" (60): frame height, and the art px from
##   its top down to the ground line.
## - optional "shadow": the ground shadow's radii in world px.
## - optional "textures": animation name -> Texture2D, in place of files
##   (tests).

## Art px to world px.
const ART_SCALE: float = 2.0
const WALK_FPS: float = 8.0
const SIDE: StringName = &"side"
const FOUR: StringName = &"four"
const FRAME_HEIGHT: int = 64
const FEET: int = 60
const SHADOW: Vector2 = Vector2(24.0, 7.0)

const TABLE: Dictionary = {
	&"brute": {
		"path": "res://assets/heroes/brute/brute_", "view": FOUR, "head": 46,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [3, 64, WALK_FPS, true],
			&"walk_up": [3, 64, WALK_FPS, true],
			&"walk_right": [3, 64, WALK_FPS, true],
			&"walk_left": [3, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"punch_down": [1, 96, 1.0, false],
			&"punch_up": [1, 96, 1.0, false],
			&"punch_right": [1, 96, 1.0, false],
			&"punch_left": [1, 96, 1.0, false],
		},
	},
	&"vampire": {
		"path": "res://assets/heroes/vampire/vampire_", "view": FOUR, "head": 50,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [3, 64, WALK_FPS, true],
			&"walk_up": [3, 64, WALK_FPS, true],
			&"walk_right": [3, 64, WALK_FPS, true],
			&"walk_left": [3, 64, WALK_FPS, true],
			&"dash_down": [1, 96, 1.0, false],
			&"dash_up": [1, 96, 1.0, false],
			&"dash_right": [1, 96, 1.0, false],
			&"dash_left": [1, 96, 1.0, false],
			&"claw_down": [1, 96, 1.0, false],
			&"claw_up": [1, 96, 1.0, false],
			&"claw_right": [1, 96, 1.0, false],
			&"claw_left": [1, 96, 1.0, false],
		},
	},
}

## Ground materials ([GroundArt]): material -> {"atlas": the PNG
## tools/sprites/tile_cleanup.py wrote, "row": its row there, "variants": how
## many tiles are in that row}. Empty until the first tiles are painted.
const TILES: Dictionary = {}

## The tables in use. Tests swap them with [method use] and put them back with
## [method reset].
static var entries: Dictionary = TABLE
static var tiles: Dictionary = TILES
## The F1 switch: every placeholder shape shows again, for comparing.
static var placeholders: bool = false
## Goes up when what is shown may have changed, so sprites look again.
static var revision: int = 1

static var _found: Dictionary = {}
static var _frames: Dictionary = {}


static func use(p_entries: Dictionary, p_tiles: Dictionary = {}) -> void:
	entries = p_entries
	tiles = p_tiles
	_changed()


static func reset() -> void:
	entries = TABLE
	tiles = TILES
	placeholders = false
	_changed()


static func set_placeholders(on: bool) -> void:
	if on != placeholders:
		placeholders = on
		_changed()


static func _changed() -> void:
	revision += 1
	_found.clear()
	_frames.clear()


static func entry(id: StringName) -> Dictionary:
	return entries.get(id, {}) as Dictionary


## True when [param id] is in the table and its base picture is there.
static func has_art(id: StringName) -> bool:
	if not entries.has(id):
		return false
	if not _found.has(id):
		_found[id] = has_strip(id, entry(id)["base"])
	return _found[id]


## True when [param id] is drawn with its art now.
static func shown(id: StringName) -> bool:
	return not placeholders and has_art(id)


static func strip_path(id: StringName, anim: StringName) -> String:
	return "%s%s.png" % [entry(id)["path"], anim]


static func has_strip(id: StringName, anim: StringName) -> bool:
	var e: Dictionary = entry(id)
	if e.has("textures"):
		return (e["textures"] as Dictionary).has(anim)
	return ResourceLoader.exists(strip_path(id, anim), "Texture2D")


static func strip(id: StringName, anim: StringName) -> Texture2D:
	var e: Dictionary = entry(id)
	if e.has("textures"):
		return (e["textures"] as Dictionary).get(anim) as Texture2D
	return load(strip_path(id, anim)) as Texture2D


static func frame_height(id: StringName) -> int:
	return entry(id).get("height", FRAME_HEIGHT)


static func feet(id: StringName) -> int:
	return entry(id).get("feet", FEET)


static func shadow(id: StringName) -> Vector2:
	return entry(id).get("shadow", SHADOW)


## Builds the SpriteFrames for [param id]. A strip whose file is missing is
## left out; [ActorSprite] then shows the walk or stand instead.
static func build_frames(id: StringName) -> SpriteFrames:
	var out := SpriteFrames.new()
	out.remove_animation(&"default")
	var anims: Dictionary = entry(id)["anims"]
	for anim: StringName in anims:
		if not has_strip(id, anim):
			continue
		var spec: Array = anims[anim]
		var sheet: Texture2D = strip(id, anim)
		out.add_animation(anim)
		out.set_animation_speed(anim, float(spec[2]))
		out.set_animation_loop(anim, bool(spec[3]))
		for i: int in int(spec[0]):
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(i * int(spec[1]), 0, int(spec[1]), frame_height(id))
			out.add_frame(anim, atlas)
	return out


## [method build_frames], made once and shared by everyone with that id.
static func frames_for(id: StringName) -> SpriteFrames:
	if not _frames.has(id):
		_frames[id] = build_frames(id)
	return _frames[id]


## How high over the feet, in world px, something floats over a figure (a
## damage number, a prompt, a bubble): [param gap] over the drawn head, or
## [param today] for a figure without art.
static func mark_height(id: StringName, today: float, gap: float) -> float:
	if not shown(id):
		return today
	return float(entry(id)["head"]) * ART_SCALE + gap
