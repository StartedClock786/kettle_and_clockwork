class_name EconomyTuning
extends Resource
## The Brass Coin economy. Slice 4.5 plan section 4: what kills pay, the
## purse, and every price and perk but the hero moves' (those are in
## upgrade_catalog.tres). Every value is on the F1 panel under "Economy".

@export_group("Coins per kill")
## Chance that a kill drops no coins at all.
@export var coin_none_chance: float = 0.25
## A Walker's, Flyer's or Digger's coin drop, lowest and highest.
@export var coin_small_min: int = 4
@export var coin_small_max: int = 7
## A Shielded's, Shooter's or Garlic-Censer Monk's.
@export var coin_medium_min: int = 5
@export var coin_medium_max: int = 10
## A Heavy's.
@export var coin_large_min: int = 6
@export var coin_large_max: int = 12

@export_group("Purse")
## The most coins the purse holds at first.
@export var purse_base: int = 350
## What each Purse Extension adds.
@export var purse_step: int = 100
@export var purse_price: int = 30

@export_group("Stall and Campfire levels")
@export var stall_2_price: int = 40
@export var stall_3_price: int = 60
@export var campfire_2_price: int = 40
@export var campfire_3_price: int = 80
## Banked Embers (Campfire level 2) reach this far (px).
@export var embers_radius: float = 120.0
## The share of max HP they heal, once per Campfire until a rest.
@export var embers_heal: float = 0.25
## Seconds that heal takes.
@export var embers_time: float = 5.0

@export_group("Health")
## A Certificate of Health and the max HP share it adds for good.
@export var certificate_price: int = 60
@export var certificate_share: float = 0.05

@export_group("Consumables")
## A tonic's price, the share of max HP it heals, how many are
## carried and the seconds between two drinks.
@export var tonic_price: int = 10
@export var tonic_heal: float = 0.35
@export var tonic_max: int = 3
@export var tonic_gap: float = 1.0
## Setting up a soup pot, a bowl, and the max HP share it adds until
## the next rest.
@export var pot_price: int = 30
@export var soup_price: int = 5
@export var soup_share: float = 0.15
## The Untaxed Candle and the hero light's radius (px) while it lasts.
@export var candle_price: int = 5
@export var candle_radius: float = 360.0
## Smelling Salts, the share of max HP a hero gets up with, and the
## seconds of safety after.
@export var salts_price: int = 30
@export var salts_heal: float = 0.3
@export var salts_safety: float = 1.5

@export_group("The eel lady")
## Three eels, eaten on the spot, and the share of max HP they heal. They stay
## the weakest healing there is.
@export var eels_price: int = 2
@export var eels_heal: float = 0.1
@export var eel_licence_price: int = 3
## The points she needs for her next stage, and what earns them ([EelLady]).
@export var eel_stage_points: int = 6
@export var eel_rest_points: int = 2
@export var eel_bought_points: int = 1
@export var eel_licence_points: int = 2
## Never a new stage in fewer rests than this.
@export var eel_min_rests: int = 2

@export_group("The mud kid")
## His IOU at the barber-dentist's.
@export var mud_iou_price: int = 3
## The points he needs for his next stage, and what earns them ([MudKid]).
@export var mud_stage_points: int = 6
@export var mud_rest_points: int = 2
@export var mud_glint_points: int = 1
@export var mud_iou_points: int = 2
## For every rest in which he works for the eel lady.
@export var mud_job_points: int = 1
## Never a new stage in fewer rests than this.
@export var mud_min_rests: int = 2

@export_group("Gag items")
@export var gag_eel_price: int = 5
@export var gag_hat_price: int = 10
@export var gag_shoe_price: int = 15
@export var gag_dent_price: int = 1
@export var gag_stamp_price: int = 10
@export var gag_wig_price: int = 15

