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
## It digs in the mud here ([CitizenDig]) and stays until that is done; then it
## stays for [member pause]. A round may have several.
@export var digs: bool = false
## The sieve leans against the boat beside this stop: he fetches it here, or
## leaves it ([CitizenDig]).
@export var sieve: bool = false
## Belongs to the round only while the eel lady has a net on her rack
## (&"net": the way to the rack and back), or only while she has none
## (&"no_net"); for the mud kid, only on days he spends in that place ([method
## MudKid.place]); for the eel lady's customers, only while he runs the stall
## ([constant Citizen.QUEUE]). Empty for always. Read when the region is loaded.
@export var only: StringName = &""
## The round begins here when the region is loaded, in the middle of its pause: he is
## at work already.
@export var starts: bool = false
## She sees to her net on the rack here ([CitizenCatch]).
@export var rack: bool = false
## Part of a visit to the eel lady's shack: it belongs to the round only by day
## and once she is known ([method EelLady.is_known]), and may lie on the Grand
## Stair and in the citizen's [member Citizen.visit_district]. The mud kid's way to
## the stall is one too, on the days he works there.
@export var visit: bool = false
