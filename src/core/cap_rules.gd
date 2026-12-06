class_name CapRules
extends RefCounted
## When the cap-legibility beats fire (Slice 2 plan section 4.4). Pure.
##
## - The kill-90 bark: once per region per save, on the kill that makes the
##   region's kill count reach [code]bark_kill[/code]. Only that exact kill
##   barks: a kill count set past it (F1 "Set kill count") does not bark late.
## - The first-poop "OVER QUOTA" stamp: once per save, on the first poop in
##   any region (the save flag [constant SaveData.FLAG_FIRST_POOP_SEEN]).
## - The poop quip: at most one every [member quip_interval] seconds per
##   player, a line picked by the loot RNG from the toucher's active hero.

## Seconds between two poop quips of one player.
var quip_interval: float = 6.0

## Player index -> clock time of that player's last quip.
var _last_quip: Dictionary = {}


## True if kill number [param k] should bark in a region whose bark has
## [param fired] already.
static func bark_due(k: int, bark_kill: int, fired: bool) -> bool:
	return not fired and bark_kill > 0 and k == bark_kill


## True if a poop should get the OVER QUOTA stamp, given whether the save
## has seen a poop before.
static func over_quota_due(first_poop_seen: bool) -> bool:
	return not first_poop_seen


## One of [param lines] chosen with [param rng] (one random number), or ""
## for no lines (no random number used).
static func pick_line(lines: Array[String], rng: RandomNumberGenerator) -> String:
	if lines.is_empty():
		return ""
	return lines[rng.randi_range(0, lines.size() - 1)]


## True if player [param player_index] may quip at clock time [param now].
func can_quip(player_index: int, now: float) -> bool:
	if not _last_quip.has(player_index):
		return true
	return now - float(_last_quip[player_index]) >= quip_interval - 1e-6


## Records a quip. Returns false (and records nothing) while throttled.
func try_quip(player_index: int, now: float) -> bool:
	if not can_quip(player_index, now):
		return false
	_last_quip[player_index] = now
	return true


## Forgets every quip (a fresh region visit).
func reset() -> void:
	_last_quip.clear()
