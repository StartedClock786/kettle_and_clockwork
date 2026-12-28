class_name WhippleReveal
extends Node2D
## The Whipple reveal (Slice 4 plan section 4.4, Citadel Area Design doc
## section 3): when the Citadel's drawbridge starts lowering during play, all
## seven Whipple coachmen, Primus to Septimus, stand in a row by the
## Bridge-Keeper and wave for the length of the lowering scene, then are
## gone. It plays once per save ([constant ResidentRules.WHIPPLE_REVEAL_FLAG],
## saved); a bridge that loads already down plays nothing. From then on each
## coachman admits there are seven of them ([method Coachman.admits_seven]).

const NAMES: Array[String] = ["Primus", "Secundus", "Tertius", "Quartus", "Quintus",
	"Sextus", "Septimus"]
const FAMILY: String = "Whipple"
## The row's spacing (px): just wide enough for a raised hand beside the next
## one's whip.
const SPACING: float = 54.0
## Their picture ([ArtCatalog]), the same as [method Coachman.sprite_key].
const ART: StringName = &"whipple"
const WAVE_SPEED: float = 8.0

## The bridge whose lowering starts the reveal.
@export var bridge_path: NodePath = ^""
## How long the seven stand there (s): the lowering plus a beat.
@export var show_time: float = Drawbridge.LOWER_TIME + 2.0

## True while the seven stand in the row.
var playing: bool = false
## Times it has played on this scene load (tests).
var plays: int = 0
var auto_step: bool = true
## The seven, Primus first; hidden while they have no art.
var sprites: Array[ActorSprite] = []
var _t: float = 0.0


func _ready() -> void:
	add_to_group(&"whipple_reveals")
	for i: int in NAMES.size():
		var s := ActorSprite.new()
		s.name = NAMES[i]
		s.position = Vector2(float(i) * SPACING, 0)
		add_child(s)
		s.set_art(ART)
		sprites.append(s)
		PersonBody.attach(s, func() -> Vector2:
			return Vector2.ZERO if playing else PersonBody.NOWHERE)
	var bridge: Drawbridge = get_node_or_null(bridge_path) as Drawbridge
	if bridge != null:
		bridge.lowering_started.connect(on_lowering_started)
	visible = false


## The bridge started lowering: plays unless it has played before.
func on_lowering_started() -> void:
	var data: SaveData = _data()
	if playing or not ResidentRules.reveal_due(data):
		return
	playing = true
	plays += 1
	_t = 0.0
	_wave()
	visible = true
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		region.game_state.call(&"set_flag", ResidentRules.WHIPPLE_REVEAL_FLAG, true)
	queue_redraw()


func step(delta: float) -> void:
	if not playing:
		return
	_t += delta
	if _t >= show_time:
		playing = false
		visible = false
	_wave()
	queue_redraw()


## Shows where each arm is now: they wave one picture apart, like the
## placeholder's, so the wave runs along the row.
func _wave() -> void:
	for i: int in sprites.size():
		var s: ActorSprite = sprites[i]
		if not playing or not s.is_shown() or not s.show_pose(&"wave", Vector2.DOWN):
			continue
		s.pause()
		var frames: SpriteFrames = s.sprite_frames
		s.frame = posmod(int(_t * frames.get_animation_speed(s.animation)) + i,
			frames.get_frame_count(s.animation))


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func _data() -> SaveData:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return region.game_state.get(&"data") as SaveData


func _draw() -> void:
	if not playing:
		return
	var c: Color = Coachman.family_color(FAMILY)
	var font: Font = ThemeDB.fallback_font
	for i: int in NAMES.size():
		var at := Vector2(float(i) * SPACING, 0)
		if sprites[i].is_shown():
			draw_colored_polygon(Talkable._ellipse(at, ArtCatalog.shadow(ART)), Color(0, 0, 0, 0.3))
		else:
			draw_circle(at + Vector2(0, -10), 10.0, c)
			draw_rect(Rect2(at + Vector2(-7, -34), Vector2(14, 14)), c.darkened(0.55))
			var wave: float = sin(_t * WAVE_SPEED + float(i)) * 0.6
			var hand: Vector2 = at + Vector2(12, -18) + Vector2(sin(wave), -cos(wave)) * 14.0
			draw_line(at + Vector2(8, -12), hand, c, 3.0)
		draw_string(font, at + Vector2(-20, 14), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 40, 8,
			Color(1, 1, 1))
