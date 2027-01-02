class_name BrassGoods
extends RefCounted
## What the regions' shops sell for Brass Coins: consumables, the lasting
## upgrades and the gag items. Slice 4.5 plan section 4.6. The table of who
## sells what, and when a good is sold out. Pure rules on the save's own
## values; prices and amounts are in [EconomyTuning], and only
## [method GameState.buy_good] sells.

const TONIC: StringName = &"tonic"
const SALTS: StringName = &"smelling_salts"
const CERTIFICATE: StringName = &"certificate_of_health"
const PURSE: StringName = &"purse_extension"
const POT: StringName = &"soup_pot"
## A bowl from a soup pot, and the candle: used up on the spot, until the
## next rest.
const SOUP: StringName = ConsumableRules.SOUP
const CANDLE: StringName = ConsumableRules.CANDLE
## The Eel-Monger's: a meal, once per rest, and her own licence, once per game
## ([EelLady]).
const EELS: StringName = &"eels"
const EEL_LICENCE: StringName = &"eel_licence"
## What the mud kid sells at her market stall ([CitizenTalk]): her eels, the same
## three a rest as in her shack.
const STALL_GOODS: Array[StringName] = [EELS]
const STALL_NAME: String = "The Eel Stall"
## The Barber-Dentist's: the mud kid's IOU ([MudKid]), once per game. It is there
## from the day he signed it, and nothing else is sold there.
const MUD_IOU: StringName = &"mud_iou"

## The one of each a region sells, in the Ledger's order.
const LASTING: Array[StringName] = [CERTIFICATE, PURSE, POT]

## Region id -> interior id -> the goods its keeper sells.
const SHOPS: Dictionary = {
	&"citadel": {
		&"leaky_ledger": [TONIC],
		&"eel_mongers_shack": [GagItems.EEL, EELS, EEL_LICENCE],
		&"knot_exactly": [PURSE],
		&"confiscated_hats": [GagItems.HAT],
		&"wick_and_wax": [CANDLE],
		&"teeth_pulled": [MUD_IOU],
		&"one_shoe_cobbler": [GagItems.SHOE],
		&"mess_hall": [POT],
		&"dents_in_and_out": [GagItems.DENT],
		&"notary_of_notaries": [CERTIFICATE],
		&"the_rubber_stamp": [GagItems.STAMP],
		&"parfumerie_exquise": [SALTS],
		&"the_wig_bracket": [GagItems.WIG],
	},
}
## What a soup pot sells.
const POT_GOODS: Array[StringName] = [SOUP]

const NAMES: Dictionary = {
	TONIC: "Tonic",
	SALTS: "Smelling Salts",
	CERTIFICATE: "Certificate of Health",
	PURSE: "Purse Extension",
	POT: "Soup Pot",
	SOUP: "Regulation Soup",
	CANDLE: "Untaxed Candle",
	EELS: "Three Eels",
	EEL_LICENCE: "Her Eel Licence",
	MUD_IOU: "The Mud Boy's IOU",
	GagItems.EEL: "An Eel, Licensed",
	GagItems.HAT: "Exhibit 14B",
	GagItems.SHOE: "The Left Shoe",
	GagItems.DENT: "One Dent",
	GagItems.STAMP: "Personal Rubber Stamp",
	GagItems.WIG: "A Judge's Second-Best Wig",
}


static func display_name(id: StringName) -> String:
	return String(NAMES.get(id, String(id)))


## The region the shop in interior [param shop] sells for, or empty when its
## keeper sells nothing.
static func region_of(shop: StringName) -> StringName:
	for region: StringName in SHOPS:
		if (SHOPS[region] as Dictionary).has(shop):
			return region
	return &""


