class_name StampChain
extends RefCounted
## *Pending Deceased*'s stamp puzzle (Slice 4 plan section 4.8 quest 2; Side
## Quests doc, Side Quest 1, stage 2). Six windows, each with a stamp that
## needs other windows' stamps on the card first:
##
## | Window | Stamp | Needs |
## | 3 | Proof of Existence | nothing |
## | 4 | Proof of Residence | 3 |
## | 6 | Proof of Employment | 3 |
## | 2 | Medical Confirmation | 6 + 4 |
## | 5 | Filing Fee Paid | 4 |
## | 1 | Final Processing | 2 + 5 |
##
## Handing the card in at a window whose needs are on it stamps that box. A
## window too early rejects the whole card: it is shredded, the card is
## blank and the ticket number goes up by one ([constant FIRST_TICKET]
## first). No limit on retries. A window already on the card changes
## nothing.
##
## The card is a bit mask (bit [code]n[/code] = window [code]n[/code]), so
## it fits a saved counter. Pure logic (src/core).

enum Result { STAMPED, REJECTED, ALREADY, UNKNOWN }

const WINDOWS: Array[int] = [1, 2, 3, 4, 5, 6]
## Window -> the windows it needs on the card first.
const NEEDS: Dictionary = {
	1: [2, 5],
	2: [6, 4],
	3: [],
	4: [3],
	5: [4],
	6: [3],
}
const STAMP_NAMES: Dictionary = {
	1: "Final Processing",
	2: "Medical Confirmation",
	3: "Proof of Existence",
	4: "Proof of Residence",
	5: "Filing Fee Paid",
	6: "Proof of Employment",
}
## The heroes' first ticket (Side Quests doc: "The heroes pull ticket
## #9,812").
const FIRST_TICKET: int = 9812
## Every window on the card.
const FULL_CARD: int = 0b1111110

## The windows stamped (bit n = window n).
var card: int = 0
## The ticket held now.
var ticket: int = FIRST_TICKET
## Rejections since this chain was made.
var rejections: int = 0


func _init(p_card: int = 0, p_ticket: int = FIRST_TICKET) -> void:
	card = p_card & FULL_CARD
	ticket = maxi(p_ticket, FIRST_TICKET)


static func is_window(window: int) -> bool:
	return NEEDS.has(window)


static func bit(window: int) -> int:
	return 1 << window


## True when [param window]'s stamp is on the card.
func has(window: int) -> bool:
	return is_window(window) and (card & bit(window)) != 0


## True when every window [param window] needs is on the card.
func can_stamp(window: int) -> bool:
	if not is_window(window):
		return false
	for n: int in NEEDS[window]:
		if not has(n):
			return false
	return true


## Hands the card in at [param window]. STAMPED puts its box on the card;
## REJECTED blanks the card and takes the next ticket; ALREADY (its box is
## on the card) and UNKNOWN (no such window) change nothing.
func hand_in(window: int) -> Result:
	if not is_window(window):
		return Result.UNKNOWN
	if has(window):
		return Result.ALREADY
	if can_stamp(window):
		card |= bit(window)
		return Result.STAMPED
	card = 0
	ticket += 1
	rejections += 1
	return Result.REJECTED


## Boxes on the card.
func count() -> int:
	var n: int = 0
	for w: int in WINDOWS:
		if has(w):
			n += 1
	return n


func is_complete() -> bool:
	return card == FULL_CARD


## The windows on the card, in window order.
func stamped_windows() -> Array[int]:
	var out: Array[int] = []
	for w: int in WINDOWS:
		if has(w):
			out.append(w)
	return out


## True when stamping [param order] in turn never rejects and fills the card.
static func is_valid_order(order: Array) -> bool:
	if order.size() != WINDOWS.size():
		return false
	var c := StampChain.new()
	for w: Variant in order:
		if c.hand_in(int(w)) != Result.STAMPED:
			return false
	return c.is_complete()


## Every order of the six windows that never rejects (the puzzle's
## solutions; [code]3, 4, 6, 2, 5, 1[/code] is one).
static func valid_orders() -> Array:
	var out: Array = []
	_orders([], out)
	return out


static func _orders(prefix: Array, out: Array) -> void:
	if prefix.size() == WINDOWS.size():
		out.append(prefix.duplicate())
		return
	for w: int in WINDOWS:
		if prefix.has(w):
			continue
		var ok: bool = true
		for n: int in NEEDS[w]:
			if not prefix.has(n):
				ok = false
				break
		if ok:
			prefix.append(w)
			_orders(prefix, out)
			prefix.pop_back()


## "9,812": a ticket number with thousands commas.
static func format_number(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
