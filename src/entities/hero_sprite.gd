class_name HeroSprite
extends ActorSprite
## The pixel-art body of a hero: an [ActorSprite] whose id is the hero's. The
## strips are made by tools/sprites/sprite_cleanup.py (see the Art Spec doc)
## and listed in [ArtCatalog]. A hero without art keeps this node hidden, and
## the player draws its placeholder circle instead.

## The hero shown now; empty when none has art.
var hero_id: StringName:
	get:
		return art_id


static func has_art(id: StringName) -> bool:
	return ArtCatalog.has_art(id)


## Path of one animation strip.
static func strip_path(id: StringName, anim: StringName) -> String:
	return ArtCatalog.strip_path(id, anim)


static func build_frames(id: StringName) -> SpriteFrames:
	return ArtCatalog.build_frames(id)


## Shows [param id], or hides the node when that hero has no art.
func set_hero(id: StringName) -> void:
	set_art(id)
