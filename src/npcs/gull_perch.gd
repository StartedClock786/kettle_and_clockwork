class_name GullPerch
extends Marker2D
## One place where a [Gull] sits: on the ground, or on top of something that
## stands here (a mooring post, a crate, a boat).

## How high over this spot it sits, in world px; 0 is on the ground.
@export var height: float = 0.0
## 1 to the right, -1 to the left: how it looks when it has landed.
@export var look: float = 1.0
## The [MooredBoat] it sits on, which rises and falls; empty for none.
@export var boat: NodePath = ^""
