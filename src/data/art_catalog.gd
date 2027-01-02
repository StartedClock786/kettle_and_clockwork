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
## - optional "detail": picture px in one art px, if not [constant DETAIL].
## - optional "shadow": the ground shadow's radii in world px.
## - optional "stride": world px walked in one round of the walk. The walk then
##   keeps pace with the figure's speed; without it, it always plays at its fps.
##   Such a walk is drawn stand, step, stand, other step; a figure with idle
##   pictures of its own has only steps in it. Or walk name -> px, when only some
##   walks keep pace: the others play at their fps.
## - optional "textures": animation name -> Texture2D, in place of files
##   (tests).

## Art px to world px. Sizes in the table are art px.
const ART_SCALE: float = 2.0
## Picture px in one art px: the art is high-res, so a full HD window still
## shows every one of them.
const DETAIL: int = 4
## Picture px along one 32 px floor cell in a ground atlas.
const CELL_PX: int = 64
const WALK_FPS: float = 8.0
const WHARF: String = "res://assets/tiles/wharf.png"
const SIDE: StringName = &"side"
const FOUR: StringName = &"four"
const FRAME_HEIGHT: int = 64
const FEET: int = 60
const SHADOW: Vector2 = Vector2(24.0, 7.0)
## Twice the distance between the Brute's feet. Smaller = quicker feet.
const BRUTE_STRIDE: float = 66.0
const PEOPLE_SHADOW: Vector2 = Vector2(18.0, 6.0)
const PEOPLE_STRIDE: float = 64.0
## Dossie's wheel is drawn turning from one spoke to the next in one round. Really
## that is 9 px; at her speed the spokes would only flicker, so they turn slower.
const DOSSIE_WHEEL_STRIDE: float = 22.0
## From one tilt to the other and back.
const DOSSIE_TILT_STRIDE: float = 96.0
## Twice the distance between the Vampire's feet when both are on the ground.
const VAMPIRE_STRIDE: float = 68.0
## Her walks to the side go further in a round than her feet do. At her speed 68
## is 5 steps a second, and from the side both steps have the same outline: with
## the camera on her that flickered and looked like walking backwards.
const VAMPIRE_SIDE_STRIDE: float = 102.0
## The Gunslinger's side walks. Longer than his feet are apart (60), or he would
## take more than 6 steps a second.
const GUNSLINGER_STRIDE: float = 74.0
## The female Shooter's walks. To the side it is ROUND in
## tools/sprites/shooter_f_steps.py: with any other number her feet slide.
const SHOOTER_F_STRIDE: float = 70.0
const SHOOTER_F_SIDE_STRIDE: float = 50.0
## The rich Shooter's: ROUND in shooter_rich_steps.py to the side.
const SHOOTER_RICH_STRIDE: float = 70.0
const SHOOTER_RICH_SIDE_STRIDE: float = 50.0
## The Heavy: 2 * STEP / STANCE in heavy_steps.py, at the size he is drawn.
const HEAVY_STRIDE: float = 51.0
## The same for the rich one (STRIDE in heavy_rich_steps.py).
const HEAVY_RICH_STRIDE: float = 48.0
## The Shielded's: how far his foot on the ground moves back in a round of his
## side walk (shielded_steps.py), so it stands still on the floor.
const SHIELDED_STRIDE: float = 46.0

## Wired in, but not painted yet: they show their placeholder until the sheet is
## in tools/sprites/source/ ("waiting" in sprites.json) and the art is built.
const WAITING: Array[StringName] = []

## The five street cats are one painted cat in five coats (cat_art.py).
const CAT_ANIMS: Dictionary = {
	&"walk_down": [4, 32, WALK_FPS, true],
	&"walk_up": [4, 32, WALK_FPS, true],
	&"walk_right": [4, 32, WALK_FPS, true],
	&"walk_left": [4, 32, WALK_FPS, true],
	&"sit_right": [1, 48, 1.0, true],
	&"wash_right": [1, 48, 1.0, true],
	&"sleep_right": [1, 48, 1.0, true],
	&"stalk_right": [1, 48, 1.0, true],
	&"leap_right": [1, 48, 1.0, true],
	&"land_right": [1, 48, 1.0, true],
	&"eat_right": [1, 48, 1.0, true],
	&"bat_right": [1, 48, 1.0, true],
	&"roll_right": [1, 48, 1.0, true],
}
## World px in one round of a cat's walk.
const CAT_STRIDE: float = 38.0

