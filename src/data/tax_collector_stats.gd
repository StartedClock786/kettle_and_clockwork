class_name TaxCollectorStats
extends Resource
## The Clockwork Tax Collector, the Citadel's boss. Slice 3 plan section 4.11,
## changed by the Tax Collector Rework Plan (no adds, a fixed round per phase,
## new moves).
## His matchup multipliers are 1.0 for every hero (no rows in the table).

@export var enemy_id: StringName = &"tax_collector"
@export var max_hp: float = 900.0
@export var move_speed: float = 55.0

@export_group("Phases")
## Phase 2 starts at or below this fraction of max HP (66%: 594 of 900),
## phase 3 at or below the next.
@export var phase2_at: float = 0.66
@export var phase3_at: float = 0.33
## Phase 3 actions run this much faster (1.2 = 20% faster).
@export var phase3_speed_mult: float = 1.2
## Seconds he walks between two actions (phase 3 divides it by
## [member phase3_speed_mult]). The plan gives no value; 1.0 is a
## placeholder (chunk 13).
@export var action_gap: float = 1.0

@export_group("Ledger shield")
## Total front arc (120 = 60 degrees to each side).
@export var shield_arc_deg: float = 120.0
@export var shield_absorb: float = 0.6
## Seconds the Brute's charged Shockwave breaks the shield.
@export var shield_break_time: float = 6.0

@export_group("Stamp slam")
@export var slam_radius: float = 70.0
@export var slam_telegraph: float = 0.8
@export var slam_damage: float = 24.0

@export_group("In Triplicate")
## Phases 2 and 3, in place of the slam: this many stamps, one after another,
## each locking onto the target when its own telegraph starts.
@export var stamp_count: int = 3
@export var stamp_radius: float = 55.0
@export var stamp_telegraph: float = 0.6
@export var stamp_damage: float = 16.0
## The filing after the last stamp (the slam's is [member weak_time]).
@export var stamp_weak_time: float = 3.0

@export_group("Coin fan")
@export var coin_count: int = 7
@export var coin_spread_deg: float = 70.0
@export var coin_speed: float = 220.0
@export var coin_damage: float = 8.0
## The flourish before the coins fly, and how far they fly. The plan gives
## neither; 0.4 s and 640 px (the arena's width) are placeholders (chunk 13).
@export var coin_telegraph: float = 0.4
@export var coin_range: float = 640.0

@export_group("Weak window")
## After every stamp slam he files: stands still, no shield.
@export var weak_time: float = 2.0
@export var weak_damage_mult: float = 1.5

@export_group("Phase 2 suction")
@export var suction_telegraph: float = 0.6
@export var suction_radius: float = 300.0
@export var suction_speed: float = 90.0
@export var suction_time: float = 2.5

@export_group("Phase 3 foreclosure")
## Side of a FORECLOSED patch, in tiles.
@export var patch_tiles: int = 2
@export var patch_dps: float = 10.0
## Patches never cover more than this fraction of the arena floor.
@export var patch_max_fraction: float = 0.4
