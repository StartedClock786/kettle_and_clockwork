class_name BrassShop
extends ShopPanel
## One player's shop for Brass Coins: a gag shop's counter, or a soup pot.
## Slice 4.5 plan sections 3 and 4.6. It opens when the keeper's talk ends
## ([ShopKeeper]); the talk itself still takes and gives nothing. What is
## sold and when it runs out is [BrassGoods]; buying goes through
## [code]GameState.buy_good[/code].

## The goods on sale ([BrassGoods] ids).
var goods: Array[StringName] = []
## The region they are bought in: each sells its own lasting upgrades.
var region_id: StringName = &""
var shop_name: String = ""


## Opens a shop named [param p_name] for [param p_player], selling
## [param p_goods] of [param p_region]. Returns it.
static func open_for(p_player: Player, p_name: String, p_goods: Array[StringName],
		p_region: StringName, p_game_state: Node) -> BrassShop:
	var shop := BrassShop.new()
	shop.name = "BrassShop"
	shop.shop_name = p_name
	shop.goods = p_goods
	shop.region_id = p_region
	shop.open_on(p_player, p_game_state)
	return shop


func title_text() -> String:
	return shop_name


func wallet_text() -> String:
	var w: Wallet = game_state.wallet()
	return "Brass %d/%d" % [w.coins, w.coin_limit]


func row_ids() -> Array[StringName]:
	return goods


func row_state(id: StringName) -> ShopRules.RowState:
	return game_state.good_state(id, region_id)


## Name, price and state, then what it does. A tonic's row counts the belt.
func row_text(id: StringName) -> String:
	var e: EconomyTuning = game_state.economy()
	var state: ShopRules.RowState = row_state(id)
	var status: String = ShopRules.state_text(state)
	if state == ShopRules.RowState.OWNED:
		status = BrassGoods.sold_out_text(id)
	if id == BrassGoods.TONIC:
		status = "%d/%d carried, %s" % [game_state.data.tonics, e.tonic_max, status]
	return "%s  [%s]  %s\n      %s" % [BrassGoods.display_name(id),
		ShopRules.cost_text({Wallet.COINS: game_state.good_price(id)}), status,
		e.good_effect(id)]


func _buy(id: StringName) -> bool:
	if not game_state.buy_good(id, region_id):
		return false
	if id == BrassGoods.EELS and player != null:
		player.eat_eels()
	return true
