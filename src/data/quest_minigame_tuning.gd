class_name QuestMinigameTuning
extends Resource
## The Citadel side quests' small rules. Slice 4 plan sections 4.8 and 4.9.

@export_group("Pending (Death and Taxes)")
## An enemy at 0 HP inside the quest's zone slumps this long, then stands.
@export var pending_time: float = 4.0
## It stands again with this share of its max HP.
@export var pending_stand_hp: float = 0.5
## Knocked this close to a coffin cart, it is finished for good.
@export var coffin_cart_radius: float = 32.0
## A pending body this close short of the ledge line (the retaining wall
## stops it about its radius short) goes over it.
@export var ledge_margin: float = 24.0

@export_group("Clipboard (Off With His Head)")
## Crackwell looks down for these times in turn (a fixed cycle, no RNG).
@export var clip_down: PackedFloat32Array = PackedFloat32Array([3.0, 2.5, 3.5, 2.8])
## Then up for this long.
@export var clip_up: float = 1.6

@export_group("Applause (En Garde, En Gaol)")
@export var applause_max: float = 100.0
## Where the meter starts at the first bout of a visit (just out of the
## cabbages; Slice 4 chunk 13).
@export var applause_start: float = 25.0
## A ricochet chain of at least chain_min bounces.
@export var chain_min: int = 3
@export var chain_bonus: float = 8.0
## A kill by a charged Shockwave or a dash-strike.
@export var heavy_kill_bonus: float = 10.0
## Every no_hit_period seconds without taking damage.
@export var no_hit_bonus: float = 5.0
@export var no_hit_period: float = 10.0
@export var kill_bonus: float = 4.0
## After drain_delay seconds without dealing damage, drains drain_rate per s.
@export var drain_delay: float = 3.0
@export var drain_rate: float = 4.0
## At or above rose_threshold, a rose falls every rose_interval seconds.
@export var rose_threshold: float = 60.0
@export var rose_interval: float = 6.0
@export var rose_heal: float = 10.0
@export var rose_drop_radius: float = 200.0
## Below this, cabbages fall instead (harmless).
@export var cabbage_threshold: float = 25.0

@export_group("Followers (Dossie, Mortimer)")
@export var follow_speed: float = 120.0
## A follower waits while the nearest player is farther than this.
@export var follow_wait_distance: float = 400.0

@export_group("Light Tax")
## A Lamp Warden snuffs a lit lamp in this long.
@export var warden_snuff_time: float = 1.5
## A Lamp Warden attacks only players this close (plan section 4.9).
@export var warden_attack_radius: float = 60.0

@export_group("Skeleton in the Closet")
## The Brute carrying the wardrobe moves at this share of his speed.
@export var carry_speed_mult: float = 0.6
## The Dance route's stand-in (plan section 4.5): a beat every waltz_beat
## seconds; an Interact within waltz_window of a beat is a hit; waltz_hits
## hits end the dance (Slice 4 chunk 14).
@export var waltz_beat: float = 0.75
@export var waltz_window: float = 0.15
@export var waltz_hits: int = 8

@export_group("Structurally Unsound")
## How far ahead a hero may get before each soldier gives up.
@export var digger_lose_distance: float = 420.0
@export var shooter_lose_distance: float = 480.0
@export var heavy_lose_distance: float = 260.0
## A soldier at his post notices a hero this close.
@export var crown_wake_radius: float = 200.0
## The Digger bursts up once his hero has stood still this long.
@export var footstep_still_time: float = 0.35
## This close to the Toll House's door, a soldier goes in.
@export var crown_arrive_radius: float = 170.0
## A beaten soldier is back at his post after this long.
@export var crown_respawn_time: float = 4.0
## One beaten inside is replaced after this long.
@export var house_respawn_time: float = 2.0
## How near to a post a burst or a slam still counts.
@export var post_margin: float = 24.0
## The roof coming down: a piece every so often, its shadow first.
@export var debris_interval: float = 1.2
@export var debris_telegraph: float = 0.9
@export var debris_radius: float = 36.0
@export var debris_damage: float = 8.0
## Seconds to run out once the last post falls.
@export var collapse_time: float = 8.0
## Bullets the second post takes.
@export var post_bullets: int = 3