## The goods the keeper in interior [param shop] sells (none for most).
static func for_shop(shop: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var region: StringName = region_of(shop)
	if region != &"":
		out.assign((SHOPS[region] as Dictionary)[shop] as Array)
	return out


## True when [param data] can take no more of [param id] now: bought for
## good, belt full, or used since the last rest. [param region] is the one it
## is bought in, [param tonic_cap] the most tonics carried.
static func is_sold_out(data: SaveData, id: StringName, region: StringName,
		tonic_cap: int) -> bool:
	match id:
		TONIC:
			return data.tonics >= tonic_cap
		SALTS:
			return data.salts >= ConsumableRules.SALTS_MAX
		CERTIFICATE:
			return data.health_certificates.has(region)
		PURSE:
			return data.purse_extensions.has(region)
		POT:
			return data.soup_pots.has(region)
		SOUP, CANDLE:
			return not ConsumableRules.can_use(data.until_rest, id)
		EELS:
			return data.eel_lady.bought
		EEL_LICENCE:
			return data.eel_lady.licence
		MUD_IOU:
			return data.mud_kid.iou_paid
	return data.gags_owned.has(id)


## True if [param region] sells [param id] at all: a known good; a lasting
## upgrade only where there is one; soup only once the pot is set up; the mud kid's
## IOU only once he has signed it, and not after he paid it himself.
static func is_offered(data: SaveData, id: StringName, region: StringName) -> bool:
	if id == SOUP:
		return data.soup_pots.has(region)
	if id == MUD_IOU:
		return data.mud_kid.owes() or data.mud_kid.iou_paid
	if LASTING.has(id):
		return SaveData.UPGRADE_REGIONS.has(region)
	return NAMES.has(id)


## The state of a row in a shop, as [ShopRules] draws it.
static func row_state(data: SaveData, id: StringName, region: StringName, tonic_cap: int,
		price: int) -> ShopRules.RowState:
	if not is_offered(data, id, region):
		return ShopRules.RowState.LOCKED
	if is_sold_out(data, id, region, tonic_cap):
		return ShopRules.RowState.OWNED
	if data.wallet.can_afford({Wallet.COINS: price}):
		return ShopRules.RowState.AVAILABLE
	return ShopRules.RowState.CANT_AFFORD


## What a sold-out row says.
static func sold_out_text(id: StringName) -> String:
	match id:
		TONIC:
			return "belt full"
		SALTS:
			return "carried"
		SOUP:
			return "one bowl per rest"
		CANDLE:
			return "one per rest"
		EELS:
			return "sold out until you rest"
		EEL_LICENCE, MUD_IOU:
			return "paid"
		POT:
			return "set up outside"
	return "owned"


## Hands over one [param id], unpaid. False (and nothing changes) when the
## region does not offer it or it is sold out. [param e] holds what a licence
## is worth to the eel lady, and an IOU to the mud kid (the defaults without it).
static func give(data: SaveData, id: StringName, region: StringName, tonic_cap: int,
		e: EconomyTuning = null) -> bool:
	if not is_offered(data, id, region) or is_sold_out(data, id, region, tonic_cap):
		return false
	match id:
		TONIC:
			data.tonics += 1
		SALTS:
			data.salts += 1
		CERTIFICATE:
			data.health_certificates.append(region)
		PURSE:
			data.purse_extensions.append(region)
		POT:
			data.soup_pots.append(region)
		SOUP, CANDLE:
			ConsumableRules.use(data.until_rest, id)
		EELS:
			data.eel_lady.buy_eels()
		EEL_LICENCE:
			data.eel_lady.pay_licence(e if e != null else EconomyTuning.new())
		MUD_IOU:
			data.mud_kid.pay_iou(e if e != null else EconomyTuning.new())
		_:
			data.gags_owned.append(id)
	return true


## The Ledger's line on what [param region] sells for good, ticked when
## bought, or empty for a region that sells nothing lasting.
static func for_sale_line(data: SaveData, region: StringName) -> String:
	if not SaveData.UPGRADE_REGIONS.has(region):
		return ""
	var parts: PackedStringArray = []
	for id: StringName in LASTING:
		var tick: String = "[x] " if is_sold_out(data, id, region, 0) else "[ ] "
		parts.append(tick + display_name(id))
	return "For sale: " + ", ".join(parts)


## The Ledger's lines on what is carried and what lasts until the next rest;
## none when there is nothing of either.
static func carried_lines(data: SaveData) -> Array[String]:
	var out: Array[String] = []
	var carried: PackedStringArray = []
	if data.tonics > 0:
		carried.append("%s %d" % [display_name(TONIC), data.tonics])
	if data.salts > 0:
		carried.append(display_name(SALTS))
	if not carried.is_empty():
		out.append("Carried: " + ", ".join(carried))
	var active: PackedStringArray = []
	for id: StringName in ConsumableRules.UNTIL_REST:
		if data.until_rest.has(id):
			active.append(display_name(id))
	if not active.is_empty():
		out.append("Until the next rest: " + ", ".join(active))
	return out