@export_group("Camp Builds (built with their regions)")
## Level 1 and 2 of any Camp Build.
@export var build_1_price: int = 30
@export var build_2_price: int = 50
## Bathing Pond: the share of max HP a Health pickup heals.
@export var pond_heal_1: float = 0.18
@export var pond_heal_2: float = 0.21
## Stage: the Quick-Swap cooldown is multiplied by this.
@export var stage_swap_mult_1: float = 0.9
@export var stage_swap_mult_2: float = 0.8
## Memorial Stone: seconds the partner who steps in takes no damage.
@export var stone_safety_1: float = 1.0
@export var stone_safety_2: float = 2.0


## Copies the coin values into [param rules] and returns it. Pass nothing to
## get a fresh [CoinRules].
func apply_to_coins(rules: CoinRules = null) -> CoinRules:
	var r: CoinRules = rules if rules != null else CoinRules.new()
	r.none_chance = coin_none_chance
	r.small_min = coin_small_min
	r.small_max = coin_small_max
	r.medium_min = coin_medium_min
	r.medium_max = coin_medium_max
	r.large_min = coin_large_min
	r.large_max = coin_large_max
	return r


## Copies the tonic values into [param belt] (its running gap is kept).
func apply_to_belt(belt: TonicBelt = null) -> TonicBelt:
	var b: TonicBelt = belt if belt != null else TonicBelt.new()
	b.cap = tonic_max
	b.gap = tonic_gap
	b.heal = tonic_heal
	return b


## The price of a gag item, or 0 for an unknown one.
func gag_price(id: StringName) -> int:
	match id:
		GagItems.EEL:
			return gag_eel_price
		GagItems.HAT:
			return gag_hat_price
		GagItems.SHOE:
			return gag_shoe_price
		GagItems.DENT:
			return gag_dent_price
		GagItems.STAMP:
			return gag_stamp_price
		GagItems.WIG:
			return gag_wig_price
	return 0


## The price of anything a [BrassShop] sells ([BrassGoods]), or 0 for an
## unknown one.
func good_price(id: StringName) -> int:
	match id:
		BrassGoods.TONIC:
			return tonic_price
		BrassGoods.SALTS:
			return salts_price
		BrassGoods.CERTIFICATE:
			return certificate_price
		BrassGoods.PURSE:
			return purse_price
		BrassGoods.POT:
			return pot_price
		BrassGoods.SOUP:
			return soup_price
		BrassGoods.CANDLE:
			return candle_price
		BrassGoods.EELS:
			return eels_price
		BrassGoods.EEL_LICENCE:
			return eel_licence_price
		BrassGoods.MUD_IOU:
			return mud_iou_price
	return gag_price(id)


## What a [BrassShop]'s row says [param id] does, with the live values.
func good_effect(id: StringName) -> String:
	match id:
		BrassGoods.TONIC:
			return "Drink with R: heals %d%% of max HP." % roundi(tonic_heal * 100.0)
		BrassGoods.SALTS:
			return "Your last hero down gets up again at %d%% HP. Works by itself." \
				% roundi(salts_heal * 100.0)
		BrassGoods.CERTIFICATE:
			return "+%d%% max HP for every hero, for good." % roundi(certificate_share * 100.0)
		BrassGoods.PURSE:
			return "Your purse holds %d more brass, for good." % purse_step
		BrassGoods.POT:
			return "Sets up a pot outside. A bowl is %d brass, one per rest." % soup_price
		BrassGoods.SOUP:
			return "+%d%% max HP for every hero until you rest." % roundi(soup_share * 100.0)
		BrassGoods.CANDLE:
			return "Your light at night reaches further until you rest."
		BrassGoods.EELS:
			return "Eaten on the spot: heals %d%% of max HP." % roundi(eels_heal * 100.0)
		BrassGoods.EEL_LICENCE:
			return "Hers, not yours. It does nothing for you."
		BrassGoods.MUD_IOU:
			return "His, not yours. It does nothing for you."
	return "Does nothing. Stands on the shelf at camp."
