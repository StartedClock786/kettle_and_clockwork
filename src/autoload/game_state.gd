extends Node
## Owns the live save and the session. Slice 2 plan section 3, rule 2.
##
## A data service, not an event bus: scenes read from it and call methods on
## it. It emits only [signal wallet_changed] and [signal upgrades_changed].
## Saved data lives in [member data] ([SaveData]); session-only data (party
## HP, clusters cleared since the last rest, Runner escaped, failed
## challenges) lives in the session fields below and is never saved.
## Tests make their own instance with [method configure] and a temporary
## [SaveStore]; the autoload itself saves to [code]user://[/code].

signal wallet_changed
signal upgrades_changed

var store: SaveStore = SaveStore.new()
var data: SaveData = SaveData.new()
var upgrades: UpgradeState = UpgradeState.new()
## The one loot RNG (plan section 3, rule 5). Seeded at launch, not saved;
## tests replace it with [method set_rng].
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## True between New Game / Continue and returning to the title. Only then is
## the game saved (including on quit).
var in_game: bool = false
## What the last [method probe] or [method continue_game] found on disk.
var last_status: SaveDecodeResult.Status = SaveDecodeResult.Status.MISSING
## The version a refused (TOO_NEW) save declared, for the title message.
var refused_version: int = 0

# --- session only (never saved; reset by New Game, Continue and rests) ---
## Player index -> Dictionary of hero id -> current HP. Empty = full HP.
var party_hp: Dictionary = {}
## Region id -> Array[StringName] of clusters cleared since the last rest.
var clusters_cleared: Dictionary = {}
## Region id -> true once the Loot Runner escaped since the last rest.
var runner_escaped: Dictionary = {}
## Challenge ids failed since the last rest.
var challenges_failed: Array[StringName] = []


func _init() -> void:
	rng.randomize()


## Points this instance at another save location (tests: a temp directory).
func configure(p_store: SaveStore) -> void:
	store = p_store


func set_rng(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng


# --- title screen ---

## True if a save file is on disk (whether or not it can be loaded).
func has_save() -> bool:
	return store.exists()


## Looks at the save on disk without starting a game, for the title screen.
## A corrupt file is renamed aside by the store, so afterwards
## [method has_save] is false. Returns the status, also kept in
## [member last_status].
func probe() -> SaveDecodeResult.Status:
	var result: SaveDecodeResult = store.read()
	_note(result)
	return last_status


## True if the save on disk loads (the title shows Continue only then).
func can_continue() -> bool:
	return probe() == SaveDecodeResult.Status.OK


## Deletes any save, starts fresh and writes the new save. New Game is the
## only thing that resets kill counts and Shard tallies (plan section 4.1).
func new_game() -> Error:
	store.delete()
	_start(SaveData.new())
	last_status = SaveDecodeResult.Status.OK
	return save()


## Loads the save and starts the game. Returns false (and starts nothing) if
## it is missing, corrupt or too new.
func continue_game() -> bool:
	var result: SaveDecodeResult = store.read()
	_note(result)
	if not result.is_ok():
		return false
	_start(result.data)
	return true


## Back to the title: stops saving until the next New Game or Continue.
func end_game() -> void:
	in_game = false


# --- saving ---

## Writes the save. Does nothing outside a game (returns ERR_UNCONFIGURED).
func save() -> Error:
	if not in_game:
		return ERR_UNCONFIGURED
	return store.write(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


# --- wallet and upgrades ---

func wallet() -> Wallet:
	return data.wallet


## Adds Shards (auto-converting to Cores). Returns the Cores this made.
func add_shards(amount: int) -> int:
	var made: int = data.wallet.add_shards(amount)
	if amount > 0:
		wallet_changed.emit()
	return made


func add_cores(amount: int) -> void:
	data.wallet.add_cores(amount)
	if amount > 0:
		wallet_changed.emit()


func add_material(id: StringName, amount: int) -> void:
	data.wallet.add_material(id, amount)
	if amount > 0:
		wallet_changed.emit()


## Buys an upgrade: spends, records it and saves. False if it can't be bought.
func buy_upgrade(id: StringName) -> bool:
	if not upgrades.buy(id, data.wallet):
		return false
	wallet_changed.emit()
	upgrades_changed.emit()
	save()
	return true


func region(region_id: StringName) -> RegionState:
	return data.region(region_id)


# --- session ---

## Clears every session-only value (as after a rest or a fresh start).
func reset_session() -> void:
	party_hp.clear()
	clusters_cleared.clear()
	runner_escaped.clear()
	challenges_failed.clear()


func _start(p_data: SaveData) -> void:
	data = p_data
	_rebuild_upgrades()
	reset_session()
	in_game = true
	wallet_changed.emit()
	upgrades_changed.emit()


## Builds the UpgradeState from the catalog and the save. Ids the catalog no
## longer knows are dropped. UpgradeState and SaveData share one owned list,
## so a purchase is in the save at once.
func _rebuild_upgrades() -> void:
	var specs: Array[UpgradeSpec] = []
	var catalog: UpgradeCatalog = _catalog()
	if catalog != null:
		specs = catalog.to_specs()
	upgrades = UpgradeState.new(specs)
	var known: Array[StringName] = []
	for id: StringName in data.upgrades_owned:
		if upgrades.spec(id) != null:
			known.append(id)
	data.upgrades_owned = known
	upgrades.owned = data.upgrades_owned


func _catalog() -> UpgradeCatalog:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"upgrades") as UpgradeCatalog
	return load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog


func _note(result: SaveDecodeResult) -> void:
	last_status = result.status
	refused_version = result.file_version \
			if result.status == SaveDecodeResult.Status.TOO_NEW else 0
