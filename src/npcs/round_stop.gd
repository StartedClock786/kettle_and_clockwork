class_name RoundStop
extends Marker2D
## One stop on a [Citizen]'s daily round: how long it stays there, where it
## looks meanwhile, and whether the stop is a door it goes through. A plain
## [Marker2D] is a stop too, with the usual spread pause.

## Seconds it stays; 0 is a corner it walks round without stopping, below 0
## the spread pause of [CitizenTuning].
@export var pause: float = -1.0
## The direction it looks while it stays (&"down", &"up", &"left",
## &"right"); empty keeps the one it came with.
@export var look: StringName = &""
## It goes in through a door here: out of sight, out of danger and not to be
## talked to until it comes out again.
@export var indoors: bool = false
## It catches fish here ([CitizenCatch]) and stays until that is done; then it
## stays for [member pause]. One stop of a round at most.
@export var catches: bool = false
