class_name ShopSecrets
extends RefCounted
## The gag shops' secrets (Slice 4 plan section 4.10): one in each of the 24
## gag shops. Six hold a cache (the cache catalog, placed in chunk 17), nine
## an interactable gag, nine a line their keeper says only at night. This is
## the table of the last two, and the rule of a gag: it plays once; its flag
## ([method flag]) is saved when it has, and from then on the prop only
## shows what it left behind. Pure rules, no scene tree.

## The gags' dialogue (one title per shop, [method title]).
const DIALOGUE: String = "res://dialogue/citadel/shop_secrets.dialogue"

## The nine shops with an interactable gag, in the plan's table order.
const GAG_SHOPS: Array[StringName] = [
	&"eel_mongers_shack", &"wick_and_wax", &"teeth_pulled", &"recruiting_office",
	&"laundry_of_grievances", &"office_of_forms", &"archive_of_lost_applications",
	&"parfumerie_exquise", &"smile_studio",
]
## Per gag shop: the prop's name in dialogue, its prompt while the gag is
## still to play, and the green stamp it shows when it plays.
const SPEAKERS: Array[String] = [
	"Licence Form", "Candle", "Tooth Jar", "Poster", "Mangle", "Form Dispenser",
	"PENDING Drawer", "Tester Bottle", "Mirror",
]
const PROMPTS: Array[String] = [
	"Fill in", "Blow out", "Inspect", "Open", "Turn", "Pull", "Open", "Sniff", "Look",
]
const STAMPS: Array[String] = [
	"EEL AT LARGE", "DARKNESS TAX: 1 COPPER", "PAID IN FULL", "TERMS: FOREVER",
	"PRESSED, UNREAD", "FORM 0 ISSUED", "PENDING", "SANS-AIL", "SMILE APPROVED",
]
## The prompt once the gag has played.
const DONE_PROMPT: String = "Look"

## The nine shops whose keeper has a night-only line, in the plan's order.
const NIGHT_SHOPS: Array[StringName] = [
	&"bargees_flophouse", &"knot_exactly", &"one_shoe_cobbler", &"mess_hall",
	&"bunkhouse_7", &"notary_of_notaries", &"the_rubber_stamp",
	&"featherstone_salon", &"the_wig_bracket",
]


## Where a shop's id holds a word the dialogue reward search bans (Slice 3
## section 3 rule 2 checks titles and conditions whole), its gag's title and
## flag use another name, as its keeper's title does.
const NAMES: Dictionary = {&"recruiting_office": "enlistment_office"}


## The saved flag of [param shop]'s gag: set once it has played. The same
## text as its dialogue title.
static func flag(shop: StringName) -> StringName:
	return StringName(title(shop))


## The dialogue title of [param shop]'s gag.
static func title(shop: StringName) -> String:
	return "secret_%s" % NAMES.get(shop, String(shop))


## The index of [param shop] in [constant GAG_SHOPS], or -1.
static func index(shop: StringName) -> int:
	return GAG_SHOPS.find(shop)


static func is_gag_shop(shop: StringName) -> bool:
	return index(shop) >= 0


static func speaker(shop: StringName) -> String:
	var i: int = index(shop)
	return SPEAKERS[i] if i >= 0 else ""


static func stamp_text(shop: StringName) -> String:
	var i: int = index(shop)
	return STAMPS[i] if i >= 0 else ""


## True once [param shop]'s gag has played in [param data].
static func is_used(data: SaveData, shop: StringName) -> bool:
	return data != null and data.flag(flag(shop))


## The prompt over [param shop]'s prop for [param data].
static func prompt(data: SaveData, shop: StringName) -> String:
	var i: int = index(shop)
	if i < 0 or is_used(data, shop):
		return DONE_PROMPT
	return PROMPTS[i]


## True when a talk with [param shop]'s prop that ends now plays the gag:
## a gag shop whose gag has not played yet.
static func plays(data: SaveData, shop: StringName) -> bool:
	return is_gag_shop(shop) and not is_used(data, shop)
