class_name HeroStats
extends Resource
## Per-hero tuning. Plan section 4.2. Fields a hero does not use stay 0.

@export var hero_id: StringName = &""
@export var max_hp: float = 100.0
@export var move_speed: float = 150.0

@export_group("Dash")
@export var dash_distance: float = 90.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 1.2

@export_group("Basic attack")
@export var attack_damage: float = 10.0
@export var attack_interval: float = 0.45
## Brute: arc radius. Gunslinger: projectile range.
@export var attack_range: float = 56.0
@export var attack_arc_deg: float = 0.0
@export var attack_windup: float = 0.0
@export var attack_active: float = 0.0
@export var knockback: float = 0.0
## Brute: how many enemies one punch hits (Slice 2 section 4.10), picked by
## [TargetPicker] among those inside the arc.
@export var punch_max_targets: int = 1
@export var projectile_speed: float = 0.0

@export_group("Signature skill")
@export var skill_cooldown: float = 6.0
## Brute shockwave (tap).
@export var tap_cone_deg: float = 0.0
@export var tap_radius: float = 0.0
@export var tap_damage: float = 0.0
## Brute shockwave (charged).
@export var charge_time: float = 0.0
@export var charge_radius: float = 0.0
@export var charge_damage: float = 0.0
@export var charge_move_mult: float = 1.0
## Total width of the charged wave's cone, in degrees (120 means 60 to
## each side of the aim). 360 or more would be a full ring.
@export var charge_cone_deg: float = 120.0
## Push speed (px/s) the charged wave gives what it hits, for
## [member GlobalTuning.knockback_duration] seconds.
@export var charge_knockback: float = 0.0
## How long a shockwave's hitbox stays on, in seconds.
@export var skill_active: float = 0.1
## Gunslinger fan volley.
@export var fan_count: int = 0
@export var fan_spread_deg: float = 0.0
@export var fan_damage: float = 0.0

@export_group("Vampire")
## Slice 3 section 4.2. The claw is the basic attack fields above (arc,
## reach, wind-up, active, damage, interval, punch_max_targets = 1); these are
## the bleed, the bite (signature tap) and the dash-strike (signature hold).
## Bite and dash-strike share [member skill_cooldown].
## Bleed stacks one claw adds.
@export var claw_bleed_stacks: int = 0
## Bleed damage per second per stack.
@export var bleed_dps_per_stack: float = 0.0
## Seconds a stack lasts; a new stack refreshes the duration of all.
@export var bleed_duration: float = 0.0
@export var bleed_max_stacks: int = 0
## Seconds between bleed ticks.
@export var bleed_tick: float = 0.0
## Bite: nearest targetable enemy within this range (aim-assisted).
@export var bite_range: float = 0.0
@export var bite_damage: float = 0.0
## Fraction of the damage dealt (after matchups) the bite heals.
@export var bite_heal_fraction: float = 0.0
## Holding the signature this long turns the bite into a dash-strike.
@export var strike_hold_time: float = 0.0
@export var strike_distance: float = 0.0
@export var strike_duration: float = 0.0
## Damage to every enemy the dash-strike passes.
@export var strike_damage: float = 0.0
## Bleed stacks the dash-strike adds to each enemy it passes.
@export var strike_bleed_stacks: int = 0

@export_group("Lines")
## Said once per region per save when the kill count reaches
## [member LootTuning.bark_kill] (Slice 2 plan section 4.4). Placeholder.
@export var bark_line: String = ""
## Said on stepping into a poop, one picked by the loot RNG. Placeholders.
@export var poop_quips: Array[String] = []
