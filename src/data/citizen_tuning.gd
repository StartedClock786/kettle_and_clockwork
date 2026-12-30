class_name CitizenTuning
extends Resource
## Citizens wandering the city (Slice 3 plan section 4.9). They are never hurt
## and never targeted; they wander, scatter from fights and say ambient lines.

@export_group("Wander")
## Walking speed between waypoints, px/s.
@export var wander_speed: float = 50.0
## The pause at each waypoint is spread between these, deterministically
## (no RNG).
@export var pause_min: float = 1.0
@export var pause_max: float = 3.0

@export_group("Scatter")
## An awake enemy or a landed player attack this close makes a citizen run.
@export var scatter_radius: float = 200.0
## Running speed away from the threat, px/s.
@export var scatter_speed: float = 140.0
## Seconds without a threat before it goes back to wandering.
@export var calm_time: float = 3.0

@export_group("Ambient lines")
## A player this close hears a line.
@export var ambient_radius: float = 60.0
## At most one line per this many seconds, per citizen.
@export var ambient_interval: float = 20.0
## How long a line stays in its bubble.
@export var ambient_line_time: float = 3.0

@export_group("Catching")
## The eel lady's catch (Eel Lady Plan, part 1): how the kinds share it.
@export var catch_eel: float = 70.0
@export var catch_roach: float = 20.0
@export var catch_trout: float = 10.0
## Fish per trip. With the net she throws until she has at least this many.
@export var catch_count: int = 5
## Seconds she waits with her hands in the water, or for the net to sink, on
## average.
@export var catch_wait: float = 1.8
## Fish per throw of the net (stage 2), at least and at most.
@export var net_min: int = 2
@export var net_max: int = 3

@export_group("Digging")
## The mud kid's work (Mud Kid Plan, part 1): how often he fills his sieve at
## each place he digs.
@export var dig_scoops: int = 2
## Of 100 sieves, this many hold a bit of brass, and this many nothing at all;
## in the others is a bent nail or a button. For looks only.
@export var dig_brass: float = 10.0
@export var dig_nothing: float = 35.0
