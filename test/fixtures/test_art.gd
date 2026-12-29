class_name TestArt
extends RefCounted
## Stand-in pictures for tests (Slice 5): plain blocks made in memory, one
## entry for every enemy in scope, a person and a prop. Swap them in with
## [code]ArtCatalog.use(TestArt.entries())[/code] and always put the table back
## with [code]ArtCatalog.reset()[/code].

## Head of every stand-in figure, in art px: taller than any placeholder.
const HEAD: int = 44


static func entries() -> Dictionary:
	var out: Dictionary = ArtCatalog.TABLE.duplicate()
	var hero: Dictionary = _four(&"walk_down", {&"walk": 3, &"shoot": 1})
	hero["anims"][&"idle_down"] = hero["anims"][&"shoot_down"]
	hero["textures"][&"idle_down"] = hero["textures"][&"shoot_down"]
	out[&"gunslinger"] = hero
	out[&"walker"] = _side(&"walk", {&"walk": 3, &"windup": 1, &"strike": 1})
	out[&"walker_f"] = out[&"walker"]
	out[&"digger"] = _side(&"mound", {&"mound": 2, &"surfaced": 1, &"strike": 1})
	out[&"shooter"] = _side(&"walk", {&"walk": 3, &"aim": 1, &"shoot": 1})
	out[&"heavy"] = _side(&"walk", {&"walk": 3, &"windup": 1, &"slam": 1, &"stagger": 1})
	out[&"loot_runner"] = _side(&"walk", {&"walk": 3, &"stumble": 1})
	out[&"shielded"] = _four(&"walk_down", {&"walk": 3, &"windup": 1, &"strike": 1})
	out[&"shielded_shield"] = _four(&"whole_down", {&"whole": 1, &"broken": 1})
	out[&"person"] = _side(&"idle", {&"idle": 1, &"walk": 3})
	out[&"front"] = _entry(ArtCatalog.SIDE, &"idle", {&"idle": 1, &"open": 1}, 112, 64)
	out[&"front"]["feet"] = 64
	return out


## Ground table: every material in [param spans] (material -> span) with 2
## variants, on one atlas made in memory.
static func tiles(spans: Dictionary) -> Dictionary:
	var rows: int = 0
	for m: StringName in spans:
		rows += int(spans[m])
	var side: int = ArtCatalog.CELL_PX
	var image := Image.create_empty(side * 6, side * rows, false, Image.FORMAT_RGBA8)
	image.fill(Color.SADDLE_BROWN)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	var out: Dictionary = {}
	var row: int = 0
	for m: StringName in spans:
		out[m] = {"atlas": "test", "texture": texture, "row": row, "variants": 2, "span": spans[m]}
		row += int(spans[m])
	return out


static func _side(base: StringName, anims: Dictionary) -> Dictionary:
	return _entry(ArtCatalog.SIDE, base, anims)


## Down, up and right are drawn; left is the right one flipped.
static func _four(base: StringName, anims: Dictionary) -> Dictionary:
	var all: Dictionary = {}
	for anim: StringName in anims:
		for dir: String in ["down", "up", "right"]:
			all[StringName("%s_%s" % [anim, dir])] = anims[anim]
	return _entry(ArtCatalog.FOUR, base, all)


static func _entry(view: StringName, base: StringName, counts: Dictionary, width: int = 64,
		height: int = 64) -> Dictionary:
	var anims: Dictionary = {}
	var textures: Dictionary = {}
	for anim: StringName in counts:
		var frames: int = counts[anim]
		anims[anim] = [frames, width, ArtCatalog.WALK_FPS, frames > 1]
		var image := Image.create_empty(width * frames, height, false, Image.FORMAT_RGBA8)
		image.fill(Color.DARK_SLATE_GRAY)
		textures[anim] = ImageTexture.create_from_image(image)
	return {"path": "", "view": view, "head": HEAD, "base": base, "anims": anims,
		"textures": textures, "height": height, "detail": 1}
