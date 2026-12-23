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
