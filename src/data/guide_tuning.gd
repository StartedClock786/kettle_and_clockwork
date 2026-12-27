class_name GuideTuning
extends Resource
## The Quest Log's step text and the Guide (Slice 5.5 plan section 4.7).

## How much of the route one press of G shows, in world px.
@export var trail_length: float = 700.0
## How long the ribbon of steam stays, in seconds.
@export var trail_time: float = 4.0
## How long a new step's text shows, in seconds.
@export var step_text_time: float = 4.0
## Closer to the goal than this there is no ribbon, only a puff at the goal.
@export var near_distance: float = 160.0
## A walk longer than this also names the goal's carriage stop.
@export var carriage_hint_distance: float = 2500.0
