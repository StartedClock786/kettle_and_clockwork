class_name AuditLedger
extends RefCounted
## The Audit Ledger text (Slice 2 plan section 4.4): one block per region the
## save has visited, in first-visit order. Each block is the region's name,
## its phase (Plentiful, Thinning, Picked Clean), the Auditor (at large or
## apprehended) and the Audit Notices approved, as "n of m". Slice 4.5 (plan
## section 4.6) adds what the region sells for good, ticked when bought, and
## under all of them what is carried and what lasts until the next rest.
##
## It never shows the raw kill count: the phase is the only window onto it.
## Pure: callers pass the save, a [LootCurve] holding the live curve values,
## the region names and how many Audit Notices each region has posted.

const EMPTY: String = "No regions audited yet."
const INDENT: String = "  "
const AUDITOR_AT_LARGE: String = "at large"
const AUDITOR_APPREHENDED: String = "apprehended"
const NO_NOTICES: String = "none posted"
## Follows the last phase: Shards have stopped, coins never do (Slice 4.5).
const PICKED_CLEAN_NOTE: String = ". No more Shards. Brass still drops."


## The ledger lines for every visited region of [param data].
## [param names]: region id -> display name (a missing name shows the id).
## [param notice_totals]: region id -> Audit Notices posted there (missing = 0).
static func lines(data: SaveData, curve: LootCurve, names: Dictionary,
		notice_totals: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in data.region_ids():
		var name: String = String(names.get(id, String(id)))
		out.append_array(region_lines(name, data.region(id), curve,
			int(notice_totals.get(id, 0))))
		var for_sale: String = BrassGoods.for_sale_line(data, id)
		if for_sale != "":
			out.append(INDENT + for_sale)
	if out.is_empty():
		out.append(EMPTY)
	out.append_array(BrassGoods.carried_lines(data))
	return out


## One region's block: its name, then three indented lines.
static func region_lines(name: String, state: RegionState, curve: LootCurve,
		notices_total: int) -> Array[String]:
	return [
		name,
		INDENT + phase_text(curve.phase(state.kill_count)),
		INDENT + "Auditor: " + auditor_text(state.runner_caught),
		INDENT + "Audit Notices approved: " + notices_text(
			state.challenges_completed.size(), notices_total),
	]


static func phase_text(phase: LootCurve.Phase) -> String:
	var text: String = LootCurve.phase_name(phase)
	return text + PICKED_CLEAN_NOTE if phase == LootCurve.Phase.PICKED_CLEAN else text


static func auditor_text(caught: bool) -> String:
	return AUDITOR_APPREHENDED if caught else AUDITOR_AT_LARGE


## "n of m"; never more approved than posted. A region without notices says
## so instead of "0 of 0".
static func notices_text(approved: int, total: int) -> String:
	if total <= 0:
		return NO_NOTICES
	return "%d of %d" % [clampi(approved, 0, total), total]