const TABLE: Dictionary = {
	&"brute": {
		"path": "res://assets/heroes/brute/brute_", "view": FOUR, "head": 46,
		"base": &"walk_down",
		"stride": BRUTE_STRIDE,
		"anims": {
			&"walk_down": [6, 80, WALK_FPS, true],
			&"walk_up": [6, 80, WALK_FPS, true],
			&"walk_right": [6, 80, WALK_FPS, true],
			&"walk_left": [6, 80, WALK_FPS, true],
			&"idle_down": [1, 80, 1.0, true],
			&"idle_up": [1, 80, 1.0, true],
			&"idle_right": [1, 80, 1.0, true],
			&"idle_left": [1, 80, 1.0, true],
			&"punch_down": [1, 96, 1.0, false],
			&"punch_up": [1, 96, 1.0, false],
			&"punch_right": [1, 96, 1.0, false],
			&"punch_left": [1, 96, 1.0, false],
		},
	},
	&"vampire": {
		"path": "res://assets/heroes/vampire/vampire_", "view": FOUR, "head": 50,
		"base": &"walk_down",
		"stride": {
			&"walk_down": VAMPIRE_STRIDE, &"walk_up": VAMPIRE_STRIDE,
			&"walk_right": VAMPIRE_SIDE_STRIDE, &"walk_left": VAMPIRE_SIDE_STRIDE,
		},
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [6, 64, WALK_FPS, true],
			&"walk_left": [6, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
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
	# His sides are drawn one by one: the revolver stays in his right hand.
	&"gunslinger": {
		"path": "res://assets/heroes/gunslinger/gunslinger_", "view": FOUR, "head": 48,
		"base": &"walk_down",
		"stride": {&"walk_right": GUNSLINGER_STRIDE, &"walk_left": GUNSLINGER_STRIDE},
		"anims": {
			&"walk_down": [3, 64, WALK_FPS, true],
			&"walk_up": [3, 64, WALK_FPS, true],
			&"walk_right": [6, 64, WALK_FPS, true],
			&"walk_left": [6, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"shoot_down": [1, 96, 1.0, false],
			&"shoot_up": [1, 96, 1.0, false],
			&"shoot_right": [1, 96, 1.0, false],
			&"shoot_left": [1, 96, 1.0, false],
			&"dash_down": [1, 96, 1.0, false],
			&"dash_up": [1, 96, 1.0, false],
			&"dash_right": [1, 96, 1.0, false],
			&"dash_left": [1, 96, 1.0, false],
		},
	},
	# His left is his right side flipped: on the painted left sheets the club
	# changes hands from picture to picture.
	&"walker": {
		"path": "res://assets/enemies/walker/walker_", "view": FOUR, "head": 44,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [6, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"windup_down": [1, 96, 1.0, false],
			&"windup_up": [1, 96, 1.0, false],
			&"windup_right": [1, 96, 1.0, false],
			&"strike_down": [1, 96, 1.0, false],
			&"strike_up": [1, 96, 1.0, false],
			&"strike_right": [1, 96, 1.0, false],
		},
	},
	# The same soldier as a woman, for looks only ([member Walker.female]).
	&"walker_f": {
		"path": "res://assets/enemies/walker_f/walker_f_", "view": FOUR, "head": 44,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [6, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"windup_down": [1, 96, 1.0, false],
			&"windup_up": [1, 96, 1.0, false],
			&"windup_right": [1, 96, 1.0, false],
			&"strike_down": [1, 96, 1.0, false],
			&"strike_up": [1, 96, 1.0, false],
			&"strike_right": [1, 96, 1.0, false],
		},
	},
	# His hole is on his spot, so the ground line runs through its middle.
	&"digger": {
		"path": "res://assets/enemies/digger/digger_", "view": FOUR, "head": 30,
		"base": &"mound", "feet": 52,
		"anims": {
			&"mound": [2, 64, 4.0, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"strike_down": [1, 96, 1.0, false],
			&"strike_up": [1, 96, 1.0, false],
			&"strike_right": [1, 96, 1.0, false],
			&"strike_left": [1, 96, 1.0, false],
		},
	},
	# In Gilded Heights. Only his hat shows while he digs; it tips before he bursts
	# out. Hit and sinking back to the left are the right ones, flipped.
	&"digger_rich": {
		"path": "res://assets/enemies/digger_rich/digger_rich_", "view": FOUR, "head": 36,
		"base": &"mound", "feet": 52,
		"anims": {
			&"mound": [6, 64, 9.0, true],
			&"telegraph": [1, 64, 1.0, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"strike_down": [1, 96, 1.0, false],
			&"strike_up": [1, 96, 1.0, false],
			&"strike_right": [1, 96, 1.0, false],
			&"strike_left": [1, 96, 1.0, false],
			&"hit_down": [1, 64, 1.0, false],
			&"hit_up": [1, 64, 1.0, false],
			&"hit_right": [1, 64, 1.0, false],
			&"sink_down": [1, 64, 1.0, false],
			&"sink_up": [1, 64, 1.0, false],
			&"sink_right": [1, 64, 1.0, false],
		},
	},
	&"loot_runner": {
		"path": "res://assets/enemies/loot_runner/loot_runner_", "view": FOUR, "head": 42,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [6, 80, 12.0, true],
			&"walk_up": [6, 80, 12.0, true],
			&"walk_right": [6, 80, 12.0, true],
			&"walk_left": [6, 80, 12.0, true],
			&"idle_down": [1, 80, 1.0, true],
			&"idle_up": [1, 80, 1.0, true],
			&"idle_right": [1, 80, 1.0, true],
			&"idle_left": [1, 80, 1.0, true],
			&"stumble_down": [1, 80, 1.0, false],
			&"stumble_up": [1, 80, 1.0, false],
			&"stumble_right": [1, 80, 1.0, false],
			&"stumble_left": [1, 80, 1.0, false],
		},
	},
	# His walk is slower than the Walker's: he takes his time and strafes.
	&"shooter": {
		"path": "res://assets/enemies/shooter/shooter_", "view": FOUR, "head": 44,
		"base": &"idle_down",
		"anims": {
			&"walk_down": [6, 64, 5.0, true],
			&"walk_up": [6, 64, 5.0, true],
			&"walk_right": [6, 64, 5.0, true],
			&"walk_left": [6, 64, 5.0, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"aim_down": [1, 96, 1.0, false],
			&"aim_up": [1, 96, 1.0, false],
			&"aim_right": [1, 96, 1.0, false],
			&"aim_left": [1, 96, 1.0, false],
			&"shoot_down": [1, 96, 1.0, false],
			&"shoot_up": [1, 96, 1.0, false],
			&"shoot_right": [1, 96, 1.0, false],
			&"shoot_left": [1, 96, 1.0, false],
		},
	},
	# The same soldier as a woman, for looks only ([member Shooter.female]).
	&"shooter_f": {
		"path": "res://assets/enemies/shooter_f/shooter_f_", "view": FOUR, "head": 44,
		"base": &"idle_down",
		"stride": {
			&"walk_down": SHOOTER_F_STRIDE, &"walk_up": SHOOTER_F_STRIDE,
			&"walk_right": SHOOTER_F_SIDE_STRIDE, &"walk_left": SHOOTER_F_SIDE_STRIDE,
		},
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [8, 64, WALK_FPS, true],
			&"walk_left": [8, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"aim_down": [1, 96, 1.0, false],
			&"aim_up": [1, 96, 1.0, false],
			&"aim_right": [1, 96, 1.0, false],
			&"aim_left": [1, 96, 1.0, false],
			&"shoot_down": [1, 96, 1.0, false],
			&"shoot_up": [1, 96, 1.0, false],
			&"shoot_right": [1, 96, 1.0, false],
			&"shoot_left": [1, 96, 1.0, false],
		},
	},
	# The wealthy one of the upper districts ([member Shooter.rich]). Left is the
	# right side flipped. After a miss she is seen from the side.
	&"shooter_rich": {
		"path": "res://assets/enemies/shooter_rich/shooter_rich_", "view": FOUR, "head": 44,
		"base": &"idle_down",
		"stride": {
			&"walk_down": SHOOTER_RICH_STRIDE, &"walk_up": SHOOTER_RICH_STRIDE,
			&"walk_right": SHOOTER_RICH_SIDE_STRIDE,
		},
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [8, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"aim_down": [1, 96, 1.0, false],
			&"aim_up": [1, 96, 1.0, false],
			&"aim_right": [1, 96, 1.0, false],
			&"shoot_down": [1, 96, 1.0, false],
			&"shoot_up": [1, 96, 1.0, false],
			&"shoot_right": [1, 96, 1.0, false],
			&"shock_right": [1, 96, 1.0, false],
			&"scold_right": [1, 96, 1.0, false],
			&"huff_right": [1, 96, 1.0, false],
		},
	},
	# His sides are posed anew by heavy_steps.py: with the stride, the planted foot
	# stays where it is on the ground.
	&"heavy": {
		"path": "res://assets/enemies/heavy/heavy_", "view": FOUR, "head": 52,
		"stride": HEAVY_STRIDE,
		"base": &"walk_right", "height": 80, "feet": 70, "shadow": Vector2(34.0, 9.0),
		"anims": {
			&"walk_down": [6, 80, 6.0, true],
			&"walk_up": [6, 80, 6.0, true],
			&"walk_right": [8, 80, 7.0, true],
			&"walk_left": [8, 80, 7.0, true],
			&"idle_right": [1, 80, 1.0, true],
			&"idle_left": [1, 80, 1.0, true],
			&"windup_down": [1, 96, 1.0, false],
			&"windup_up": [1, 96, 1.0, false],
			&"windup_right": [1, 96, 1.0, false],
			&"windup_left": [1, 96, 1.0, false],
			&"slam_down": [1, 96, 1.0, false],
			&"slam_up": [1, 96, 1.0, false],
			&"slam_right": [1, 96, 1.0, false],
			&"slam_left": [1, 96, 1.0, false],
			&"stagger_down": [1, 80, 1.0, false],
			&"stagger_up": [1, 80, 1.0, false],
			&"stagger_right": [1, 80, 1.0, false],
			&"stagger_left": [1, 80, 1.0, false],
		},
	},
	# The Heavy of the rich districts, for looks only ([member Heavy.rich]). Left is
	# the right side flipped. Staggered, he is seen from the side from everywhere:
	# his strongbox springs open, then he gathers up his coins.
	&"heavy_rich": {
		"path": "res://assets/enemies/heavy_rich/heavy_rich_", "view": FOUR, "head": 52,
		"stride": HEAVY_RICH_STRIDE,
		"base": &"walk_right", "height": 80, "feet": 70, "shadow": Vector2(34.0, 9.0),
		"anims": {
			&"walk_down": [6, 80, 6.0, true],
			&"walk_up": [6, 80, 6.0, true],
			&"walk_right": [8, 80, 7.0, true],
			&"idle_down": [1, 80, 1.0, true],
			&"idle_up": [1, 80, 1.0, true],
			&"idle_right": [1, 80, 1.0, true],
			&"windup_down": [1, 96, 1.0, false],
			&"windup_up": [1, 96, 1.0, false],
			&"windup_right": [1, 96, 1.0, false],
			&"slam_down": [1, 96, 1.0, false],
			&"slam_up": [1, 96, 1.0, false],
			&"slam_right": [1, 96, 1.0, false],
			&"stagger_down": [2, 96, 2.5, false],
			&"stagger_up": [2, 96, 2.5, false],
			&"stagger_right": [2, 96, 2.5, false],
		},
	},
	# Left is the right side flipped.
	&"shielded": {
		"path": "res://assets/enemies/shielded/shielded_", "view": FOUR, "head": 44,
		"base": &"idle_down", "stride": SHIELDED_STRIDE,
		"anims": {
			&"walk_down": [6, 64, WALK_FPS, true],
			&"walk_up": [6, 64, WALK_FPS, true],
			&"walk_right": [8, 64, WALK_FPS, true],
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"windup_down": [1, 96, 1.0, false],
			&"windup_up": [1, 96, 1.0, false],
			&"windup_right": [1, 96, 1.0, false],
			&"strike_down": [1, 96, 1.0, false],
			&"strike_up": [1, 96, 1.0, false],
			&"strike_right": [1, 96, 1.0, false],
		},
	},
	# His shield: it can point another way than he does ([Shielded] holds it up).
	&"shielded_shield": {
		"path": "res://assets/enemies/shielded_shield/shielded_shield_", "view": FOUR,
		"base": &"whole_down",
		"anims": {
			&"whole_down": [1, 32, 1.0, true],
			&"whole_up": [1, 32, 1.0, true],
			&"whole_right": [1, 32, 1.0, true],
			&"broken_down": [1, 32, 1.0, true],
			&"broken_up": [1, 32, 1.0, true],
			&"broken_right": [1, 32, 1.0, true],
		},
	},
	# The Wharf's citizens: stand, step, stand, other step, so the first picture
	# is also how they stand.
	# Her head mark is over the basket.
	&"citizen_eel_seller": {
		"path": "res://assets/people/citizen_eel_seller/citizen_eel_seller_", "view": FOUR, "head": 54,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# The eel lady at work ([CitizenCatch]): the same woman with an empty basket,
	# and without it, catching fish by hand.
	&"eel_seller_empty": {
		"path": "res://assets/people/eel_seller_empty/eel_seller_empty_", "view": FOUR, "head": 54,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"eel_seller_catch": {
		"path": "res://assets/people/eel_seller_catch/eel_seller_catch_", "view": SIDE, "head": 44,
		"base": &"idle", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle": [1, 64, 1.0, true],
			&"reach": [1, 64, 1.0, true],
			&"dip": [1, 64, 1.0, true],
			&"snatch": [1, 64, 1.0, true],
			&"rise": [1, 64, 1.0, true],
			&"hold": [1, 64, 1.0, true],
			&"wriggle": [1, 64, 1.0, true],
			&"show": [1, 64, 1.0, true],
		},
	},
	# Stage 2: fishing with her net, and the open net alone, as it flies (its
	# "feet" are its middle).
	&"eel_seller_net": {
		"path": "res://assets/people/eel_seller_net/eel_seller_net_", "view": SIDE, "head": 44,
		"base": &"idle", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle": [1, 64, 1.0, true],
			&"swing": [1, 64, 1.0, true],
			&"throw": [1, 64, 1.0, true],
			&"pull": [1, 64, 1.0, true],
			&"haul": [1, 64, 1.0, true],
			&"full": [1, 64, 1.0, true],
		},
	},
	# She sets the basket down, picture by picture; backwards she picks it up. The
	# last one is without the basket.
	&"eel_seller_basket": {
		"path": "res://assets/people/eel_seller_basket/eel_seller_basket_", "view": SIDE, "head": 44,
		"base": &"set_1", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"set_1": [1, 96, 1.0, true],
			&"set_2": [1, 96, 1.0, true],
			&"set_3": [1, 96, 1.0, true],
			&"set_4": [1, 96, 1.0, true],
			&"set_5": [1, 96, 1.0, true],
			&"set_6": [1, 96, 1.0, true],
		},
	},
	# The front of the basket in her hands, over what lies in it.
	&"eel_seller_set_rim": {
		"path": "res://assets/props/eel_seller_set_rim/eel_seller_set_rim_", "view": SIDE, "head": 0, "height": 24, "feet": 24,
		"base": &"set_1",
		"anims": {
			&"set_1": [1, 96, 1.0, true],
			&"set_2": [1, 96, 1.0, true],
			&"set_3": [1, 96, 1.0, true],
			&"set_4": [1, 96, 1.0, true],
			&"set_5": [1, 96, 1.0, true],
		},
	},
	# Without the basket: standing, bent over the basket with closed hands, and
	# lifting her net.
	&"eel_seller_bare": {
		"path": "res://assets/people/eel_seller_bare/eel_seller_bare_", "view": FOUR, "head": 44,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"grip_right": [1, 64, 1.0, true],
			&"lift_right": [1, 64, 1.0, true],
		},
	},
	# Her net alone: folded, as it lies in the basket, and hanging from its knot.
	&"eel_net_parts": {
		"path": "res://assets/props/eel_net_parts/eel_net_parts_", "view": SIDE, "head": 0, "height": 32, "feet": 32,
		"base": &"folded",
		"anims": {&"folded": [1, 32, 1.0, true], &"hanging": [1, 32, 1.0, true]},
	},
	&"eel_net": {
		"path": "res://assets/props/eel_net/eel_net_", "view": SIDE, "head": 0, "height": 32, "feet": 17,
		"base": &"idle",
		"anims": {&"idle": [1, 32, 1.0, true]},
	},
	# The front of the basket on her head, over the fish in it. It is drawn with
	# her walk, so its "feet" are only the basket's lower half.
	&"eel_seller_rim": {
		"path": "res://assets/props/eel_seller_rim/eel_seller_rim_", "view": FOUR, "head": 54, "feet": 14,
		"base": &"walk_down",
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# Her basket on the ground: all of it, and what is in front of the fish.
	&"eel_basket": {
		"path": "res://assets/props/eel_basket/eel_basket_", "view": SIDE, "head": 13, "height": 16, "feet": 16,
		"base": &"idle",
		"anims": {&"idle": [1, 32, 1.0, true], &"front": [1, 32, 1.0, true]},
	},
	# The river fish, seen from above; their "feet" are their middle. "held" is
	# the fish out of the water, from the side, hanging from her hand.
	&"fish_eel": {
		"path": "res://assets/props/fish_eel/fish_eel_", "view": FOUR, "head": 0, "height": 32, "feet": 17,
		"base": &"swim_right",
		"anims": {
			&"swim_down": [3, 32, WALK_FPS, true],
			&"swim_up": [3, 32, WALK_FPS, true],
			&"swim_right": [3, 32, WALK_FPS, true],
			&"swim_left": [3, 32, WALK_FPS, true],
			&"held": [3, 32, WALK_FPS, true],
		},
	},
	&"fish_trout": {
		"path": "res://assets/props/fish_trout/fish_trout_", "view": FOUR, "head": 0, "height": 32, "feet": 17,
		"base": &"swim_right",
		"anims": {
			&"swim_down": [3, 32, WALK_FPS, true],
			&"swim_up": [3, 32, WALK_FPS, true],
			&"swim_right": [3, 32, WALK_FPS, true],
			&"swim_left": [3, 32, WALK_FPS, true],
			&"held": [3, 32, WALK_FPS, true],
		},
	},
	&"fish_roach": {
		"path": "res://assets/props/fish_roach/fish_roach_", "view": FOUR, "head": 0, "height": 32, "feet": 17,
		"base": &"swim_right",
		"anims": {
			&"swim_down": [3, 32, WALK_FPS, true],
			&"swim_up": [3, 32, WALK_FPS, true],
			&"swim_right": [3, 32, WALK_FPS, true],
			&"swim_left": [3, 32, WALK_FPS, true],
			&"held": [3, 32, WALK_FPS, true],
		},
	},
	# The Wharf's street cats, what they hunt and play with ([StreetCat]).
	&"cat_grey": {
		"path": "res://assets/animals/cat_grey/cat_grey_", "view": FOUR, "head": 17, "height": 32, "feet": 28,
		"base": &"walk_down", "stride": CAT_STRIDE, "anims": CAT_ANIMS,
	},
	&"cat_ginger": {
		"path": "res://assets/animals/cat_ginger/cat_ginger_", "view": FOUR, "head": 17, "height": 32, "feet": 28,
		"base": &"walk_down", "stride": CAT_STRIDE, "anims": CAT_ANIMS,
	},
	&"cat_black": {
		"path": "res://assets/animals/cat_black/cat_black_", "view": FOUR, "head": 17, "height": 32, "feet": 28,
		"base": &"walk_down", "stride": CAT_STRIDE, "anims": CAT_ANIMS,
	},
	&"cat_cream": {
		"path": "res://assets/animals/cat_cream/cat_cream_", "view": FOUR, "head": 17, "height": 32, "feet": 28,
		"base": &"walk_down", "stride": CAT_STRIDE, "anims": CAT_ANIMS,
	},
	&"cat_brown": {
		"path": "res://assets/animals/cat_brown/cat_brown_", "view": FOUR, "head": 17, "height": 32, "feet": 28,
		"base": &"walk_down", "stride": CAT_STRIDE, "anims": CAT_ANIMS,
	},
	&"mouse": {
		"path": "res://assets/animals/mouse/mouse_", "view": SIDE, "head": 7, "height": 16, "feet": 14,
		"base": &"idle",
		"anims": {&"idle": [1, 24, 1.0, true], &"walk": [2, 24, 14.0, true]},
	},
	# The gull ([Gull]). While it flies its "feet" are its belly, with its legs
	# drawn in: [constant Gull.LEGS] makes up for it.
	&"gull": {
		"path": "res://assets/animals/gull/gull_", "view": SIDE, "head": 15, "height": 32, "feet": 24,
		"base": &"idle",
		"anims": {&"idle": [1, 24, 1.0, true], &"cry": [1, 24, 1.0, true], &"fly": [2, 24, 6.0, true]},
	},
	&"cork_float": {
		"path": "res://assets/props/cork_float/cork_float_", "view": SIDE, "head": 4, "height": 16, "feet": 14,
		"base": &"idle",
		"anims": {&"idle": [1, 16, 1.0, true]},
	},
	# A hidden cache ([CacheSpot]): closed, open, nailed shut, and shut with the
	# grey cat asleep on it.
	&"cache": {
		"path": "res://assets/props/cache/cache_", "view": SIDE, "head": 28, "height": 48, "feet": 44,
		"base": &"idle",
		"anims": {
			&"idle": [1, 40, 1.0, true],
			&"open": [1, 40, 1.0, true],
			&"shut": [1, 40, 1.0, true],
			&"cat": [1, 40, 1.0, true],
		},
	},
	&"citizen_mudlark": {
		"path": "res://assets/people/citizen_mudlark/citizen_mudlark_", "view": FOUR, "head": 40,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# Digging and shaking his sieve ([CitizenDig]), and the boat he lives in.
	&"mudlark_dig": {
		"path": "res://assets/people/mudlark_dig/mudlark_dig_", "view": SIDE, "head": 40,
		"base": &"ready", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"ready": [1, 64, 1.0, true],
			&"scoop": [1, 64, 1.0, true],
			&"lift": [1, 64, 1.0, true],
			&"shake_1": [1, 64, 1.0, true],
			&"shake_2": [1, 64, 1.0, true],
			&"find": [1, 64, 1.0, true],
		},
	},
	# Taking it off his back (backwards: putting it on), him without it, and the
	# sieve alone.
	&"mudlark_sieve": {
		"path": "res://assets/people/mudlark_sieve/mudlark_sieve_", "view": SIDE, "head": 40,
		"base": &"off_1", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"off_1": [1, 64, 1.0, true],
			&"off_2": [1, 64, 1.0, true],
			&"off_3": [1, 64, 1.0, true],
		},
	},
	&"mudlark_bare": {
		"path": "res://assets/people/mudlark_bare/mudlark_bare_", "view": FOUR, "head": 40,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"sieve": {
		"path": "res://assets/props/sieve/sieve_",
		"view": SIDE, "head": 15, "base": &"idle", "height": 24, "feet": 22,
		"anims": {&"idle": [1, 24, 1.0, true]},
	},
	&"mudlark_boat": {
		"path": "res://assets/props/mudlark_boat/mudlark_boat_",
		"view": SIDE, "head": 32, "base": &"idle", "height": 48, "feet": 44,
		"anims": {&"idle": [1, 128, 1.0, true]},
	},
	# The small house in the boat's place, from his stage 4 on: free-standing, its foot on
	# the ground line (tools/sprites/houses.json).
	&"mud_kids_house_front": {
		"path": "res://assets/props/mud_kids_house_front/mud_kids_house_front_",
		"view": SIDE, "head": 80, "base": &"idle", "height": 80, "feet": 80,
		"anims": {&"idle": [1, 80, 1.0, true]},
	},
	# His sister once she is well, on her walks ([MinnowOut]).
	&"minnow": {
		"path": "res://assets/people/minnow/minnow_", "view": FOUR, "head": 30,
		"base": &"walk_down", "shadow": Vector2(13.0, 5.0), "stride": PEOPLE_STRIDE * 0.75,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# His sister in front of the boat ([Minnow]), and the small things that tell
	# how the two are doing. All of it is seen from the front only.
	&"minnow_sick": {
		"path": "res://assets/people/minnow_sick/minnow_sick_", "view": SIDE, "head": 23,
		"base": &"look", "shadow": Vector2(16.0, 5.0),
		"anims": {
			&"look": [1, 64, 1.0, true],
			&"cough": [1, 64, 1.0, true],
			&"droop": [1, 64, 1.0, true],
			&"calm": [1, 64, 1.0, true],
			&"wave_1": [1, 64, 1.0, true],
			&"wave_2": [1, 64, 1.0, true],
		},
	},
	&"mudlark_things": {
		"path": "res://assets/props/mudlark_things/mudlark_things_",
		"view": SIDE, "head": 15, "base": &"tonic", "height": 20, "feet": 18,
		"anims": {
			&"tonic": [1, 16, 1.0, true],
			&"tonic_empty": [1, 16, 1.0, true],
			&"medicine": [1, 16, 1.0, true],
			&"medicine_half": [1, 16, 1.0, true],
			&"iou": [1, 16, 1.0, true],
			&"iou_rolled": [1, 16, 1.0, true],
			&"spoon": [1, 16, 1.0, true],
			&"soup": [1, 16, 1.0, true],
		},
	},
	&"citizen_bargee": {
		"path": "res://assets/people/citizen_bargee/citizen_bargee_", "view": FOUR, "head": 44,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"citizen_net_mender": {
		"path": "res://assets/people/citizen_net_mender/citizen_net_mender_", "view": FOUR, "head": 46,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"citizen_dock_clerk": {
		"path": "res://assets/people/citizen_dock_clerk/citizen_dock_clerk_", "view": FOUR, "head": 41,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"citizen_night_wanderer": {
		"path": "res://assets/people/citizen_night_wanderer/citizen_night_wanderer_", "view": FOUR, "head": 42,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# The eel lady's two customers from Baker's Row.
	&"citizen_queuer": {
		"path": "res://assets/people/citizen_queuer/citizen_queuer_", "view": FOUR, "head": 42,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	&"citizen_market_shopper": {
		"path": "res://assets/people/citizen_market_shopper/citizen_market_shopper_", "view": FOUR, "head": 42,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# The seven Whipple coachmen ([Coachman], [WhippleReveal]). He only ever
	# stands. His head mark is over the hat.
	&"whipple": {
		"path": "res://assets/people/whipple/whipple_", "view": FOUR, "head": 50,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"wave_down": [4, 64, 7.0, true],
		},
	},
	# He only ever stands.
	&"bridge_keeper": {
		"path": "res://assets/people/bridge_keeper/bridge_keeper_", "view": FOUR, "head": 44,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
		},
	},
	&"miller": {
		"path": "res://assets/people/miller/miller_", "view": FOUR, "head": 42,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
		},
	},
	# On the Wharf, and at camp ([AgnesResident]): resting, and at her shelf.
	&"agnes": {
		"path": "res://assets/people/agnes/agnes_", "view": FOUR, "head": 44,
		"base": &"walk_down", "shadow": PEOPLE_SHADOW, "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [4, 64, WALK_FPS, true],
			&"walk_left": [4, 64, WALK_FPS, true],
			&"rest_down": [1, 64, 1.0, true],
			&"judge_down": [1, 64, 1.0, true],
			&"nod_down": [1, 64, 1.0, true],
			&"straighten_right": [2, 64, 1.5, true],
			&"pleased_right": [1, 64, 1.0, true],
		},
	},
	&"woolsworth": {
		"path": "res://assets/people/woolsworth/woolsworth_", "view": FOUR, "head": 28,
		"base": &"walk_down", "shadow": Vector2(24.0, 7.0), "stride": PEOPLE_STRIDE,
		"anims": {
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [3, 64, WALK_FPS, true],
			&"walk_left": [3, 64, WALK_FPS, true],
		},
	},
	# She rolls: from the side her wheel turns, from the front and back she tilts
	# from side to side (dossie_art.py). Her head mark is over the flag.
	&"dossie": {
		"path": "res://assets/people/dossie/dossie_", "view": FOUR, "head": 43,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW, "stride": {
			&"walk_down": DOSSIE_TILT_STRIDE, &"walk_up": DOSSIE_TILT_STRIDE,
			&"walk_right": DOSSIE_WHEEL_STRIDE, &"walk_left": DOSSIE_WHEEL_STRIDE,
		},
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
			&"walk_down": [4, 64, WALK_FPS, true],
			&"walk_up": [4, 64, WALK_FPS, true],
			&"walk_right": [3, 64, WALK_FPS, true],
			&"walk_left": [3, 64, WALK_FPS, true],
		},
	},
	# How the tour leaves her: her flag black, or winking.
	&"dossie_truth": {
		"path": "res://assets/people/dossie_truth/dossie_truth_", "view": FOUR, "head": 43,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
		},
	},
	&"dossie_lies": {
		"path": "res://assets/people/dossie_lies/dossie_lies_", "view": FOUR, "head": 43,
		"base": &"idle_down", "shadow": PEOPLE_SHADOW,
		"anims": {
			&"idle_down": [1, 64, 1.0, true],
			&"idle_up": [1, 64, 1.0, true],
			&"idle_right": [1, 64, 1.0, true],
			&"idle_left": [1, 64, 1.0, true],
		},
	},
	# A wall-side front stands on the line at the top of its door's trigger and
	# is painted 16 art px further down, past the door, so a hero in the
	# doorway is in front of it. The roof reaches 64 world px into Baker's Row;
	# the front goes see-through while a hero is behind it. Put together from
	# building blocks: tools/sprites/houses.json.
	&"leaky_ledger_front": {
		"path": "res://assets/props/leaky_ledger_front/leaky_ledger_front_",
		"view": SIDE, "head": 80, "base": &"idle", "height": 96, "feet": 80,
		"anims": {&"idle": [1, 144, 1.0, true]},
	},
	&"bargees_flophouse_front": {
		"path": "res://assets/props/bargees_flophouse_front/bargees_flophouse_front_",
		"view": SIDE, "head": 80, "base": &"idle", "height": 96, "feet": 80,
		"anims": {&"idle": [1, 192, 1.0, true]},
	},
	&"eel_mongers_shack_front": {
		"path": "res://assets/props/eel_mongers_shack_front/eel_mongers_shack_front_",
		"view": SIDE, "head": 80, "base": &"idle", "height": 96, "feet": 80,
		"anims": {&"idle": [1, 144, 1.0, true], &"mended": [1, 144, 1.0, true],
			&"nice": [1, 144, 1.0, true]},
	},
	&"knot_exactly_front": {
		"path": "res://assets/props/knot_exactly_front/knot_exactly_front_",
		"view": SIDE, "head": 80, "base": &"idle", "height": 96, "feet": 80,
		"anims": {&"idle": [1, 144, 1.0, true]},
	},
	# Stands on the ground before the shack, so it is no part of its picture.
	&"eel_barrel": {
		"path": "res://assets/props/eel_barrel/eel_barrel_",
		"view": SIDE, "head": 22, "base": &"idle", "height": 28, "feet": 24,
		"anims": {&"idle": [1, 24, 1.0, true]},
	},
	# The rack for the eel lady's net ([NetRack]), 88 world px high: posts and a
	# beam from the building blocks ("things" in houses.json), and the barrel she
	# sets her basket on, there and in her shop.
	&"net_rack": {
		"path": "res://assets/props/net_rack/net_rack_",
		"view": SIDE, "head": 44, "base": &"idle", "height": 48, "feet": 44,
		"anims": {&"idle": [1, 48, 1.0, true]},
	},
	&"goods_barrel": {
		"path": "res://assets/props/goods_barrel/goods_barrel_",
		"view": SIDE, "head": 18, "base": &"idle", "height": 24, "feet": 22,
		"anims": {&"idle": [1, 16, 1.0, true]},
	},
	# Her market stall ([EelStall]), 160 world px high: open, with more on it once the mud
	# kid runs it, and shut for the night (tools/sprites/stall_art.py).
	&"eel_stall": {
		"path": "res://assets/props/eel_stall/eel_stall_",
		"view": SIDE, "head": 76, "base": &"open", "height": 80, "feet": 76,
		"anims": {&"open": [1, 84, 1.0, true], &"rich": [1, 84, 1.0, true], &"shut": [1, 84, 1.0, true]},
	},
	# Free-standing: two storeys and a roof, so it hides more behind it.
	&"customs_house_front": {
		"path": "res://assets/props/customs_house_front/customs_house_front_",
		"view": SIDE, "head": 128, "base": &"idle", "height": 144, "feet": 128,
		"anims": {&"idle": [1, 192, 1.0, true]},
	},
	# The Toll House ([TollHouseSite]): whole while it stands; its storeys (the
	# ground one first) and roof, each on its own foot, for when it folds.
	&"toll_house_front": {
		"path": "res://assets/props/toll_house_front/toll_house_front_",
		"view": SIDE, "head": 160, "base": &"idle", "height": 176, "feet": 160,
		"anims": {&"idle": [1, 144, 1.0, true]},
	},
	&"toll_house_wall_1": {
		"path": "res://assets/props/toll_house_wall_1/toll_house_wall_1_",
		"view": SIDE, "head": 48, "base": &"idle", "height": 48, "feet": 48,
		"anims": {&"idle": [1, 144, 1.0, true]},
	},
	&"toll_house_wall_2": {
		"path": "res://assets/props/toll_house_wall_2/toll_house_wall_2_",
		"view": SIDE, "head": 32, "base": &"idle", "height": 32, "feet": 32,
		"anims": {&"idle": [1, 128, 1.0, true]},
	},
	&"toll_house_wall_3": {
		"path": "res://assets/props/toll_house_wall_3/toll_house_wall_3_",
		"view": SIDE, "head": 32, "base": &"idle", "height": 32, "feet": 32,
		"anims": {&"idle": [1, 128, 1.0, true]},
	},
	&"toll_house_wall_4": {
		"path": "res://assets/props/toll_house_wall_4/toll_house_wall_4_",
		"view": SIDE, "head": 32, "base": &"idle", "height": 32, "feet": 32,
		"anims": {&"idle": [1, 128, 1.0, true]},
	},
	&"toll_house_roof": {
		"path": "res://assets/props/toll_house_roof/toll_house_roof_",
		"view": SIDE, "head": 35, "base": &"idle", "height": 35, "feet": 35,
		"anims": {&"idle": [1, 128, 1.0, true]},
	},
	# The city coach and its horse at the Citadel's stops ([CarriageStop]).
	&"citadel_coach": {
		"path": "res://assets/props/citadel_coach/citadel_coach_",
		"view": SIDE, "head": 62, "base": &"idle", "height": 72, "feet": 66,
		"anims": {&"idle": [1, 168, 1.0, true]},
	},
	# The Grand Funicular ([FunicularArt]), from tools/sprites/funicular_art.py.
	&"funicular_car": {
		"path": "res://assets/props/funicular_car/funicular_car_",
		"view": SIDE, "head": 86, "base": &"idle", "height": 92, "feet": 90,
		"anims": {&"idle": [1, 64, 1.0, true]},
	},
	&"funicular_trestle": {
		"path": "res://assets/props/funicular_trestle/funicular_trestle_",
		"view": SIDE, "head": 77, "base": &"idle", "height": 82, "feet": 80,
		"anims": {&"idle": [1, 104, 1.0, true]},
	},
	&"funicular_station": {
		"path": "res://assets/props/funicular_station/funicular_station_",
		"view": SIDE, "head": 112, "base": &"idle", "height": 118, "feet": 115,
		"anims": {&"idle": [1, 116, 1.0, true]},
	},
	&"funicular_barrier": {
		"path": "res://assets/props/funicular_barrier/funicular_barrier_",
		"view": SIDE, "head": 42, "base": &"idle", "height": 48, "feet": 46,
		"anims": {&"idle": [1, 84, 1.0, true]},
	},
	# The Great Falls' rock with the water gaol ([FallsArt]), from
	# tools/sprites/falls_art.py: the face, and what is in front of someone in the
	# alcove. All three are the same frame; each stands on its own ground line.
	&"great_falls_rock": {
		"path": "res://assets/props/great_falls_rock/great_falls_rock_",
		"view": SIDE, "head": 36, "base": &"idle", "height": 114, "feet": 36,
		"anims": {&"idle": [1, 256, 1.0, true]},
	},
	&"great_falls_bars": {
		"path": "res://assets/props/great_falls_bars/great_falls_bars_",
		"view": SIDE, "head": 82, "base": &"idle", "height": 114, "feet": 82,
		"anims": {&"idle": [1, 256, 1.0, true]},
	},
	# The gates in the cliff between the Wharf and Baker's Row, and the rocks on its
	# brink, from tools/sprites/cliff_art.py. A gate is the stonework before the
	# stairs, with the arch cut out; the cliff itself is [CliffFace].
	&"gate_great": {
		"path": "res://assets/props/gate_great/gate_great_",
		"view": SIDE, "head": 114, "base": &"idle", "height": 119, "feet": 114,
		"anims": {&"idle": [1, 240, 1.0, true]},
	},
	&"gate_small": {
		"path": "res://assets/props/gate_small/gate_small_",
		"view": SIDE, "head": 102, "base": &"idle", "height": 107, "feet": 102,
		"anims": {&"idle": [1, 144, 1.0, true]},
	},
	&"cliff_peak_1": {
		"path": "res://assets/props/cliff_peak_1/cliff_peak_1_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 50, "feet": 50,
		"anims": {&"idle": [1, 72, 1.0, true]},
	},
	&"cliff_peak_2": {
		"path": "res://assets/props/cliff_peak_2/cliff_peak_2_",
		"view": SIDE, "head": 42, "base": &"idle", "height": 42, "feet": 42,
		"anims": {&"idle": [1, 74, 1.0, true]},
	},
	&"cliff_peak_3": {
		"path": "res://assets/props/cliff_peak_3/cliff_peak_3_",
		"view": SIDE, "head": 34, "base": &"idle", "height": 34, "feet": 34,
		"anims": {&"idle": [1, 74, 1.0, true]},
	},
	&"cliff_peak_4": {
		"path": "res://assets/props/cliff_peak_4/cliff_peak_4_",
		"view": SIDE, "head": 48, "base": &"idle", "height": 48, "feet": 48,
		"anims": {&"idle": [1, 74, 1.0, true]},
	},
	# An end post of the Stair Bridge.
	&"bridge_post": {
		"path": "res://assets/props/bridge_post/bridge_post_",
		"view": SIDE, "head": 28, "base": &"idle", "height": 32, "feet": 30,
		"anims": {&"idle": [1, 16, 1.0, true]},
	},
	# Its railing, seen from above ([BridgeSide]).
	&"bridge_rail": {
		"path": "res://assets/props/bridge_rail/bridge_rail_",
		"view": SIDE, "head": 63, "base": &"idle", "height": 63, "feet": 63,
		"anims": {&"idle": [1, 8, 1.0, true]},
	},
	# The camp's fire ([Campfire]) and the kettle pad that leads there ([CampDoor]),
	# painted by tools/sprites/camp_art.py. The
	# flame is a picture of its own: it alone grows with the Campfire level.
	&"campfire_base": {
		"path": "res://assets/props/campfire_base/campfire_base_",
		"view": SIDE, "head": 20, "base": &"idle", "height": 32, "feet": 28,
		"anims": {&"idle": [1, 48, 1.0, true]},
	},
	&"campfire_flame": {
		"path": "res://assets/props/campfire_flame/campfire_flame_",
		"view": SIDE, "head": 40, "base": &"idle", "height": 48, "feet": 46,
		"anims": {&"idle": [6, 40, 10.0, true]},
	},
	# Lies on the ground; its "feet" are the middle of the pad.
	&"camp_pad": {
		"path": "res://assets/props/camp_pad/camp_pad_",
		"view": SIDE, "head": 18, "base": &"idle", "height": 40, "feet": 18,
		"anims": {&"idle": [8, 72, 5.0, true]},
	},
	# Signs from tools/sprites/quay_art.py: which way a signpost's boards point, and
	# the Briar's blank one ([Signpost]); [MapPost]; [AuditChallenge].
	&"signpost": {
		"path": "res://assets/props/signpost/signpost_",
		"view": SIDE, "head": 40, "base": &"right", "height": 48, "feet": 46,
		"anims": {&"right": [1, 64, 1.0, true], &"left": [1, 64, 1.0, true], &"both": [1, 64, 1.0, true], &"twin": [1, 64, 1.0, true], &"closed": [1, 64, 1.0, true]},
	},
	&"map_post": {
		"path": "res://assets/props/map_post/map_post_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 56, 1.0, true]},
	},
	&"notice_post": {
		"path": "res://assets/props/notice_post/notice_post_",
		"view": SIDE, "head": 46, "base": &"idle", "height": 48, "feet": 46,
		"anims": {&"idle": [1, 32, 1.0, true]},
	},
	# The arch over the road to camp ([CampGateArch]).
	&"camp_gate_arch": {
		"path": "res://assets/props/camp_gate_arch/camp_gate_arch_",
		"view": SIDE, "head": 59, "base": &"idle", "height": 61, "feet": 59,
		"anims": {&"idle": [1, 160, 1.0, true]},
	},
	# The drawbridge ([DrawbridgeArt]): a tower with its wheel, the notice.
	&"drawbridge_post": {
		"path": "res://assets/props/drawbridge_post/drawbridge_post_",
		"view": SIDE, "head": 62, "base": &"idle", "height": 64, "feet": 62,
		"anims": {&"idle": [1, 48, 1.0, true]},
	},
	&"drawbridge_notice": {
		"path": "res://assets/props/drawbridge_notice/drawbridge_notice_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 48, 1.0, true]},
	},
	# The Goods Hoist ([HoistArt]), shut and open, and the crate one rides in: all of
	# it, and its front over the rider's legs.
	&"goods_hoist": {
		"path": "res://assets/props/goods_hoist/goods_hoist_",
		"view": SIDE, "head": 94, "base": &"idle", "height": 96, "feet": 94,
		"anims": {&"idle": [1, 72, 1.0, true], &"open": [1, 72, 1.0, true]},
	},
	&"hoist_crate": {
		"path": "res://assets/props/hoist_crate/hoist_crate_",
		"view": SIDE, "head": 42, "base": &"idle", "height": 44, "feet": 42,
		"anims": {&"idle": [1, 44, 1.0, true], &"front": [1, 44, 1.0, true]},
	},
	# The two boats in the east river ([MooredBoat]); their "feet" are the waterline.
	&"moored_barge": {
		"path": "res://assets/props/moored_barge/moored_barge_",
		"view": SIDE, "head": 62, "base": &"idle", "height": 72, "feet": 62,
		"anims": {&"idle": [1, 176, 1.0, true]},
	},
	&"sunk_skiff": {
		"path": "res://assets/props/sunk_skiff/sunk_skiff_",
		"view": SIDE, "head": 36, "base": &"idle", "height": 44, "feet": 36,
		"anims": {&"idle": [1, 64, 1.0, true]},
	},
	# Quay clutter, for looks only: recipes in tools/sprites/houses.json.
	&"pile_hoist": {
		"path": "res://assets/props/pile_hoist/pile_hoist_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 88, 1.0, true]},
	},
	&"pile_barrels": {
		"path": "res://assets/props/pile_barrels/pile_barrels_",
		"view": SIDE, "head": 42, "base": &"idle", "height": 44, "feet": 42,
		"anims": {&"idle": [1, 60, 1.0, true]},
	},
	&"pile_nets": {
		"path": "res://assets/props/pile_nets/pile_nets_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 100, 1.0, true]},
	},
	&"pile_sacks": {
		"path": "res://assets/props/pile_sacks/pile_sacks_",
		"view": SIDE, "head": 38, "base": &"idle", "height": 40, "feet": 38,
		"anims": {&"idle": [1, 80, 1.0, true]},
	},
	&"pile_rope": {
		"path": "res://assets/props/pile_rope/pile_rope_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 80, 1.0, true]},
	},
	&"pile_freight": {
		"path": "res://assets/props/pile_freight/pile_freight_",
		"view": SIDE, "head": 58, "base": &"idle", "height": 60, "feet": 58,
		"anims": {&"idle": [1, 112, 1.0, true]},
	},
	&"pile_knot": {
		"path": "res://assets/props/pile_knot/pile_knot_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 84, 1.0, true]},
	},
	&"clerk_crates": {
		"path": "res://assets/props/clerk_crates/clerk_crates_",
		"view": SIDE, "head": 50, "base": &"idle", "height": 52, "feet": 50,
		"anims": {&"idle": [1, 60, 1.0, true]},
	},
	&"flat_planks": {
		"path": "res://assets/props/flat_planks/flat_planks_",
		"view": SIDE, "head": 34, "base": &"idle", "height": 36, "feet": 34,
		"anims": {&"idle": [1, 52, 1.0, true]},
	},
	&"flat_net": {
		"path": "res://assets/props/flat_net/flat_net_",
		"view": SIDE, "head": 18, "base": &"idle", "height": 20, "feet": 18,
		"anims": {&"idle": [1, 32, 1.0, true]},
	},
	&"flat_timber": {
		"path": "res://assets/props/flat_timber/flat_timber_",
		"view": SIDE, "head": 34, "base": &"idle", "height": 36, "feet": 34,
		"anims": {&"idle": [1, 52, 1.0, true]},
	},
	&"flat_wheel": {
		"path": "res://assets/props/flat_wheel/flat_wheel_",
		"view": SIDE, "head": 14, "base": &"idle", "height": 16, "feet": 14,
		"anims": {&"idle": [1, 32, 1.0, true]},
	},
	&"mooring_post": {
		"path": "res://assets/props/mooring_post/mooring_post_",
		"view": SIDE, "head": 15, "base": &"idle", "height": 16, "feet": 15,
		"anims": {&"idle": [1, 16, 1.0, true]},
	},
}

## Ground materials ([GroundArt]): material -> {"atlas": the PNG
## tools/sprites/ground_tiles.py wrote, "row": where its band starts there, in
## cells, "variants": how many pictures lie side by side, "span": how many cells
## wide and high one picture is}. A strip (an edge, a wall, the steps) has a
## "size" in cells instead of a span. Optional "texture": a Texture2D in place of
## the file (tests). A material whose atlas is missing is left out.
const TILES: Dictionary = {
	&"mud": {"atlas": WHARF, "row": 0, "variants": 4, "span": 3},
	&"planks": {"atlas": WHARF, "row": 3, "variants": 4, "span": 2},
	&"wet_mud": {"atlas": WHARF, "row": 5, "variants": 4, "span": 3},
	&"stone": {"atlas": WHARF, "row": 8, "variants": 3, "span": 3},
	# The Stair Bridge's deck is the quay's planks.
	&"bridge": {"atlas": WHARF, "row": 3, "variants": 4, "span": 2},
	&"wall": {"atlas": WHARF, "row": 11, "variants": 1, "size": Vector2i(4, 1)},
	&"sea_wall": {"atlas": WHARF, "row": 12, "variants": 1, "size": Vector2i(4, 1)},
	&"cliff_west": {"atlas": WHARF, "row": 13, "variants": 1, "size": Vector2i(1, 4)},
	&"quay_edge": {"atlas": WHARF, "row": 17, "variants": 1, "size": Vector2i(8, 1)},
	&"kerb": {"atlas": WHARF, "row": 18, "variants": 1, "size": Vector2i(8, 1)},
	&"steps": {"atlas": WHARF, "row": 19, "variants": 1, "size": Vector2i(8, 5)},
	&"mud_from_west": {"atlas": WHARF, "row": 24, "variants": 1, "size": Vector2i(1, 3)},
	&"mud_from_east": {"atlas": WHARF, "row": 27, "variants": 1, "size": Vector2i(1, 3)},
	&"mud_from_north": {"atlas": WHARF, "row": 30, "variants": 1, "size": Vector2i(3, 1)},
}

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


## The cells one picture of a ground material covers.
static func tile_size(spec: Dictionary) -> Vector2i:
	return spec.get("size", Vector2i.ONE * int(spec.get("span", 1)))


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


static func detail(id: StringName) -> int:
	return entry(id).get("detail", DETAIL)


## Picture px to world px, for the node that draws [param id].
static func draw_scale(id: StringName) -> float:
	return ART_SCALE / detail(id)


static func feet(id: StringName) -> int:
	return entry(id).get("feet", FEET)


## How fast the walk [param anim] of [param id] plays at [param speed] (world
## px/s), as a share of its fps.
static func walk_pace(id: StringName, anim: StringName, speed: float) -> float:
	var stride: float = stride_of(id, anim)
	if stride <= 0.0:
		return 1.0
	var spec: Array = (entry(id)["anims"] as Dictionary).get(anim, [1, 0, 1.0, true])
	return speed / stride * float(spec[0]) / float(spec[2])


## World px walked in one round of the walk [param anim], or 0 when it has none.
static func stride_of(id: StringName, anim: StringName) -> float:
	var stride: Variant = entry(id).get("stride", 0.0)
	return (stride as Dictionary).get(anim, 0.0) if stride is Dictionary else stride


## True when the walk [param anim] of [param id] keeps pace with its speed.
static func has_stride(id: StringName, anim: StringName) -> bool:
	return stride_of(id, anim) > 0.0


## True when the first picture of the walk of [param id] is the standing one
## (the walks with a stride, unless standing is drawn by itself), so setting off
## must skip it.
static func walk_starts_standing(id: StringName) -> bool:
	return entry(id).has("stride") and not (entry(id)["anims"] as Dictionary).has(&"idle_down")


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
			atlas.region = Rect2(atlas.region.position * detail(id), atlas.region.size * detail(id))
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
