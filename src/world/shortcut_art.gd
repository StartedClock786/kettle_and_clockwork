class_name ShortcutArt
extends Node2D
## The pictures of a [TravelShortcut], made by it: the funicular's
## ([FunicularArt]) or a goods hoist's ([HoistArt]). Looks only: the ride, its path
## and its time are the shortcut's.

var shortcut: TravelShortcut


## True while the pictures replace the placeholder.
func is_painted() -> bool:
	return false


## Shows [param ride] where its rider is now; called whenever it moves the rig.
func show_ride(_ride: ShortcutRide) -> void:
	pass


## The rider gets out.
func end_ride(_ride: ShortcutRide) -> void:
	pass


## The mark at one of the shortcut's ends, drawn by the end itself.
func draw_end(_end: ShortcutEnd, _font: Font) -> void:
	pass
