class_name GagItems
extends RefCounted
## The gag items sold in the Citadel's gag shops. Slice 4.5 plan section 4.6:
## bought once each, no effect, shown on camp's Curiosities shelf. Pure table;
## the prices are in [EconomyTuning].

const EEL: StringName = &"eel_licensed"
const HAT: StringName = &"exhibit_14b"
const SHOE: StringName = &"left_shoe"
const DENT: StringName = &"one_dent"
const STAMP: StringName = &"personal_stamp"
const WIG: StringName = &"second_best_wig"

## Every gag item, in shelf order.
const IDS: Array[StringName] = [EEL, HAT, SHOE, DENT, STAMP, WIG]

## Exhibit 14B's evidence tag: every look adds a line, up to the last.
const TAG_LINES: Array[String] = [
	"EXHIBIT 14B. One hat.",
	"Seized from: a head.",
	"Head released without charge.",
	"Owner denies the hat.",
	"Hat denies the owner.",
	"Witness (another hat) withdrew.",
	"Case adjourned. Hat not.",
	"Continued on Exhibit 14C.",
]
## The saved counter of the tag's lines read ([member SaveData.counters]).
const TAG_COUNTER: StringName = &"exhibit_14b_lines"

## The prompt over each item, by [constant IDS] order.
const PROMPTS: Array[String] = ["Look", "Read the tag", "Poke", "Knock", "Stamp", "Dust"]


static func prompt(id: StringName) -> String:
	var i: int = IDS.find(id)
	return PROMPTS[i] if i >= 0 else ""


## The tag after [param reads] looks: that many lines, never more than there
## are.
static func tag_text(reads: int) -> String:
	return "\n".join(TAG_LINES.slice(0, clampi(reads, 0, TAG_LINES.size())))
