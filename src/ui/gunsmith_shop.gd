class_name GunsmithShop
extends ShopPanel
## One player's Gunsmith shop. Slice 2 plan section 4.6. The panel and its
## input are [ShopPanel]'s.
##
## The stall's own row comes first (Slice 4.5 plan sections 2 and 4.2): its
## next level, for Brass Coins, puts higher moves on sale. The cursor starts
## on the first move below it, so a hasty second press never buys a level.
##
## Each row: name, effect text, cost and state (available, can't afford,
## locked: needs ..., owned). Buying goes through
## [code]GameState.buy_upgrade[/code] (spends, applies at once through
## [StatResolver], saves) and flashes the buyer's wallet.

const MERCHANT: StringName = &"gunsmith"
const TITLE: String = "Gunsmith"
## The id of the stall's row among the upgrade ids.
const STALL_ROW: StringName = &"stall_level"
## What the stall sells from each level on.
const STALL_TEXTS: Dictionary = {
	2: "Gus sells level III moves.",
	3: "Gus sells master moves.",
}

var stall: Node


func _init() -> void:
	selected = 1


## Opens a shop for [param p_player] at [param p_stall] in that player's HUD
## (or under the player without one), selling from [param p_game_state]'s
## catalog. Returns the shop.
static func open_for(p_player: Player, p_stall: Node, p_game_state: Node) -> GunsmithShop:
	var shop := GunsmithShop.new()
	shop.name = "GunsmithShop"
	shop.stall = p_stall
	shop.open_on(p_player, p_game_state)
	return shop


func title_text() -> String:
	return TITLE


func wallet_text() -> String:
	var w: Wallet = game_state.wallet()
	return "Cores %d   Shards %d/10   Gear Scrap %d   Wax Seal %d   Brass %d/%d" % [
		w.cores, w.shards, w.material(Wallet.BRASS_SCRAP), w.material(Wallet.WAX_SEAL),
		w.coins, w.coin_limit]


## The upgrade ids on sale here, in catalog order.
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	var catalog: UpgradeCatalog = _catalog()
	if catalog == null:
		return out
	for def: UpgradeDef in catalog.for_merchant(MERCHANT):
		# Slice 4: an upgrade that needs a key item is not on the shelf
		# until the item is held (the Flare Round and the Formula).
		if _upgrades() != null and _upgrades().spec(def.id) != null \
				and _upgrades().is_on_shelf(def.id):
			out.append(def.id)
	return out


## Every row's id, top to bottom: the stall, then the upgrades on sale.
func row_ids() -> Array[StringName]:
	var out: Array[StringName] = [STALL_ROW]
	out.append_array(ids())
	return out


func stall_level() -> int:
	return game_state.data.stall_level(MERCHANT)


func row_state(id: StringName) -> ShopRules.RowState:
	if id == STALL_ROW:
		return ShopRules.stall_state(stall_level(), game_state.stall_price(MERCHANT),
			game_state.wallet())
	return ShopRules.row_state(_upgrades(), game_state.wallet(), id)


## The row of [param id] as shown: name, cost, state, then the effect text.
func row_text(id: StringName) -> String:
	var state: ShopRules.RowState = row_state(id)
	if id == STALL_ROW:
		return _stall_text(state)
	var spec: UpgradeSpec = _upgrades().spec(id)
	var needs: String = ""
	if state == ShopRules.RowState.LOCKED:
		needs = ShopRules.needs_text(_upgrades(), id)
	return "%s  [%s]  %s\n      %s" % [spec.display_name, ShopRules.cost_text(spec.cost),
		ShopRules.state_text(state, needs), spec.effect_text]


## The stall's row: the next level with its price, or the last one, owned.
func _stall_text(state: ShopRules.RowState) -> String:
	if state == ShopRules.RowState.OWNED:
		return "Stall level %d  %s\n      Gus sells everything he makes." % [
			StallRules.LAST, ShopRules.state_text(state)]
	var next: int = stall_level() + 1
	return "Stall level %d  [%s]  %s\n      %s" % [next,
		ShopRules.cost_text({Wallet.COINS: game_state.stall_price(MERCHANT)}),
		ShopRules.state_text(state), STALL_TEXTS[next]]


func _buy(id: StringName) -> bool:
	return game_state.buy_stall_level(MERCHANT) if id == STALL_ROW \
			else game_state.buy_upgrade(id)


func _upgrades() -> UpgradeState:
	return game_state.get(&"upgrades") as UpgradeState if game_state != null else null


func _catalog() -> UpgradeCatalog:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"upgrades") as UpgradeCatalog
	return load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog
