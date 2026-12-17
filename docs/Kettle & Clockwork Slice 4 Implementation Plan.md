# Kettle & Clockwork: Slice 4 Implementation Plan

*Paste this document at the start of a new thread, together with the Slice 1, 2 and 3 Implementation Plans (their architecture rules, technical decisions and Changes logs still apply). The decisions behind this plan are in the Slice 4 Grilling Log (13 Dec 2026), the Hero Moves doc (13 Dec 2026), the Side Quests doc (Citadel quests 1 to 10 and the two cross-region quests) and the Citadel Area Design doc. Every number and rule below is a decision, not a suggestion. Where a value is "tunable", it is a default that lives in a data resource and can change without touching code.*

*Status: **approved by the user on 14 Dec 2026, as written** (gate 2). Section 2 lists every gap this plan fills, including the five items the Grilling Log left open; the rows marked **(proposed)** were approved with it.*

## 0. Prerequisite gates

1. **Slice 3 signed off.** The Slice 3 chunk status table is complete (chunk 20 done, 13 Dec 2026). Before chunk 0: the user declares Slice 3 complete, and the `slice3-citadel` tag (local only so far) is pushed to the remote. *The Slice 3 playtest checklist and hand timings are waived as a gate (Grilling Log, "Scope"); Slice 4's acceptance playtest covers them.*
2. **This plan approved.** The user vetoes or approves section 2 (especially the **(proposed)** rows) before chunk 0.
3. **No other gates.** Every quest is already written and approved in the Side Quests doc; every move in the Hero Moves doc. The later heroes' kits are not needed: their routes and spots are greybox stand-ins (section 4.5).

*Gate 1 passed 14 Dec 2026: the user declared Slice 3 complete. The `slice3-citadel` tag (lost with the earlier session's checkout) was re-made on `e125fb6`, the chunk 20 commit, but this session cannot push tags (the push is refused); it still has to be pushed from a local checkout: `git tag -a slice3-citadel e125fb6 -m "Slice 3"` then `git push origin slice3-citadel`. Gate 2 passed 14 Dec 2026: the user approved this plan as written. `slice4` branches from `main` at `ee2583e` (the chunk 20 commit plus a plan-only commit).*

## 1. What we are building

Slice 4 is **"Citadel content"**: it fills the region Slice 3 built. Every Citadel side quest, the day and night cycle, hidden caches with a collectible set, the camp's residents, the city's reaction to the boss, the Gunslinger's first master move (the Flare Round), the later heroes' spots and quests (locked, with stand-ins), a secret in every gag shop, and the first two cross-region quests. Everything stays **greybox**: final art and audio are **Slice 5** (Grilling Log, changes the Slice 3 Grilling Log).

**Scope:**

1. **Day and night:** two phases; time passes only when resting at a Campfire, where the player picks the phase (no timers). Night swaps some people and opens night-only caches; clusters and patrols are the same in both.
2. **Hidden caches and the Lost Receipts:** 24 hand-placed caches (21 receipts, 3 Cores), counted on the Ledger; the full set pays a camp gag.
3. **Camp residents and gags** from finished quests; merchants for heroes not yet in the game stay closed.
4. **The city after the boss:** Crier Pettibone calls Day and Night, everyone gets after-boss lines; the Whipple septuplets' reveal at the bridge.
5. **The Flare Round,** the Gunslinger's Fan Volley master (hold E), sold by Gus once *Light Tax* gives the Lamplighter's Formula.
6. **Ten Citadel side quests:** *Collateral*, *Pending Deceased* and *Off With His Head (Allegedly)* (the three stamp quests, which replace the stand-in notaries), *Kill #34*, *Death and Taxes*, *The Glorious Heritage Tour*, *Light Tax*, and the three hero-locked quests *En Garde, En Gaol* (Duelist), *The Skeleton in the Closet* (Necromancer) and *Overtime* (Clockwork Engineer).
7. **Two cross-region quests:** *Just One Small Favour* Part 1 (Ambrose, "An Average Pebble") and *Over Quota* (Horace).
8. **Mini-bosses and quest enemies:** AME-1 and Sir Brassbottom (real fights); the Tithe Twins, Brother Pungent, the Clockwork Sentry, the Lamp Wardens, the Brass Shield-Guards and the Pending Militia (existing bases, one twist each).
9. **Eight hero spots:** 6 for the later heroes (greybox stand-ins, locked) and 2 for the Flare Round.
10. **Interiors:** one secret in each of the 24 gag shops; the story buildings filled by their quests; after-boss lines for keepers.
11. **Save version 3** with migration from Slice 3 saves (stand-in stamps swapped, nothing lost).

**The loop to prove:** New Game → into the Citadel → meet the stamp quests' givers → *Collateral*, *Pending Deceased* and *Off With His Head* give the 3 stamps → the boss → the bridge. Alongside: rest and wake at night (Nell at the barracks gate, Mortimer's Gala, night caches), buy out the Gunsmith and play *Light Tax*, buy the Flare Round and light the Baker's Row alley, find receipts, watch camp fill with the people you helped, and hear Pettibone call the hours after the boss.

**Definition of done for Slice 4:**

1. All chunks below are complete and the full suite (Slices 1 to 4) is green from the CLI (`tools/test.sh all`).
2. **Main-path integration test** (chunk 19): New Game to the lowered bridge through the three stamp quests, scripted input, with and without the Vampire.
3. **100% integration test** (chunk 19): every open quest, every cache, both Flare spots, the Flare Round bought; then, with the F1 stand-in heroes, the three hero-locked quests and the six later-hero spots.
4. A Slice 3 end-of-slice save loads in Slice 4 and keeps everything; stand-in stamps are swapped as section 4.12 says.
5. Quitting and continuing at any quest stage restores the identical state.
6. The tuning panel can change every value in section 4.
7. The playtest checklist (Slice 3's waived items plus Slice 4's) and the timing measurement in chunk 19 are filled in.

**Out of scope (deliberately deferred):** final art and audio (Slice 5); the Duelist, Clockwork Engineer and Necromancer kits, their lines and their hero-only routes in final form (their slices); every other merchant level (Light Boots, Piercing Round, Bullet Spin and the rest of the Hero Moves doc); merchants for heroes not in the game (their stalls stay closed); *Just One Small Favour* parts 2 to 6 and every other region's quests; the Whispering Briar beyond the bridge stub; 2P split-screen rendering; gamepad bindings; a currency for shops (the "three coppers" in quests are scripted, not a wallet item); multiple save slots; a settings menu; the Overworld.

## 2. Decisions taken in this plan (veto any before chunk 0)

The Grilling Log and the Hero Moves doc hold the user's decisions. These fill the gaps they left. **(proposed)** marks a Grilling Log "Open" item or a gap this plan fills; the rest restate locked decisions where the code needs them pinned down.

| Topic | Decision |
| --- | --- |
| Never block | **(locked)** Quests have no fail states that lose progress. Escorted and quest NPCs are never hurt (layer `npcs`). A quest item or ammo is unlimited while the quest needs it. A mini-game failure resets only that attempt ("Again, from the top."). |
| Phase choice | **(proposed)** The Campfire *Rest* option asks **"Wake at: Day / Night"** (the current phase first, so Interact twice is a normal rest). The phase is save-wide (2P share it). New Game starts at Day. Carriages, shortcuts, wipes and scene changes never change the phase. A wipe respawns at the last rested Campfire in the current phase. |
| Night look | **(proposed)** Night tints every outdoor `Region` to 55% brightness, blue-shifted (`night_tint`, tunable), with a 220 px soft light around each hero (`hero_light_radius`). Interiors are unchanged. Baker's Row is darker (25%, `dark_street_tint`) until *Light Tax* is done. Enemies, clusters and patrols are identical in both phases (locked). |
| Quest enemies | **(proposed)** Enemies a quest spawns (the Pending Militia squad, the Lamp Wardens, the Clockwork Sentries, the arena bouts, the audition guards, the mini-bosses) have `counts_for_loot = false`, **do not count toward the region kill count**, drop nothing, never become Tobin, and are gone after a rest unless their stage still runs. Same rule as the boss's adds. The Citadel's 91 counted enemies are unchanged. |
| Guarded props | **(proposed)** A quest prop guarded by a cluster (the jam, the cabbage) lies at the cluster's spot and can be picked up only while that cluster is cleared since the last rest. If it is already cleared when the stage starts, the prop is free at once. |
| Stamp quests | **(locked)** Exactly 3 quests stamp: *Collateral* (Ivy's "PAID", stage 3), *Pending Deceased* (Pendleworth's Final Processing, stage 3), *Off With His Head* (Crackwell's "QUOTA MET", stage 3). The stand-in notaries are removed (chunk 8). |
| Stamp aliases | **(proposed)** Until the notaries are removed, `StampBook` treats each notary source as an alias of its quest source (`notary_bakers_row` = `collateral`, `notary_bureau_terrace` = `pending_deceased`, `notary_gilded_heights` = `off_with_his_head`), so one stamp can never be earned twice. Section 4.12 does the same in the save. |
| Hero-locked givers | **(proposed, Grilling Log open item)** The givers are **present with a "not now" line** before their hero joins, so the world foreshadows them: Florian is in the arena pit fending off militia with his ladle ("Come back with someone who knows a proper stance."); Mortimer knocks from his wardrobe on Gala nights ("Not yet, dear. I'm waiting for someone who understands bones."); Pettibone (after the boss) only croaks the hours. The Errands page does not list a locked quest. |
| Stand-in heroes | **(proposed)** F1 gets **Recruit Duelist / Engineer / Necromancer (stand-in)**: each sets a debug flag `standin_<hero>` that `QuestGate` reads as "recruited". They never join the roster or the Party page (no kit exists). A separate F1 toggle **Pretend active: none / duelist / engineer / necromancer** makes `DialogueContext.active_hero` and every hero-only check read that hero while the body stays the real one. Both are debug-only and never saved by a normal play path (search test). |
| Hero-only routes | **(locked)** Final forms come with each hero. Slice 4 builds them as **stand-ins**: the route's start, its end state and one Interact prompt between them (for example the Duel route's Brassbottom fight with salutes but no Duelist kit). Each stand-in carries the tag `hero_standin` so the hero's slice finds them all (search test, like Slice 3's `temporary_stand_in`). |
| Flare Round input | **(locked, Hero Moves)** Hold E = Flare Round once owned; tap E stays Fan Volley. **(proposed)** Before the Flare Round is owned, Fan Volley fires on press (as now). Once owned, a tap fires Fan Volley **on release** if E was held less than `flare_hold` (0.5 s), and a hold past 0.5 s fires the flare on release. Fan Volley and the flare share the 7.0 s signature cooldown (like the Vampire's bite and dash-strike). |
| Flare Round numbers | **(proposed, open item)** Section 4.6. Price **3 Upgrade Cores**, no materials. The prototype flares during *Light Tax* use the same numbers with their own 1.0 s cooldown (`prototype_cooldown`), unlimited, only on Baker's Row while stages 3 to 4 run. |
| Flare and garlic | **(proposed, open item)** A flare burst that reaches a Garlic-Censer Monk's cloud **puts the cloud out for 6 s** (`cloud_burn_time`): no cloud drawn, no damage bonus; the Monk keeps swinging and the cloud returns. Rings and garlic bullets are not affected. Garlic still ends on death (Slice 3 rule unchanged). |
| Hero spots | **(proposed, open item)** Section 4.7: 8 spots (2 per later hero, 2 Flare), outside the cache set, never on the main path; rewards: 4 Cores, 2 shortcuts, 2 gags. |
| Lost Receipts | **(proposed, open item)** Name **Lost Receipts**; **21 receipts** (14 day, 7 night) plus **3 caches with a Core**, 24 caches in all (section 4.2). The full set pays **"The Refund"** at camp (section 4.3). |
| Gag-shop secrets | **(proposed)** 24 gag shops: 6 hold a cache, 9 an interactable gag, 9 a night-only line (section 4.10). |
| Choices | **(proposed)** A flavour choice is saved as one flag per quest (`choice_<quest>_<option>`); dialogue sets it (dialogue may set flags, Slice 3 rule 2). No choice changes a reward (Side Quests doc rule). |
| Merchants | **(locked)** Gus's shelf gains only the Flare Round. Light Boots and the other Hero Moves levels wait for their slices (the Grilling Log: "In Slice 4 the only new Core spend is the Flare Round"). Florian's stall appears after his quest but stays shut. |
| Main path length | With the stamp quests, the Slice 3 target of 60 to 90 minutes (first-time) applies. Chunk 19 measures it, the side quests (target 15 to 25 minutes each) and the 100% total (target 4 to 5 hours). |
| Save | **(proposed, open item)** Version 3, section 4.12. |

## 3. Architecture additions

All Slice 1 to 3 rules still apply. Additions:

1. **New pure classes under `src/core/`:** `DayPhase`, `CacheRules`, `ReceiptSet`, `QuestGate`, `HeroSpotRules`, `FlareRules`, `StampChain` (*Pending Deceased*), `ClipboardWatch` (*Off With His Head*), `MilitiaLog` (*Kill #34*), `PendingState` (*Death and Taxes*), `DueTag` (AME-1), `ApplauseMeter` (*En Garde*), `TourRoute` (*Heritage Tour*), `LampRow` (*Light Tax*), `PebbleShow` (Ambrose), `ResidentRules` (camp). None reference `Node`.
2. **Quest starts are data.** `QuestDef` gains `start_conditions` (all must hold): `flags`, `heroes` (recruited or stand-in), `upgrades_owned`, `boss_defeated`, `phase`, and a `kill_rule` id (only *Kill #34*'s). `QuestGate` evaluates them; a giver whose quest cannot start plays its "not now" title.
3. **New objective types** (`QuestStageDef.Objective`): `HAVE_ALL` (every listed key item held; for prop hunts in any order) and `COUNT` (a named counter reaches `target_count`; lamps lit, windows stamped, auditions). The six Slice 3 types are unchanged. Rewards are still paid only by `QuestRules` (Slice 3 rule 2); a search test still forbids reward calls in `.dialogue` files.
4. **Phase-only nodes.** A `PhaseOnly` component (`day`, `night` or `both`) shows or hides an NPC, prop or cache with the phase; `DialogueContext` gains `phase()` and `boss_beaten()`. After-boss lines are dialogue conditions, not new NPCs.
5. **Camp residents are data.** `CampResidentDef` (id, scene, condition flags, phase, line pool); camp spawns the ones whose conditions hold. No resident logic lives in quest scripts.
6. **Mini-games are pure first.** Each quest's rule (stamp chain, clipboard timing, applause, DUE tag, pending, lamps, tour, pebbles) is a pure class with its own unit tests; the scene only wires input and visuals to it.
7. **Hero spots** are one `HeroSpot` node type (`spot_id`, `hero`, `move`, `reward`), driven by `HeroSpotRules` (open if the hero is recruited or stand-in and owns the move, or the move is a base move). The real mechanics replace the stand-in Interact in each hero's slice.
8. **2P-readiness:** the phase, caches, receipts, quests, hero spots and choices are save-wide; mini-game HUD (Stamp Card, Applause Meter) shows on the rig of the player inside the quest area; the prototype flares work for any player whose active hero is the Gunslinger.

**New folders:** `res://src/quests/citadel/` (one script per quest), `res://src/camp/` (residents), `res://src/minibosses/` (AME-1, Sir Brassbottom), `res://dialogue/citadel/` (one `.dialogue` per quest), `res://scenes/regions/citadel/interiors/` gains the bell train room and the quest sets.

**Collision:** no new layers. Flare projectiles are on `player_attacks`. Lamps, braziers and hero-spot props are on `world` with an `Area2D` on `pickups` for detection.

## 4. Gameplay specification and tuning defaults

### 4.1 Day and night (resource `day_night_tuning.tres`)

- **Phases:** `DAY`, `NIGHT`. Saved as `time_phase`. Changed only by *Rest* (section 2) or F1 *Set Day / Set Night*.
- **Night-only people (locked list plus proposals):** Nell at the barracks gate (*Kill #34*, "every evening"); the Pompington Gala (*Skeleton in the Closet*: wardrobe, footmen, guests); *Light Tax* stages 2 and 3 (Old Hettie, the Chandler's night counter, Gus's travelling bench); Mortimer's camp visits; Gus's night lantern. **(proposed)** 6 of the 39 citizens swap for night citizens (lamp-less wanderers, a watchman) and the day market stalls on Baker's Row close.
- **Day-only (proposed):** Edmund at his bakery, Dossie at her post, the Reaper on the steps, Dimble at the scaffold, Ambrose in the market.
- **Both:** every other quest giver, coachmen, shopkeepers, the Bridge-Keeper, the Tax Office clerk.
- **Night caches:** a cache marked night shows and opens only at night; by day its spot is shut (a shuttered hatch, a sleeping cat on it).
- **After the boss:** Pettibone calls the new phase ("DAY!" / "NIGHT!" in a bubble, any player within 400 px) when it changes; after *Overtime* the Tally's bells ring instead (a "BONG" world stamp over the Tally on every phase change).

| Value | Default |
| --- | --- |
| `night_tint` | (0.42, 0.45, 0.62) = about 55% brightness |
| `dark_street_tint` | (0.20, 0.22, 0.32) = about 25% |
| `hero_light_radius` | 220 px |
| `dark_zone_tint` | (0.08, 0.08, 0.12), for dark rooms and the Baker's Row alley, day and night |

### 4.2 Hidden caches and the Lost Receipts

- **`CacheSpot`** (Slice 3 node) gains `contents` (`RECEIPT` or `CORE`), `phase` (`day`, `night`, `both`) and `opened` (saved in `caches_opened`). Interact opens it: a receipt goes to the set ("LOST RECEIPT 7/21" world stamp), a Core into the wallet. Opened caches stay open.
- **Ledger:** a new page **Receipts**: "Lost Receipts: n / 21", then one line per district ("Baker's Row 2 / 3"). No positions.
- **Placement (proposed):** the 14 named reserved spots, 2 of the Wharf's filler spots, 6 gag-shop interiors and 2 new spots.

| # | `cache_id` | District | Phase | Holds |
| --- | --- | --- | --- | --- |
| 1 | `behind_the_falls` | Wharf | day | **Core** |
| 2 | `under_the_stair_bridge` | Wharf | day | receipt |
| 3 | `screen_0_10` | Wharf | night | receipt |
| 4 | `screen_8_9` | Wharf | day | receipt |
| 5 | `leaky_ledger` (interior) | Wharf | day | receipt |
| 6 | `funicular_trestle` | as placed in Slice 3 | night | receipt |
| 7 | `mill_race` | Baker's Row | day | receipt |
| 8 | `confiscated_hats` (interior) | Baker's Row | day | receipt |
| 9 | `madame_fortuna` (interior) | Baker's Row | night | receipt |
| 10 | `lift_a_top` | Garrison Steps | day | receipt |
| 11 | `scaffold_trapdoor` | Garrison Steps | night | receipt |
| 12 | `dents_in_and_out` (interior) | Garrison Steps | day | receipt |
| 13 | `drainage_ditch` (new) | Garrison Steps | night | receipt |
| 14 | `under_the_fountain` | Bureau Terrace | day | receipt |
| 15 | `archive_attic` | Bureau Terrace | day | receipt |
| 16 | `ministry_of_queues` (interior) | Bureau Terrace | night | receipt |
| 17 | `lift_b_top` | Gilded Heights | day | receipt |
| 18 | `hedge_maze_heart` | Gilded Heights | night | **Core** |
| 19 | `croquet_club` (interior) | Gilded Heights | day | receipt |
| 20 | `west_battlements` | Outer Ward | day | receipt |
| 21 | `moat_ring` | Outer Ward | night | receipt |
| 22 | `kitchen_sluice` (new) | Outer Ward | day | receipt |
| 23 | `tally_gears` | Keep | day | **Core** |
| 24 | `keep_cistern` | Keep | day | receipt |

- The other 6 filler spots (`screen_1_10`, `screen_3_10`, `screen_5_10`, `screen_6_10`, `screen_7_9`, `screen_7_10`) stay empty `poi` markers.
- Hero spots are **not** caches (locked), so every cache opens with the starters on the first visit. Exceptions by design: the Keep's two need `appointment_kept`, and `behind_the_falls` needs the ledge that opens beside the falls after the Vampire's rescue (Slice 3 chunk 18).

### 4.3 Camp residents and gags

| Resident | Condition | Phase | What it does |
| --- | --- | --- | --- |
| Ivy | *Collateral* done | both | by the fire with her ledger ("Owed: nothing."); now and then stamps a hero's boots or Mort's spade and laughs; turns down bread |
| The #34 hero | *Kill #34* done | both | when that hero is active and near the fire: "...Thirty-four." (the real number), at most once per camp visit |
| Mortimer | *The Skeleton in the Closet* done | night | visits at dinner time: "Finally, someone answers the bell." |
| Florian | *En Garde, En Gaol* done | day | fencing piste; corrects each hero's posture once per visit; his stall shows **"Closed until the Duelist arrives"** (locked: merchants stay closed) |
| AME-1 | *Death and Taxes* done with `choice_death_and_taxes_intern` | day | follows the Reaper's box across camp once per visit, then off-screen |
| Horace | *Over Quota* done | both | in a mud wallow by the fire; a faint "DING" and a smile whenever a poop drops in any region |
| Gus's lantern | *Light Tax* done | night | a flare-lit lantern on the Gunsmith's stall; "Still my pistol, though." |
| The Engineer's bell hammer | *Overtime* done | both | on the (absent) Engineer's workbench spot; taps "BONG" on each phase change |
| The Refund | all 21 receipts | both | **(proposed)** a Citadel refund clerk walks into camp, reads the receipts, stamps **REFUNDED**, hands over a cheque for "0 coppers, less processing" and leaves; the framed cheque hangs on the camp's notice post from then on |

### 4.4 The city after the boss

- **Crier Pettibone** (NPC, `Talkable`) appears once `boss_tax_collector_defeated` is set and walks the Grand Stair between the Garrison and Gilded landings (on the stair, never a patrol; citizens' rules). He calls the phase (section 4.1). After *Overtime* he sits on a bench at the Bureau Terrace landing and sleeps.
- **After-boss lines:** every Citadel citizen gains 1 after-boss ambient line; every shopkeeper (24 gag shops) and every story NPC gains 1 after-boss line; quest givers whose quest has not started get an after-boss first line. All are `if boss_beaten()` conditions in the existing `.dialogue` files.
- **The Whipple reveal (area doc section 3):** when the bridge lowers, all seven Whipples stand in a row by the Bridge-Keeper and wave (once, during the lowering scene); from then on each coachman admits there are seven of them.
- **Dossie's walk:** after *Heritage Tour* with `choice_heritage_truth`, she stands at the Citadel's camp gate (5760, 8050) running the "Citadel Atrocities Walk" with three citizens around her.

### 4.5 Hero-locked quests and stand-ins

| Quest | Opens when | Before that |
| --- | --- | --- |
| *En Garde, En Gaol* | Duelist recruited | Florian in the arena pit with his "not now" line |
| *The Skeleton in the Closet* | Necromancer recruited | the wardrobe knocks on Gala nights; "not now" line |
| *Overtime* | Clockwork Engineer recruited **and** the boss beaten | Pettibone only croaks the hours (after the boss) |

- `QuestGate` reads "recruited" as roster membership **or** the stand-in flag (section 2).
- **Hero-only parts built as stand-ins:** the Duel route (Brassbottom salutes before every attack; no Duelist kit), the Dance route (an Interact rhythm prompt: 8 Interact presses on a beat, misses pop a bone and are applauded), the three Overtime repairs (Interact at each, with the pretend Engineer), and the six later-hero spots (section 4.7). All tagged `hero_standin`.

### 4.6 The Flare Round (resource `flare_tuning.tres`)

| Value | Default |
| --- | --- |
| Input | hold E 0.5 s (`flare_hold`), fires on release (section 2) |
| Projectile | 360 px/s along the aim-assisted aim, range 320 px; bursts on the first enemy, a wall or at full range |
| Burst | radius 120 px; 6 damage to every enemy inside (matchups apply) |
| Scare | every non-boss enemy in the burst stops any wind-up and moves away from the burst point at its own speed for 1.5 s (`scare_time`); it cannot attack while scared; mini-bosses and the Tax Collector ignore it |
| Garlic cloud | a Monk inside the burst loses its cloud for 6 s (`cloud_burn_time`), section 2 |
| Light | the burst lights a 200 px circle for 4 s (`light_time`); every `Flammable` prop (lamp-post, brazier) within 120 px is lit |
| Cooldown | shared 7.0 s signature cooldown with Fan Volley |
| Price | 3 Upgrade Cores at Gus's, only while the Lamplighter's Formula is held and all 4 earlier upgrades are owned |
| Prototype | *Light Tax* stages 3 and 4 on Baker's Row only: same numbers, unlimited, own cooldown 1.0 s, works without the upgrade |

- **`Flammable`** props: `lit` state, saved where the world needs it (the Baker's Row lamps as one flag, `bakers_row_lit`; the alley brazier; the hedge gate braziers). A lit lamp can be snuffed only by a Lamp Warden.
- **Dark zones:** `DarkZone` rects drawn at `dark_zone_tint` until their brazier is lit (saved). The Baker's Row alley stays dark day and night until lit, even after *Light Tax* (locked: "only a flare lights" it).
- **(proposed)** The Hero Moves rule "every Gunslinger bullet carries his upgrades" does **not** cover the flare: it is a burst, not a bullet, so it never ricochets and ignores Heavier Rounds.

### 4.7 Hero spots (8, proposed)

| `spot_id` | Hero (move) | Where | Obstacle | Reward |
| --- | --- | --- | --- | --- |
| `duelist_bunkhouse` | Duelist (base parry) | Garrison Steps, Bunkhouse 7's back yard (1900, 4300) | a clockwork fencing dummy guards the back door; parry its thrust | gag: the sergeant's cat's commission ("Rank: General") |
| `duelist_arena_gate` | Duelist (base parry) | Gilded Heights, the Tax Arena's champions' gate (8050, 2500) | a fencing dummy guards the gate | **Core** (in the lining of a spare coin-armour) |
| `engineer_sluice` | Engineer (Power Coupling) | Bureau Terrace, dead sluice "Form 7-B" on the numbered channels (3000, 3500) | dead socket; a turret powers it and the channel drains | **Core** on the channel bed |
| `engineer_battlement_switch` | Engineer (base turret) | Outer Ward, west battlements (3400, 760) | a switch out of reach; a turret's shot hits it | **shortcut:** a postern gate from the Outer Ward's west wall down to Gilded Heights west (3300, 1850), saved flag `shortcut_postern` |
| `necro_mudflat_bridge` | Necromancer (base Raise Squad) | Wharf, the mud flats' far edge (1600, 7900) | a bone pile forms a bridge to a sunken barge | **Core** in the barge |
| `necro_guest_wing_lever` | Necromancer (base Raise Squad) | Outer Ward, the Guest Wing yard (5000, 1300) | a bone pile holds a lever that lifts the old dungeon grate | gag: the one-star prisoner reviews the heroes ("Two stars. Brought no food.") |
| `flare_bakers_alley` | Gunslinger (Flare Round) | Baker's Row, a dark alley east of the market canal (8000, 5700) | the alley's brazier; dark until lit (locked) | **Core** at the alley's end |
| `flare_hedge_gate` | Gunslinger (Flare Round) | Gilded Heights, the hedge maze's Night Gate (6900, 3100) | two braziers, **night only**: the gate opens when both are lit at night, then stays open | **shortcut:** a path through the maze from the Servants' Ramp top to the Tax Arena forecourt, saved flag `shortcut_hedge_gate` |

- The Duelist's and Necromancer's base moves and the Engineer's base turret open their spots as soon as the hero joins (Hero Moves doc). `engineer_sluice` needs Power Coupling (a later master).
- Every spot joins `poi` and keeps the 400 px spacing from cluster members (layout test).

### 4.8 The quests

Each quest is one `QuestDef` (data), one `.dialogue` file with the three existing heroes' reactions (the later heroes' lines wait for their slices, locked), and the pure rule its mechanic needs. Story locations come from the Citadel Area Design doc. Only what the code needs is below; the Side Quests doc is the script.

**1. *Collateral*** (stamp). Edmund at his bakery, Baker's Row (4550, 5850), day.
- Stages: TALK Edmund (gives key item `edmunds_loaf`) → TALK the Matron in the Collateral Ward (reads the ledger) → TALK Ivy at her window (the coppers scene; **stamp** `collateral`; takes the loaf; Ivy leaves the Ward) → TALK Edmund (choice: tell / don't tell; **1 Core**).
- World: Ivy's window empty afterwards; Ivy at camp.

**2. *Pending Deceased*** (stamp). Pendleworth on the bench in the Hall of Windows, Bureau Terrace, both phases.
- **`StampChain`:** windows 1 to 6 with the requirement table (3: none; 4: 3; 6: 3; 2: 6 + 4; 5: 4; 1: 2 + 5). Interact a window: if its needs are on the card it stamps; otherwise "REJECTED", the card is shredded, the ticket number goes up by 1 (9,812 first) and the card is blank. No limit on retries.
- **Stamp Card HUD:** the second HUD exception (locked): six boxes in the bottom-right corner, only inside the Hall while stage 2 runs.
- Clues: six `Talkable` or readable props (poster, leaflet, plaque, Mrs. Higgle, the note, Pendleworth's memory).
- Stages: TALK Pendleworth → COUNT `windows_stamped` = 6 (window 1 only after 2 + 5) → TALK Pendleworth at Window 1 (the montage; **stamp** `pending_deceased`; **1 Core**). The display shows the final ticket number (saved).

**3. *Off With His Head (Allegedly)*** (stamp). Dimble at the scaffold, Garrison Steps (3400, 4400), day.
- Props (`HAVE_ALL`): the cabbage (guarded by C2 Kitchen Garden, Outer Ward), the jam (guarded by C3 Evidence Yard, Garrison Steps), the trapdoor key (in a **Clockwork Sentry**, a quest enemy on the Outer Ward's west battlements, (3300, 1050), only while stage 2 runs).
- **`ClipboardWatch`:** Crackwell looks down for 3.0, 2.5, 3.5, 2.8 s in turn and up for 1.6 s (`clip_down`, `clip_up`; a fixed cycle, no RNG). Four actions in order at four scaffold spots (trapdoor, Fennick, cabbage, jam), one Interact each. An action while she looks up: "Again, from the top." and the show resets to action 1. **Stage gag (proposed):** once per show, the Brute or the Vampire as active hero can press E on the stage to make her next look-up skip (the crowd looks away / weeps); the Gunslinger has no gag (none in the script).
- Stages: TALK Dimble → HAVE_ALL three props → COUNT `show_actions` = 4 (**stamp** `off_with_his_head`) → TALK Dimble (choice: Cabbage / Natural Causes / Paperwork, framed at the block; **1 Core**).

**4. *Kill #34*.** Nell at the barracks gate, Garrison Steps, night.
- **`MilitiaLog`:** "Zealot Militia" = every non-garlic Walker in Garrison Steps, Bureau Terrace, Gilded Heights and the Outer Ward (locked); they wear a scarf. The first one killed when the region kill count after the kill is **34 or more** is Tobin: the log saves that kill number and the credited hero (bleed kills credit the Vampire, Slice 3 rule). Unlock: Tobin exists. The quest's display name is "Kill #N".
- Stages: TALK Nell → TALK the roster (Barracks) → TALK the Infirmary orderly → TALK the Lost & Found helmet (dent per hero; the killer's line if active) → TALK the Quartermaster (**1 Core**, the pay envelope) → TALK Nell (choice: truth / lie).
- World: truth → Mara Ashe joins Garrison Steps patrol P1 Scaffold Square as one of its two Walkers, nameplate *M. ASHE* (same stats, counts like any Walker); Nell gone. Lie → Nell at the gate in both phases from then on; her pail is rusty once `bridge_citadel_lowered`.

**5. *Death and Taxes*.** The Reaper on the Grand Stair at the Gilded Heights landing (5600, 2650), day.
- **`PendingState`:** inside the quest's zone (the Impound Vault Yard and the top of the Tradesmen's Stair, rect 3200, 1200, 1400, 600) while stage 2 runs, an enemy at 0 HP slumps "Pending" for 4.0 s (`pending_time`), untargetable but knockable, then stands at 50% HP. It is finished for good if knocked within 32 px of a **coffin cart** (4 props in the yard) or across the yard's **ledge** line (the Outer Ward retaining wall, y 1800). Everywhere else, and outside stage 2, enemies die normally (locked).
- Stage 2 spawns its own **Pending Militia** squad (4 scarfed Walkers, quest enemies) in the yard; the counted C3 cluster is not needed.
- **AME-1** (resource `ame1_stats.tres`), arena inside the Impound Vault: section 4.9.
- Stages: TALK Reaper → CLEAR `pending_squad` → DEFEAT `ame1` → TALK Reaper (choice: scrap / intern; **1 Core**).

**6. *The Glorious Heritage Tour*.** Dossie on the Bureau Terrace landing (5900, 3700), day.
- **`TourRoute`:** 4 stops: Founders' Fountain (Bureau Terrace), the Hall of Smiles (Gilded interior), the Guest Wing (Outer Ward interior), the Tax Lord's First Coin (**proposed:** a glass case on the Outer Ward landing). Dossie walks at 120 px/s to the next stop and waits when the nearest player is more than 400 px away. At each stop: Interact the exhibit (the truth shows), then Interact the plaque (chalk).
- After each chalked plaque, 3 **Brass Shield-Guards** (Shielded base, quest enemies; twist: they always face Dossie's nearest player and walk only toward the plaque) come from the next street. Dossie is never hurt.
- Stages: TALK Dossie → COUNT `plaques_chalked` = 4 → TALK Dossie (choice: truth / lies; **1 Core**).

**7. *Light Tax*** (the Gunsmith's master quest). Gus at camp.
- Unlock: all 4 Gunsmith upgrades owned (`gs_ricochet_2`, `gs_ricochet_3`, `gs_heavy_rounds`, `gs_wide_volley`).
- Stages: TALK Gus → (night) TALK Old Hettie (flint), TALK the Chandler at Wick & Wax (casings), TALK the Customs Clerk in the Half-Sunk Customs House (the confiscated formula, for a signature on Form 9), as `HAVE_ALL` of key items `hettie_flint`, `brass_casings`, `confiscated_formula` → TALK Gus at his travelling bench on Baker's Row (night; he takes the three items and builds the prototype crate; needs the Gunslinger in the party, else "Bring the lad with my pistol.") → COUNT `lamps_lit` = 8 (**`LampRow`**: 8 lamp-posts along Baker's Row; 4 **Lamp Wardens**, Walker base, quest enemies, twist: they walk to the nearest lit lamp and snuff it in 1.5 s; one Garlic-Censer Monk; lamps stay lit once every Warden is down; choice: pay / burn the notice; gives key item `lamplighters_formula`; sets `bakers_row_lit`) → buy `gs_flare_round` from Gus (the quest ends; FLAG `upgrade_gs_flare_round`).
- World: Baker's Row lit at night from then on; Gus's night lantern.

**8. *En Garde, En Gaol*** (Duelist-locked). The Tax Arena interior, Gilded Heights.
- Three bouts (quest enemies), from section 4.9: **The Tithe Twins**, **Brother Pungent**, **Sir Brassbottom**.
- **`ApplauseMeter`** (0 to 100, `applause_tuning`): +8 for a ricochet chain of 3 or more, +10 for a kill by a charged Shockwave or a dash-strike, +5 for every 10 s without taking damage, +4 per kill; after 3 s without dealing damage it drains 4 per second. At 60 or more a rose falls within 200 px every 6 s (heals 10); below 25 a cabbage falls (harmless, loud splat). Full meter in any bout = the **Crowd route**: the pardon, remaining bouts skipped.
- Routes: Fight (win 3 bouts), Crowd (fill the meter), Duel (stand-in, section 4.5). Same reward.
- Stages: TALK Florian → (bouts or meter) FLAG `florian_pardoned` → TALK Florian (**1 Core**; Florian to camp).

**9. *The Skeleton in the Closet*** (Necromancer-locked). The wardrobe at Pompington Manor's back gate (3200, 2500), night.
- Routes: **Makeover** (`HAVE_ALL`: the wig from a footman, Interact to knock it off; the mask from the cloakroom; the cravat from the napping dowager; then walk Mortimer in), **Delivery** (Brute active: the Brute carries the wardrobe at 60% speed; footmen bounce off), **Dance** (stand-in). Mortimer follows at 120 px/s and waits like Dossie. Footmen never block for long (no fail state).
- Stages: TALK Mortimer → (any route) FLAG `mortimer_at_gala` → TALK Mortimer (the reunion; key item `dinner_bell`, the future Necromancer upgrade, applied when his kit exists; Mortimer to camp at night).

**10. *Overtime*** (Engineer-locked, after the boss). Pettibone on the Grand Stair.
- Stages: TALK Pettibone → TALK the hatch in the Great Tally Works (opens the **bell train** room) → COUNT `bell_repairs` = 3 (Drive Wheel, Escapement, Hammer Line: stand-in Interact each; touching a gear wakes the 3 **Clockwork Sentries** in the room) → TALK Pettibone (choice: Citadel chime / Kettle tune; **1 Core**).
- World: the bells take over the phase calls; Pettibone to his bench; the Engineer's bell hammer at camp.

**11. *Just One Small Favour*, Part 1** ("An Average Pebble"). Ambrose in the Baker's Row market (7000, 5900), day.
- **`PebbleShow`:** 4 pebbles lie in Baker's Row and the Wharf (pickups, key items `pebble_1` to `pebble_4`). Showing a pebble: he refuses the first three shown ("Far too ambitious."), then accepts the **first** one shown, whichever is held. He hands it back as a keepsake.
- Stages: TALK Ambrose → COUNT `pebbles_shown` = 4 → TALK Ambrose (keepsake only, no Core: locked, the Core is the chain's finale). Sets `ambrose_part1_done`; he leaves the Citadel and waits for the Briar.

**12. *Over Quota*** (cross-region). Horace appears at the next Campfire rest in the region where the first poop of the save dropped.
- New saved counter `poops_dropped` (save-wide); his invoice shows it.
- Auditions, each guarded by a short quest fight: **Woolsworth the Sheep** (3 quest Walkers, the Wharf's west warehouses); **the Clockwork Mule** (pried out of a Clockwork Sentry, Garrison Steps west yard); **(proposed)** the third candidate is **the Croquet Club's "mole"**, the Rich Digger in his top hat (Gilded Heights, its patrol P1): Horace: "Burying it? That's fraud." Clatter replaces him once Granny Marrow is at camp (later slice). All fail (script).
- Stages: TALK Horace → COUNT `auditions` = 3 → TALK Horace (the piglets; choice of sign; **1 Core** in a paper bag). Horace to camp.

### 4.9 Mini-bosses and quest enemies

**AME-1** (`ame1_stats.tres`; arena: the Impound Vault interior, about 24 × 16 tiles, doors lock as in Slice 3):

| Value | Default |
| --- | --- |
| HP | 420 |
| Speed | 70 px/s, chases the DUE holder |
| Scythe sweep | 150° arc, radius 90 px, telegraph 0.7 s, damage 20 |
| DUE tag (`DueTag`) | at the start AME-1 stamps DUE on the active hero. **Quick-swap:** the tag stays on the benched hero; AME-1 stands "re-filing" for 2.0 s, then stamps the new active hero. **Dash through a guard:** the tag moves to that guard |
| Guards | 2 Pending Militia (Walkers, quest enemies), a new one every 12 s while fewer than 2 |
| Reap | AME-1 kills a tagged guard in one sweep, then **files paperwork**: 3.0 s still, takes ×1.5 damage |
| Matchups | 1.00 both ways (boss rule) |

**Sir Brassbottom** (`brassbottom_stats.tres`; bout 3 of the arena):

| Value | Default |
| --- | --- |
| HP | 600 |
| Speed | 40 px/s; immune to normal knockback (Heavy rule) |
| Overhead chop | telegraph 1.0 s (a red line 140 px long ahead), damage 30; afterwards the blade is stuck in the sand for 1.5 s: takes ×1.5 damage |
| Cleave | 180° arc, radius 100 px, telegraph 0.8 s, damage 20 |
| Rhythm | chop, cleave, cleave, repeat |
| Stagger | the Brute's charged Shockwave staggers him for 1.5 s |
| Duel route | salutes before every attack (+0.6 s telegraph) |

**One-twist enemies (quest enemies, existing bases):**

| Enemy | Base | Twist |
| --- | --- | --- |
| Tithe Twins | 2 Shielded | chained at the waist (they stay within 48 px of each other) and always face the same way, the twin behind showing an open back |
| Brother Pungent | Garlic-Censer Monk | on a cart pushed by 2 acolyte Walkers in a 160 px circle; his cloud moves with the cart; the cart stops when both acolytes are down |
| Clockwork Sentry | Shielded | dormant at its station until a player touches a gear or prop within 200 px ("STATION. GUARDED."); never leashes from its station |
| Lamp Warden | Walker | walks to the nearest lit lamp and snuffs it in 1.5 s; attacks only players within 60 px |
| Brass Shield-Guard | Shielded | always faces the nearest player; walks toward the last chalked plaque |
| Pending Militia | Walker (scarf) | `PendingState` inside its zone (section 4.8, quest 5) |

### 4.10 Interiors

- **Story buildings** are filled by their quests (the Ward, the Hall of Windows, the Barracks, the Infirmary, Lost & Found, the Quartermaster's, the Castle Kitchens, the Impound Vault, the Guest Wing, the Hall of Smiles, the Tax Arena, Pompington Manor, the Great Tally Works' bell train).
- **One secret per gag shop (proposed):**

| District | Cache | Interactable gag | Night-only line |
| --- | --- | --- | --- |
| Wharf | The Leaky Ledger | Eel-Monger's Shack (the eel licence form) | The Bargee's Flophouse; Knot Exactly |
| Baker's Row | Previously Confiscated Hats; Madame Fortuna's Futures | Wick & Wax (a candle that charges a darkness tax); Teeth Pulled (the collateral tooth jar) | One Shoe Cobbler |
| Garrison Steps | Dents In & Out | The Recruiting Office (the asterisk is a door); The Laundry of Grievances (the complaint mangle) | The Mess Hall; Bunkhouse 7 |
| Bureau Terrace | The Ministry of Queues | The Office of Forms About Forms (the form dispenser); The Archive of Lost Applications (the PENDING drawer) | The Notary of Notaries; The Rubber Stamp |
| Gilded Heights | The Croquet Club | Parfumerie Exquise (*Eau de Sans-Ail*, a Vampire line); Smile Studio (the paint-a-smile mirror) | Lady Featherstone's Salon; The Wig Bracket |

That is 6 caches, 9 gags and 9 night lines. Every keeper also gains one after-boss line (section 4.4).

### 4.11 Tuning panel additions (F1)

New sliders: every value in sections 4.1, 4.6 and 4.9, `pending_time`, the clipboard cycle, the applause rates, Dossie's and Mortimer's follow speed. New buttons: **Set Day**, **Set Night**, **Recruit Duelist / Engineer / Necromancer (stand-in)**, **Pretend active** (cycles), **Give Lamplighter's Formula**, **Buy all Gunsmith upgrades**, **Open all caches**, **Beat the boss** (sets the flag and the Seal), **Start quest…** (a list of every Slice 4 quest), **Complete current stage**, **Tag Tobin now** (makes the next militia kill Tobin), **First poop**. The F2 overlay adds: the phase, receipts n/21, Tobin's kill number, the applause meter and the DUE holder while those run.

### 4.12 Save version 3

```json
{
  "version": 3,
  "time_phase": "day",
  "caches_opened": [],
  "poops_dropped": 0,
  "regions": { "citadel": { "tobin_kill": 0, "tobin_hero": "" } },
  "flags": { "...": true }
}
```

(Only new or changed keys are shown; every Slice 3 key stays. Choices, hero spots, lit braziers, shortcuts and world changes are flags: `choice_<quest>_<option>`, `spot_<spot_id>`, `bakers_row_lit`, `shortcut_postern`, `shortcut_hedge_gate`, `over_quota_due_<region>`, and so on. The Lost Receipts count derives from `caches_opened`.)

- **`counters`** (new, `StringName` → int): `pending_ticket`, `lamps_lit`, `pebbles_shown` and every other `COUNT` objective's counter.
- **Migration v2 → v3 (locked):** a kept appointment stays kept. On an unfinished slip, stand-in stamps are swapped for their quest's stamp (`notary_bakers_row` → `collateral`, Crumb; `notary_bureau_terrace` → `pending_deceased`, Quill; `notary_gilded_heights` → `off_with_his_head`, Gilt). The three notary quests are dropped from `quests`. **(proposed)** `time_phase` = day, no caches opened; `poops_dropped` = 1 if `first_poop_seen`, else 0; if `first_poop_seen` and *Over Quota* has not started, `over_quota_due_citadel` is set (Horace waits at the next Citadel rest). Tobin is untagged; the next militia kill at or past 34 tags him.
- **v1 → v3** runs v1 → v2 → v3. A version 4 file is refused (existing rule).
- A quest whose stamp source is already on the slip still runs in full and pays its Core; `StampBook` never stamps a source twice.

## 5. Test strategy

Same as Slices 1 to 3. Additions:

- **Pure rules first:** every class in section 3 rule 1 has unit tests that walk every branch (for example every order of the six windows; every clipboard timing edge at ±1 tick; every DUE handover).
- **Quest tests** drive each `QuestDef` through every stage and every route and choice, and assert: the reward is paid once, by `QuestRules`; a stamp quest stamps only while the slip has fewer than 3; a choice changes no reward; quit and continue at each stage restores it.
- **The Lab** gets a night corner (a dark zone with a brazier and a lamp row), a cache of each kind, one hero spot of each kind, and stand-ins of every quest enemy (F1 spawn buttons), so system chunks (1 to 5) never depend on the Citadel layout.
- **Layout tests** extend Slice 3's: caches and hero spots are `poi`, 400 px from every cluster member, inside their district rect; no Slice 4 prop breaks the one-reason-per-screen rule or the patrol-stair rule; the 91 counted enemies are unchanged.
- **Search tests:** no `.dialogue` file pays a reward (Slice 3); no `temporary_stand_in` node survives chunk 8; every `hero_standin` node is listed; the stand-in flags are set only by the F1 panel; no quest script reads `standin_` flags except through `QuestGate`.
- **Integration tests** (chunk 19): main path, 100%, persistence, migration, 2P.

## 6. Implementation chunks

Do them in order; do not start a chunk while the suite is red. Systems first (chunks 0 to 5, in the Lab), then one chunk per quest, the three stamp quests first (locked build order).

### Chunk 0: Branch, resources, save version 3

- Branch `slice4` from `main` at the `slice3-citadel` commit (gate 1). Add resource scripts and `.tres` defaults: `day_night_tuning`, `flare_tuning`, `quest_minigame_tuning` (pending time, clipboard cycle, applause rates, follow speeds), `ame1_stats`, `brassbottom_stats`, `CacheDef` + `cache_catalog` (the 24 rows of section 4.2), `HeroSpotDef` + `hero_spot_catalog` (the 8 rows of section 4.7), `CampResidentDef` + `camp_residents` (section 4.3). `QuestDef.start_conditions` and the two new objective types (data only; `QuestRules` learns them in chunk 3). `UpgradeDef` gains `requires_items`; the catalog gains `gs_flare_round` (3 Cores, requires all 4 Gunsmith upgrades and `lamplighters_formula`). `SaveData` version 3 with `time_phase`, `caches_opened`, `poops_dropped`, `counters` and the region Tobin fields; migration v2 → v3 and v1 → v3 (section 4.12). `StampBook` source aliases (section 2).
- **Tests:** `Tuning` loads every new default; the cache catalog has 24 unique ids, 21 receipts (14 day, 7 night) and 3 Cores, and each of its 16 reserved-spot ids exists as a `CacheSpot` in `citadel.tscn` (the 8 new ones are placed in chunk 17); the hero spot catalog has 8 unique ids, 2 per hero or move as in section 4.7; `gs_flare_round` is not buyable without all 4 upgrades or without the formula, and is with both; a Slice 3 end-of-slice fixture save (v2) loads as v3 with the notary stamps swapped, the notary quests dropped, phase day, no caches, `poops_dropped` and `over_quota_due_citadel` as section 4.12 says, and everything else equal; a v2 save with `appointment_kept` keeps it; the Slice 2 fixture (v1) loads as v3; a v3 round-trip keeps every new key; a notary stamp and its quest stamp count once.
- **Acceptance:** suite green; Slice 1 to 3 tests untouched and green, except those that assert `VERSION == 2`, which are updated to 3, not weakened.

### Chunk 1: Day and night

- `DayPhase` (pure), the Rest menu's "Wake at" choice, `PhaseOnly`, the night tint and hero lights, `DarkZone`, night caches shut by day, `DialogueContext.phase()`. Lab: a night corner.
- **Tests:** Rest offers the current phase first and switches when asked; nothing else changes the phase (carriage, shortcut, wipe, scene change, quit and continue); `PhaseOnly` nodes show and hide on change without a scene reload; clusters and patrols are identical in both phases (same members, same positions); 2P share the phase.
- **Acceptance:** suite green; manual: rest at the Lab Campfire, pick Night, see the tint and your light, rest again for Day.

### Chunk 2: Caches and the Lost Receipts

- `CacheRules`, `ReceiptSet`, `CacheSpot` contents and opening, the Ledger's Receipts page, the world stamp, the Refund resident (spawned only; chunk 4 wires camp).
- **Tests:** a cache opens once and stays open across quit and continue; a night cache cannot be opened by day; a Core cache pays exactly 1 Core; the Ledger counts per district; 21 receipts set `receipts_complete` once.
- **Acceptance:** suite green; manual: open both Lab caches, by day and by night.

### Chunk 3: Quest system additions and stand-ins

- `QuestGate` and `start_conditions`; `HAVE_ALL` and `COUNT`; `counters`; choice flags; "not now" titles; guarded props (section 2); quest enemies (section 2); the F1 stand-in buttons and **Pretend active**; the `hero_standin` tag.
- **Tests:** a quest with unmet conditions does not start and its giver plays "not now"; each condition kind (flag, hero, stand-in, upgrades, boss, phase); `HAVE_ALL` in every order; `COUNT` exactly at the target; a guarded prop is locked until its cluster is cleared and free if it already is; a quest enemy adds nothing to the kill count, the loot curve or `MilitiaLog`; Pretend active changes dialogue and route checks, not the body, the party or the save.
- **Acceptance:** suite green; manual: the Lab Clerk gets a second errand that needs a stand-in hero.

### Chunk 4: Camp and the city after the boss

- `ResidentRules`, camp residents (section 4.3), Pettibone and his phase calls, after-boss conditions in the existing dialogue files, the Whipple reveal, Florian's closed stall.
- **Tests:** each resident appears exactly when its condition and phase hold; Pettibone appears only after the boss, calls each phase change once, and moves to his bench after *Overtime*'s flag; every citizen, keeper and story NPC has an after-boss line that only shows after the boss (dialogue run per hero); the reveal plays once.
- **Acceptance:** suite green; manual: F1 *Beat the boss*, walk the stair, rest for Night, hear "NIGHT!".

### Chunk 5: The Flare Round and hero spots

- `FlareRules`; the hold-E split (section 2); the flare, scare, cloud burn and light; `Flammable`; Gus's shelf with the formula; `HeroSpot` and `HeroSpotRules` with stand-in openings. Lab: a lamp row, a brazier alley, a Monk, one spot per hero.
- **Tests:** before purchase, E still fires Fan Volley on press; after purchase, a 0.49 s hold fires Fan Volley on release and a 0.5 s hold fires the flare; shared cooldown; the burst damages, scares (no attack for 1.5 s, wind-ups cancelled; bosses and mini-bosses unaffected), puts a cloud out for 6 s and lights lamps within 120 px; the Vampire inside a burnt cloud takes normal damage; a spot opens only with its hero (recruited or stand-in) and move; each reward pays once.
- **Acceptance:** suite green; manual: F1 formula and upgrades, buy the Flare Round, light the Lab alley, burn a Monk's cloud with the Vampire as partner.

### Chunk 6: *Collateral* (stamp 1)

- Edmund, the Ward and its ledger, the Matron, Ivy, both endings; quest data and dialogue.
- **Tests:** every stage; the stamp at Ivy's scene only while the slip has room; the Core at the return; both choices pay the same; Ivy at camp after; quit and continue at each stage.
- **Acceptance:** suite green; manual: the whole quest with each starter active once.

### Chunk 7: *Pending Deceased* (stamp 2)

- `StampChain`, the six windows and clues, the Stamp Card HUD, the shredder, the ticket counter, the montage, the final display.
- **Tests:** every valid order succeeds; every too-early window rejects and resets; the ticket number goes up once per rejection and is saved; the card shows only inside the Hall during stage 2; the stamp and Core once.
- **Acceptance:** suite green; manual: one flawless run ("NOW SERVING: 9,812"), one with two rejections.

### Chunk 8: *Off With His Head (Allegedly)* (stamp 3) and the notaries' removal

- Dimble, the props and guarded pickups, the Clockwork Sentry, `ClipboardWatch`, the show, the stage gags, the certificate. **Remove the three stand-in notaries** and their quests; the Slice 3 main-path test now stamps through the three quests.
- **Tests:** the props in any order; each prop's guard rule; an action while she looks up resets the show; the gag skips one look-up once per show; the stamp and Core once; the `temporary_stand_in` search test now finds none.
- **Acceptance:** suite green (including the updated Slice 3 main path); manual: the show, caught once.

### Chunk 9: *Kill #34*

- `MilitiaLog`, the militia scarf, Nell at night, the three Garrison interiors' clues, the helmet per hero, the envelope, both endings and their world changes.
- **Tests:** Tobin is the first militia kill at or past 34 (not a garlic Walker, not a quest enemy, not outside tiers 3 to 6); the title shows his number; the killer hero (bleed credit) is saved; truth puts Mara Ashe in patrol P1 and keeps 91 counted enemies; lie keeps Nell in both phases.
- **Acceptance:** suite green; manual: F1 *Tag Tobin now*, kill a militia Walker, play it through.

### Chunk 10: *Death and Taxes*

- The Reaper, `PendingState` and its zone, coffin carts and the ledge, the Pending Militia, AME-1 and `DueTag`, both endings.
- **Tests:** pending only inside the zone during stage 2 (the siege and every other fight unchanged); a pending enemy stands at 50% after 4 s; cart and ledge finish it; every DUE handover rule; a reap opens the 3 s window; AME-1's wipe resets like the boss.
- **Acceptance:** suite green; manual: the fight, passing the tag once each way.

### Chunk 11: *The Glorious Heritage Tour*

- Dossie, `TourRoute`, the four stops, the Brass Shield-Guards, both endings (the Atrocities Walk at the gate).
- **Tests:** she waits beyond 400 px and resumes; plaques need the exhibit first; one ambush per chalked plaque; she is never hurt; both endings place her correctly.
- **Acceptance:** suite green.

### Chunk 12: *Light Tax*

- The unlock, the night investigation, Gus's bench, `LampRow`, the Lamp Wardens, prototype flares, the notice choice, the formula, the purchase ending the quest, Baker's Row lit.
- **Tests:** the quest cannot start before 4 upgrades; prototype flares only on Baker's Row in stages 3 and 4, never run out, and vanish after; Wardens snuff lit lamps; lamps stay lit when every Warden is down; the quest ends only on purchase; Baker's Row's tint after; the alley spot still dark.
- **Acceptance:** suite green; manual: the whole quest, then light the alley.

### Chunk 13: *En Garde, En Gaol* (Duelist-locked)

- The arena, Florian, Herald Trumpington, the three bouts and their enemies, Sir Brassbottom, `ApplauseMeter`, roses and cabbages, the three routes (Duel as stand-in), the pardon.
- **Tests:** locked without the Duelist (stand-in opens it); every applause rule; a full meter ends the quest in any bout; the three routes pay the same; Brassbottom's numbers and salute.
- **Acceptance:** suite green; manual: one fight route, one crowd route.

### Chunk 14: *The Skeleton in the Closet* (Necromancer-locked)

- The wardrobe, the Gala at night, the footmen, the Makeover and Delivery routes, the Dance stand-in, the reunion, the Dinner Bell.
- **Tests:** locked without the Necromancer; Gala only at night; both real routes and the stand-in end the same; the Delivery route only with the Brute active.
- **Acceptance:** suite green.

### Chunk 15: *Overtime* (Engineer-locked)

- The hatch, the bell train room, the stand-in repairs, the Clockwork Sentries, the chime choice, the bells taking over.
- **Tests:** locked until the Engineer and the boss; Sentries wake only on a gear touch; the three repairs in any order; the bells replace Pettibone's calls.
- **Acceptance:** suite green.

### Chunk 16: *Just One Small Favour* Part 1 and *Over Quota*

- Ambrose and `PebbleShow`; `poops_dropped`, Horace's arrival rule, the invoice, the three auditions, the piglets, the sign, the wallow.
- **Tests:** Ambrose accepts the first pebble shown after three refusals, whichever order; he leaves after; Horace waits at the next rest in the first poop's region (also for a migrated save); the invoice number equals `poops_dropped`; each audition fight once.
- **Acceptance:** suite green.

### Chunk 17: Citadel placement pass

- Place the 8 new caches, the 8 hero spots, the dark alley, the hedge gate, the coffin carts, the lamp row and every quest NPC in `citadel.tscn` at the positions above; night citizens; Pettibone's walk.
- **Tests (layout):** section 5's layout list; every cache and spot is reachable on foot with the starters (the Keep's after `appointment_kept`) except the later-hero spots, which need their stand-in.
- **Acceptance:** suite green; manual: one walk of the city by day and by night.

### Chunk 18: Interiors and after-boss pass

- The 24 secrets (section 4.10), the story buildings' quest sets, every after-boss line.
- **Tests:** every interior loads and exits; every keeper's dialogue runs to its end for every active hero, by day and by night, before and after the boss; each secret works once.
- **Acceptance:** suite green.

### Chunk 19: Slice 4 acceptance

- **Main-path integration test:** New Game → the three stamp quests → the clerk → the boss → the bridge; with the starters, and with the Vampire freed first. Scripted input.
- **100% integration test:** every open quest, every cache, both Flare spots and the Flare Round; then the stand-in heroes, the three locked quests and the six spots; the Refund plays.
- **Persistence test:** quit and continue at every quest stage of the main path ends in the identical state.
- **Migration test:** the Slice 3 end-of-slice save continues into Slice 4 (stamps swapped, everything kept).
- **2P-readiness:** two rigs share the phase, caches, quests and choices; the Stamp Card and Applause Meter show only on the rig inside the area; search tests extended to `src/quests/citadel/`, `src/camp/`, `src/minibosses/`.
- Fill in the checklist and the measurement below; tag `slice4-citadel-content`.

**Playtest checklist (yes/no plus one line of tuning changed):**

1. Slice 3 items 1 to 12 (waived there, answered here).
2. Do the three stamp quests feel like the way into the Tax Office, not a toll?
3. Does choosing Day or Night at a Campfire feel like a choice, and is night readable?
4. Do the receipts make you look around without feeling like a checklist?
5. Is the Flare Round worth its 3 Cores, and does hold E feel distinct from tap E? (If taps feel late, drop `flare_hold` to 0.4 s before anything else.)
6. Do *Kill #34* and *Collateral* land as quiet beats in a comic city?
7. Is AME-1's DUE tag clear without being told twice? Is Brassbottom fair?
8. Does the Applause Meter reward style rather than grinding? (If the crowd route is too fast, halve the kill bonus first.)
9. Does camp feel like it fills with the people you helped?
10. After the boss, does the city feel changed?

**Timing measurement:** a first-time main path (target **60 to 90 minutes**), each side quest (target **15 to 25 minutes**), a fast run (target **15 to 20 minutes**), and the total to 100% (target **4 to 5 hours**).

## 7. Rules for the implementing thread

Slice 1 section 7 applies unchanged: chunk by chunk, tests and code together, never silently change a rule (stop, state the conflict, propose a fix, wait), keep placeholder art trivial, update the status table after each chunk. Approved changes go in the Changes log below.

**Chunk status**

| Chunk | Status |
| --- | --- |
| 0 Branch, resources, save version 3 | **Done** (branch `slice4`, merged into `main`; 64 new tests; `tools/test.sh dev` 2207 green, `input` 29 green, `slow` 140 green (one red test was my own key-by-key rewrite in `slice3_acceptance_test` using the wrong assert type; fixed, and its file re-run green); 19 of 19 targeted mutations caught. No game behaviour changes yet, so the manual check in a window is short: Continue a Slice 3 save, open the Campfire Ledger's Errands page: the slip shows the same number of stamps; visit Gus at camp: still four rows, no Flare Round. Eight choices are flagged for veto in the chunk 0 notes) |
| 1 Day and night | **Done** (40 new tests: `day_phase_test` 17, `day_night_test` 23; `tools/test.sh dev`, `input` and `slow` green. Manual check in a window: F1 *Go to Lab*, rest at the Lab Campfire, pick **Night**: the Lab darkens and blue-shifts, a soft light follows the hero, the Watchman appears in the south-west night corner and the Porter goes; the dark alley there is near-black day and night; rest again and pick **Day**. Ten choices are flagged for veto in the chunk 1 notes) |
| 2 Caches and the Lost Receipts | **Done** (branch `slice4-chunk2`, merged into `main` 14 Dec 2026; 30 new tests: `cache_rules_test` 15, `caches_test` 15; `tools/test.sh dev` 2277 green, `input` 29 green, `slow` 140 green; 6 of 6 targeted mutations caught. Manual check in a window: F1 *Go to Lab*, walk to the night corner (south-west), Interact on the box by the porter: "PRACTICE RECEIPT" and the box stays open; the box by the dark alley is shuttered with a cat on it; rest at the Lab Campfire for **Night**, Interact on it: "+1 CORE" and the wallet flashes; Campfire, Ledger, **Receipts**: "Lost Receipts: 0 / 21" and seven districts; F1 *Open all caches*: the page reads 21 / 21. Nine choices are flagged for veto in the chunk 2 notes) |
| 3 Quest system additions and stand-ins | **Done** (branch `slice4-chunk3`, merged into `main` 14 Dec 2026; 67 new tests: `quest_gate_test` 15, `quest_rules_slice4_test` 23, `prop_rules_test` 8, `hero_standin_search_test` 5, `quest_gate_play_test` 16; `tools/test.sh dev` 2344 green (only `dev` was run for this chunk, at the user's request; `input` and `slow` not run); 8 of 8 targeted mutations caught. Manual check in a window: F1 *Go to Lab*, finish the Lab kettle errand, talk to the Lab Clerk: "Come back with one" (not now); F1 *Recruit Duelist (stand-in)*, talk to him again: he asks for a stance; the Fencing Dummy just east of him wobbles for the real hero; F1 *Pretend active* until it reads duelist, talk to the dummy: it salutes; back to the Clerk: +1 Core. Ten choices are flagged for veto in the chunk 3 notes) |
| 4 Camp and the city after the boss | **Done** (branch `slice4-chunk4`, merged into `main` 16 Dec 2026; 54 new tests: `resident_rules_test` 24, `camp_residents_test` 14, `after_boss_test` 16; `tools/test.sh all` green with chunk 5; 11 of 11 targeted mutations caught. Manual check in a window: F1 *Beat the boss*, walk the Grand Stair between the Garrison and Gilded landings: Pettibone walks it; rest at the Garrison Campfire for **Night** with him in view: "NIGHT!"; talk to a citizen and a keeper: an after-boss line first; *Beat the boss* also gave the Seal, so take it to the Bridge-Keeper: seven Whipples wave in a row beside him while the bridge lowers. At camp, F1 *Open all caches*: the refund clerk walks in to the new notice post. Thirteen choices are flagged for veto in the chunk 4 notes, plus a note on a flaky Slice 3 test) |
| 5 The Flare Round and hero spots | **Done** (branch `slice4-chunk5`, merged into `main` 16 Dec 2026; 45 new tests: `flare_rules_test` 8, `hero_spot_rules_test` 6, `flare_round_test` 19, `flare_lab_test` 12; `tools/test.sh all` green; 17 targeted mutations caught, two of them only after their tests were tightened (the ignite radius and the cloud-burn time read from tuning). Manual check in a window: F1 *Buy all Gunsmith upgrades*, *Give Lamplighter's Formula*, *+1 Core* three times; at camp Gus lists the Flare Round: buy it. F1 *Go to Lab*, swap to the Gunslinger, walk to the night corner (south-west), hold E half a second and release toward the dark alley: the flare bursts, the brazier lights and the alley brightens; Interact on the plaque at its end: +1 CORE. F1 *Spawn Garlic Group*, F1 *Recruit Vampire*, put him in the party as partner, flare the Monk: its cloud vanishes for 6 s. Eleven choices are flagged for veto in the chunk 5 notes) |
| 6 *Collateral* | **Done** (branch `slice4-chunk6`, merged into `main` 16 Dec 2026; 31 new tests: `collateral_quest_test` 10, `collateral_dialogue_test` 13, `collateral_test` 4, `collateral_slow_test` 3, `after_boss_test` +1 (and 8 story rows); `tools/test.sh all` 2643 run, the only 3 red were the planned updates below, and those files re-run green (32 of 32); 13 of 13 targeted mutations caught. Manual check in a window: by day, walk to Edmund outside his bakery on Baker's Row (4550, 5850) and take the loaf; up the row, the Collateral Ward: talk to the Matron (she reads the ledger; the lectern now shows the entry), then Ivy at the intake window: PAID, the slip gets its stamp, and when the talk ends she walks out of the front door; leave and come back: her window is empty, stamp and loaf on the desk. Back to Edmund by day: choose *Tell him* or *Don't tell him*, +1 Core either way. Camp: Ivy by the fire. Do it once with each starter active (Brute, Gunslinger, then the Vampire). Eleven choices are flagged for veto in the chunk 6 notes) |
| 7 *Pending Deceased* | **Done** (branch `slice4-chunk7`, merged into `main` 16 Dec 2026; 41 new tests: `stamp_chain_test` 8, `pending_deceased_quest_test` 10, `pending_deceased_test` 8, `pending_deceased_dialogue_test` 10, `pending_deceased_slow_test` 3, `after_boss_test` +1 (and 4 story rows), `quest_rules_slice4_test` +1; `tools/test.sh all` 2682 run, the only red file was `citadel_interiors_slow_test` (its dialogue walker did not follow a choice; fixed, see (k)) and it re-ran green (4 of 4); 10 of 10 targeted mutations caught. Manual check in a window: walk up to the Bureau Terrace and enter the Hall of Windows (the display reads NOW SERVING: 1). Talk to Pendleworth on the west bench: ticket #9,812, and a Stamp Card appears bottom right. **Flawless run:** hand the card in at windows 3, 4, 6, 2, 5, 1 ("Hand in card" prompt): a green stamp each, a box on the card; at Window 1 "NOBODY THERE", the card goes and Pendleworth walks to Window 1; talk to him: the reveal, the slip stamp, +1 Core; the ghosts fade one by one (THUNK) and the display rolls to NOW SERVING: 9,812; he and Mrs. Higgle fade. **Two rejections** (a new game): try Window 1 first, then Window 4: REJECTED twice, the shredder chews, Pendleworth's bubble stays cheerful and the card reads Ticket #9,814; finish the run: NOW SERVING: 9,814. Leave and come back: the hall is empty and the display keeps the number. Eleven choices are flagged for veto in the chunk 7 notes) |
| 8 *Off With His Head* and the notaries' removal | **Done** (branch `slice4-chunk8`, merged into `main` 17 Dec 2026; 60 new tests: `clipboard_watch_test` 16, `off_with_his_head_quest_test` 13, `clipboard_tuning_test` 4, `off_with_his_head_dialogue_test` 7, `off_with_his_head_test` 18, `after_boss_test` +1, `pending_deceased_slow_test` +1 (a chunk 7 fix, see (o)); the notaries' own tests went with them or were rewritten, see (n) (6 fewer cases); `tools/test.sh all` 2738 green in 46.5 min on the 2-core cloud machine (the Slice 3 main path now takes 6.5 to 9 min a run, three runs: starters 9.2 min of play, with the Vampire 12.0, quitting and continuing 9.0; no wipe); 12 of 13 targeted mutations caught, the 13th equivalent (dropping the write-back of a float-array slider entry changes nothing: Godot shares the array `get` returns). Manual check in a window, by day: talk to Dimble beside the scaffold on Garrison Steps (3250, 4440). Down the street, clear the Evidence Yard and pick up the Jam (GUARDED before, GOT IT after). Up in the Outer Ward, clear the Kitchen Garden (east) and pick up the Cabbage; walk to the west battlements (3300, 1050): the Clockwork Sentry wakes as you come close ("STATION. GUARDED."), beat it: TRAPDOOR KEY. Back at the scaffold Crackwell is on her balcony, "writing..." or "WATCHING": Interact Open trapdoor, Drop Fennick, Swap in cabbage, Splash jam while she writes; do one while she is WATCHING: AGAIN, FROM THE TOP, and the show starts over. With the Brute active, press E on the stage: THE CROWD LOOKS AWAY, and her next look-up is skipped. The fourth: QUOTA MET, the slip's stamp, Dimble flat on the boards; talk to him, pick a cause: +1 Core and the frame over the block. The choices are flagged for veto in the chunk 8 notes, (a) to (p)) |
| 9 *Kill #34* | **Done** (branch `slice4-chunk9`, merged into `main` 17 Dec 2026; 51 new tests: `militia_log_test` 11, `kill_34_quest_test` 14, `kill_34_dialogue_test` 13, `kill_34_test` 13; `tools/test.sh dev` 1964 green (only `dev` was run for this chunk, at the user's request; `input` and `slow` not run, so `after_boss_test`'s four new rows and `citadel_interiors_slow_test`'s walk of the four new Garrison clues are untested); 10 of 10 targeted code mutations caught. Manual check in a window: rest at the Garrison Campfire for **Night**; Nell waits 140 px west of the Barracks door with her lunch pail ("My da's on patrol"). F1 *Tag Tobin now*, then kill a scarfed Walker (Scaffold Square's patrol, say; garlic Walkers wear no scarf); F2 reads "Tobin: kill #N". Talk to Nell: the quest starts, the Errands page calls it "Kill #N". The Barracks roster ("Status: pending"), the Infirmary orderly, the Lost & Found shelf (the tag shows the real number, the dent is the killer's, and that hero's line if active), the Quartermaster (+1 Core). Back to Nell at night: *Tell the truth* and she walks home; rest and a Scaffold Square Walker reads M. ASHE. Or, on a second save, *Lie*: rest for Day and she is still at the gate. Ten choices are flagged for veto in the chunk 9 notes) |
| 10 *Death and Taxes* | **Done** (branch `slice4-chunk10`; 74 new tests: `pending_state_test` 8, `due_tag_test` 11, `death_and_taxes_quest_test` 11, `death_and_taxes_test` 18, `ame1_test` 19, `death_and_taxes_dialogue_test` 7; `after_boss_test` +1 row; `tools/test.sh dev` 2038 green in 75 s (only `dev` was run for this chunk, at the user's request; `input` and `slow` not run, so `after_boss_test`'s new Reaper row is untested); 16 of 16 targeted mutations caught. Manual check in a window, by day: talk to the Reaper on the Grand Stair just west of the Gilded Heights landing (5600, 2650). Up the Tradesmen's Stair into the Outer Ward: the Impound Vault Yard reads "NOBODY DIES (by order)" with the ledge line along the retaining wall, four coffin carts, and four Pending Militia in red scarves east of the C3 cluster. Beat one: "Ow. Ow. I'm pending.", it lies slumped (shots pass it by) and stands at half HP after 4 s; punch or shoot it into a cart (BOXED) or against the ledge (OVER THE EDGE). All four: ERRAND NOTED. Into the Impound Vault (now 24 x 16 tiles): walk up and the doors bar, the AME-1 bar shows, two guards come in and DUE hangs over your hero. Quick-swap: RE-FILING, it stands 2 s, then DUE on the new hero. Dash through a guard: DUE over the guard, AME-1 reaps it (FILING PAPERWORK) and stands 3 s taking x1.5. Beat it: CASE CLOSED, the scythe rack empty, the Errands page lists Reapers Scythe. F2 reads "DUE: P1 brute" (and so on) during the fight. Back to the Reaper by day: the swing, *Scrap it* or *Take it on as an intern*, +1 Core; with the intern, AME-1 follows his box across camp by day. Sixteen choices are flagged for veto in the chunk 10 notes) |
| 11 *The Glorious Heritage Tour* | **Done** (branch `slice4-chunk11`, merged into `main` 17 Dec 2026; 54 new tests: `tour_route_test` 9, `heritage_tour_quest_test` 14, `heritage_tour_dialogue_test` 9, `heritage_tour_test` 18, `heritage_tour_slow_test` 4; `after_boss_test` +1 row; `tools/test.sh all` 2914 run in 60 min on the 2-core cloud machine, the only 2 red were `citadel_interiors_slow_test`'s stale count (see (p)) and `core_purity_test` (the word "Node" in a `TourRoute` comment), both fixed and their files re-run green (7 of 7); 13 of 13 targeted mutations caught. Manual check in a window, by day: Dossie, a brass automaton with a flag, stands on the Bureau Terrace landing (5900, 3700); talk to her and she sets off for Founders' Fountain (walk 450 px away and she stops with a "?", come back and she goes on). At the fountain's east side: Read the plaque first (EXHIBIT FIRST), Inspect the coin slot (MANDATORY GRATITUDE - 2 COPPERS), Chalk the plaque: CORRECTED, VANDALS! and three brass Shielded come from the north-east, walking for the plaque with their shields always on you. She walks up the Grand Stair to the Hall of Smiles' door in Gilded Heights; inside, her twin by a portrait: inspect, chalk, guards come in at the door, she walks out. Out again, she heads for the Guest Wing (Outer Ward): the same. Then the glass case on the Outer Ward landing: the fourth plaque, and talk to her: the freeze, *Keep the truth* or *Restore the lies*, +1 Core. Truth: she stands west of the camp gate (5560, 7860) with a crowd of three; lies: back at her post, winking, the plaques scrubbed clean. Sixteen choices are flagged for veto in the chunk 11 notes) |
| 12 *Light Tax* | **Done** (branch `slice4-chunk12`, merged into `main` 17 Dec 2026; 51 new tests: `lamp_row_test` 7, `light_tax_quest_test` 14, `light_tax_dialogue_test` 8, `light_tax_test` 19, `light_tax_slow_test` 3; `after_boss_test` +3 rows; `tools/test.sh all` 2968 green in 52 min on the 2-core cloud machine (a first run aborted when the engine crashed in `slice3_lab_acceptance_test` after its sped-up bot lost the boss fight; that test passes alone and passed on the re-run: it is load-sensitive, noted for chunk 19 beside chunk 4's (n)); 15 of 15 targeted mutations caught. Manual check in a window: F1 *Buy all Gunsmith upgrades*; at camp Gus leans out beside his stall: talk to him (the offer). Rest for **Night** and go to Baker's Row: the street is dark and every lamp-post wears a red LIGHT TAX UNPAID seal; Old Hettie sits on her doorstep (1640, 5520): her flint. Wick & Wax: the Chandler's casings and his receipt tax. The Half-Sunk Customs House on the Wharf: the Clerk's formula (Form 9). Gus's bench (2600, 5960): with only the Brute in the party, "Bring the lad with my pistol."; with the Gunslinger, the crate. As the Gunslinger, hold E half a second and release at a lamp: a prototype flare lights it; four Lamp Wardens with brass snuffers walk to lit lamps and put them out after 1.5 s; a Monk shuffles in (flare it: the cloud goes). Light all eight: BAKER'S ROW IS LIT, the street comes out. Read the notice on the last lamp: *Settle it* or *Burn it*. Back at camp, talk to Gus (the shelf line) and his shop opens: buy the Flare Round (3 Cores). Back on Baker's Row at night it stays lit; the alley east of the market canal (8000, 5700) is still dark: flare its brazier and Interact at its end: +1 CORE. The choices are flagged for veto in the chunk 12 notes, (a) to (o)) |
| 13 *En Garde, En Gaol* | Not started |
| 14 *The Skeleton in the Closet* | Not started |
| 15 *Overtime* | Not started |
| 16 *Just One Small Favour* Part 1 and *Over Quota* | Not started |
| 17 Citadel placement pass | Not started |
| 18 Interiors and after-boss pass | Not started |
| 19 Slice 4 acceptance | Not started |

**Changes log**

*Chunk 12 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`LampRow`** (pure, `src/core/`): the 8 lamps as a bit mask; a lamp lights once; **a snuff needs a Warden standing** (`stays_lit` once none is), so "the lamps stay lit once every Warden is down" is a rule, not just an absence of snuffers; the row is lit when all 8 burn at once; a Warden makes for the **nearest lit lamp** (a tie goes to the lower index); a snuff is done at `warden_snuff_time` (1.5 s, 90 ticks of 1/60 s, 0.0001 s drift allowed).*
- *(b) **`LightTax`** (`src/quests/citadel/light_tax.gd`, pure): ids, stage indices, the Citadel positions and the entry points `light(rules, lamp)` / `snuff(rules, lamp, wardens_left)`. **Saved state:** the stage's COUNT `lamps_lit` and beside it `lamp_row_mask` (which lamps). **Not saved:** the Wardens and the Monk (quest enemies; a scene loaded mid-stage brings all of them back) and a Warden's snuff in progress.*
- *(c) **The prototype stages.** Section 4.6's "stages 3 and 4" are read in the plan's own 1-based numbering: the bench stage and the lamps stage (indices 2 and 3). So a prototype can be fired on the row while you walk to the bench, before Gus has built the crate; nothing depends on it (no lamp lights before the lamps stage). "Baker's Row" is the district rect (640, 5400, 10240, 900). If the prototypes should start only once the crate is built, `LightTax.prototype_runs` drops one condition.*
- *(d) **The prototypes in the kit:** while a prototype zone arms the Gunslinger where he stands (`BakersRowLamps.arms`, group `prototype_flare_zones`), E is split as if the Flare Round were owned; a hold of 0.5 s fires a flare with the same numbers on its **own** `prototype_cooldown` (1.0 s, `GunslingerKit.prototype_cd`), never touching the shared signature cooldown; a tap still fires Fan Volley on its 7 s cooldown. Unlimited. Off the row, before the bench or once the lamps are done, E is back to the press (or, owned, the real Flare Round).*
- *(e) **The three pieces are handed over by night only, the Customs Clerk's too** (section 4.8's "(night)" covers all three talks; section 4.1 lists the Clerk in both phases, so by day he says only his own lines). Each piece goes to the save when its talk ends (a COLLECT, saved) with a green stamp naming it. Old Hettie (new `OldHettie`, night `PhaseOnly`) does it herself. **The Chandler (Wick & Wax's keeper) and the Clerk** keep their scripts: a new **`LightTaxHandover`** node beside each in its interior (written by `make_citadel.py`) runs their Light Tax title while the piece is due, through a new generic **`Talkable.talk_override`** (an object whose `override_talk(ctx)` returns another file and title, or nothing).*
- *(f) **Gus's bench** (`GusBench`, night `PhaseOnly`) stands from the pieces stage through the lamps (section 4.1's night list), at (2600, 5960). **Its talk is the TALK event only with the Gunslinger in the talking rig's party** ("Bring the lad with my pistol." otherwise), through a new generic **`Talkable.talk_event_id(player)`** (empty = no event; `npc_id` by default). F1 Pretend active does not count (it only pretends later heroes).*
- *(g) **Gus at camp:** the stall stays the shop. A new **`GusWord`** (a `Talkable` the `GunsmithStall` makes as its child, 60 px right of the counter, out of `poi`) is there only while Gus has a word: the offer (the four upgrades owned, the quest not started: the TALK `gus` that starts it) and the shelf line once the row is lit ("Prototypes were the easy part..."), **after which his shop opens for that player**. So every Slice 2 and chunk 5 shop test is untouched.*
- *(h) **The Lamp Warden** (`LampWarden`, `src/enemies/`, `scenes/lamp_warden.tscn`, Walker stats and matchups): makes for the nearest lit lamp and stops within 28 px of it; snuffs it after 1.5 s there; **the snuff starts over** if it moves off, engages a player or is scared by a flare. It **targets only players within `warden_attack_radius`** (new, 60 px, in `quest_minigame_tuning.tres`). With no lamp lit it stands where it is.*
- *(i) **The row** (`BakersRowLamps`, one node at the scene origin) builds its 8 `RowLamp`s (a `Flammable` whose state is the row's), the 4 Warden spawners and the Monk's (chunk 8's `QuestEnemySpawner`, stage 3), and the notice. Lamps wear a red **LIGHT TAX UNPAID** seal until the row is lit and are drawn over the dark street (z 51). **The eighth lamp completes the stage even with Wardens standing** (all 8 burn at once); the stage then gives the formula and `bakers_row_lit`, a green "BAKER'S ROW IS LIT" stamp shows, two placeholder figures stand by every lamp (the street out of its houses), and the spawners take the remaining Wardens and the Monk away (their stage is over).*
- *(j) **The notice's choice ids are `paid` and `burnt`** (flags `choice_light_tax_paid` / `choice_light_tax_burnt`), and the response reads "Settle it (three coppers)": the reward search test bans the word "pay" in dialogue code and in responses (not weakened). The notice (`LightTaxNotice`) is readable only once the row is lit; it draws PAID or ash after. Hettie's "Three coppers. Worth every one." follows the settled one.*
- *(k) **The purchase:** `GameState.buy_upgrade` raises the saved flag `upgrade_gs_flare_round` (a FLAG event) **only for the Flare Round** (other purchases add no flag, so older saves and tests are unchanged). Bought before the last stage (F1), the quest ends as soon as the stage comes. Quest data `quest_light_tax.tres`: start conditions the four upgrades; TALK `gus` → HAVE_ALL `hettie_flint`, `brass_casings`, `confiscated_formula` → TALK `gus_bench` (takes the three) → COUNT `lamps_lit` = 8 (gives `lamplighters_formula`, sets `bakers_row_lit`) → FLAG `upgrade_gs_flare_round`. No Core (the Flare Round is the reward). The Errands lines are mine.*
- *(l) **Placement** (`make_citadel.py`; not layout points, like Nell, so nothing placed before moved; `citadel.tscn` changed only by additions, which renumbers its ext_resource ids): the lamps along the row's middle street, (1200, 5800) to (4000, 5800) every 400 px (west of Market Watch's patrol); Wardens at (1600 to 4000, 5880); the Monk (2800, 5640); Old Hettie (1640, 5520); the bench (2600, 5960); the notice by the last lamp. **The dark street** is a `night_only` `DarkZone` over the whole district, lit by `bakers_row_lit` (chunk 1 note (e)). **The flare alley is placed now** (chunk 17 lists it; the chunk's acceptance lights it): a `DarkZone` (7920, 5600, 160 x 160), its brazier (7960, 5740, flag `bakers_alley_lit`) and the hero spot `flare_bakers_alley` at the catalog's (8000, 5700). A prototype flare can light that brazier during the quest (it is a flare); the spot still pays only with the Flare Round bought. Chunk 17 only checks these.*
- *(m) **Dialogue** (`dialogue/citadel/light_tax.dialogue`, titles `gus`, `hettie`, `chandler_light_tax`, `clerk_light_tax`, `bench`, `notice`): the script's lines are used for Gus's offer, the three heroes' stage 1 reactions, Hettie's "Phosphor from the river reeds, and patience.", the Chandler's casings and receipt tax, the Clerk's "Hazardous Optimism" and Form 9, the crate and the orange street, Gus's shelf line and Hettie's "Three coppers. Worth every one." **Mine:** Gus's directions, Hettie's other lines and the heroes' answers to her, the Chandler's and the Clerk's lines and the heroes' answers, the bench's tips, the notice's text and the burn, and Hettie's after-boss line (not a giver: always first after the boss). The file sets only the choice.*
- *(n) **F1:** a "Light Tax" heading with `warden_snuff_time` and `warden_attack_radius` (keys `quest_minigames/<field>`); the prototypes' cooldown is already under "Flare Round" (`flare/prototype_cooldown`).*
- *(o) **Tests updated, not weakened:** `after_boss_test` gains Old Hettie's three story rows (before the quest, during the pieces, after).*

*Chunk 11 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`TourRoute`** (pure, `src/core/`): the stops and the walk. The current stop is the number of plaques chalked; at it the exhibit is inspected first, then the plaque chalks (`CHALK`), before it the plaque is refused (`NEED_EXHIBIT`), every other stop is `SHUT`. One instance is one leg of Dossie's walk: waypoints at `follow_speed`, a tick's leftover carried past a corner; she waits (does not move) while the nearest player is **farther than** `follow_wait_distance` (exactly 400 px still walks) and resumes at once.*
- *(b) **Saved state:** the stage's COUNT `plaques_chalked` and beside it `tour_exhibits_seen` (section 4.12 counters). **Not saved:** Dossie's place on a leg (a scene loaded mid-tour starts her at the current leg's first point) and the ambushes (leaving the scene takes them away). Ids, stage indices, positions, the legs and the two entry points `HeritageTour.inspect(rules, stop)` / `chalk(rules, stop)` are in `src/quests/citadel/heritage_tour.gd` (pure).*
- *(c) **The props do not wait for Dossie:** an exhibit and its plaque work while their stop is current, whether she has arrived or not (she is the guide, not a key). If a stop is done before she gets there, her next leg starts where she stands.*
- *(d) **Placement** (not layout points, like the Reaper; `citadel.tscn` and the two interiors changed only by additions): Dossie's post is the plan's (5900, 3700). Founders' Fountain: the coin slot (5840, 3450) and the plaque (5920, 3420) on the fountain's east side (clear of Pettibone's walk at x 5700 and the `under_the_fountain` cache), she waits at (6030, 3540). The Tax Lord's First Coin: a glass case (6000, 1440) and plaque (6080, 1460) on the Outer Ward landing, she waits at (5900, 1520). Interior stops: she waits outside the door ((6620, 1940) for the Hall of Smiles, (6720, 880) for the Guest Wing) and **her twin** stands inside at (400, 150) by the exhibit (160, 120) and plaque (240, 130); after the plaque the twin walks out of the door and is gone. **Her legs** go by the Grand Stair through each retaining wall; `make_citadel.py` keeps the same points (`DOSSIE_LEGS`) and checks every segment is on the floor.*
- *(e) **The Atrocities Walk stands at (5560, 7860), not (5760, 8050):** the plan's spot is on the camp road just above the camp gate's own Area2D and beside its signpost, so talking to her there would walk you into the gate. Moved about 280 px (the area doc allows about 200). Her crowd of three is drawn by her node (placeholders), not three Citizens.*
- *(f) **The choice flags are `choice_heritage_tour_truth` / `choice_heritage_tour_lies`** (`QuestRules.choice_flag` of `quest_heritage_tour`); section 4.4 writes `choice_heritage_truth`.*
- *(g) **The restored lies wash the chalk off:** after *Restore the lies* the four plaques read as before with "a very small wink" in a corner, and draw clean; after *Keep the truth* the chalk stays. Mine.*
- *(h) **Phases:** Dossie keeps the day at her post and at the gate (section 4.1, "Dossie at her post"); **while the tour runs (stages 1 and 2) she keeps both phases**, so a tour isn't stranded at nightfall. The twins have no `PhaseOnly` (interiors).*
- *(i) **The ambush:** three Brass Shield-Guards per chalked plaque, **the fourth included** (they arrive as the honest tour starts), from the plaque's `ambush_offset` (outdoors the street to the north-east, about 350 px; inside, the door), with a red "VANDALS!" stamp. Quest enemies of the quest at any stage (`quest_stage = -1`): no kill count, no loot, never Tobin, gone after a rest once the quest is done. Re-reading a chalked plaque sends nobody.*
- *(j) **`BrassShieldGuard`** (`src/enemies/`, `scenes/brass_shield_guard.tscn`; Shielded stats and matchups, `enemy_id` shielded): walks **only** toward its plaque and stops within 40 px; **its shield snaps to the nearest player every tick** instead of turning at the Shielded's 180 degrees/s; strikes any player in reach. "Dossie's nearest player" (4.8) is read as the player nearest the guard (4.9's wording). `Enemy` gains a `_walk_motion` hook for this; its default is the old chase, unchanged.*
- *(k) **`TourProp`** (one script for exhibits and plaques, a `Talkable`): read through its dialogue; **it acts when the talk ends**: an exhibit is inspected, a plaque chalks (green "CORRECTED") or refuses (red "EXHIBIT FIRST"). Prompts: Inspect / Chalk when they would act, else Read. Reading one is also a TALK event for its id (`tour_exhibit_fountain` and so on), which no stage waits for. The twins' ids are `dossie_hall_of_smiles` / `dossie_guest_wing` (interior ids must be unique).*
- *(l) **Quest data** `quest_heritage_tour.tres` ("The Glorious Heritage Tour"): TALK `dossie` → COUNT `plaques_chalked` = 4 → TALK `dossie` (1 Core). No start conditions. The Errands lines are mine.*
- *(m) **Dialogue** (`dialogue/citadel/heritage_tour.dialogue`, titles `dossie`, `exhibit_<stop>`, `plaque_<stop>`): the script's lines are used for "Please keep your hands inside the tour! Gratitude is mandatory and also free!", the three heroes' stage 1 reactions, the four truths, the freeze and "If I say this to anyone, they will melt me.", and both endings' gist. **Mine:** Dossie's opening and stop lines, her not-seeing-the-chalk line, the heroes' lines at the freeze and at each exhibit, the plaques' official texts and chalk, the endings' lines, the Core line ("Sixty years of tips I was never allowed to accept.") and her after-boss line (a giver's: first, only before her quest starts). The file sets only the choice. **Every title ends in `=> END`:** Dialogue Manager otherwise runs on from a title's last line into the next title.*
- *(n) **F1:** a "Heritage Tour" heading with `follow_speed` and `follow_wait_distance` (keys `quest_minigames/<field>`, already in `quest_minigame_tuning.tres`; Mortimer reads the same two in chunk 14). Dossie reads them every tick. No "Start quest..." list yet (section 4.11; no chunk has added it).*
- *(o) **A chunk 9 bug, fixed here** (this chunk's slow test found it): `MilitiaWatch.refresh` is called deferred and ran after the city had already been left when a door was taken in the frame it loaded (`get_tree()` null). It now returns when not in the tree.*
- *(p) **Tests updated, not weakened:** `citadel_interiors_test` (the Hall of Smiles and the Guest Wing list TourProp, TourProp, Dossie); `after_boss_test` (Dossie's story row); `citadel_interiors_slow_test`: its NPC count was still chunk 7's 35 (chunk 9 added four clues but only ran `dev`), now **45** (+4 clues, +6 tour people), and its save states now include the tour at the Hall of Smiles (exhibit seen), at the Guest Wing, and done with the truth. The chunk 10 test `.uid` files Godot wrote on import are committed with this chunk.*

*Chunk 10 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`PendingState`** (pure, `src/core/`): the rule (inside the zone, during the quest's stage 2, not a boss), one enemy's slump (4.0 s to the tick: 240 ticks of 1/60 s), standing at `pending_stand_hp` of its max HP (at least 1), a cart within `coffin_cart_radius` (the edge counts) and the ledge. `Enemy` asks `PendingZone.catching` whenever its HP reaches 0 (a hit or a bleed tick) and goes pending instead of dying when a zone catches it.*
- *(b) **A slumped enemy** (`Enemy.is_pending`): untargetable (aim-assist and ricochet pass it by), takes no damage, cannot move or attack, ignores a flare's scare, its bleed is cleared. **Every hit with knockback pushes it, even a knockback-immune Heavy** (a slumped body has no footing; otherwise the yard's counted Heavy could never be finished during the stage). It is finished (dies, credited to the last hitter, counts and drops loot like any death) on the tick it is in a cart or over the ledge. **When the stage ends, every slumped enemy is finished at once** (the backlog drifts up).*
- *(c) **The ledge:** the Outer Ward's retaining wall row (y 1792 to 1824) is solid, so a body never crosses y 1800 except down the Tradesmen's Stair gap; a slumped body pushed to within **`ledge_margin` (new, 24 px, in `quest_minigame_tuning.tres`, an F1 slider)** of the line goes over (a Walker against the wall stands about 10 px short of it).*
- *(d) **`PendingZone`** (`src/quests/citadel/`, a `Node2D` at (3200, 1200), size 1400 x 600, the ledge its bottom edge) holds the four **`CoffinCart`**s as children: (3450, 1300), (4450, 1300), (3450, 1720), (4400, 1720), scenery without collision so a knocked body rolls in. **The rule covers every enemy in the zone**, the counted C3 cluster's too (finished, they still count). Bosses and mini-bosses are exempt by the `bosses` group. While the stage runs the zone draws its edge, the ledge line and "NOBODY DIES (by order)"; a finish shows BOXED or OVER THE EDGE. Chunk 17 lists the carts among its placements: they are placed now (the quest needs them); chunk 17 only checks them.*
- *(e) **The squad** (`PendingSquad`, at (4250, 1450), east of C3): four Walkers in a 48 px square while stage 2 runs, quest enemies of that stage. They wear the scarf through a new **`Enemy.scarf`** (drawn like the militia's), since `MilitiaLog` never calls a quest enemy militia. When the fourth is finished the squad sends the CLEAR event for `pending_squad` (saved through `GameState.quest_event`). **Progress inside the stage is not saved:** a scene loaded mid-stage brings all four back.*
- *(f) **Quest data** `quest_death_and_taxes.tres`: TALK `reaper` → CLEAR `pending_squad` → DEFEAT `ame1` → TALK `reaper` (1 Core). No start conditions. **Added: AME-1's defeat gives the key item `reapers_scythe` (off the vault's rack) and the return takes it**, so the empty rack, the Errands page and "You hand him the scythe" agree; drop the two data lines to undo. The Errands lines are mine. Ids and stage indices live in `DeathAndTaxes` (`src/quests/citadel/death_and_taxes.gd`, pure).*
- *(g) **The Reaper** (`Reaper`, a Talkable with a `PhaseOnly`, day) at the plan's (5600, 2650), just west of the Grand Stair at the Gilded Heights landing (Pettibone walks x 5700). Like Nell he is **not a layout point**, so nothing else in `citadel.tscn` moved: it changed only by the Reaper, the zone, its carts and the squad. Drawn sitting with his box; with his scythe once AME-1 is beaten.*
- *(h) **AME-1** (`Ame1`, `src/minibosses/`, `scenes/ame1.tscn`, on `Tuning.ame1`, read every tick): chases the DUE holder at 70 px/s; **starts a sweep once the holder is within 80% of its reach** (72 px), facing locked for the 0.7 s telegraph; the sweep hits **every player in the 150 degree arc**, not only the holder, through `Player.receive_hit` (a dash's invulnerability dodges it; matchups 1.00: it has no rows). **A 0.25 s recovery after each sweep** (placeholder, not an F1 value). It is **knockable** (the plan gives it no immunity, unlike Sir Brassbottom), ignores scares, never goes pending, drops nothing.*
- *(i) **`DueTag`** (pure, `src/core/`): AME-1 stamps the active hero of the **nearest player** at the start and whenever nobody holds the tag and it is not standing still. **Quick-swap:** re-filing starts once per swap (2.0 s, it stands still); when it ends AME-1 stamps whoever is that player's active hero then (swapping back meanwhile changes nothing). **Dash through a guard:** only the holder's player passes it (in 2P a partner cannot take it), also while AME-1 re-files; "a dash" is a plain dash or a kit move that moves the hero (the Vampire's dash-strike); "through" is within 28 px of the guard. **Reap:** only the tagged guard in the arc dies, in one stroke; untagged guards are never hurt by the sweep. **A tagged guard killed by a hero just drops the tag**: AME-1 stamps the nearest player at once, with no paperwork.*
- *(j) **Guards:** two at the fight's start, at the vault's four `GuardSpawns` in turn; the 12 s top-up timer counts only while fewer than two. They are scarfed Walkers, quest enemies of stage 3 (index 2), fight normally, and die normally (the vault has no pending zone).*
- *(k) **The arena** (`Ame1Arena`): the Impound Vault is regenerated at **24 x 16 tiles** (`make_citadel.py`'s `ARENA_INTERIORS`; every other interior keeps 16 x 10 and is unchanged) with `DoorBars`, four `GuardSpawns` and the arena node. AME-1 is placed (dormant, at (384, 160)) only while stage 3 runs; walking into the fight rect or a first hit starts the fight; the doors lock as in Slice 3; a wipe resets everything (connected to each player's `wiped`); its death stamps CASE CLOSED, unlocks the doors and **the arena reports the DEFEAT event itself** (AME-1 is not in `quest_bosses`). Nothing is paid in the vault. The scythe rack (tagged IMPOUNDED) is drawn until AME-1 is beaten.*
- *(l) **F1:** a "Death and Taxes" heading with `pending_time`, `pending_stand_hp`, `coffin_cart_radius`, `ledge_margin` (keys `quest_minigames/<field>`) and every value of `ame1_stats.tres` (keys `ame1/<field>`, `guard_count` a whole number); Print values gains an `[ame1_stats.tres]` block. **F2:** "DUE: P1 brute", "DUE: P1 brute (re-filing)", "DUE: a guard" or "DUE: filing" while the fight runs (left out otherwise, so the overlay tests stay exact).*
- *(m) **Dialogue** (`dialogue/citadel/death_and_taxes.dialogue`, title `reaper`): the script's lines are used for the Reaper's "Nine hundred years...", the three heroes' stage 1 reactions, "Ow. Ow. I'm pending." (also the slump bubble of every scarfed enemy) and the return's beats as directions (the swing, the backlog drifting up, the look a beat too long). **Mine:** his box and the Harvest Tax lines, the yard and vault tips, the heroes' yard lines and their reactions to the look, the scrap and intern lines, the Core line, the after-quest lines for each choice and his after-boss line (a giver's: first, only before his quest starts). The file sets only the choice (tested).*
- *(n) **Scrap or intern** is two responses at the return, `choice_death_and_taxes_scrap` / `choice_death_and_taxes_intern`; both end on the same Core line. The intern is chunk 4's camp resident `ame1_intern`, which now has its quest.*
- *(o) **Tests updated, not weakened:** `after_boss_test` gains the Reaper's story row (slow, not run this chunk). `citadel_interiors_test` needed no change (the vault holds no Talkable).*
- *(p) **A test trap found on the way:** a test player 300 px below AME-1 stands on the vault's exit gate, so the doors unlocking on its death sent them through it (the real router loaded the Citadel). The tests keep the player off the gate; in play the doors only open after the fight, when walking out is the point.*

*Chunk 9 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`MilitiaLog`** (pure, `src/core/`): militia is a counted, non-garlic Walker that is no quest enemy, **judged by the district it stands in when it enters the tree** (where it was placed, or respawned on a rest), not where it dies, so a militia Walker chased onto Baker's Row is still militia. Tobin is the first militia kill whose kill number (after the kill) is 34 or more; once tagged, nothing changes him. The quest's name is `MilitiaLog.title`, "Kill #N".*
- *(b) **Credit:** `Enemy` gains `last_hit_hero` (the hit's `source_id`, or the bleeding hero on a bleed tick, so a bleed kill is the Vampire's). `LootDirector` gains `enemy_counted(enemy, k, killer)`, emitted after a counted kill is recorded; the region's new **`MilitiaWatch`** (`src/quests/citadel/`, a node in `citadel.tscn`) tags the militia (`Enemy.militia`, drawn as a red scarf), listens to it and calls `GameState.record_militia_kill`, which tags Tobin and saves.*
- *(c) **F1 *Tag Tobin now*** sets `GameState.tag_tobin_next` (session only, never saved): the next militia kill is Tobin whatever its number; it clears once he is tagged, and the button does nothing after that. **F2** shows "Tobin: kill #N" once he is tagged (left out before, so the overlay tests stay exact).*
- *(d) **The title:** the data's `display_name` stays "Kill #34"; `QuestRules.title(id)` gives "Kill #N" for this quest (the Errands page uses it). Dialogue reads `tobin_kill()` and `tobin_hero()` (new on `DialogueContext`); the helmet's tag is the first line to use interpolation (`{{tobin_kill()}}`).*
- *(e) **Quest data** `quest_kill_34.tres`: start conditions `kill_rule = tobin_tagged` **and phase night** (Nell is only there at night). TALK `nell` → TALK `barracks_roster` → TALK `infirmary_orderly` → TALK `lost_found_helmet` → TALK `quartermaster` (**1 Core**, the envelope) → TALK `nell` (choice `choice_kill_34_truth` / `_lie`). **No key item for the helmet:** nothing in the plan's data takes or needs it, so it is narration only. The Errands lines are mine. Ids and stage indices live in `Kill34` (`src/quests/citadel/kill_34.gd`, pure).*
- *(f) **Nell** (`Nell`, a Talkable with a `PhaseOnly`, night) stands at **(8060, 4520), 140 px west of the Barracks door**, clear of its spawn; she is **not added to the generator's layout points** (her screen is the door's), so nothing else moved: `citadel.tscn` changed only by Nell and the `MilitiaWatch`. Before Tobin she plays `nell_waiting` (the gated giver's "not now"). After a **lie** her `PhaseOnly` follows the save (both phases) and her pail is drawn rusty once `bridge_citadel_lowered`. After the **truth** she walks home (260 px south at 70 px/s, untalkable) and is gone; a gate loaded after it is empty in every phase.*
- *(g) **Mara Ashe:** once the truth is told, `MilitiaWatch` puts the nameplate *M. ASHE* on patrol P1's first Walker. She is told from the other Walker by where the cluster placed her (new `Enemy.placed_at`, set by `EncounterCluster` on every spawn), so a respawn brings her back with her nameplate and **a dead Mara never passes it to the other Walker**. She is the same Walker as placed: the 91 counted enemies are unchanged.*
- *(h) **The paper trail** (`Kill34Clue`, one script with a `kind`): the roster in the Barracks (128, 120) and the helmet shelf at the Lost & Found (130, 120) are read ("Read" prompt); the orderly in the Infirmary (380, 140) and the Quartermaster (360, 130) are talked to. All four are written by `make_citadel.py` as interior extras; each is a TALK event for its id.*
- *(i) **Dialogue** (`dialogue/citadel/kill_34.dialogue`, titles `nell_waiting`, `nell`, `roster`, `orderly`, `helmet`, `quartermaster`): the script's lines are used for Nell, the three heroes' stage 1 reactions, the roster, the orderly's shrug, the helmet, the killers' lines and the Quartermaster. **The script's "Outskirts" is "City Patrol" / "city patrol"** (the Citadel has no Outskirts district). The helmet's dent is written for all six heroes (whoever is credited); the killer's own line only for the three in the game. **The lie's response reads `Lie ("We didn't find him.")`**: a colon there is read as a speaker's name. **Mine:** Nell's waiting lines, her line while you search, her line after a lie, the roster's idle line, the orderly's three hero reactions and idle line, the Quartermaster's idle line and his "opens a drawer" direction, and after-boss lines (Nell's, a giver's, first only before her quest starts; the orderly's and the Quartermaster's always). The file sets only the choice (tested).*
- *(j) **Tests updated, not weakened:** `citadel_interiors_test` (the four Garrison buildings now list a `Kill34Clue` each); `after_boss_test` (four story rows: Nell waiting, Nell offering, the orderly, the Quartermaster; slow, not run this chunk).*

*Chunk 8 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`ClipboardWatch`** (pure, `src/core/`) runs Crackwell's fixed cycle: down 3.0, up 1.6, down 2.5, up 1.6, down 3.5, up 1.6, down 2.8, up 1.6, round again (a period ends when its time is reached, with 0.0001 s of tick drift: 180 ticks are the 3.0 s look down). An action at the next spot while she looks down is done; while she looks up it is **caught, and the show starts over from the top: no action done, the cycle from her first look down, the gag back** (a show is one attempt). **The wrong spot is "NOT YET" and changes nothing, even while she looks up** (it is not one of the four actions yet).*
- *(b) **Saved state:** the stage's COUNT counter `show_actions` (actions done; a catch sets it back to 0 through `set_count`). Her clock is not saved: a scaffold loaded mid-show keeps the actions done and starts her cycle at the first look down. Ids, stage indices and the one entry point `OffWithHisHead.act(rules, watch, action)` are in `src/quests/citadel/off_with_his_head.gd` (pure).*
- *(c) **The stage gag:** E is the skill button, so `Player` gains a `skill_pressed` signal (E going down in `step`, so scripted input counts too). On the stage (within 160 px of the scaffold), while the show runs, with the Brute or the Vampire as the rig's active hero (or F1 Pretend active): once per show, her next look-up is skipped ("THE CROWD LOOKS AWAY" / "THE CROWD WEEPS", green stamps). **Used while she is looking up, it ends that look-up at once** instead. The hero's own skill still fires (the Brute's Shockwave is the flex).*
- *(d) **The show is by day only,** like Dimble (section 4.1): `ScaffoldShow` has a `PhaseOnly` (day), so at night the set (Crackwell, the crowd, Fennick, the spots) is gone and the spots do nothing. The props and the Sentry work in both phases. **Crackwell is not a Talkable:** she is drawn on a balcony north-east of the scaffold only while the show runs, "writing..." with her head down or "WATCHING" with the opera glass; her lines are bubbles ("Again, from the top."; at the end "Splendid. Next week, twelve.", or "And your slip, while I'm stamping. QUOTA MET." when the slip took the stamp).*
- *(e) **Placement:** the plan's (3400, 4400) is the Scaffold landmark itself, so `ScaffoldShow` sits there and **Dimble stands 150 px west, at (3250, 4440)**. The four `ScaffoldSpot`s (Area2Ds on `triggers`, prompts "Open trapdoor", "Drop Fennick", "Swap in cabbage", "Splash jam"; not `poi`) are 56 px apart along the platform's front edge, left to right in the show's order, (3316, 4424) to (3484, 4424). Garrison patrol P1 (Scaffold Square) still walks round the scaffold, unchanged (the 91 counted enemies are the same).*
- *(f) **Props:** `CabbageProp` at the Kitchen Garden's spot (7700, 1550) and `JamProp` at the Evidence Yard's (4200, 5100), chunk 3's `QuestProp`s for stage 1 with their clusters as guards. Key items `cabbage`, `raspberry_jam`, `trapdoor_key`; the show's completion takes all three.*
- *(g) **The Clockwork Sentry** (`ClockworkSentry`, `src/enemies/`, a Shielded with Shielded stats and matchups; `scenes/clockwork_sentry.tscn`): dormant at its station until a player comes within 200 px of it (read as "touches a gear or prop within 200 px": you reach for the key on its back) or it is hit; then "STATION. GUARDED." and it fights like a Shielded; it never leashes. It is placed by a new reusable **`QuestEnemySpawner`** (`src/quests/`) at (3300, 1050) while stage 1 runs and the key is not held, as a quest enemy; when it falls the key goes to the save (a COLLECT, "TRAPDOOR KEY" stamp), and none is placed again in that scene. Chunks 15 and 16 can use the same spawner.*
- *(h) **The finale** (the fourth action): the stage's data takes the props and stamps the slip (through `StampBook`); "QUOTA MET" in red over the scaffold; Dimble lies fainted (he saw the jam) until he is talked to (stage 3). After the quest, a frame over the block reads "Cause of death:" and the cause chosen; Fennick is gone from the boards from the second action on.*
- *(i) **Dialogue** (`dialogue/citadel/off_with_his_head.dialogue`, title `dimble`): the script's lines are used (Dimble's "Twenty-two years...", Fennick's charge and his "honestly very good", the three heroes' stage 1 reactions, "Splendid. Next week, twelve." for Crackwell's bubble). **Mine:** Dimble's opening, the props' directions and the props stage's lines (only what is still missing), the show stage's tips (the gag hint to the Brute and the Vampire; the Gunslinger's "Quick hands, quiet feet. Say when."), his coming round and the three heroes' reactions to the jam, the three certificate lines, the Core line ("Twenty-two years of execution fees. Have one back."), the after-quest lines (the frame, Fennick's postcard) and his after-boss line (a giver's: first, only before his quest starts). The file sets only the choice.*
- *(j) **Quest data** `quest_off_with_his_head.tres` ("Off With His Head (Allegedly)"): TALK `dimble` → HAVE_ALL the three props → COUNT `show_actions` = 4 (takes the props, stamp `off_with_his_head`) → TALK `dimble` (1 Core). No start conditions. The choice is `choice_off_with_his_head_cabbage` / `_natural_causes` / `_paperwork`. The Errands lines are mine.*
- *(k) **The notaries are gone:** `stand_in_notary.gd`, `stand_in_notaries.dialogue` and the three `quest_notary_*.tres` are deleted and out of the catalog and the project's dialogue list; the Lab's three nodes are removed (**the Lab's stamps now come from F1 +1 Stamp**); the Citadel's three are no longer written by `make_citadel.py`, **but their three spots stay in its layout plan as points with no node**: they covered their screens before the shell doors and citizens were placed, and dropping them moved six shell doors. With them kept, `citadel.tscn` changed only by the removed notaries and the new nodes.*
- *(l) **`StampBook`'s aliases stay.** Section 2 says "until the notaries are removed", but a version 3 save made during chunks 0 to 7 can hold a notary's stamp under his own id (the migration only rewrites version 2 saves); the alias keeps that stamp from being earned twice. It costs three lines.*
- *(m) **The Gate Clerk no longer sends you to notaries:** "Three stamps. Three offices. All in order.", "One more stamp and the Collector will see you.", "Have it stamped by three offices in the city... Any office will do. Ours all stamp something."; the Appointment's Errands line is "Have the Appointment Slip stamped by three offices in the city."*
- *(n) **Tests updated, not weakened:** the Slice 3 main path (`slice3_acceptance_test`) now earns the three stamps through the quests by scripted input (Collateral, then Pending Deceased after a rest at the Bureau Campfire, then Off With His Head: the Evidence Yard, a rest at the Outer Ward Campfire, the Kitchen Garden and the Sentry fought, a rest at the Garrison Campfire, the show acted only while Crackwell looks down with 0.6 s left, as a player watching her); the starters' run takes 9 to 10 min of play (was 5.6), about 7 min real, no wipe. Its Slice 2 save test and the Lab's (`appointment_test`, `appointment_slow_test`, `slice3_lab_acceptance_test`) stamp with F1 +1 Stamp; `slice3_two_player_slow_test` has player 2 talk to Edmund and stage the show; `appointment_quest_test` stamps through the three quests' sources; `appointment_dialogue_test` checks no clerk line names a notary; `stand_in_search_test` now finds none and checks the files are gone; `citadel_test` and `collateral_test` check the givers' spots and that no notary is left; the Crumb and Quill alias tests put the notary's stamp straight on the save.*
- *(o) **A chunk 7 bug, fixed here** (the main path's bot found it): Pendleworth switched `monitorable` off for his walk to Window 1 and on again there, and a player already standing by Window 1 (where the card goes in last) was never noticed: Interact found nobody until the player stepped away. He now leaves and rejoins only the `interactables` group (which is all Interact reads). `pending_deceased_slow_test` gains that case.*
- *(p) **F1:** the clipboard cycle as five sliders under "Off With His Head" (`quest_minigames/clip_down:0` to `:3`, one per look down, and `quest_minigames/clip_up`; `TuningParams` reads and writes one entry of a float array for a field `name:index`); Print values gains a `[quest_minigame_tuning.tres]` block. The show reads the live values every frame.*

*Chunk 7 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`StampChain`** (pure, `src/core/`) holds the plan's table, the card as a bit mask (bit n = window n) and the ticket. A window whose needs are on the card stamps; one too early rejects (card blank, ticket + 1); **a window already on the card changes nothing** ("ALREADY STAMPED", not a rejection: the doc only rejects a window "too early"). There are exactly 5 valid orders; the test checks all 720.*
- *(b) **Saved state** (section 4.12 counters): `pending_card` (the bit mask), `pending_ticket` (the ticket number; 0 reads as 9,812) and `windows_stamped` (the stage's COUNT, the boxes on the card). A rejection sets the count back to 0, so `QuestRules` and `GameState` gain **`set_count`** (a counter that can go down; it completes a COUNT only when set to the target). The ids and the one entry point, `PendingDeceased.hand_in(rules, window)`, are in `src/quests/citadel/pending_deceased.gd` (pure).*
- *(c) **Window 1 is the sixth box.** It is dusty and empty, its nameplate "E. PENDLEWORTH, Final Processing". Handing the card in there with 2 and 5 on it stamps "NOBODY THERE" and completes stage 1; Pendleworth then gets up and walks to Window 1 at 80 px/s (untalkable on the way), and his talk there is stage 2 (the reveal, the stamp, the Core). A hall loaded at stage 2 has him at the window at once.*
- *(d) **The windows** (`HallWindow`, an `Area2D` on `triggers`, prompt "Hand in card", not a Talkable): before the quest they stamp a red "TAKE A TICKET"; while stage 1 runs they hand the card in and save at once; from stage 2 on they are out of the interactables (so Interact at Window 1 finds Pendleworth) and after the quest they stay shut. A rejection: a red "REJECTED" stamp, the window's shredder chews for 1.2 s, and Pendleworth says "Happens to everyone. Happened to me eleven thousand times." in a bubble (also his first line at the windows' stage once the ticket is past 9,812).*
- *(e) **The Stamp Card HUD** (`StampCard`, `src/ui/`): bottom right, "STAMP CARD" and "Ticket #9,812" over six boxes numbered 1 to 6 (two rows of three); a stamped box gets a red frame and its stamp's first word. `PendingHall` puts one in the HUD of every player in the hall while stage 1 runs and removes it otherwise; it reads the saved card every frame, so 2P cards agree. Leaving the hall takes it away.*
- *(f) **The hall** (16 x 10 tiles, as generated): the display "NOW SERVING: n" over the windows; windows 1 to 6 west to east along the north wall at (104 + 64(n - 1), 56); Pendleworth on the west bench (104, 184), his Window 1 spot (104, 92); Mrs. Higgle on the east bench (400, 184); the leaflet (268, 128) by Window 4, the note (332, 128) by Window 5, the plaque (396, 128) by Window 6 (each nearest its window, below the counter so Interact at a window still finds the window); the poster over the ticket machine on the east wall (464, 200); 8 ghosts drawn on the benches. Nothing within talking range of the door.*
- *(g) **The montage** (`PendingHall`) plays when the quest finishes in the hall: a THUNK every 0.5 s from 0.6 s as the 8 ghosts take their papers and fade, the display rolling up (ease-in) to the ticket held, then Pendleworth and Mrs. Higgle fade 1 s after the last ghost. A hall loaded with the quest done is empty at once and shows the ticket (9,812 flawless, + 1 per rejection). Timings are placeholders, not F1 values. The doc's "Request for Leave: Permanent" is his last line at the window.*
- *(h) **Dialogue** (`dialogue/citadel/pending_deceased.dialogue`): titles `pendleworth`, `higgle`, `hall_poster`, `hall_leaflet`, `hall_plaque`, `hall_note`. The clue texts and the three heroes' stage 1 reactions are the doc's. Pendleworth's memory is a response at the windows' stage ("What does Final Processing need?"), with two more of mine ("Who works Window 1?", "I'll keep at it."). **Mine:** his opening and ticket lines, the heroes' reactions to the reveal ("...You were the window.", "Forty years waiting on yourself. The Citadel would be proud.", "The longest queue in the city, and the clerk was at the back of it."), the slip line, the Core line ("A processing fee. Refunded."), the after-quest lines, and two after-boss lines (Pendleworth's, a giver's, comes first only before his quest starts; Mrs. Higgle's always). The file sets nothing.*
- *(i) **The stamp:** the data's `reward_stamp` at Window 1, through `StampBook` (never a fourth, never if Quartus stamped: his alias). His slip line shows only while the slip has room and neither he nor Quartus has stamped; without a slip, the stamp issues one. A full slip: no stamp, the quest still pays its Core.*
- *(j) **Quest data** `quest_pending_deceased.tres` ("Pending Deceased"): TALK `pendleworth` → COUNT `windows_stamped` = 6 → TALK `pendleworth` (stamp `pending_deceased`, 1 Core). No start conditions, no key items. The Errands lines are mine. Talking to Mrs. Higgle or reading a clue is a TALK event no stage waits for.*
- *(k) **Generator and tests updated, not weakened:** `make_citadel.py` writes the hall's extras (a new `NODE2D_EXTRAS` set keeps `PendingHall` a `Node2D`; the rest are `Area2D`s); only `hall_of_windows.tscn` changed. `citadel_interiors_test` (the hall lists five `HallClue`s and `Pendleworth`); `citadel_interiors_slow_test` (its states now include *Pending Deceased* at the windows after a rejection, at Window 1 and done; runs 29 x 4 x 3 → 35 x 4 x 3; its dialogue walker now takes the first response at a choice, as the quest dialogue tests do, since Pendleworth is the first interior NPC with one); `after_boss_test` (4 story rows and a test that Pendleworth's after-boss line comes first only before his quest); `quest_rules_slice4_test` (+1, `set_count`).*

*Chunk 6 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **The loaf (a conflict between the plan and the script, settled the plan's way):** the plan's data takes `edmunds_loaf` at Ivy's stage; the Side Quests doc has Ivy not taking it and, on *Don't tell him*, Edmund taking it back. As built: she looks at it and doesn't take it, and when she walks out she leaves it on her desk beside her stamp (drawn there from then on); *Don't tell him* becomes "He doesn't ask about the loaf. He wraps a fresh one for tomorrow and sets it aside." If the script's line matters more, move `take_items` to the return stage (one data line) and restore it.*
- *(b) **Edmund** (`Edmund`, `src/quests/citadel/`) stands at the plan's (4550, 5850), with a `PhaseOnly` (day). **Notary Crumb steps 120 px east** to (4670, 5850) until chunk 8 removes him; `citadel_test`'s notary spot for him is updated and it now also checks Edmund's spot. Both are written by `make_citadel.py` (the scene was regenerated, which renumbers its ext_resource ids; the generator is still deterministic).*
- *(c) **Edmund is day-only** (section 4.1), so the first and last stages need the day; the Ward is an interior, so the Matron and Ivy are there in both phases.*
- *(d) **Quest data** `quest_collateral.tres` ("Collateral"): TALK `edmund` (gives `edmunds_loaf`) → TALK `ward_matron` → TALK `ivy` (stamp `collateral`, takes the loaf, sets `ivy_left_ward`) → TALK `edmund` (1 Core). No start conditions. The Errands lines are mine. Ids and stage indices live in `Collateral` (`src/quests/citadel/collateral.gd`, pure).*
- *(e) **The stamp:** given by the data when Ivy's talk ends, through `StampBook` (so never a fourth, and never if Crumb stamped: his alias). Her scene shows "She wipes her eyes, takes your Appointment Slip and stamps that too. Habit." only while the slip has room and neither she nor Crumb has stamped. Without a slip, the stamp issues one (Slice 3 veto 1). A full slip: no stamp, the quest still runs and pays its Core.*
- *(f) **Ivy leaves when the conversation ends** (the flag comes with the stage, as the clerk's gate does): `WardIvy` drops out of the interactables, takes her coat and walks to the Ward's front door at 80 px/s, then is gone. Her window (frame, bars, desk) is drawn at the node and stays: an empty window with her stamp and the loaf. A Ward loaded with `ivy_left_ward` set shows it empty at once.*
- *(g) **The ledger** (`WardLedger`, "Read" prompt) is a readable prop: "every line blank under Released" before the Matron, the E. Tallow entry once she has read it (stage 1 on), and "Across the entry, in fresh red ink: PAID." after Ivy. Its TALK id `ward_ledger` is no objective.*
- *(h) **The Ward's layout:** Ivy's window at (128, 150), the Matron at (360, 150), the ledger at (420, 210). `make_citadel.py` writes interior extras under `src/quests/` as `Area2D`s (like `src/npcs/`). The Bakery stays a shell (Edmund stands outside).*
- *(i) **Dialogue** (`dialogue/citadel/collateral.dialogue`, the plan's new folder): titles `edmund`, `matron`, `ivy`, `ledger`. Stage directions are the speaker's line in asterisks (the existing style). The Matron speaks up inside Ivy's scene ("She was never released..."). The coppers line is the active hero's; a hero without lines yet (a later hero via Pretend active) gets it as narration. The script's reactions are used for the Brute, the Gunslinger and the Vampire; **mine:** the answers to the Matron's "From whom?", the three reactions to the ledger ("...Six.", "Three coppers. For a kid.", "I have seen a great many prices. That is the smallest."), Edmund's opening and in-between lines, the post-quest lines for each choice, the non-quest lines of the Matron, Ivy and the ledger, and three after-boss lines (Edmund, the Matron, Ivy; Edmund's comes first before his quest starts, section 4.4). The file sets only the choice (`choose`), checked by a test.*
- *(j) **The choice** is two responses at the return, *Tell him* / *Don't tell him*, `choice_collateral_tell` / `choice_collateral_dont_tell`; both end on the same Core line ("Twenty years I've been saving it. For when she came home."). Edmund remembers it afterwards.*
- *(k) **Tests updated, not weakened:** `citadel_test` (Crumb's spot, plus Edmund's); `citadel_interiors_test` (the Ward now lists WardIvy, WardMatron, WardLedger); `citadel_interiors_slow_test` (its four save states now include *Collateral* at the Matron's stage, Ivy's scene and done; runs 26 × 4 × 3 → 29 × 4 × 3; a speaker may be anyone in the same room, since the Matron speaks in Ivy's scene); `after_boss_test` (8 story rows and a test that Edmund's after-boss line comes first). The whole quest through real talks runs in `test/slow/collateral_slow_test.gd` (each over 1 s).*

*Chunk 5 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`FlareRules`** (pure) holds one rig's E: before the Flare Round is owned a press fires Fan Volley; owned, the press starts a hold that counts the time after the press tick, and the release fires Fan Volley under `flare_hold` or the flare at it or past it (0.0001 s of tick drift allowed: 30 ticks of 1/60 s are a 0.5 s hold). Readiness is checked on the fire, so a release during the shared 7 s cooldown fires nothing. A hero swap mid-hold forgets the hold (nothing on release).*
- *(b) **`FlareShot`** (`src/entities/`) flies like a bullet from the rig's parent: it reaches an enemy within 20 px of its centre (targetable only: a burrowed Digger is passed over), a wall (a shape query on `world`, like `Projectile`), or full range, and bursts there. It never ricochets and ignores Heavier Rounds (section 4.6).*
- *(c) **`FlareBurst`** damages through a `Hitbox` from the firing rig, so matchups apply and the kill is the Gunslinger's; as with any of his hits, a Shielded facing him absorbs its usual share. Then it scares the survivors, burns clouds, lights `Flammable`s within `ignite_radius`, and leaves a `PointLight2D` of `light_radius` for `light_time`. The light does not lift a `DarkZone` (only a lit brazier does, section 4.6).*
- *(d) **The scare lives in `Enemy`:** `scare(from, seconds)` drops any wind-up or strike (`_cancel_actions`) and, while it lasts, `process_tick` runs `_step_scared` instead of `step` (straight away from the burst at its own speed; a knockback still pushes it), so no subclass can attack while scared. `scare_immune()` is false except for the Tax Collector; AME-1 and Sir Brassbottom override it in chunks 10 and 13. Leashing enemies cannot be scared.*
- *(e) **Garlic:** `GarlicSource.burn(seconds)` (censers only) sets `burnt_left`; while it runs `has_cloud()` is false (no cloud drawn, no x1.2 for the Vampire), the censer still swings, and it counts down in physics ticks.*
- *(f) **`Flammable`** (`src/world/`, group `flammables`): a lamp or brazier, lit for good through its `lit_flag` (a FLAG event, saved), or for the scene without one (the Lab lamps). `night_only` (the hedge gate braziers) takes a flare only at night. `snuff()` is there for the Lamp Wardens (chunk 12).*
- *(g) **`HeroSpotRules` (pure) and `HeroSpot`:** a spot is open to its hero when recruited (roster or stand-in) and owning the move: base moves at once, learned ones through `MOVE_UPGRADES` (only `flare_round` → `gs_flare_round` so far). **A stand-in hero counts as owning its moves** (there is no kit to learn Power Coupling with), so `engineer_sluice` opens to the stand-in Engineer; a real Engineer in the roster still needs the upgrade. A catalogued spot reads its row from `hero_spot_catalog`; the Lab's spots carry their own exports.*
- *(h) **Two openings:** a flare spot lists its braziers (`flammables`); Interact claims the reward once every one is lit **and** the Flare Round is owned. A stand-in spot (tagged `hero_standin`) claims on Interact when the active hero (or F1 Pretend active) is its hero and it is open; otherwise a red "NOT YET" stamp. `GameState.claim_hero_spot` pays once: it saves `spot_<id>` (a FLAG event), adds 1 Core, or sets the shortcut's flag; a gag shows its text as a green stamp.*
- *(i) **The Lab:** in the night corner, `AlleyBrazier` (flag `lab_alley_lit`, which the chunk 1 dark alley reads) and `FlareSpot` (`lab_flare_alley`, a Core) at the alley's end; a new `FlareCorner` (south, x 768 to 1376, y 1184) with a row of four lamps and the three stand-in spots: Duelist (`lab_duelist_dummy`, a gag), Engineer (`lab_engineer_sluice`, shortcut flag `shortcut_lab_sluice`) and Necromancer (`lab_necro_bridge`, a Core). The search test lists the three new `hero_standin` nodes. **No Monk is placed in the Lab** (every Lab test would have to fight it); F1 *Spawn Garlic Group* brings one for the manual check.*
- *(j) **F1:** *Give Lamplighter's Formula* (the key item; the shelf updates at once) and *Buy all Gunsmith upgrades* (owns the four Gunsmith upgrades without spending; never the Flare Round). Sliders: every value of `flare_tuning.tres` under "Flare Round" (keys `flare/<field>`); Print values gains a `[flare_tuning.tres]` block.*
- *(k) **Pettibone's call radius** now reads `DayNightTuning.crier_call_radius` (chunk 0's tunable); chunk 4 had a fixed 400 px export.*

*Chunk 4 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`ResidentRules`** (pure) answers who is at camp (every listed quest done and flag set, and a phase the resident keeps), who calls the hours (nobody before the boss, Pettibone after it, the bells after *Overtime*), whether the Whipple reveal is due, and the #34 number in words.*
- *(b) **`CampResidents`** (camp's node, `src/camp/`) spawns a node for every resident whose conditions hold, every physics tick and on each phase change (a flag raised at camp, for example by F1, shows at once); the phase only shows or hides it, so night and day swap without a reload. Each resident is a small `CampResident` subclass. "Once per visit" means once per scene load. All resident lines beyond the plan's are mine.*
- *(c) **Florian's piste and his shut stall stay at night;** only Florian keeps the day. The stall reads "Closed until the Duelist arrives" and is not an interactable (nothing to buy).*
- *(d) **The #34 hero** says "...Thirty-four." (the saved kill number in words) in their own bubble when active within 140 px of the fire.*
- *(e) **Horace** DINGs (a green stamp and a smile) whenever `poops_dropped` grows. He remembers the count for the session, so a poop dropped while the party is away DINGs once on the next camp visit; the first visit of a session only notes the count.*
- *(f) **Ivy** stamps PAID on the boots of the nearest hero within 160 px every 20 s and laughs. "Turns down bread" is not built (there is no bread gag yet).*
- *(g) **AME-1** follows a coffin-shaped file box (the Reaper's box) across the south of camp once per visit, then both are gone. **The bell hammer** sits on the Engineer's workbench spot (200, 300) and stamps BONG on each phase change at camp.*
- *(h) **Camp gains a `NoticePost`** at (320, 400); the Refund (chunk 2's `RefundClerk`) spawns there.*
- *(i) **Pettibone** (`Crier`, a `Talkable`, `src/npcs/`) walks (5700, 4700) to (5700, 2500) at 45 px/s with a 3 s pause at each end and stops while talked to. Before the boss he is hidden and out of the interactables and `poi` groups; he appears as soon as the flag is set. His bench is (5560, 3700) on the Bureau Terrace landing. After *Overtime* he sleeps there and a BONG stamp shows over the Great Tally on each phase change. His dialogue (`pettibone.dialogue`) only croaks the hours; *Overtime*'s giver lines come with chunk 15.*
- *(j) **After-boss lines.** Citizens: a new `Citizen.after_boss_lines` (one each, said first once the boss is beaten), written by `tools/citadel/make_citadel.py` (the scene's source; `citadel.tscn` was regenerated, which renumbers its ext_resource ids). Keepers: an `if boss_beaten()` opening line in each of the 24 titles. Story NPCs: the Gate Clerk (in his kept branch), the Miller, the Customs Clerk and the Count in his cell; the falls voice, a giver, gets an after-boss first line only while his quest has not started. The Bridge-Keeper's after-boss talk is his existing Seal and lowered branches; the stand-in notaries get none (removed in chunk 8).*
- *(k) **The Whipple reveal** is a `WhippleReveal` node at (10330, 7480), west of the Bridge-Keeper. It plays when the drawbridge starts lowering during play (not when the city loads with it down) for the lowering plus 2 s, once per save (`whipple_reveal_seen`, saved).*
- *(l) **The coachmen admit there are seven** once `bridge_citadel_lowered` is set: the greeting gains "Yes, there are seven of us. Mother liked a matching set.", and once their stop is unlocked, opening the travel menu shows "<Name>, one of seven. At your service." in a bubble.*
- *(m) **F1 Beat the boss** sets `boss_tax_collector_defeated` (a FLAG event, saved) and gives the Seal unless the bridge is already down; a second press does nothing.*
- *(n) **A pre-existing flaky test:** `slice3_acceptance_test`'s main path failed twice at `_step_the_bridge` (the save read back as empty) while other test runs shared the two CPU cores, at `main` before chunk 4 as well; run alone it passes, at `main` and on this branch. Its first failure aborts the rest of that suite, which is why a contended `slow` run shows 137 cases instead of 140. Not changed; noted for chunk 19.*

*Chunk 3 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **`QuestGate`** (pure, `src/core/quest_gate.gd`) evaluates `start_conditions` and owns the stand-ins: "recruited" is the roster or the saved flag `standin_<hero>` (later heroes only; a starter's stand-in flag means nothing). Only `quest_gate.gd` spells that flag and only the F1 panel calls `GameState.set_standin` (search test `hero_standin_search_test`). `QuestRules` has one (`gate`) and checks it on **every** start, by objective or by dialogue's `advance`. A quest that has started keeps running if a condition later stops holding.*
- *(b) **Pretend active** is `GameState.pretend_hero` (session only, never saved; kept across rests, scene changes, New Game and Continue). `wire_dialogue` gives the context that hero as `active_hero`; code checks use `GameState.active_hero_for(player)`. The body, party and roster never change.*
- *(c) **"Not now":** `Talkable` gains `gated_quest` and `not_now_title` (default `not_now`): while that quest has not started and cannot start, Interact runs that title. For a giver with more than one quest (the Lab Clerk) the dialogue branches on the new `can_start("quest_x")` instead.*
- *(d) **The Lab's second errand** is *A Proper Stance* (`quest_lab_stance`, needs `lab_errand_done` and the Duelist): FLAG `lab_stance_asked` (the Clerk's offer) → FLAG `lab_stance_shown` (the Fencing Dummy, `LabStanceDummy`, tagged `hero_standin`, sets it only when the active hero reads duelist) → TALK the Clerk, **1 Core**. The lines are mine.*
- *(e) **HAVE_ALL** completes on the COLLECT of any listed item once all are held, or at once when the stage becomes current with everything held. **COUNT** completes when `QuestRules.add_count` (or `GameState.add_count`, which saves) brings its counter to the target or past it; counters keep counting past the target and pay once.*
- *(f) **Choices:** `QuestRules.choice_flag(quest, option)` drops the `quest_` prefix (`quest_death_and_taxes` + `intern` = `choice_death_and_taxes_intern`). Dialogue's `choose(quest, option, others)` sets that flag and clears the other options listed, so one choice flag stays per quest; `chose(quest, option)` reads it.*
- *(g) **`DialogueContext`** also gains `boss_beaten()` (section 3 rule 4 names it with chunk 4; `QuestGate` needed it now) and `counter(name)`; `recruited()` now counts stand-ins, through `QuestGate`.*
- *(h) **Guarded props** are `QuestProp` (`src/quests/`, an Area2D on `triggers`, interactable only while showing): item, quest and stage, and an optional guard cluster. Guarded, Interact stamps red "GUARDED"; free, it gives the key item (a COLLECT event) and stamps "GOT IT". A rest re-guards it (the cluster is no longer cleared). Rules in `PropRules`.*
- *(i) **Quest enemies:** `Enemy` gains `quest_enemy`, `quest_id`, `quest_stage` (below 0 for any stage); a quest enemy forces `counts_for_loot` off and joins `quest_enemies`. The loot director checks `PropRules.counts`, and `Region.rest_at` removes quest enemies whose stage no longer runs. The plan's "nothing to `MilitiaLog`" test waits for chunk 9, where `MilitiaLog` arrives; it must use `PropRules.counts`.*
- *(j) **F1** gains *Recruit Duelist / Engineer / Necromancer (stand-in)* and *Pretend active: none* (cycles). F2 is unchanged.*

*Chunk 2 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **The Lab's caches:** the day cache (by the porter) holds a receipt and the night cache (by the dark alley) a Core, so the Lab has one of each kind. A cache the catalog does not know never counts toward the 21; its stamp reads "PRACTICE RECEIPT".*
- *(b) **The Ledger's third page:** the Audit Ledger page's rows are Errands, Receipts, Back; the Errands and Receipts pages each have Audit Ledger, Back. `quest_test`'s row list for the Audit Ledger page gains the Receipts row (updated, not weakened).*
- *(c) **District names** on the Receipts page are the Citadel's District nodes' names ("Floodgate Wharf", "The Outer Ward", "The Keep"), kept in `CacheCatalog.DISTRICT_NAMES`. Only districts with receipts are listed; all seven have at least one (the Keep: 1, beside its Core).*
- *(d) **`CacheSpot` stays a `Node2D`** (the scenes keep their node type). Interact finds a child `CacheHatch` (an `Area2D` on `triggers`, radius 24 px), which is in the `interactables` group only while the cache can be opened, so a shut or opened cache never takes an Interact from an NPC beside it.*
- *(e) **The stamps:** "LOST RECEIPT n/21" (counted after the opening) or "+1 CORE", green, 1.6 s, 48 px above the spot. An opened cache draws as an open, empty box; a closed one as a small box (greybox).*
- *(f) **`receipts_complete`** is set through `GameState.set_flag` (a FLAG quest event) only when a receipt completes the set, and only if not set already. Pure rules: `CacheRules` (open once, in phase, what it pays) and `ReceiptSet` (counts derive from `caches_opened`, as section 4.12 says).*
- *(g) **F1 Open all caches** opens the 24 catalogued caches whatever the phase, pays the 3 Cores as a player would, raises the flag and redraws the region's caches. The Lab's two are left alone.*
- *(h) **F2** shows "Receipts: n/21" only once one is found (as the stamps line), so the camp overlay test stays exact.*
- *(i) **The Refund** is `src/camp/refund_clerk.gd`, with its origin at the notice post (chunk 4 adds the post and spawns it for the resident `the_refund`). The clerk walks in at 120 px/s, reads for 2 s ("Twenty-one receipts. All in order. Remarkable."), stamps REFUNDED, which sets `refund_paid` (saved), says "Your refund: 0 coppers, less processing. Good day." for 2 s and walks off. A clerk spawned with `refund_paid` set shows only the framed cheque. Both lines are mine (the plan gives only the gist).*

*Chunk 1 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **A day cache is shut at night,** as a night cache is by day. Section 4.1 only says night caches are shut by day; the cache catalog has a separate `both` phase and the table marks 14 caches "day", so "day" is read as day-only. Shut spots draw a shuttered hatch (a night cache by day also gets the sleeping cat). If day caches should open at night too, they become `both` in the catalog: one data change.*
- *(b) **`GameState` gains a third signal, `phase_changed`,** beside `wallet_changed` and `upgrades_changed`. Regions listen to it; nothing else changes the phase. `GameState.set_phase` does not save (the rest saves; the F1 buttons save).*
- *(c) **The Wake at page** has just the two rows (current phase first); Dash or `ui_cancel` goes back to the main page without resting. A wipe's rest keeps the phase. Tests that rested with one Interact now press it twice (the plan's "Interact twice is a normal rest"): `party_selection_test`, `world_test`, `slice2_acceptance_test`, `slice3_lab_acceptance_test` (2), `slice3_acceptance_test` (2). Not weakened: each still asserts the rest.*
- *(d) **The night look:** a `NightLook` (a `CanvasModulate`) in every region, at `night_tint` outdoors at night and white otherwise; a `HeroLight` (a `PointLight2D`, soft radial, radius `hero_light_radius`) on every rig, on only outdoors at night. Both re-read the tuning every frame. The HUD and debug panels are CanvasLayers, so they keep their colours.*
- *(e) **`DarkZone`** draws a multiply rect over everything under it (heroes included, z 50) and is not brightened by hero lights, so a dark place stays dark until its `lit_flag` is set. The multiply is target / ambient, so the place ends at `dark_zone_tint` (or, with `night_only`, `dark_street_tint` at night only) whatever the phase. Baker's Row's dark street is a `night_only` zone with `lit_flag = bakers_row_lit`, placed in chunk 12 or 17.*
- *(f) **`PhaseOnly`** hides its parent by `visible = false` and a disabled process mode, which also takes a Talkable or Citizen out of physics (nobody can talk to it). Its `when` is `DayPhase.Show` (day, night, both).*
- *(g) **Interiors** are `WorldMap.is_interior`: every scene under `/interiors/` and the Great Tally Works. Camp, the Test Field, the Lab and the Citadel are outdoors.*
- *(h) **Tuning:** each tint is three sliders, one per channel (keys `day_night/night_tint:r` and so on, written with `set_indexed`); Print values writes each Color once. The two print tests now look for the property name before the `:`; `slice3_tuning_params_test` counts the Slice 4 keys after the Slice 3 ones.*
- *(i) **F2** always shows "Phase: Day/Night"; `debug_tools_test`'s camp overlay list gains that line.*
- *(j) **The Lab night corner** (south-west, around (128 to 608, 1088 to 1216)): the dark alley (`lab_alley_lit`, chunk 5 adds its brazier), the night-only Lab Watchman and day-only Lab Porter (`dialogue/lab_night.dialogue`, the watchman's lines use `phase()`), and two caches, `lab_day_cache` and `lab_night_cache`. `CacheSpot` reads its phase from the cache catalog, else from its own `phase` export (the Lab's caches are not in the catalog).*

*Chunk 0 implementation notes (no rule changes; choices flagged for veto):*

- *(a) **Stamps are saved under the id that gave them; aliases compare.** `StampBook.canonical()` maps each notary to its quest (`notary_bakers_row` → `collateral`, `notary_bureau_terrace` → `pending_deceased`, `notary_gilded_heights` → `off_with_his_head`); `has_stamp`, `can_stamp` and `DialogueContext.stamped` compare canonical ids, so a notary and its quest stamp once between them. Live stamps keep the id given (so every Slice 3 test that expects `notary_bakers_row` on the slip is untouched); only the migration rewrites ids.*
- *(b) **The migration always swaps notary stamps,** also on a kept slip (where they no longer matter). Section 4.12 asked only for unfinished slips; swapping both keeps the data uniform and changes nothing a player sees. Non-notary sources (`debug_N`) are kept. A file with no `version` counts as current and is not migrated (the existing reading rule).*
- *(c) **Horace on old saves:** a version 1 or 2 save with `first_poop_seen` gets `poops_dropped = 1` and `over_quota_due_citadel`, even when the first poop fell in the Test Field (Slice 2), because the region is not on record; Horace then waits at the next Citadel rest. Not set when `quest_over_quota` has started.*
- *(d) **The Flare Round is an upgrade with a stat:** `UpgradeCatalog` requires every upgrade to have an effect, so `gs_flare_round` raises `gunslinger.flare_round` from 0 to 1 (`UpgradeStats.FLARE_ROUND`); chunk 5's kit reads it. It is `optional = true` (not needed for the main path).*
- *(e) **`requires_also` and `requires_items`** are new `UpgradeDef` fields (the old single `requires` stays). An upgrade whose items are not all held is **off the shelf**: `UpgradeState.is_on_shelf` is false, the Gunsmith's shop does not list it, and `is_unlocked` is false. `UpgradeState.held_items` is the save's own key item list (shared, like `owned`), so giving or taking the Formula shows at once.*
- *(f) **`counters`** is a top-level save key (`StringName` → whole number, at least 0), written as JSON integers; bad entries are dropped on read. Tobin's hero is read only with a kill number above 0.*
- *(g) **Catalog data:** the cache catalog marks its 8 new spots `new_spot = true` (6 gag-shop interiors, `drainage_ditch`, `kitchen_sluice`); a test checks that the 16 others exist as `CacheSpot`s in `citadel.tscn` and the 8 new ones do not yet (chunk 17 places them). `funicular_trestle` (4660, 5600) is in Baker's Row. Hero spots carry their position and reward text; camp residents carry quest ids that chunks 6 to 16 must use: `quest_collateral`, `quest_kill_34`, `quest_skeleton_closet`, `quest_en_garde`, `quest_death_and_taxes`, `quest_over_quota`, `quest_light_tax`, `quest_overtime`.*
- *(h) **Tests updated, not weakened** (planned schema changes): the version asserts (2 → 3) in `save_v2_test`, `save_data_test`, `save_migration_test` and `slice3_acceptance_test`; `save_codec_test`'s schema lists gain the version 3 keys; `save_v2_test` and `slice3_acceptance_test` now check every Slice 2 value inside `flags` and `regions` key by key (the migration adds a flag and regions gain keys) instead of comparing the whole dictionary; `save_v2_test` compares a migrated Slice 2 save with `SaveFixture.migrated_to_v3(slice2_save())`; `quest_def_test` lists 8 objective types; `slice2_tuning_test` and `game_state_test` expect the Flare Round as the fifth catalog entry, and `slice2_tuning_test` still checks the first four against the Slice 2 table; the Gunsmith fixture's base values include the new stat.*
- *(i) **Tooling:** Godot 4.7.2 was fetched fresh for this session. `tools/test.sh dev` ignores a path argument (it always runs `test/unit` and `test/scene`); run single files with the full command in `docs/TESTING.md`.*

*Planned rule changes from earlier slices (approved in the Slice 4 Grilling Log, 13 Dec 2026):*

- *Slice 3 section 2, "Stamps": "any Citadel side quest can give a stamp" narrows to exactly three (Collateral, Pending Deceased, Off With His Head). The stand-in notaries are removed in chunk 8.*
- *Slice 3 section 1, "Out of scope": Citadel final art and audio move from Slice 4 to Slice 5.*
- *Slice 3 chunk 20: the playtest checklist and hand timings are waived as a gate; chunk 19 here answers them.*
- *Hero Moves doc: Gunslinger hold E becomes the Flare Round once owned; tap E stays Fan Volley (fires on release once the master is owned, section 2).*
