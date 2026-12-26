class_name CampShop
extends ShopPanel
## Agnes Tenon's shop at camp (Slice 4.5 plan section 4.4): the next level of
## every Campfire, for Brass Coins. The Camp Builds that need a carpenter join
## it with their regions.

const TITLE: String = "Agnes Tenon"
const CAMPFIRE_ROW: StringName = &"campfire_level"
const LEVEL_NAMES: Dictionary = {2: "Banked Embers", 3: "Something Warm"}


static func open_for(p_player: Player, p_game_state: Node) -> CampShop:
	var shop := CampShop.new()
	shop.name = "CampShop"
	shop.open_on(p_player, p_game_state)
	return shop


func title_text() -> String:
	return TITLE


func wallet_text() -> String:
	var w: Wallet = game_state.wallet()
	return "Brass %d/%d" % [w.coins, w.coin_limit]


func row_ids() -> Array[StringName]:
	return [CAMPFIRE_ROW]


func row_state(_id: StringName) -> ShopRules.RowState:
	if game_state.data.campfire_level >= CampLevels.LAST:
		return ShopRules.RowState.OWNED
	if game_state.wallet().can_afford({Wallet.COINS: game_state.campfire_price()}):
		return ShopRules.RowState.AVAILABLE
	return ShopRules.RowState.CANT_AFFORD


## The next level with its price and what it does, or the last one, owned.
func row_text(id: StringName) -> String:
	var state: ShopRules.RowState = row_state(id)
	var owned: bool = state == ShopRules.RowState.OWNED
	var level: int = CampLevels.LAST if owned else game_state.data.campfire_level + 1
	var price: String = "" if owned \
			else "[%s]  " % ShopRules.cost_text({Wallet.COINS: game_state.campfire_price()})
	return "Campfire level %d: %s  %s%s\n      %s" % [level, LEVEL_NAMES[level], price,
		ShopRules.state_text(state), effect_text(level)]


## What Campfire level [param level] does, with the live values.
func effect_text(level: int) -> String:
	if level >= 3:
		return "A rest gives you a tonic if you carry none."
	return "Stand by any Campfire: heals %d%% of max HP, once per rest." \
			% roundi(game_state.economy().embers_heal * 100.0)


func _buy(_id: StringName) -> bool:
	return game_state.buy_campfire_level()
