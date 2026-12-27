class_name DebugReadout
extends RefCounted
## The F2 debug overlay's text (Slice 2 plan section 4.9): the raw kill count
## of the current region, the Shard chance of the next kill, the luck
## smoothing tally against its expected value, and the wallet. Pure: the
## overlay passes the live values in. Debug only; the ledger never shows a
## number to the player.


## The overlay lines. [param state] is null outside a combat region (the
## Camp Hub, the test arena); [param region_name] is what to call the region.
static func lines(region_name: String, state: RegionState, curve: LootCurve,
		wallet: Wallet, tonics: int = 0) -> Array[String]:
	var out: Array[String] = ["Debug (F2)"]
	if state == null:
		out.append("Region: %s (no loot)" % region_name)
	else:
		var k: int = state.kill_count
		var expected: float = curve.expected_shards(k)
		out.append("Region: %s" % region_name)
		out.append("Kill count: %d (%s)" % [k, LootCurve.phase_name(curve.phase(k))])
		out.append("Next kill %d: Shard chance %.3f" % [k + 1, curve.shard_chance(k + 1)])
		out.append("Shards dropped: %d / expected %.1f (ahead %+.1f, band %.1f)" % [
			state.shards_dropped, expected, state.shards_dropped - expected, curve.luck_band])
	out.append(wallet_line(wallet, tonics))
	return out


## "Wallet: 3 Cores, 4/10 Shards, 8 Gear Scrap, 1 Wax Seal, 24 Brass,
## 2 Tonics". Tonics are the save's, not the wallet's.
static func wallet_line(wallet: Wallet, tonics: int = 0) -> String:
	return "Wallet: %d Cores, %d/%d Shards, %d Gear Scrap, %d Wax Seal, %d Brass, %d Tonics" % [
		wallet.cores, wallet.shards, Wallet.SHARDS_PER_CORE,
		wallet.material(Wallet.BRASS_SCRAP), wallet.material(Wallet.WAX_SEAL),
		wallet.coins, tonics]


## Slice 3 (section 4.15): "P1 garlic: ring, censer" for a player whose
## Vampire is under garlic, "P1 garlic: none" otherwise.
static func garlic_line(player_index: int, effects: Array[StringName]) -> String:
	var names: PackedStringArray = []
	for e: StringName in effects:
		names.append(String(e))
	return "P%d garlic: %s" % [player_index, ", ".join(names) if not names.is_empty() else "none"]


## Slice 3 (section 4.15): "Sleeping enemies: 3 of 12" (off-screen sleep,
## section 2).
static func sleeping_line(sleeping: int, total: int) -> String:
	return "Sleeping enemies: %d of %d" % [sleeping, total]


## Slice 3 (section 4.15): "Quests: quest_lab_errand 2/3, ..." with each
## active quest's current stage (1-based) of its stage count; empty when no
## quest is active.
static func quests_line(rules: QuestRules) -> String:
	if rules == null:
		return ""
	var parts: PackedStringArray = []
	for id: StringName in rules.state.active_ids():
		var d: QuestDef = rules.def(id)
		var count: int = d.stages.size() if d != null else 0
		parts.append("%s %d/%d" % [id, rules.state.stage(id) + 1, count])
	if parts.is_empty():
		return ""
	return "Quests: " + ", ".join(parts)


## Slice 5.5 (section 4.7): "Guide P1: quest_collateral to edmund, 1840 px in
## 2.1 ms": the followed quest, its open goals and, once the Guide was asked,
## the way it found last and how long that took ([param length] below 0: no
## way; [param msec] below 0: not asked yet).
static func guide_line(player_index: int, rules: QuestRules, length: float, msec: float) -> String:
	if rules == null or rules.followed() == &"":
		return ""
	var goals: PackedStringArray = []
	for t: GuideRules.Target in GuideRules.open_targets(rules, rules.followed()):
		goals.append(String(t.goal.node if t.goal.node != &"" \
				else (t.goal.district if t.goal.district != &"" else t.goal.scene)))
	var line: String = "Guide P%d: %s to %s" % [player_index, rules.followed(),
		", ".join(goals) if not goals.is_empty() else "(no goal yet)"]
	if msec >= 0.0:
		line += (", %d px" % roundi(length) if length >= 0.0 else ", no way") + " in %.1f ms" % msec
	return line


## Slice 3 (section 4.15): "Stamps: 2/3 (collateral, debug_1)", or
## "Stamps: 3/3, appointment kept"; empty while the slip has no stamp and
## the appointment is not kept.
static func stamps_line(book: StampBook) -> String:
	if book == null or (book.count() == 0 and not book.is_kept()):
		return ""
	var names: PackedStringArray = []
	for s: StringName in book.sources():
		names.append(String(s))
	var line: String = "Stamps: %d/%d" % [book.count(), StampBook.SLOTS]
	if not names.is_empty():
		line += " (%s)" % ", ".join(names)
	if book.is_kept():
		line += ", appointment kept"
	return line


## Slice 4 (section 4.11): the Lost Receipts found ("Receipts: 7/21"), or
## an empty line before the first one (the overlay leaves it out).
static func receipts_line(receipts: ReceiptSet) -> String:
	if receipts == null or receipts.found() == 0:
		return ""
	return "Receipts: %d/%d" % [receipts.found(), receipts.total()]


## Slice 4 (section 4.11): Tobin's kill number ("Tobin: kill #37"), or
## empty while untagged (*Kill #34*).
static func tobin_line(kill_number: int) -> String:
	return "" if kill_number <= 0 else "Tobin: kill #%d" % kill_number


## Slice 4 (section 4.11): who holds AME-1's DUE tag while its fight runs
## ("DUE: P1 brute", "DUE: a guard", "DUE: filing"), or empty when no tag
## is given ([param tag] null, *Death and Taxes*).
static func due_line(tag: DueTag) -> String:
	return "" if tag == null else "DUE: %s" % tag.describe()


## Slice 4 (section 4.11): the Applause Meter while a bout runs in the Tax
## Arena ("Applause: 42/100"), or empty when no meter is given ([param
## meter] null, *En Garde, En Gaol*).
static func applause_line(meter: ApplauseMeter) -> String:
	if meter == null:
		return ""
	return "Applause: %d/%d" % [roundi(meter.value), roundi(meter.max_value)]


## Slice 4 (section 4.11): the day/night phase ("Phase: Night").
static func phase_line(phase: StringName) -> String:
	return "Phase: %s" % DayPhase.label(phase)
