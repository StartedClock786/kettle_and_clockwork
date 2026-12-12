# Kettle & Clockwork: Slice 3 Implementation Plan

*Paste this document at the start of a new thread, together with the Slice 1 and Slice 2 Implementation Plans (their architecture rules, technical decisions and Changes logs still apply). The decisions behind this plan are in the Slice 3 Grilling Log (7 Dec 2026) and the Citadel Area Grilling Log (7 Dec 2026). Every number and rule below is a decision, not a suggestion. Where a value is "tunable", it is a default that lives in a data resource and can change without touching code.*

## 0. Prerequisite gates

1. **Slice 2 done.** The user declared Slice 2 complete on 7 Dec 2026. Before chunk 0: the Slice 2 chunk status table is brought up to date and the commit is tagged `slice2-economy`.
2. **Kill-count measurement** from Slice 2 chunk 11 (kills on a thorough Test Field clear, time, Cores at the end) is recorded in the Slice 2 plan **before chunk 17** (the Citadel's combat content). Chunks 0 to 16 do not need it.
3. **Citadel Area Design doc** (`claude/Kettle & Clockwork Citadel Area Design.md`, drafted 7 Dec 2026) is approved **before chunk 16**. It must list everything section 4.13 asks for. Chunks 0 to 15 do not need it; they are built and tested in the Lab scene.
4. **Vampire Rescue Quest doc** (from the Vampire quest thread) is approved **before chunk 18**. If it is not ready, chunk 18 builds the stand-in quest in section 4.8 and the real one replaces it later.

*Gate 1 passed 7 Dec 2026: the Slice 2 status table is up to date. `slice3` branches from `slice2` at `c5bafc7`, which includes the Slice 2 chunk 11 tests; the `slice2-economy` tag is on the earlier commit and is not on the remote (see the chunk 0 notes).*

*Gate 3 passed 12 Dec 2026: the user approved the Citadel Area Design doc as written, with its five review items as proposed (the siege's group A stays on the stair, the Whipple septuplets, the 25 shells, the four Audit Notices, 17 signposts). Chunk 16 may start; chunk 17 still needs gate 2.*

## 1. What we are building

Slice 3 is the **first real region**: the Gilded Citadel, a big, explorable tiered hill city with the castle at its top, its own small ecosystem, a third playable hero, the first boss and the first Foreclosure Seal. It proves that the game's systems carry a whole region, and that the main path is fun from start to finish. Everything is **greybox** (placeholder art); final art, audio, side quests and filled-in interiors are Slice 4, "Citadel polish".

**Scope:**

1. **Roster and party selection:** three recruitable heroes; in 1P you pick any 2 at a Campfire.
2. **The Vampire:** a full third kit (claw and bleed, life-steal bite, dash-strike, longer dash).
3. **Two new enemy bases:** the **Shooter** (ranged) and the **Heavy** (slow, big HP, staggerable).
4. **Garlic,** an enemy attribute with three visible sources that counter the Vampire; the **Garlic-Censer Monk** is the censer carrier.
5. **Roaming patrols, enemy leash and off-screen sleep,** so a big city works.
6. **Dialogue** (Dialogue Manager addon, Banjo-Kazooie style box) and a **quest system** (pure `QuestState`).
7. **Citizens** wandering the city and scattering from fights.
8. **Carriage fast travel** (all fast travel moves here, between and inside regions).
9. **City map** at Campfires and carriage stops, plus **signposts**.
10. **The Appointment Slip:** 3 stamps open the Tax Office. In Slice 3 the stamps come from 3 stand-in notaries; from Slice 4 they are side-quest rewards.
11. **Boss: the Clockwork Tax Collector** (3 phases) in his own arena inside the Great Tally.
12. **The first Foreclosure Seal,** handed to the Bridge-Keeper, who lowers the bridge toward the Whispering Briar.
13. **The Citadel greybox:** the whole area at full size (about 70 screens), districts, interiors as shells, combat content, Campfires, carriage stops, the funicular and lifts, the Loot Runner.
14. **The Vampire rescue quest** (main path, optional for the boss).
15. **Save version 2** with migration from Slice 2 saves.

**The loop to prove:** New Game → walk from camp into the Citadel on foot → explore the districts, meet citizens, unlock carriage stops, read the map → fight clusters and patrols (garlic keepers, Shooters, Heavies) → collect 3 stamps → the Tax Office clerk accepts the Appointment Slip → beat the Tax Collector → give the Seal to the Bridge-Keeper → the bridge lowers. Alongside: free the Vampire, pick him at a Campfire, and feel garlic change how he plays.

**Definition of done for Slice 3:**

1. All chunks below are complete and the full suite (Slices 1 to 3) is green from the CLI.
2. The main-path integration test (chunk 20) runs from New Game to the lowered bridge with scripted input, with and without the Vampire.
3. A Slice 2 save loads in Slice 3 and keeps its wallet, upgrades, kill counts and Test Field progress.
4. Quitting and continuing at any step of the main path restores the identical state.
5. The tuning panel can change every value in section 4.
6. The playtest checklist and the timing measurement in chunk 20 are filled in.

**Out of scope (deliberately deferred):** all side quests and the stamps as their rewards (Slice 4), filled-in interiors and gag-shop content beyond shells (Slice 4), time of day and the Citadel's completionist layer (Slice 4), hidden cache contents (Slice 4; Slice 3 only reserves their spots), final art and audio, the Gunsmith rescue quest, the Minotaur bounty, the other merchants (including the Blood Alchemist, so no Vampire upgrades), other regions beyond the bridge stub, 2P split-screen rendering (its own slice), a currency for shops (idea: copper coins, later), gamepad bindings, multiple save slots, a settings menu, a pause-menu map, the Overworld.

## 2. Decisions taken in this plan (veto any before chunk 0)

The Grilling Logs hold the user's decisions. These fill the gaps they left:

| Topic | Decision |
| --- | --- |
| Total length | **Banjo-Tooie size, raised** (user, 7 Dec 2026). **Per region:** about **4 to 5 hours at 100%** (main path **60 to 90 minutes**, plus side quests, Audit Notices and exploring); **speedrun about 15 to 20 minutes**. **Whole game:** about **26 to 30 hours at 100%**, speedrun about **1.5 to 2 hours**. The Slice 3 main path targets **45 to 75 minutes** for a first-time player, because the stand-in notaries are quicker than the stamp-giving side quests that replace them in Slice 4; chunk 20 measures it. |
| Stamps | The Appointment Slip needs **exactly 3 stamps**. Stamps are only handed out while the slip has fewer than 3; after that, nobody gives one. **In Slice 4 any Citadel side quest can give a stamp** (the user's "can be from everyone"); in Slice 3, three temporary **stand-in notaries** give them (section 4.10). Which side quests carry a stamp is decided in Slice 4. |
| Party change | Choosing the party at a Campfire does **not** heal. A **Rest heals and revives the whole roster**, benched heroes included (Zero Exhaustion rule). A benched hero keeps its HP until a rest. |
| Life-steal | Unlimited (no cap per fight or per time), but it **never heals above max HP** and **only the bite steals life**. |
| Bleed credit | Bleed damage counts as the Vampire's damage; a bleed kill is credited to the Vampire (barks, quips, `last_killer`). |
| Leash return | A leashed enemy walks home at 1.5× speed, is **untargetable while returning**, and **heals to full** at home. If every member of a cluster leashes home, the cluster goes dormant again and a running Audit Notice challenge on it **fails** (VOID). |
| Boss doors | The arena doors **lock** during the fight. A wipe ends it, the boss resets, the party respawns at the last rested Campfire. |
| Boss adds | Adds spawned by the boss have `counts_for_loot = false` and drop nothing. |
| Flags | Saved `flags` becomes an open dictionary (quest and world flags); the Slice 2 rule "unknown flags are dropped" ends. |
| Quest log | No HUD quest log. The Campfire **Ledger** gains an **Errands** page: one line per active quest with its current step. |
| Key items | Saved as a list (Appointment Slip, Foreclosure Seal). Shown only on the Errands page. |
| New layer | Collision layer **8 `npcs`** for citizens and talkable NPCs. Enemies and player attacks never hit it. |
| Off-screen sleep | Enemies and citizens farther than **1600 px** (`sim_radius`) from every player do not process (no movement, no attacks, no timers). Clusters still wake normally because a sleeping enemy is never within aggro range. |
| Linked wake | A cluster may be split into **sub-groups**; a sub-group with a `wake_link` wakes when its linked sub-group has lost **50%** of its members (`link_wake_fraction`, tunable), or normally by aggro, whichever is first. The whole cluster still counts as one cluster (one `cluster_cleared`, one Audit Notice whose timer starts at the first wake). Used by the Outer Ward's gatehouse siege. |
| Dialogue addon | **Dialogue Manager 3** (Nathan Hoad, MIT). Its asset listing targets Godot 4.4+; chunk 0 must prove it runs on the project's **Godot 4.7.2**, headless, with gdUnit4. If it does not, the fallback is our own minimal runner (`DialogueScript`, section 4.7) with the same file layout, decided in chunk 0. *(Chunk 0: v3.10.5 passes; no fallback.)* |

## 3. Architecture additions

All Slice 1 and Slice 2 rules still apply. Additions:

1. **New pure classes under `src/core/`:** `RosterState`, `BleedState`, `LifeSteal`, `ShooterBrain`, `HeavyCycle`, `GarlicRules`, `LeashRule`, `PatrolPath`, `SimRadius`, `QuestState`, `QuestRules`, `StampBook`, `CarriageNet`, `CitizenBrain`, `BossPhases`, `ForeclosureGrid`, `MapModel`, `WakeLink`. None reference `Node`.
2. **Dialogue never decides rewards.** `.dialogue` files may read anything through `DialogueContext` and may set flags and advance a quest stage through it, but **rewards are only paid by `QuestRules` when a stage completes**, from the `QuestDef` data. A search test enforces that no `.dialogue` file calls a wallet, upgrade, key-item or recruit function.
3. **`DialogueContext`** is the only object dialogue sees: `active_hero`, `party`, `roster`, `flag(name)`, `set_flag(name)`, `quest_stage(id)`, `advance_quest(id)`, `has_item(id)`, `stamps()`. Hero reactions are conditions on `active_hero`.
4. **Hero kits stay data-driven.** The Vampire is `VampireKit` + `vampire_stats.tres` + matchup rows; `HeroKits.create` learns the id. Nothing in the Brute or Gunslinger kits changes.
5. **Enemy attributes are components, not subclasses.** Garlic is a `GarlicSource` child node configured by an enum on the enemy; any base can carry it.
6. **One region scene, many districts.** The Citadel outdoor area is one `Region` scene; districts are `District` nodes (id, name, rect) used by the map, citizens and the sim radius. Interiors are separate `Region` scenes reached through `RegionGate` doors (Slice 2's router, unchanged).
7. **Travel lives in `CarriageNet`**, not in the Campfire. `WorldMap` gains carriage stop ids → scene and spawn marker. **Shortcuts** (the funicular and lifts) are in-scene `Shortcut` props, not carriage stops: a ride moves the rig along a path inside the same scene.
8. **2P-readiness (extends Slice 2 rule 8):** party selection is per player; dialogue opens on the rig of the player who interacted; the boss targets the nearest player; citizens scatter from any player's fight; carriage and map menus are per rig. The later 2P slice adds "both players near each other" for boss and quest starts (Grilling Log note).
9. **Points of interest:** every node that gives a screen a reason to exist (cluster, patrol, door, landmark, shortcut end, Campfire, stop, signpost, citizen waypoint, notary, quest NPC, reserved cache spot) joins the `poi` group, for the one-reason-per-screen test (section 4.13).

**New folders:** `res://src/quests/` (QuestDirector, Talkable, notaries), `res://src/npcs/` (Citizen, Coachman, BridgeKeeper), `res://src/boss/` (TaxCollector, arena), `res://src/world/` (Shortcut), `res://dialogue/` (`.dialogue` files), `res://scenes/regions/citadel/` (outdoor area and interiors), `res://scenes/lab.tscn` (systems test bed).

**Collision:** layer 8 `npcs` (new). Enemy bullets are on `enemy_attacks`, masking `players` and `world`.

## 4. Gameplay specification and tuning defaults

### 4.1 Roster, party and Campfires

- **Roster:** heroes the save has recruited. New Game: Brute, Gunslinger. The Vampire joins when his rescue quest completes (`hero_vampire_recruited`).
- **Party (1P):** any 2 heroes from the roster, in any order; the first is active when you leave the Campfire. Default party: Brute, Gunslinger. With only 2 recruited heroes the Party page still shows (swap order only).
- **Campfire menu:** *Rest*, *Party*, *Map* (only where the region has a map), *Ledger* (pages: Audit Ledger, Errands). **Travel is removed** (rule change, section 7).
- **Party page:** move up/down selects a hero, Interact toggles it in or out (at most 2, at least 1 must be alive or the page refuses to close), a second press on a selected hero moves it to the front. Dash or `ui_cancel` confirms and closes. Changing the party does not heal; the active hero's cooldowns follow it.
- **Rest:** as Slice 2, plus heals and revives **every roster hero**.

### 4.2 The Vampire (resource `vampire_stats.tres`)

| Value | Default |
| --- | --- |
| Max HP | 100 |
| Move speed | 175 px/s |
| Dash | 130 px over 0.18 s, cooldown 1.2 s, invulnerable (Slice 1 rule; bullets: section 4.3) |
| Basic: Claw | 70° arc, 44 px reach, wind-up 0.06 s, active 0.10 s, damage 9, interval 0.30 s, **1 target** (like the punch), adds **1 bleed stack** |
| Bleed | 3 damage per second per stack for 4 s, **max 3 stacks**, a new stack refreshes the duration; ticks every 0.5 s |
| Signature tap: Bite | on the nearest targetable enemy within 56 px (aim-assisted), damage 16, **heals 50% of damage dealt** (after matchups); no target in range = no bite, no cooldown |
| Signature hold: Dash-strike | hold 0.4 s, release: lunges 160 px along the aim in 0.2 s, invulnerable, hits **every** enemy it passes for 14 and adds 1 bleed stack each |
| Signature cooldown | 5.0 s, shared by bite and dash-strike, starts on release |

- One press = one claw (Slice 2 attack rules, `AttackTrigger`, buffer 0.10 s).
- Bleed ticks bypass shields (internal damage); the claw itself is absorbed by a shield like a punch.
- **Matchups (Vampire):**

| vs | Dealt | Taken |
| --- | --- | --- |
| Walker | 1.00 | 1.00 |
| Shielded | 0.85 | 1.00 |
| Flyer | 1.15 | 0.90 |
| Digger | 1.00 | 1.00 |
| Shooter | 1.00 | 1.20 |
| Heavy | 1.00 | 1.15, and **bleed ×1.5** |

### 4.3 Shooter (resource `shooter_stats.tres`)

| Value | Default |
| --- | --- |
| HP | 30 |
| Speed | 60 px/s |
| Behaviour | keeps a distance of 160 to 240 px from the nearest player (steps back if closer, closes in if farther), strafes slowly |
| Telegraph | **stops, glows 0.5 s, fires one bullet** at the player's position at the start of the glow |
| Bullet | 180 px/s, range 400 px, damage 8, stopped by walls |
| Interval | 2.2 s from shot to shot |

- **Dash through bullets: half damage.** An enemy bullet that hits a dashing hero deals 50% (`dash_bullet_mult`). **Only enemy bullets**; melee and every other hit are still fully dodged by the dash.
- **Bullets cannot be destroyed** (punches, shockwaves and bullets pass through them).
- **Matchups:** Brute dealt 1.00, taken 1.20; Gunslinger dealt 1.15, taken 1.00; Vampire as section 4.2.

### 4.4 Heavy (resource `heavy_stats.tres`)

| Value | Default |
| --- | --- |
| HP | 160 |
| Speed | 45 px/s |
| Attack | ground slam: wind-up 0.9 s (red flash plus a red circle on the ground), radius 60 px around a point 30 px ahead, damage 22 |
| Interval | 2.5 s |
| Knockback | immune to normal knockback |
| Stagger | the Brute's **charged Shockwave** staggers it for 1.2 s: interrupts a wind-up, it stands still and takes normal damage |

- **Matchups:** Brute dealt 1.00, taken 0.85 (plus stagger); Gunslinger dealt 0.80, taken 1.20; Vampire dealt 1.00, taken 1.15, bleed ×1.5.

### 4.5 Garlic (resource `garlic_tuning.tres`)

`Enemy.garlic` = `NONE`, `RING`, `BULLETS` or `CENSER`. Effects apply to **the Vampire only**; other heroes are unaffected.

| Source | Carriers | Tell | Effect on the Vampire |
| --- | --- | --- | --- |
| Ring | garlic chasers (Walkers) and Heavies | yellow ring on the floor around the enemy, radius 72 px, moves with it | **life-steal is 0** while he stands inside any ring |
| Bullets | garlic Shooters | yellow bullets | a hit **blocks his bleed from applying for 3 s** (existing stacks keep ticking) |
| Censer | Garlic-Censer Monks (Walker base, own sprite) | swinging censer, yellow cloud radius 96 px | **+20% damage taken** while inside a cloud (does not stack with several clouds) |

- A ring or cloud disappears when its carrier dies. Garlic ends on death; nothing lingers.
- A small yellow icon over the Vampire's head shows each effect while it is active (world space, no HUD).
- About **one third** of the Citadel's enemies carry garlic (chunk 17 checks the count; the area doc's layout has 31 of 91, 34%).

### 4.6 Patrols, leash, sleep and linked wake

- **Patrol groups:** 1 to 3 enemies walking a `PatrolPath` (a hidden `Line2D`, looping or back-and-forth) at 70% of their speed. A patrol is an `EncounterCluster` with a path: same per-member aggro (200 px), same `cluster_cleared`, same reset on rest, **no first-clear base material**, no Audit Notices. Kills count toward the region's kill count (Grilling Log).
- **Leash:** an awake enemy farther than **900 px** (`leash_radius`) from its home point (its placed position, or the nearest point on its patrol path) gives up: a grumble puff, walks home (section 2 rules), then stands dormant (cluster) or resumes its path (patrol). It can be woken again normally.
- **Sleep:** section 2 (`sim_radius` 1600 px).
- **Linked wake:** section 2. `WakeLink` (pure) decides when a linked sub-group wakes; a leash or reset puts every sub-group back to dormant.

### 4.7 Dialogue

- **Box (Banjo-Kazooie style):** a box at the bottom of the screen with the **speaker's name** on top and the text below, typed out at 40 characters per second. A small **"…" bubble** pops over the speaker's head in the world while they talk, so you can see who it is. Placeholder portraits are not needed.
- **Controls:** Interact finishes the typing, then advances. Dash skips to the end of the current line. Choices: move up/down, Interact picks. The player is held still (`Player.modal`).
- **Ambient lines** (citizens, barks): Slice 2's speech bubbles, never the box.
- **Hero reactions:** only the **active** hero answers (`if active_hero == "brute"` lines).
- **Talkable:** an NPC component (on `npcs`) with `dialogue_file`, `start_title` and an Interact prompt; the nearest-interactable rule from Slice 2 picks it.
- **Fallback runner (only if Dialogue Manager fails chunk 0):** `DialogueScript`, a pure parser for a subset: `~ title`, `Name: line`, `if`/`elif`/`else` on `DialogueContext` values, `- choice => title`, `do set_flag(...)`, `do advance_quest(...)`, `=> title`, `=> END`.

### 4.8 Quests

- **`QuestDef`** (resource): id, name, stages. Each stage has one objective and an optional on-complete: flags to set, key items to give or take, a reward.
- **Objective types:** `TALK(npc_id)`, `REACH(area_id)`, `CLEAR(cluster_id)`, `COLLECT(item_id)`, `DEFEAT(boss_id)`, `FLAG(name)`.
- **Rewards** (only from `QuestDef`, paid by `QuestRules`): Cores, Shards, key items, stamps (through `StampBook`), recruit hero.
- **`QuestState`** (saved): quest id → stage index and done flag. A quest starts when its first stage's objective is first offered (usually a `TALK`).
- **Errands page** (Campfire Ledger): one line per active quest, its current stage's short text.
- **Stand-in Vampire rescue** (only if the Vampire quest doc is not ready by chunk 18), in **the water gaol behind the great falls at Floodgate Wharf** (area doc section 6): TALK to the Vampire through the falls → TALK to the miller at his wheel on Baker's Row (sets `mill_wheel_stopped`; the falls dry up and the gaol door opens) → CLEAR the Garlic Keepers cluster at the foot of the falls → TALK to the Vampire in the gaol → recruit. Six hero reaction lines, placeholders.

### 4.9 Citizens and carriages

**Citizens** (`Citizen`, layer `npcs`):
- Wander between waypoints inside their `District` at 50 px/s, pause 1 to 3 s at each (deterministic spread, no RNG).
- **Scatter:** when any awake enemy is within 200 px, or a player attack lands within 200 px, they run away from it at 140 px/s, then go back to wandering after 3 s of calm. They are never hurt and never targeted.
- **Ambient lines:** a citizen within 60 px of a player says one of its lines in a bubble, at most once per 20 s per citizen.

**Carriages:**
- **`CarriageStop`:** id, region, display name, a coachman (`Talkable`), a spawn marker, and a `CarriageStyle` (cosmetic per region). Camp's stop is unlocked from New Game.
- **Coachmen:** each region has one **coachman family** of identical siblings, one per stop (the Citadel: the septuplets Primus to Septimus, area doc section 3). `Coachman` has `family` and `first_name`; they share one sprite per family.
- **Unlock:** talking to a coachman for the first time unlocks his stop (saved). The first trip into the Citadel is on foot.
- **Travel menu** (Interact the coachman after unlocking): unlocked stops grouped by region; the current stop is marked "(here)"; picking one fades out and calls `SceneRouter.go_to(scene, spawn)`. Travel does not rest and does not move the respawn point.

**Shortcuts** (`Shortcut`, in-scene): the Citadel's grand funicular and 2 secret lifts (area doc section 2.1). Each has a top end and a bottom end and a saved flag. **Locked until used from the top:** before that, the bottom end is a closed gate with a sign. Once unlocked, Interact at either end rides to the other: the rig is modal and moves along the shortcut's path (funicular about 8 s, lifts about 3 s), no scene change, no fade. Riding does not rest and does not move the respawn point.

### 4.10 Map, signposts and the Appointment Slip

- **City map:** opened from the Campfire menu and at every carriage stop (a framed map on a post). `MapModel` draws district rects (greybox), **visited districts** with their names, unvisited ones greyed as *"UNSURVEYED"*, plus discovered Campfires, unlocked carriage stops, unlocked shortcuts, the Tax Office and a **you-are-here** marker. A district counts as visited the first time a player enters it (saved).
- **Signposts:** a post prop with a short label shown when a player is within 80 px (world space).
- **Appointment Slip (`StampBook`):** 3 slots. `give_stamp(source_id)` adds a stamp only if the slip has fewer than 3 and this source has not stamped yet. Stamps are saved per source.
- **Stand-in notaries (Slice 3 only):** three placeholder NPCs, each in a different district at the place the area doc marks for a future stamp-giving side quest. One short dialogue each, then a stamp. They are tagged `temporary_stand_in` and Slice 4 removes them. A search test lists them, so none survives Slice 4 by accident.
- **Tax Office door:** the Keep gate. A clerk at the door. Without 3 stamps: *"Appointment only."* (and a different line per stamp count). With 3: he takes the slip (key item removed, `appointment_kept` set) and the gate opens for good.

### 4.11 Boss: the Clockwork Tax Collector (resource `tax_collector_stats.tres`)

Arena: **the Great Tally Works**, its own interior scene inside the Great Tally in the Keep, about 30 × 20 tiles among the gears; doors lock on entry.

| Value | Default |
| --- | --- |
| HP | 900 |
| Phases | 1: 100–66%, 2: 66–33%, 3: 33–0% |
| Speed | 55 px/s |
| Ledger shield | front arc ±60°, absorb 60% (reuses `ShieldState`); the Brute's charged Shockwave breaks it for 6 s; bullets do not chain from the front |
| Stamp slam | red circle radius 70 px under the target, telegraph 0.8 s, damage 24 |
| Coin fan | 7 coins across 70°, 220 px/s, damage 8 each, enemy bullets (dash half damage applies) |
| Weak window | after every stamp slam: **2.0 s "filing"**, stands still, ledger lowered (no shield), takes ×1.5 damage |
| Phase 2 adds | whistles in 3 garlic Militia Walkers every 15 s, at most 4 alive, `counts_for_loot = false` |
| Phase 2 suction | 0.6 s telegraph (coin vortex), then pulls every player within 300 px toward him at 90 px/s for 2.5 s |
| Phase 3 foreclosure | every stamp slam also stamps a 2 × 2 tile patch **FORECLOSED**: standing on it deals 10 damage per second; patches never cover more than 40% of the arena floor; all patches vanish on a wipe or his death |
| Rhythm | phase 1: slam, coin fan, repeat; phase 2 adds suction every third action; phase 3 actions 20% faster |

- **Boss bar:** his name and an HP bar at the bottom centre while the fight runs, the one HUD exception, gone when he dies.
- **Matchups:** 1.00 both ways for every hero (bosses use the same table; no rows means 1.0).
- **Death:** stamps "PAID" on himself, drops the **Foreclosure Seal** (key item) and **1 Core** pickup, sets `boss_tax_collector_defeated`. Not counted toward the kill count.
- **Re-entry:** the arena is empty except his **ledger lying on the floor**; Interact reads a gag line. No rematch.
- **Wipe:** standard (last rested Campfire), boss full HP, adds and patches gone.
- **The Tally stops** when he dies (the face freezes at the region kill count; Slice 3 only freezes the face, the city-wide consequences are Slice 4).

### 4.12 The Seal and the Bridge-Keeper

- The Bridge-Keeper (NPC, `Talkable`) stands by the raised drawbridge at the east edge of Floodgate Wharf, with a foreclosure notice nailed to it. Before the Seal: a line about his foreclosed bridge. With the Seal: he takes it (key item removed), stamps his notice VOID, the bridge lowers (an animation of about 2 s) and `bridge_citadel_lowered` is saved.
- The far side is a short stub (about 20 tiles) ending in a sign: *"WHISPERING BRIAR — Closed for audit. Reopening soon."*
- This is the DK64-style rule: **each region's Seal goes to a different person** whose foreclosure it voids.

### 4.13 The Citadel greybox (what the Citadel Area Design doc must define)

The area doc (`claude/Kettle & Clockwork Citadel Area Design.md`) decides the content. This plan fixes only what the code needs, and what the doc must contain:

1. **Districts:** id, name, rect, and how they connect (no loading between them). *(Area doc: 7 districts in a pyramid, about 70 screens.)*
2. **Campfires:** more than 2 (user), positions. *(Area doc: 5, all on the Grand Stair.)*
3. **Carriage stops:** one per district, positions, and **the region's coachman family** (one family name plus one first name per stop). *(Area doc: 7 stops, the septuplets Primus to Septimus.)*
4. **Combat content:** encounter clusters (fewer than Slice 2's density, each special), patrol groups, about one third garlic, the Loot Runner (1, with 3 spawn points), Audit Notices with their templates, linked sub-groups where used.
5. **Interiors:** every enterable building (gag shops, houses, the water gaol, the Great Tally Works boss arena), with what each holds in Slice 3 (shell only, or content). The Tax Office is the Keep gate, not an interior. *(Area doc: 42 interiors, 25 shells plus 17 quest and story buildings.)*
6. **Citizens:** count and districts.
7. **The three stand-in notary spots** (future stamp-giving side quests).
8. **Signposts and landmarks.**
9. **The entrance from camp** (on foot, through camp's east gate) and **the bridge** with the Bridge-Keeper.
10. **Size against the length target:** the area must hold a 60 to 90 minute main path and, with Slice 4's side quests, **4 to 5 hours at 100%** (section 2). Dense and surprising, not padded: **every walkable 1280 × 720 cell holds at least one `poi` node** (the one-reason-per-screen rule).
11. **Shortcuts:** the funicular and lifts, their ends and unlock rule.

**Kill-count target:** a thorough clear of clusters plus patrols should land at **80 to 100 kills**, unless the Slice 2 measurement says otherwise (gate 2). The area doc's layout has 91. Cores now come more from quests than kills (Grilling Log); chunk 17 checks the Core supply against the Gunsmith's needs.

**Spacing rules from Slice 2 still hold:** every cluster member at least 400 px from every member of another cluster or patrol path; the Runner's spawn points at least 400 px from every member. **New:** no patrol path within 400 px of the Grand Stair or any landing.

### 4.14 Save version 2

```json
{
  "version": 2,
  "roster": ["brute", "gunslinger"],
  "party": ["brute", "gunslinger"],
  "quests": { "quest_vampire_rescue": { "stage": 0, "done": false } },
  "key_items": [],
  "stamps": [],
  "carriage_stops_unlocked": ["camp"],
  "districts_visited": [],
  "flags": { "...": true }
}
```

(Only the new or changed keys are shown; every Slice 2 key stays. Shortcut unlocks are flags: `shortcut_funicular`, `shortcut_lift_a`, `shortcut_lift_b`.)

- **Migration:** a version 1 save loads with the new keys at their defaults and is written back as version 2 on the next save. Nothing from version 1 is lost.
- `flags` is an open dictionary (section 2).
- `campfires_discovered` stays (respawn and ledger); Travel no longer reads it.

### 4.15 Tuning panel additions (F1)

New sliders: every value in sections 4.2 to 4.6, 4.9 (citizen speeds and scatter radius, shortcut ride times) and 4.11, plus `dash_bullet_mult`, `leash_radius`, `sim_radius` and `link_wake_fraction`. New buttons: **Recruit Vampire**, **+1 Stamp** (from a debug source), **Give Seal**, **Go to Lab**, **Go to Test Field**, **Unlock all carriage stops**, **Unlock all shortcuts**, **Visit all districts**. The F2 overlay adds: garlic effects active on the Vampire, active quest stages, stamps, and the count of sleeping enemies.

## 5. Test strategy

Same as Slices 1 and 2. Additions:

- **The Lab scene** (`scenes/lab.tscn`, reachable from F1) is the test bed for every system chunk (1 to 15): a flat area with spawn points, a Campfire, a carriage stop, a short shortcut and a few districts. Scene tests use it instead of the Citadel, so they do not break when the area layout changes.
- **Dialogue tests** run `.dialogue` files headless through `DialogueContext` with a fake player, and assert lines, conditions and flags. A search test checks that no dialogue file calls a reward function (rule 2).
- **Quest tests** drive `QuestState` through every objective type and assert that rewards are paid exactly once, by `QuestRules` only.
- **Layout tests** for the Citadel read the scene and assert the area doc's rules (area doc section 11: spacing, patrols clear of the stair, garlic share, every district has a carriage stop, map rects cover every walkable tile, one `poi` per walkable cell).
- **The main-path integration test** (chunk 20) uses scripted input and debug-free play, with and without the Vampire.

## 6. Implementation chunks

Do them in order; do not start a chunk while the suite is red.

### Chunk 0: Branch, addon check, resources, layers, Lab

- Branch `slice3` from `slice2-economy`. Install Dialogue Manager 3 (latest 3.x) and prove it on Godot 4.7.2: the editor plugin loads, a `.dialogue` file compiles, and a headless gdUnit4 test runs one line with a condition and a mutation. **If it fails**, record why in the changes log and use the fallback runner (section 4.7). Add resource scripts and `.tres` defaults: `vampire_stats`, `shooter_stats`, `heavy_stats`, `garlic_tuning`, `tax_collector_stats`, `QuestDef`, `CarriageStyle`. Layer 8 `npcs`. Matchup rows for the Vampire, Shooter and Heavy. Save version 2 with migration. The Lab scene.
- **Tests:** `Tuning` loads every new default; matchup table has every hero × enemy row from sections 4.2 to 4.4; a v1 save (Slice 2 fixture) loads into v2 with all its data and the new defaults, and writes back as v2; a v2 round-trip keeps every new key; unknown flags are now kept; the addon test (or the fallback's parser test) passes.
- **Acceptance:** suite green; Slice 1 and 2 tests untouched and green.

### Chunk 1: Roster and party selection

- `RosterState` (pure: recruited heroes, party of 1 to 2, order); `PartyState` built from the party selection; Campfire Party page; Rest heals the whole roster; Travel removed from the Campfire menu (rule change).
- **Tests:** any 2 of 3 in any order; the first is active on leaving; at least one living hero required; party change does not heal; benched heroes keep HP until rest; rest heals and revives benched heroes; Campfire menu has no Travel; the Slice 2 Travel tests are retired with a note in the changes log, not deleted silently; 2 rigs each pick their own party.
- **Acceptance:** suite green; manual: in the Lab, recruit the Vampire (F1), choose Vampire + Brute, leave, swap.

### Chunk 2: Vampire kit

- `BleedState`, `LifeSteal` (pure); `VampireKit` (claw, bite, dash-strike, longer dash); stats and matchups wired.
- **Tests:** claw hits one target and adds a stack; 3 stacks max, refresh on a new stack, ticks every 0.5 s for 3/s per stack; bleed kill credited to the Vampire; bite heals 50% of damage dealt after matchups, never above max HP, no bite without a target in 56 px; dash-strike hits every enemy along 160 px and adds a stack to each, invulnerable during; tap vs hold at 0.4 s; shared 5 s cooldown starts on release and ticks in the background; Heavy takes bleed ×1.5; claw absorbed by a front shield, bleed ticks not; one press = one claw.
- **Acceptance:** suite green; manual: in the Lab, bleed a Walker cluster and bite to heal.

### Chunk 3: Shooter and enemy bullets

- `ShooterBrain` (pure: distance band, strafe, glow, fire), `EnemyBullet`, dash half damage for enemy bullets only.
- **Tests:** keeps 160 to 240 px; glow 0.5 s then exactly one bullet at the position from the glow's start; 2.2 s interval; bullet range 400 px, stopped by walls; dashing hero takes 50% from a bullet and 0 from a melee hit; bullets cannot be hit or destroyed by punches, shockwaves or player bullets; matchup rows apply.
- **Acceptance:** suite green; manual: dodge and dash through Shooter fire.

### Chunk 4: Heavy and stagger

- `HeavyCycle` (pure: chase, wind-up, slam, stagger); ground circle telegraph; knockback immunity.
- **Tests:** wind-up 0.9 s then a 60 px slam for 22; 2.5 s interval; normal knockback ignored; the charged Shockwave staggers for 1.2 s and cancels a wind-up in progress; the tap wave and punches do not stagger; matchups and bleed ×1.5.
- **Acceptance:** suite green; manual: stagger a Heavy mid-swing with the Brute.

### Chunk 5: Garlic

- `GarlicRules` (pure), `GarlicSource` component (ring, bullets, censer), Garlic-Censer Monk scene, effect icons over the Vampire.
- **Tests:** ring: life-steal 0 inside, back to normal outside, ring follows its carrier and vanishes on death; garlic bullet: bleed cannot be applied for 3 s after a hit, existing stacks keep ticking; censer: ×1.2 damage taken inside, two clouds still ×1.2; no effect on the Brute or Gunslinger in any source; icons show and clear.
- **Acceptance:** suite green; manual: fight a mixed garlic group with the Vampire, then with the Brute, and feel the difference.

### Chunk 6: Patrols, leash and sleep

- `PatrolPath`, patrol groups on `EncounterCluster`, `LeashRule`, `SimRadius`.
- **Tests:** patrols walk their path at 70% speed and loop or reverse; patrol kills count, pay no base material, reset on rest; an enemy past 900 px from home leashes, is untargetable while returning, heals at home; a fully leashed cluster goes dormant and fails its running Audit Notice; enemies beyond 1600 px from every player do not move or tick, and wake normally; a Slice 2 cluster in range behaves exactly as before.
- **Acceptance:** suite green; manual: drag a patrol 2 screens and watch it give up.

### Chunk 7: Dialogue

- Dialogue box, "…" speaker bubble, `Talkable`, `DialogueContext`, choices, skip, modal hold; hero-reaction conditions.
- **Tests:** typing at 40 chars/s; Interact completes then advances; Dash skips the current line; choices pick the right branch; `active_hero` lines show only for that hero; `set_flag` and `advance_quest` work through the context; the reward search test (rule 2); the dialogue opens on the interacting rig only.
- **Acceptance:** suite green; manual: talk to a Lab NPC with each active hero.

### Chunk 8: Quest system

- `QuestDef`, `QuestState`, `QuestRules`, `QuestDirector` (listens for talk, area, cluster, item, boss and flag events), key items, Errands page.
- **Tests:** each objective type completes its stage; stages run in order; rewards paid exactly once, also across save and reload; key items given and taken; recruit-hero reward adds to the roster; Errands shows one line per active quest; quest state round-trips in the save.
- **Acceptance:** suite green; manual: a three-stage test quest in the Lab.

### Chunk 9: Citizens

- `CitizenBrain` (pure), `Citizen` scene, ambient lines.
- **Tests:** wander stays inside the district; scatter from an awake enemy or a landed attack within 200 px, back after 3 s of calm; never damaged by any attack; enemies never target them; ambient line once per 20 s per citizen; sleep beyond `sim_radius`.
- **Acceptance:** suite green; manual: start a fight in a Lab street full of citizens.

### Chunk 10: Carriages and shortcuts

- `CarriageNet` (pure), `CarriageStop`, `Coachman` (family and first name), travel menu, `CarriageStyle`, the camp carriage. `Shortcut` (section 4.9).
- **Tests:** camp stop unlocked at New Game; talking unlocks a stop once (saved); the menu lists only unlocked stops, grouped by region, "(here)" does nothing; travel lands at the stop's spawn in the right scene, keeps HP, does not rest or move the respawn point; style changes only the look; coachmen of one family share a sprite and differ by first name; a shortcut is locked from the bottom and unlocked by using it from the top (flag saved); once unlocked it rides both ways, holds the rig modal for its ride time, keeps HP and does not move the respawn point.
- **Acceptance:** suite green; manual: unlock two Lab stops and ride between them and camp; unlock and ride the Lab shortcut.

### Chunk 11: Map and signposts

- `MapModel` (pure), map UI (Campfire menu and carriage posts), districts visited, signposts.
- **Tests:** entering a district marks it visited (saved); unvisited districts show "UNSURVEYED"; Campfires, stops and shortcuts show only when discovered or unlocked; you-are-here follows the player; the map opens at a Campfire and a carriage post but not from the HUD; signpost label shows within 80 px.
- **Acceptance:** suite green; manual: open the map in the Lab.

### Chunk 12: Appointment Slip

- `StampBook` (pure), stand-in notaries (tagged), Tax Office door and clerk.
- **Tests:** a stamp only while fewer than 3, once per source; the clerk's line changes with the stamp count; with 3 he takes the slip and the door opens for good (saved); the search test lists every `temporary_stand_in` node.
- **Acceptance:** suite green; manual: collect 3 stamps in the Lab and pass the clerk.

### Chunk 13: The Clockwork Tax Collector

- `BossPhases`, `ForeclosureGrid` (pure), `TaxCollector`, arena scene, boss bar, adds, suction, drops, re-entry gag.
- **Tests:** phase changes at 66% and 33%; slam telegraph 0.8 s, damage 24; coin fan of 7 across 70°; ledger shield absorbs 60% from the front and breaks for 6 s on a charged Shockwave; weak window 2.0 s at ×1.5 with no shield; adds every 15 s, at most 4, not counted; suction pulls within 300 px only; foreclosed patches deal 10/s and never exceed 40% of the floor; doors lock during the fight; wipe resets everything; death drops the Seal and 1 Core and sets the flag; re-entry shows only the ledger; no rematch; solo-hero scene tests: the Brute alone, the Gunslinger alone and the Vampire alone each beat him within 5 minutes of simulated time with scripted play.
- **Acceptance:** suite green; manual: beat him with each starter pair.

### Chunk 14: Seal and Bridge-Keeper

- Bridge-Keeper, the drawbridge, the stub and its sign.
- **Tests:** without the Seal the bridge stays up and blocks; with it the Seal is removed, the flag saved, the bridge walkable; after reload the bridge is still down.
- **Acceptance:** suite green.

### Chunk 15: Lab acceptance

- One Lab run that uses every system together: party with the Vampire, mixed garlic group with a Shooter and a Heavy, a patrol leash, citizens scattering, a dialogue quest, a carriage ride, a shortcut ride, the map, 3 stamps, the boss, the Seal, the bridge.
- **Acceptance:** suite green; the systems are ready for the Citadel.

### Chunk 16: Citadel greybox I, the city

*Needs gate 3 (the Citadel Area Design doc).*

- The outdoor area at full size (area doc sections 1 to 4 and 8 to 10): the 7 districts in a pyramid, retaining walls, the Grand Stair and its landings, the 7 side routes, the Tally and its chains, the canals and falls (cosmetic), landmarks and tier colours, Campfires, carriage stops and the septuplet coachmen, signposts, map rects, the entrance from camp (camp's east gate now leads here; the Test Field moves to F1 only), the bridge and the Bridge-Keeper, **the grand funicular and the 2 secret lifts**, interior doors and shells, citizens, the three notary spots, reserved cache spots, every `poi` node.
- **Tests (layout):** every district has a carriage stop; every Campfire and stop is reachable on foot from the entrance (the Keep's once `appointment_kept` is set); map rects cover the walkable area; **every walkable 1280 × 720 cell holds at least one `poi` node**; the shortcuts are locked from below and unlock from the top; camp's gate leads here; the Test Field is reachable only from F1; every door leads to an existing interior and back.
- **Acceptance:** suite green; manual: walk the whole city, ride the funicular down from the Outer Ward.

### Chunk 17: Citadel greybox II, combat

*Needs gate 2 (the kill-count measurement).*

- Clusters, patrols, garlic share, Shooters and Heavies, Audit Notices, the Loot Runner, from the area doc section 5. **`WakeLink` and linked sub-groups** for the gatehouse siege (section 2, section 4.6).
- **Tests (layout):** spacing rules (section 4.13), including no patrol path within 400 px of the stair or a landing; garlic carriers are 30% to 37% of all enemies; total counted enemies within the area doc's target; Runner spawn points at least 400 px from every member; a scripted thorough clear reaches the kill-count target and enough Cores and Brass Scrap for the Gunsmith's required upgrades (with the Runner, quests not counted).
- **Tests (linked wake):** sub-group B wakes when A has lost 50% of its members, C when B has; aggro still wakes any sub-group directly; the siege is one cluster (one `cluster_cleared`, one Audit Notice) and its timer starts at the first wake; a leash or rest puts every sub-group back to dormant.
- **Acceptance:** suite green; manual: one thorough clear, write down kills and time.

### Chunk 18: Vampire rescue quest

*Needs gate 4, or builds the stand-in from section 4.8.*

- The **water gaol** behind the great falls at Floodgate Wharf (area doc section 6): the gaol interior, the miller at his wheel on Baker's Row, `mill_wheel_stopped` drying the falls and opening the gaol door, the quest data, dialogue with six hero reactions, the recruit reward.
- **Tests:** the quest runs stage by stage; stopping the wheel dries the falls and opens the gaol door (saved); the reward recruits the Vampire once; he appears in the Campfire Party page; the boss path does not require it (a test beats the boss with the quest untouched).
- **Acceptance:** suite green; manual: free him and take him into a garlic fight.

### Chunk 19: Interiors and gag shops pass

- Every interior from the area doc section 7 (**42**: 25 shells plus 17 quest and story buildings) as a greybox room with its NPCs and placeholder gag lines (content stays light; Slice 4 fills them).
- **Tests:** every interior loads, has an exit back to the right door, and every NPC's dialogue runs to its end for every active hero.
- **Acceptance:** suite green.

### Chunk 20: Slice 3 acceptance

- **Main-path integration test:** New Game → on foot into the Citadel → unlock a carriage stop → 3 stamps → the clerk → the boss → the Seal → the bridge lowered. Once with the starters only, once after freeing the Vampire and taking him in the party. Scripted input, one press per attack.
- **Persistence test:** the same run, quitting and continuing between every step, ends in the identical state.
- **Migration test:** a Slice 2 end-of-slice save continues into Slice 3 with everything kept.
- **2P-readiness:** two rigs pick their own parties, open their own menus and dialogue, and share the stamps, quests, key items and kill count; search tests extended to `src/quests/`, `src/npcs/`, `src/boss/` and `src/world/`.
- Fill in the checklist and the measurement below; tag `slice3-citadel`.

**Playtest checklist (yes/no plus one line of tuning changed):**

1. Does the Citadel feel big and alive, or empty somewhere? (Name the district and the screen; cut empty screens.)
2. Did you ever get lost? Did the map, landmarks and signposts fix it without a HUD marker?
3. Do clusters feel special now that there are fewer? Do patrols keep the streets tense without being annoying?
4. Does the Vampire feel different from both starters? Does garlic make you *play* him differently, or just feel punished? (If punished, lower the censer to ×1.15 before touching the ring.)
5. Can you read every garlic source at a glance?
6. Do Shooters feel fair? Is half damage through a dash readable? (If not, lengthen the glow to 0.6 s before slowing bullets.)
7. Does staggering a Heavy with the Brute feel great, and is the Heavy still beatable without the Brute?
8. Does the Tax Collector read clearly in every phase? Is the filing window satisfying? Is phase 3 too cramped? (If so, cap patches at 30%.)
9. Does the Appointment Slip make you explore rather than feel blocked?
10. Is the carriage faster than walking without making the city feel small? Does the funicular feel like a reward?
11. Do the dialogue box and the "…" bubble make it clear who is talking?
12. Does the gatehouse siege feel like the hardest fight before the boss, and do its staged wake-ups read as waves?

**Timing measurement:** a first-time main path (target **45 to 75 minutes** with the stand-in notaries), a thorough clear, and a fast run (target **15 to 20 minutes**). Compare with the target in section 2 (60 to 90 minute main path, **4 to 5 hours at 100%** per region) and note how much time Slice 4's side quests must add to reach it.

## 7. Rules for the implementing thread

Slice 1 section 7 applies unchanged: chunk by chunk, tests and code together, never silently change a rule (stop, state the conflict, propose a fix, wait), keep placeholder art trivial, update the status table after each chunk. Approved changes go in the Changes log below.

**Chunk status**

| Chunk | Status |
| --- | --- |
| 0 Branch, addon check, resources, layers, Lab | **Done** (commit `717ed4e` on branch `slice3`; Dialogue Manager 3.10.5 passes on Godot 4.7.2 headless, no fallback; 62 new tests, 1493 green in total; 17 of 17 targeted mutations caught. The manual check in a window is yours: open the project in the editor and check the Dialogue Manager tab appears; in play, press F1, scroll to Debug and press *Go to Lab*; you land in a flat 60 × 40 field next to the Lab Campfire; the west gate takes you back to camp. Three choices are flagged for veto in the chunk 0 notes) |
| 1 Roster and party selection | **Done, dev suite only** (commit `3d6e3d2` on `slice3`; 37 new tests, 3 Slice 2 Travel tests retired; `tools/test.sh dev` 1374 green; 9 of 9 targeted mutations caught; `input`, `slow` and `all` deferred to the end of the slice, see the Changes log. The manual check in a window is yours: F1, *Recruit Vampire*, *Go to Lab*, Lab Campfire, *Party*, pick Vampire + Brute, Dash, leave, swap. Two choices are flagged for veto in the chunk 1 notes) |
| 2 Vampire kit | **Done, dev suite only** (commit `99f52a3` on `slice3`; 61 new tests; `tools/test.sh dev` 1435 green; 18 of 18 targeted mutations caught, a 19th was equivalent. The manual check in a window is yours: F1, *Recruit Vampire*, *Go to Lab*, Lab Campfire, *Party*, pick Vampire + Brute; claw a Walker a few times and watch the red drops and numbers; get hurt, then tap the signature next to an enemy to bite and heal; hold it 0.4 s and let go to lunge through a group. Four choices are flagged for veto in the chunk 2 notes) |
| 3 Shooter and enemy bullets | **Done, dev suite only** (commit `b96f250` on `slice3`; 40 new tests; `tools/test.sh dev` 1475 green; 11 of 13 targeted mutations caught, the other 2 equivalent. The manual check in a window is yours: F1, *Go to Lab*, F1, *Spawn Shooter*; watch it back off, glow and fire; step aside during the glow to see the shot go where you stood; dash through a bullet and see the half-damage number. Five choices are flagged for veto in the chunk 3 notes) |
| 4 Heavy and stagger | **Done, dev suite only** (commit `ecc692b` on `slice3`; 39 new tests; `tools/test.sh dev` 1514 green; 14 of 14 targeted mutations caught, a 15th was equivalent. The manual check in a window is yours: F1, *Go to Lab*, F1, *Spawn Heavy*; let it walk up and watch the red circle fill during its wind-up, step out of the circle to dodge the slam; then hold the Brute's signature 0.8 s and release on it mid-wind-up: "STAGGER", stars over its head, no slam, and it stands still for 1.2 s. Punch it and see it does not budge. Five choices are flagged for veto in the chunk 4 notes) |
| 5 Garlic | **Done, dev suite only** (commit `1f3f2ee` on `slice3`, merged into `main`; 43 new tests; `tools/test.sh dev` 1573 green; 14 of 14 targeted mutations caught. The manual check in a window is yours: F1, *Recruit Vampire*, *Go to Lab*, Lab Campfire, *Party*, pick Vampire + Brute; F1, *Spawn Garlic Group*: a Walker with a yellow floor ring, a Shooter firing yellow bullets and a purple Monk in a yellow cloud. As the Vampire, bite inside the ring (no heal, ring icon over his head), take a yellow bullet and claw (no red drops for 3 s), stand in the cloud and see bigger numbers; swap to the Brute and feel none of it. Five choices are flagged for veto in the chunk 5 notes) |
| 6 Patrols, leash and sleep | **Done, dev suite only** (commit `46e8aa8` on `slice3`, merged into `main`; 57 new tests; `tools/test.sh dev` 1630 green; 20 of 20 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*, F1, *Spawn Patrol*: two Walkers walk up and down a north-south line at the far east of the Lab (x 1600). Walk up to wake them, then run west to the Lab Campfire; past 900 px from their line they say "Hmph.", turn round and walk back faster, and your attacks pass through them on the way; at the line they are healed and patrol again. F2 shows "Sleeping enemies"; drop *sim_radius* in F1 under the distance to the patrol and watch them freeze. Five choices are flagged for veto in the chunk 6 notes) |
| 7 Dialogue | **Done, dev suite only** (commit `1a6578d` on `slice3`, merged into `main`; 43 new tests; `tools/test.sh dev` 1672 green; 15 of 15 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; walk up to the Lab Tester (the green figure just north of the start) until "Talk" shows, press Interact; the box types at the bottom with "Lab Tester" on top and a "…" over his head; Interact finishes the typing, then advances; Dash shows the rest of a line but never advances; your hero answers (a different line for each), with the "…" over you; pick a lever with up/down and Interact. Talk again: he remembers you. Repeat with the Vampire after F1 *Recruit Vampire* and the Party page. Five choices are flagged for veto in the chunk 7 notes) |
| 8 Quest system | **Done, dev suite only** (commit `f159dcb` on `slice3`, merged into `main`; 62 new tests; `tools/test.sh dev` 1734 green; 18 of 18 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; talk to the Lab Clerk (the blue figure east of the Lab Tester): he asks for his kettle and "ERRAND NOTED" stamps over you. At the Lab Campfire, *Ledger*, then *Errands*: "The Lab Kettle: Fetch the kettle from the Lab's far shelf." Walk to the "Shelf" square in the north-west; the stamp shows again and Errands now lists the kettle and "Key items: Lab Kettle". Talk to the clerk again: "ERRAND DONE", +1 Core (the wallet flashes), Errands says "No errands." F2 shows "Quests: quest_lab_errand 2/3" while it runs. Five choices are flagged for veto in the chunk 8 notes) |
| 9 Citizens | **Done, dev suite only** (commit `f04dfc8` on `slice3`, merged into `main`; 39 new tests; `tools/test.sh dev` 1773 green; 14 of 14 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; walk south-east from the start into the faint yellow "Lab Street" (x 640 to 1280, y 760 to 1040). Five citizens stroll between their spots and pause; stand next to one and it says a line in a bubble (once per 20 s each). F1, *Spawn Heavy* (or any spawn button) in the middle of the street: everyone within 200 px of the enemy shows a yellow "!" and runs away from it, staying inside the street; punch it and the ones near the hit run too. Kill it, wait 3 s, and they stroll again. Your attacks pass through them. Five choices are flagged for veto in the chunk 9 notes) |
| 10 Carriages and shortcuts | **Done, dev suite only** (commit `75c4784` on `slice3`, merged into `main`; 65 new tests; `tools/test.sh dev` 1838 green, `input` 29 green; 20 of 20 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; walk south from the Lab Campfire to the carriage at the west (Alpha Testwick, "Talk"), talk to him to the end: his prompt now reads "Travel". Do the same with Beta at the carriage in the south-east. Interact Beta: "Where to?" lists *Camp* and *Lab* with *Lab East (here)*, which does nothing; pick *Lab West* and you are put by Alpha with the screen fading in, HP as it was. Pick *Camp* and you land by Ned Hobb's cart in camp; talk to Ned to ride back to the Lab. For the lift: walk to the far east of the Lab (x 1824): the bottom end (y 640) is a closed gate, Interact only says the sign; the top end (y 160) rides you down in 3 s (you stand still and cannot be hurt), and from then on it rides both ways. Five choices are flagged for veto in the chunk 10 notes) |
| 11 Map and signposts | **Done, dev suite only** (commit `1f61a7b` on `slice3`, merged into `main`; 43 new tests; `tools/test.sh dev` 1881 green, `input` 29 green; 16 of 16 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; at the Lab Campfire the menu now reads Rest, Party, **Map**, Ledger. *Map*: a parchment plan of the Lab with "Lab Yard" named (you are standing in it), the street and the heights greyed "UNSURVEYED", the red "Lab Tax Office" square, the Lab Campfire, and a pink "You are here" arrow; Dash goes back to the Campfire menu. Walk into the street (south-east) and the heights (far east), open the map again: both named. Next to each Lab carriage there is now a framed map on a post ("Map"); Interact opens the same map, and stops and the lift appear on it once unlocked. Walk up to the sign posts at the street corner and near the lift: their label shows within 80 px. F1 *Visit all districts* names every district. Five choices are flagged for veto in the chunk 11 notes) |
| 12 Appointment Slip | **Done, dev suite only** (commit `ce2e491` on `slice3`, merged into `main`; 59 new tests; `tools/test.sh dev` 1940 green, `input` 29 green; 18 of 18 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; walk north from the start to the walled **Lab Keep** at the top middle: its gate is shut (iron bars, "APPOINTMENT ONLY") and the Gate Clerk stands outside. Talk to him: "Appointment only.", he hands you a slip ("ERRAND NOTED"; the Ledger's Errands page now reads "The Appointment: Have the Appointment Slip stamped by three notaries." and "Key items: Appointment Slip"). Find the three grey notaries marked "(stand-in)": Crumb in the Lab Yard (west, x 160), Quill at the east end of the Lab Street, Gilt in the Lab Heights (north-east); each stamps once ("KA-CHUNK") and says so if you ask again. Talk to the clerk between stamps: his first line changes with the count. With three he keeps the slip and the gate opens; walk in. Quit and Continue: still open. F1 *+1 Stamp* does the same from debug sources; F2 shows "Stamps: n/3 (...)". Five choices are flagged for veto in the chunk 12 notes) |
| 13 The Clockwork Tax Collector | **Done, dev suite only** (commit `e888ceb` on `slice3`; 58 new dev tests plus 3 solo-hero fights in `test/slow`; `tools/test.sh dev` 1998 green, `input` 29 green; 28 of 29 targeted mutations caught, the 29th equivalent. The solo fights: the Brute alone wins in 37 s, the Gunslinger in 43 s, the Vampire in 42 s of simulated time. The manual check in a window is yours: F1, *Go to Lab*, F1, *+1 Stamp* three times, talk to the Gate Clerk, walk through the open Lab Keep gate to the door marked "Great Tally Works" at the top of the Keep. In the arena, walk up from the door: the bars drop behind you, his name and HP bar appear at the bottom. Watch the red circle under you (0.8 s) and step out; after each slam he stands "filing..." with his ledger down: hit him then. Step round him while he flourishes before the coin fan. Below two thirds: Militia Walkers with garlic rings come from the corners and every third action is a coin vortex that pulls you in (walk out of the ring). Below a third every slam leaves a dark red FORECLOSED square that hurts to stand on. Win: "PAID", "FORECLOSURE SEAL", a Core to pick up, the bars lift. Leave and come back: only his ledger on the floor (Interact reads it). F1 *Give Seal* gives the Seal without the fight. Five choices are flagged for veto in the chunk 13 notes) |
| 14 Seal and Bridge-Keeper | **Done, dev suite only** (commit `c81556a` on `slice3`; 23 new tests; `tools/test.sh dev` 2021 green, `input` 29 green; 13 of 13 targeted mutations caught. The manual check in a window is yours: F1, *Go to Lab*; walk to the far east of the Lab Heights, south of the lift, to the moat at x 1888 (y 960): a raised drawbridge over the water with a "FORECLOSED" notice on its post and the Bridge-Keeper (oilskin hat, big key) beside it. Walk into the bridge: it blocks. Talk to him: his bridge is foreclosed, and your hero answers. F1 *Give Seal*; the Ledger's Errands page now reads "The Foreclosed Bridge: Take the Foreclosure Seal to the Bridge-Keeper at Floodgate Wharf." Talk to him again: he takes the Seal ("ERRAND DONE"), "VOID" stamps over the notice, and the bridge swings down over about 2 s. Walk across the 20-tile stub to the sign at its end: "WHISPERING BRIAR — Closed for audit. Reopening soon." Quit and Continue: the bridge is already down. Four choices are flagged for veto in the chunk 14 notes) |
| 15 Lab acceptance | **Done, dev suite only** (commit `1ed25d3` on `slice3`; one new test in `test/slow/` (about 26 s); `tools/test.sh dev` 2021 green, `input` 29 green; 11 of 11 targeted mutations caught; no game code changed. The run, in one Lab session: F1 *Go to Lab*, Rest, *Recruit Vampire*, Party Vampire + Brute; the Lab Clerk's kettle errand; a garlic group and a Heavy in the Lab Street (no heal from a bite inside the ring, the cloud, a garlic bullet, bleed, the Brute staggering the Heavy mid-swing, citizens scattering inside their street and calming); a patrol hurt, dragged west until it leashes, untargetable home, healed, patrolling; both Lab coachmen, Lab East to Lab West to camp and back, HP kept; the lift down and up; the map at a carriage post; three notary stamps, the Gate Clerk, the gate walked through to the Great Tally Works door; Rest; the Tax Collector beaten by the party; the Seal to the Bridge-Keeper and the stub walked to the Briar sign; Errands empty; quit and Continue restore the identical save. The systems are ready for the Citadel. The manual check in a window is yours: play the same run by hand in the Lab (the order above; every step has its own manual check in chunks 1 to 14). Two choices are flagged for veto in the chunk 15 notes) |
| 16 Citadel greybox I, the city | Not started (gate 3 passed 12 Dec 2026) |
| 17 Citadel greybox II, combat | Not started (needs gate 2) |
| 18 Vampire rescue quest | Not started (needs gate 4 or the stand-in) |
| 19 Interiors and gag shops pass | Not started |
| 20 Slice 3 acceptance | Not started |

**Changes log**

*Plan edits before implementation:*

- *7 Dec 2026: **length target is Banjo-Tooie size** (user). Section 2's first reading (10 to 12 hours for the whole game) was wrong: the user meant 10 to 12 hours per region, then chose Banjo-Tooie size instead. Section 2, section 4.13 item 10 and the chunk 20 timing measurement now used 3 to 4 hours per region at 100%, a 60 to 90 minute main path and a 15 to 20 minute speedrun per region.*
- *7 Dec 2026 (evening), from the Citadel Area Grilling Log and the Citadel Area Design doc (user decisions):*
  - ***Length raised to 4 to 5 hours per region at 100%*** (whole game about 26 to 30 hours). Main path per region stays 60 to 90 minutes. Section 2, section 4.13 item 10, chunk 20.
  - ***The region is the whole Citadel*** (city and castle), a tiered hill city of 7 districts and about 70 screens, held to the one-reason-per-screen rule (`poi` group and layout test). Sections 1, 3 rule 9, 4.13, chunk 16.
  - ***Coachman families:*** each region has one family of identical siblings, one per stop (the Citadel's septuplets Primus to Septimus). Section 4.9, section 4.13 item 3, chunk 10.
  - ***The Vampire's prison moves*** from Cell Block G in the castle to the **water gaol behind the great falls at Floodgate Wharf**, opened by stopping the miller's wheel on Baker's Row. Section 4.8 (stand-in quest), section 4.13 item 5, chunk 18.
  - ***The boss arena is inside the Great Tally*** in the Keep (the Great Tally Works); the Tax Office is the Keep gate. Sections 4.10, 4.11, 4.13 item 5.
  - ***Interiors grow to 42*** (25 shells plus 17 quest and story buildings). Section 4.13 item 5, chunk 19.
  - ***Shortcuts:*** a grand funicular and 2 secret lifts, unlocked from the top, as in-scene `Shortcut` props. Sections 3 rule 7, 4.9, 4.13 item 11, chunks 10 and 16.
  - ***Linked wake*** for cluster sub-groups (the gatehouse siege's staged wake-ups, instead of a wave spawner). Sections 2, 4.6, chunk 17.
  - ***Patrols stay off the Grand Stair:*** no patrol path within 400 px of the stair or a landing. Section 4.13, chunk 17.

*Planned rule changes from earlier slices (approved in the Grilling Log, 7 Dec 2026):*

- *Slice 2 section 4.1: **Travel moves from the Campfire menu to the carriage.** Campfires keep Rest, saving, the respawn point and the Ledger, and gain Party selection.*
- *Slice 1 chunk 9 note (a) / Slice 2 section 4.5: **enemies now leash** (900 px from home). Slice 2 said "no leashing".*
- *Slice 1 section 4.2: **the dash is no longer fully invulnerable against enemy bullets**; it takes 50% from them. Every other hit is still fully dodged.*
- *Slice 2 chunk 2 note: **unknown flags are no longer dropped**; `flags` is an open dictionary. (Applied in chunk 0.)*
- *Slice 2 section 4.1: **camp's east gate leads to the Citadel**; the Test Field is reachable only from the F1 panel.*
- *Master Design Document section 6: Slice 3 no longer contains the Gunsmith rescue, the Minotaur bounty or 2P split-screen; split-screen is its own slice, the Gunsmith rescue comes later, the Minotaur is a side-quest idea.*

*Approved rule changes during implementation:*

- *8 Dec 2026, **fast test loop** (user; plan `claude/Kettle & Clockwork Test Split Implementation Plan.md`, commits `1fc26eb` and `5c763f8`). Tests that press real actions live in `test/input/` (28), tests that took 1 s or more in `test/slow/` (125); suites with both kinds are split (`foo_test.gd` plus `foo_input_test.gd` or `foo_slow_test.gd`). While coding run `tools/test.sh dev` (`test/unit` + `test/scene`, 1340 tests, about 2.5 min) and the input and slow files for the system you touch. **"Suite green" and chunk acceptance still mean `tools/test.sh all`** (1493 tests); section 5 and section 7 are otherwise unchanged. Every later chunk puts new tests that simulate input in `test/input/` and new tests of 1 s or more in `test/slow/`, so the main-path integration test (chunk 20), the solo-boss runs (chunk 13) and the layout clears (chunk 17) go in `test/slow/` or `test/input/`.*

- *8 Dec 2026, **dev suite only until the slice is done** (user). While Slice 3 is built, each chunk runs `tools/test.sh dev` only; `input`, `slow` and `all` are not run per chunk. A chunk whose dev suite is green is marked "Done, dev suite only". Before chunk 20's acceptance (or earlier if the user asks) one `tools/test.sh all` run must be green, and any input or slow test a chunk broke is fixed then. This narrows section 7's "do not start a chunk while the suite is red" to the dev suite until then.*

*Chunk 15 implementation notes (no rule changes, no game code changed; two choices the plan left open are flagged for veto):*

- *File: `test/slow/slice3_lab_acceptance_test.gd`, one test, `test_one_lab_run_uses_every_slice3_system_together`, in twelve steps that build on each other (the run stops at the first failing step). A real `GameState`, `SceneRouter` and save directory, the real Lab, camp and Great Tally Works scenes, everything in them on its own physics. Player 1 is driven by the suite through `Player.step` on every physics tick (its own physics processing is off), one press per attack; a rig with a menu, box or ride open is held still. The fights, the leash and the long walks run at 600 physics ticks per second with a time scale of 10, as the chunk 13 solo fights do (every tick is still 1/60 s). It takes about 26 s.*
- *Steps: (1) New Game in camp, F1 *Go to Lab*, the Lab Yard visited. (2) Rest at the Lab Campfire (respawn point), F1 *Recruit Vampire*, Party page to Vampire + Brute, saved. (3) The Lab Clerk's errand through real talks, the shelf walked into, 1 Core. (4) F1 *Spawn Garlic Group* and *Spawn Heavy* in the Lab Street: every citizen within 200 px of an enemy scatters before any hit lands; inside the ring a bite lands and heals 0, inside the cloud the censer shows, neither would touch the Brute; then the street bot: the Vampire claws the Walker, Monk and Shooter (bleed applied, a garlic bullet lands, bites when hurt, out of the Heavy's circle), the party swaps and the Brute lets his charged Shockwave go on the Heavy during a wind-up (an interrupting stagger), then punches it down; no citizen leaves the street, all calm 4 s later. (5) F1 *Spawn Patrol*: woken, a member clawed, the party runs to the Lab Yard; it leashes past 900 px, is untargetable, walks home, full HP, dormant, patrolling again. (6) Both Lab coachmen unlock their stops; Lab East to Lab West, Lab West to camp, Ned back to Lab East; HP kept, respawn point unchanged. (7) The lift from the top through the sensor (unlocked, 3 s down), then up from the bottom. (8) The map at the Lab East post: three named districts, both stops, the lift, the Campfire, the Tax Office, you-are-here. (9) Crumb, Quill and Gilt stamp the slip, the Gate Clerk takes it, the gate opens (physics point query); Rest heals the whole roster (the benched Brute and the Gunslinger too); the party walks through the gate into the Great Tally Works door. (10) The Tax Collector fought by the party with the chunk 13 bot for whichever hero is active; phase 3 reached; the Seal and the flag; out through the arena door on foot, the Core swept into the wallet (2 Cores). (11) The Bridge-Keeper takes the Seal, VOID, the bridge lowers on its own ticks, the party walks over it and the stub to the Briar sign (label shown). (12) Errands reads \"No errands.\", six quests done; quit (close request) and Continue: the save is identical to the one quit with, the party, roster, stamps, Cores, districts and stops are back, the gate is open and the bridge down (point queries), the lift unlocked, and the arena holds only his ledger.*
- ***Veto 1, moves between distant places are placements,** as in every Lab scene test; walking is used where it is the thing tested (the shelf, the patrol drag, the Keep gate and the door, the arena exit, the bridge and the stub). Chunk 20's main-path test walks the Citadel with scripted input.*
- ***Veto 2, the bot plays sensibly:** in the boss fight it tags out a hero below 30% HP when the partner is above 50%, and the ring check calls the kit's `try_bite` directly (the function the button calls) so the heal can be measured to the point. Without the tag-out the Vampire sometimes fell to 0 and the Brute finished the fight.*
- *Measured (for the playtest, not a rule change): the street fight leaves the Vampire at 48 of 100 at worst, every run; over six runs with the tag-out the party beats the Tax Collector in 52 to 72 s, the active hero's lowest HP 10 to 30, one tag-out each time. Frame interleaving varies the boss fight between runs; it passed all six.*
- *Mutations caught: the bite ignoring the ring, the charged wave never staggering, never leashing, no heal at home, citizens ignoring enemies (first survived: the bite's hit alarmed them before the check; the scatter is now checked before any hit), the shortcut unlock not saved, the Keep gate never opening, districts never visited, a carriage trip not carrying HP, the bridge never walkable, the party not saved.*
- *Note: the run prints \"ObjectDB instances were leaked at exit\" when it ends; the chunk 10 and 14 scene suites with dialogue print the same, and gdUnit reports 0 orphans. Not from this chunk.*

*Chunk 14 implementation notes (no rule changes; four choices the plan left open are flagged for veto):*

- *Files: `Drawbridge` in `src/world/` (a `StaticBody2D` on `world`, groups `drawbridges` and `poi`, exports `lowered_flag` and `size`); `BridgeKeeper` in `src/npcs/` (a `Talkable`, `npc_id` `bridge_keeper`, "Bridge-Keeper", group `bridge_keepers`); `dialogue/bridge_keeper.dialogue`; quest data `quest_bridge_seal.tres` ("The Foreclosed Bridge"), in the catalog.*
- *The Seal and the flag are quest data (rule 2): stage 1 COLLECT `foreclosure_seal` (the boss's drop or F1 *Give Seal*, both a COLLECT event); stage 2 TALK `bridge_keeper` ("Take the Foreclosure Seal to the Bridge-Keeper at Floodgate Wharf."; takes the Seal, sets `bridge_citadel_lowered`). It pays nothing else. His dialogue: lowered ("She's down and she stays down..."); holding the Seal (he takes it, a reaction from each hero, "There. VOID. Stand clear, she's coming down!"); otherwise his foreclosed bridge (a reaction from each hero). Rule 2 search test green on the file.*
- *`Drawbridge` reads its flag every physics tick and never sets it, like `TaxOfficeGate`. While raised it blocks the span (`size`, centred on it; the water under it). When the flag turns up during play: "VOID" over the notice (a `WorldStamp`) and on it, then it lowers over `LOWER_TIME` 2.0 s (a constant; section 4.15 lists no slider), **still blocking**, then its shape is disabled for good (`lowered` signal). Loaded with the flag set: down at once, no animation, no stamp. Placeholder: water, posts, the deck hinged at the far end standing up and swinging down, chains, a notice reading FORECLOSED (+ VOID).*
- *`Region` gained `wall_rects` (blocks of wall tiles) and `is_interior_wall(cell)`, for long walls, moats and corridors (chunk 16 will want them); `BossArena`'s floor cells now use it (unchanged for the arena, which has none).*
- *The Lab grows from 60 to **83 columns**: tiles x 59 to 61 are a moat (walls) but for a 3 x 2 gap at y 29 to 30 where `LabDrawbridge` stands (centre (1936, 960), 96 x 64 px); past it a corridor 4 tiles tall (y 28 to 31) runs 20 tiles (x 62 to 81) to the border wall, everything else east of the moat is wall. `LabBridgeKeeper` at (1856, 904), on the near side; the sign `BriarSign` at (2560, 960) at the stub's end. `lab_test`'s size check now expects 83 x 40 and the wall rects, and that the old 60 columns have no walls but the Keep's pillars (planned, not weakened).*
- ***Veto 1, the errand appears only once you hold the Seal:** the quest starts with the Seal (its first stage is COLLECT), so talking to him before the boss starts nothing and the Errands page stays quiet until then. If he should hand out the errand on first meeting, the quest needs a TALK stage first, and his has-Seal branch must not be reached in that same talk.*
- ***Veto 2, a Seal from an older save:** a save that got the Seal from chunk 13 before this quest existed holds it with the quest unstarted; his has-Seal branch then starts the quest (`advance_quest`, only when `quest_stage` is -1), the COLLECT stage is already met, and the talk completes the rest. With the quest already running he does not advance it, so one talk never moves two stages.*
- ***Veto 3, the bridge lowers when the conversation ends** (the TALK completes then, chunk 8 veto 2), and blocks until it is fully down. His last line already says it is coming down.*
- ***Veto 4, the Lab gets a wider map:** the stub needs room, so the Lab grows east rather than squeezing a short stub into the Lab Heights. The new strip belongs to no district (map unchanged).*
- *Tests: `test/unit/bridge_quest_test.gd` 7 (the real catalog through QuestRules: no start without the Seal, the Seal starts it at the keeper's stage, the Seal taken and the flag set once, once across a save and reload, the dialogue start with and without the Seal), `test/scene/bridge_keeper_dialogue_test.gd` 5 (every branch for every hero, the start guard, no flag or item touched), `test/scene/bridge_test.gd` 11 (in the Lab with a real GameState: the gap and the moat, the 20-tile stub and its sign, the keeper on the near side, blocked by a physics point query and by walking into it without the Seal, F1 Give Seal and the Errands line, the Seal taken and the flag on disk, VOID, still blocking while lowering, down after 120 ticks, walkable by walking across, on its own physics ticks, down at once after Continue, a Seal from an older save, player 2 handing it over), `lab_test.gd` updated; all under 0.5 s. Mutations caught: the bridge never walkable, no animation, animating on load, no VOID, half the lowering time, ignoring the flag, the Seal not taken, no flag set, the quest starting on a talk, the dialogue always advancing, never advancing, wall rects ignored, the wrong npc id.*

*Chunk 13 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `BossPhases` and `ForeclosureGrid` in `src/core/` (pure); `TaxCollector`, `BossArena`, `BossBar` and `BossLedger` in `src/boss/`; `scenes/tax_collector.tscn`; the arena `scenes/regions/citadel/great_tally_works.tscn` (a `Region`, id `great_tally_works`, "Great Tally Works", 30 x 20 tiles, not a combat region, four 2 x 2 gears, its door in an alcove in the south wall).*
- *`BossPhases`: phase 2 at or below 66% of max HP (594 of 900), phase 3 at or below 33% (297), never back. A gap (walk) before every action; phase 1 alternates slam and coin fan, slam first; from phase 2 every third action of the phase is a suction (the count restarts when the phase goes up). Slam: telegraph 0.8 s, a 0.12 s hit window (`SLAM_ACTIVE`, like every melee enemy), then filing 2.0 s. Coin fan: a flourish, then the coins. Suction: telegraph 0.6 s, pull 2.5 s. Adds: a wave the moment phase 2 starts, then every 15 s; a wave is `min(3, 4 - alive)`. Every value is read live from `Tuning.tax_collector`.*
- *`TaxCollector` extends `Enemy` (no subclass of a base kit; `_load_stats` builds its `EnemyStats` view from `TaxCollectorStats`): `counts_for_loot` false, knockback immune, groups `quest_bosses` and `bosses`, signal `defeated(boss_id)` (chunk 8's DEFEAT objective; a test runs a DEFEAT quest through it). He walks at the nearest player at 55 px/s only between actions and stops 48 px away. The slam is the base `Hitbox` placed at the slam point (locked when the telegraph starts) with radius 70. Coins are `EnemyBullet`s (7 across 70 degrees at 220 px/s for 8, so a dash takes half). Adds are `walker.tscn` with ring garlic, no loot, awake, coming in at the arena's four `AddSpawns` in turn. The pull moves every player within 300 px straight toward him at 90 px/s (never closer than 28 px); a player walks out of it at full speed. He starts dormant.*
- *`Enemy` gained three hooks the base keeps at their old values: `_shield_absorb()` (the global Shielded value), `_shield_break_time(hitbox)` (the hit's own time) and `_damage_taken_mult()` (1.0; bleed ticks do not use it). The boss returns his own absorb (0.6), break time (6 s) and x1.5 while filing. `ShieldState` gained `lowered` and `is_up()`; a lowered shield absorbs nothing and stops no ricochet; `Enemy.shield_info` now reads `is_up()` (unchanged for the Shielded, which never lowers).*
- *`BossArena` (a node in the arena scene): the fight starts when a player walks into `fight_rect` (the arena above the door landing) or on the first hit on him. Then he wakes, the doors lock (the exit `RegionGate` stops monitoring and the `DoorBars` body on `world` blocks the alcove) and every player's HUD gets a `BossBar` (his name and HP, bottom centre). Phase 3 slams stamp `ForeclosureGrid` patches (drawn dark red under everything). A player's `wiped` resets the fight at once (full HP, phase 1, dormant at his start, ledger up, adds and coins freed, patches gone, doors open, bars gone) before the region sends the party to the last rested Campfire. His death: "PAID" over him, his adds go, then the arena gives the key item `foreclosure_seal` (`GameState.give_key_item`, a COLLECT event, saved), drops 1 Core pickup through the arena's `LootDirector`, sets `boss_tax_collector_defeated` (saved), slams a green "FORECLOSURE SEAL" over every player, clears the patches, unlocks the doors and shows his ledger. With the flag set, the arena frees him on load and shows only the ledger (`BossLedger`: Interact says a gag line in the reader's bubble); no rematch.*
- *The Lab: the door to the arena, `TallyWorksDoor` ("Great Tally Works"), is inside the Lab Keep at (960, 64), so it is reached only through the Tax Office gate; the arena's exit returns to a new Lab spawn `lab_keep` at (960, 144). Chunk 16 points both at the Citadel's Keep. `WorldMap` gains `GREAT_TALLY_WORKS` and `TALLY_WORKS_DOOR_SPAWN`. `lab_test`'s west-gate test now expects the Lab's two gates by name (planned, not weakened).*
- *"The Tally stops" (the face freezing at the kill count) needs the Great Tally, which comes with chunk 16; it will read `boss_tax_collector_defeated`.*
- *F1: heading Tax Collector with every value of `tax_collector_stats.tres` (keys `tax_collector/<field>`, a new `extra["tax_collector"]`, a `[tax_collector_stats.tres]` block in Print values) and **Give Seal** (section 4.15; gives the key item through `GameState`, saved; nothing when held).*
- ***Veto 1, values the plan does not give** (all in `tax_collector_stats.tres`, all F1 sliders): a **1.0 s walk between actions** (`action_gap`), a **0.4 s flourish before the coin fan** (`coin_telegraph`) and a **coin range of 640 px** (`coin_range`, the arena's width). Phase 3's "20% faster" divides the telegraphs and the gaps by 1.2; the 2.0 s filing window and the 2.5 s pull keep their length.*
- ***Veto 2, phase 3 keeps phase 2's adds and suctions** (the plan's rhythm line reads as cumulative), the first wave arrives the moment phase 2 starts, and **his adds vanish when he dies**.*
- ***Veto 3, his ledger faces where he faces:** between actions he turns to the nearest player at once; during an action (telegraph, slam, filing, flourish, suction) his facing is locked, which is the window to get round the ledger. Normal knockback does not move him (like the Heavy). If the ledger should turn at a limited rate like the Shielded's, give it `turn_toward` with a turn rate.*
- ***Veto 4, the Seal and the Core come from the arena, not from a quest:** the Seal is a key item given on his death (a COLLECT event, so a later quest can react to it), the Core a pickup (swept into the wallet if you leave it). His ledger also appears on the floor right after the win, not only on re-entry.*
- ***Veto 5, FORECLOSED floor:** a patch is the 2 x 2 tiles centred on the slam's landing point (gears and walls never count); it hurts in ticks of 0.5 s (5 a tick, so 10 per second), and dashing over one is safe; a patch that would take the floor past 40% is not stamped at all (overlaps count once).*
- *Solo-hero fights (`test/slow/tax_collector_solo_slow_test.gd`): a party of one each, the real kits, boss, adds, coins, suction and patches on real physics, one press per attack. The scripted bot steps out of slam circles (dashing late), steps round him during the coin flourish, walks out of the suction and off FORECLOSED floor, fights adds that come close, and otherwise attacks, going round the ledger while he is busy (the Gunslinger keeps 200 px). The Brute charges his Shockwave at the ledger, the Gunslinger fires her fan, the Vampire bites when hurt. To keep it fast, the suite runs the engine at 600 physics ticks per second with a time scale of 10 (every tick is still exactly 1/60 s), so each fight takes about 4 s. Results: Brute 37 s (lowest HP 90 of 140), Gunslinger 43 s (52 of 80), Vampire 42 s (36 of 100). Without stepping out of the fan, the Brute hugging him wipes in 26 s: a point-blank fan lands most of its coins.*
- ***For the playtest (not a rule change):** a careful fight lasts about 40 s at 900 HP. If he should feel like a longer first boss, raise `max_hp` in F1 before touching anything else.*
- *Tests: `test/unit/boss_phases_test.gd` 15, `foreclosure_grid_test.gd` 8, `slice3_tuning_params_test.gd` +3, `test/scene/tax_collector_test.gd` 32 (in the arena with a real GameState and router: the Lab door and back, dormant until a player walks in or hits him, the doors and bars, the boss bar on every HUD, phases at 66% and 33%, the slam telegraph and its 24, dodging it, the coin fan, the ledger from the front only and its flank window, the 6 s break, filing at x1.5 for 2 s, adds every 15 s at most 4 and never counted, the suction within 300 px only, none of either in phase 1, patches only in phase 3 at 10/s, the 40% cap, a dash over a patch, the wipe reset and re-entry at full HP, the Seal, the Core and the flag on disk, the DEFEAT event, no kill count, re-entry and Continue with only the ledger, the gag line, the nearest of two players, F1 Give Seal, live values; all under 0.4 s), `lab_test.gd` updated; `test/slow/tax_collector_solo_slow_test.gd` 3. Mutations caught: phase 2 strictly below 66%, suction on the wrong turn, phase 3 not faster, filing shortened in phase 3, no cap on alive adds, no wave when phase 2 starts, no patch cap, walls covered, no x1.5 while filing, the ledger up while filing, the global absorb, the hit's own break time, the pull ignoring its radius, adds counting for loot, the slam following the target, the facing not locked during actions (first survived; the flank test now catches it), adds staying after his death, doors never locking, a reset keeping the patches, no flag, a rematch on re-entry, patches from phase 2, patch damage halved, no boss bar, a reset not healing him, no Core, a hit not starting the fight, the wipe not wired. Equivalent: a patch hurting a dashing player (`PartyState` already refuses damage during a dash).*

*Chunk 12 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `StampBook` in `src/core/` (pure: the save's own `stamps` array, `count`, `is_full`, `has_stamp`, `can_stamp`, `give_stamp(source_id)`, `is_kept`, and `raised`, the flags the last stamp set); `StandInNotary` in `src/quests/` (a `Talkable` with `stamp_source`, tagged `temporary_stand_in`); `TaxOfficeGate` in `src/world/` (a `StaticBody2D` on `world`, groups `tax_office_gates` and `poi`); `dialogue/tax_clerk.dialogue`, `dialogue/stand_in_notaries.dialogue` (one title per notary); quest data `quest_appointment.tres` and `quest_notary_bakers_row`, `_bureau_terrace`, `_gilded_heights.tres`, all in the catalog.*
- *Stamps: `StampBook.give_stamp` takes over chunk 8's static `QuestRules.give_stamp` (gone; its test now calls the new instance method): a stamp only while the slip has fewer than 3, once per source. `QuestRules.give_stamp(source_id)` runs it, emits a new `stamped(source_id, count)` signal and turns the flags the stamp raised into FLAG events. A stage's `reward_stamp` and F1 both go through it; dialogue reaches neither (rule 2 search test green on both new files; `DialogueContext` gains only a read, `stamped(source_id)`).*
- *The slip and the gate are quest data (rule 2): `quest_appointment` ("The Appointment") has three stages: FLAG `appointment_slip_issued` (gives the key item `appointment_slip`), FLAG `appointment_slip_full` ("Have the Appointment Slip stamped by three notaries."), TALK `tax_clerk` ("Show the stamped slip to the clerk at the Tax Office."; takes the slip, sets `appointment_kept`). `StampBook` sets `appointment_slip_issued` with the first stamp (unless already set) and `appointment_slip_full` with the third; the clerk's dialogue sets `appointment_slip_issued` in his no-slip branch. Each notary is a one-stage quest: TALK `notary_<spot>`, `reward_stamp` `notary_<spot>`.*
- *The clerk (`npc_id` `tax_clerk`, "Gate Clerk"): kept: "Your appointment is kept..."; 3 stamps: "Three stamps. Three notaries. All in order." with a reaction for each hero; 2: "Appointment only. Two stamps..."; 1: "Appointment only. One stamp..."; a blank slip: "Appointment only. Your slip is blank..."; no slip: "Appointment only." and he issues one (hero reactions). The notaries: a stamp ("KA-CHUNK", plus "No slip?" and a spare when you have none), "already stamped", or "three stamps already" (nothing given).*
- *`TaxOfficeGate` reads `open_flag` (`appointment_kept`) every physics tick and never sets it; once set, its shape is disabled for good (and it loads open). Placeholder: stone posts, bars and an "APPOINTMENT ONLY" sign while shut.*
- *The Lab: a walled **Lab Keep** at tiles x 24 to 36, y 0 to 7 (23 `pillars`, the first in the Lab) around the existing "Lab Tax Office" landmark, with the gate `LabKeepGate` in a 2-tile gap at (960, 240) and `LabGateClerk` outside at (960, 300). The three notaries, one per Lab district: `NotaryBakersRow` (Crumb) in the Lab Yard at (160, 448), `NotaryBureauTerrace` (Quill) in the Lab Street at (1248, 896), `NotaryGildedHeights` (Gilt) in the Lab Heights at (1440, 288). `EnemySpawns/North` moved from (960, 240) to (960, 416), since the gate now stands there. `lab_test`'s "no pillars" check now accepts exactly the Keep's walls (planned, not weakened).*
- *Search test (`test/unit/stand_in_search_test.gd`): reads every `.tscn` under `scenes/`, `src/` and `test/fixtures/` and lists each node tagged `temporary_stand_in` or running `stand_in_notary.gd`; the list must equal `EXPECTED_NODES` (the three Lab notaries; chunk 16 adds the Citadel's), every one must be both tagged in its scene and a notary, and `STAND_IN_FILES` lists the script, the dialogue and the three notary quests. Slice 4 empties both lists and deletes the files.*
- *F1: **+1 Stamp** (section 4.15) stamps from the first unused debug source (`debug_1`, `debug_2`, `debug_3`) through `QuestRules`, so it issues the slip and moves the quest like a notary; nothing once full. F2: "Stamps: 2/3 (notary_bakers_row, debug_1)", plus ", appointment kept", shown only once the slip has a stamp or the appointment is kept (camp's exact-lines test is unchanged).*
- ***Veto 1, who issues the slip:** whoever comes first, the clerk's first talk or the first stamp (a notary hands over a spare). The slip is given and taken only by `quest_appointment`; after it is kept it never comes back. If the slip should come only from the clerk, a notary would have to refuse until you hold one.*
- ***Veto 2, the Lab notaries use the real Citadel spot ids** (`notary_bakers_row`, `notary_bureau_terrace`, `notary_gilded_heights`), so chunk 16 only places the same three NPCs in their districts, and a stamp got in the Lab counts there (as the Lab errand's Core does). They speak as Notary Crumb, Quill and Gilt (placeholders).*
- ***Veto 3, the gate opens when the conversation ends,** not mid-line: the clerk's TALK stage completes at the end of the talk (chunk 8 veto 2), and his last line already says "The gate is open." With three stamps one talk is enough, even if you never met him before.*
- ***Veto 4, a notary talked to with a full slip** gives nothing and says so; his quest still completes (it paid nothing), so he never stamps later either. Since nobody gives a stamp after three, nothing is lost. Notary talks that complete their quest show chunk 8's "ERRAND DONE" stamp.*
- ***Veto 5, the Lab gets walls:** the Lab Keep is the Lab's first interior wall, so the gate has something to close. The space behind it is empty until chunk 13 puts the Great Tally Works door there.*
- *Tests: `test/unit/stamp_book_test.gd` 14 (with the F2 line), `appointment_quest_test.gd` 13 (the real catalog's quests through QuestRules), `stand_in_search_test.gd` 6, `quest_rules_test.gd` +2, `dialogue_context_test.gd` +1, `test/scene/appointment_dialogue_test.gd` 11 (both files headless, every branch, every hero), `appointment_test.gd` 12 (in the Lab with a real GameState: real talks, the gate checked by a physics point query before and after, the save on disk, Continue, 2P, F1, F2); all under 1 s. Mutations caught: no 3-stamp cap, a source stamping twice, the slip never issued by a stamp, the slip never filled, raised flags not sent as events, the gate never opening, the gate not blocking, the gate on the wrong flag (it first survived; the test now waits two physics frames with a full slip before the clerk), the slip not taken, the clerk not issuing, a notary untagged in the scene, untagged in code, F1 not saving, no F2 line, a notary's npc id not his source, `stamped` always false, stamp rewards ignored, two counts sharing a clerk line.*

*Chunk 11 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `MapModel` in `src/core/` (pure: district rects with `district_label` "UNSURVEYED" until visited, `visit` on the save's own `districts_visited` array, `district_at`, markers of kind CAMPFIRE, STOP, SHORTCUT, TAX_OFFICE, LANDMARK with a `shown` flag, `markers()` only the shown ones, `set_here`, and the view transform `to_view` / `rect_to_view` that fits the region into the frame keeping its shape); `MapView` in `src/ui/` (the drawn map, per rig, modal); `MapPost`, `MapLandmark` and `Signpost` in `src/world/`.*
- *`WorldMap.DISTRICTS` (district id -> scene id), like `CARRIAGE_STOPS`: a test checks every listed district is placed in its scene and every Lab district is listed. District ids are unique across the game, since the save keeps one list. Now `lab_yard` ("Lab Yard", x 32 to 640, the Campfire, start, west stop and shelf), `lab_street` (chunk 9) and `lab_heights` ("Lab Heights", x 1280 to 1888, the east stop and the lift). The Citadel's seven come with chunk 16.*
- *Visiting: `Region._physics_process` checks every player against its districts (collected once in `_ready`) each tick; the first entry calls `GameState.visit_district` (saves). Any player visits for both. `Region.has_map()` is true when the region has a district; `Region.map_model()` builds the map from the scene and the save: districts, Campfires with an id (shown once in `campfires_discovered`), carriage stops (shown once unlocked), shortcuts (top to bottom, shown once their flag is set) and `MapLandmark`s (always).*
- *Opening: the Campfire's main page is Rest, Party, **Map**, Ledger where the region has a map (camp has none, so its menu is unchanged); *Map* closes the Campfire menu and opens the `MapView` in that rig's HUD. Every `CarriageStop` in a region with a map makes a `MapPost` child at (104, 24) from the stop (triggers layer, `interactables`, `poi`); Interact opens the map on the rig that pressed. No input action opens a map (a test checks the `InputMap` has no map action and the HUD holds no map). The map is built when it opens; only the you-are-here marker moves, every frame, to the opener's position.*
- *Signposts: `Signpost` (`text`, groups `signposts` and `poi`) shows its label over the post while any player is within 80 px (`SHOW_RADIUS`, inclusive, a constant: section 4.15 lists no slider for it). The Lab has two: "Lab Street" at (608, 736) and "Lab Lift (up)" at (1760, 704).*
- *F1: **Visit all districts** (section 4.15) visits every `WorldMap.DISTRICTS` entry and saves.*
- ***Veto 1, the Tax Office is always on the map,** whether or not its district has been visited, so the goal of the slice is never hidden. The Lab has a placeholder `MapLandmark` "Lab Tax Office" at (960, 160) for chunk 12's door and clerk. If it should appear only once its district is visited, give `MapModel.add_landmark` a `shown` argument.*
- ***Veto 2, a map post works before its stop is unlocked:** the framed map is on the post, not the coachman, so you can read it on your first visit. Unlocked stops are what shows on it.*
- ***Veto 3, "where the region has a map" means it has a district:** camp has none, so no Map row at its Campfire and no post at its carriage. The Test Field has none either.*
- ***Veto 4, closing:** Interact, Dash or `ui_cancel` all close the map (there is nothing to choose on it). A map opened from a Campfire goes back to that Campfire's main page; one opened at a post just closes.*
- ***Veto 5, what counts as entering:** a player's position inside a district's rect (the first one listed where rects overlap), checked every physics tick, any player. Being carried through a district by a shortcut ride or a carriage trip counts too, since the rig's position is inside it.*
- *Tests: `test/unit/map_model_test.gd` 14, `test/scene/map_test.gd` 29 (placement both ways, visiting and saving, Continue, F1, every marker rule, the Campfire Map row in the Lab and not in camp, back to the Campfire menu, posts at every Lab stop and none in camp, the post through the real sensor, 2P, no map from the HUD, you-are-here following, signposts within 80 px, for any player, by themselves); all under 0.3 s. Planned updates, not weakened: `party_selection_test` and `quest_test` now expect Rest, Party, Map, Ledger at the Lab Campfire. Mutations caught: no visit on entry, a visit not saved, no "UNSURVEYED", hidden markers drawn, a Campfire, stop or shortcut shown before it is found, you-are-here not following, the sign radius made exclusive, the sign reading player 1 only, no Map row, no map post, a post in camp, no return to the Campfire, F1 not saving, the Tax Office drawn as a plain landmark.*

*Chunk 10 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `CarriageNet` in `src/core/` (pure: stops, the save's own unlocked array shared, `unlock`, `unlock_all`, `can_travel`, `menu_rows(here)` with region headings); `CarriageStop` in `src/world/` (`stop_id`, `style`; region, name and spawn id from `WorldMap.CARRIAGE_STOPS`; its `Coachman` and `SpawnMarker` are children; groups `carriage_stops` and `poi`); `Coachman` in `src/npcs/` (a `Talkable` with `family` and `first_name`; `sprite_key()` and `family_color()` come from the family only); `CarriageMenu` in `src/ui/`; `TravelShortcut`, `ShortcutEnd` and `ShortcutRide` in `src/world/`.*
- ***The plan's `Shortcut` is `TravelShortcut`:** Godot 4.7.2 has a native `Shortcut` class and refuses a script class of that name. Everything else is as section 4.9 says.*
- *`WorldMap` gains `CARRIAGE_STOPS` (stop id -> scene id, spawn marker id, display name; a stop's region is its scene id, and the menu groups by it in this order), `carriage_net(unlocked)` and `SHORTCUT_FLAGS` (`shortcut_funicular`, `shortcut_lift_a`, `shortcut_lift_b` from section 4.14, plus the Lab's `shortcut_lab_lift`). Stops now: `camp` (camp, west of the fire at (320, 560), Ned Hobb), `lab_west` (320, 960, Alpha Testwick) and `lab_east` (1600, 1120, Beta Testwick). The Citadel's seven come with chunk 16. A test loads every listed stop's scene and checks the stop, its coachman and its spawn marker are there.*
- *`GameState`: `carriages()`, `is_stop_unlocked`, `unlock_carriage_stop` (saves), `unlock_all_carriage_stops` and `unlock_all_shortcuts` (F1; both save). `SceneRouter.travel_to_stop(id)`: same scene = place the party (no reload), otherwise `go_to` (HP carries, nothing rests, the respawn point stays); every arriving rig's `WipeFade` plays. `Region.travel_by_carriage(from, to)` refuses \"(here)\", locked and unknown stops and a second trip while leaving, then calls the router deferred.*
- *Unlock: the first Interact runs the coachman's greeting; when it ends (`talked`) his stop unlocks and saves. From then on Interact opens the travel menu on that rig, and the prompt reads \"Travel\" instead of \"Talk\". A talk with a coachman is also a TALK quest event (`npc_id` `coachman_<first name>`, e.g. `coachman_alpha`).*
- *Menu: \"Where to?\", a heading per region with an unlocked stop, its unlocked stops in `WorldMap` order, the current one \"Name (here)\". Up/down move between stops (headings skipped, wrapping), Interact goes, Dash or `ui_cancel` closes (no Back row). Picking \"(here)\" does nothing and the menu stays open. Opening it closes any other menu on that rig.*
- *Shortcut: a `Line2D` child \"Path\" (hidden), first point the top, last the bottom; a `ShortcutEnd` (layer `triggers`, groups `interactables` and `poi`) is made at each. Interact at the top unlocks (`GameState.set_flag`, so a FLAG event, saved) and rides down; at a locked bottom (drawn as gate bars and \"CLOSED\") the player only says the sign line for 2.5 s. Ride time: `kind` FUNICULAR reads `GlobalTuning.funicular_ride_time` (8 s), LIFT `lift_ride_time` (3 s), read when a ride starts. The ride is the rig's modal; it sets the rig's position along the path each physics tick (through walls, no collision), then lets go at the far end. HP kept, no rest, `spawn_position` and the respawn Campfire untouched, no scene change, no fade. The Lab lift: x 1824, y 160 (top) to 640 (bottom), flag `shortcut_lab_lift`.*
- *F1: heading Shortcuts with `funicular_ride_time` and `lift_ride_time` (globals, printed in the global block); buttons **Unlock all carriage stops** and **Unlock all shortcuts** (section 4.15). The Citadel's `CarriageStyle` is now black lacquer with brass trim (area doc section 3); it was purple.*
- ***Veto 1, a rider cannot be hurt:** `Player.is_invulnerable()` is true while riding, since the rig is held still. If enemies should be able to hit a rider, drop `is_riding()` from it.*
- ***Veto 2, the carriage \"fade\" is a fade-in on arrival:** the screen cuts to black when the trip happens and fades back in over 0.6 s (the wipe's `WipeFade`), rather than fading out before leaving, so a trip needs no timer. Same-scene trips fade too.*
- ***Veto 3, coachmen's lines are a template in code** (`Coachman.GREETING`, his first name and family filled in, compiled at the first talk), so a family needs no `.dialogue` file per sibling and none admits there are seven. The rule 2 search test does not see it; it holds no `do` line and calls nothing. Placeholder names: camp's coachman is **Ned Hobb**, the Lab's are **Alpha and Beta Testwick**; the Citadel's will be the Whipple septuplets (area doc's proposed family name).*
- ***Veto 4, the stop unlocks when the greeting ends,** not when it starts (there is no way out of a conversation, chunk 7 veto 4, so it always ends).*
- ***Veto 5, a ride cannot be cancelled;** if another menu opens on the rig mid-ride (none can today, since a rider cannot interact), the ride ends at once at the far end. 2P: each rig rides on its own; a rig with a menu open cannot start a ride.*
- *Tests: `test/unit/carriage_net_test.gd` 15, `test/scene/carriage_test.gd` 28, `test/scene/shortcut_test.gd` 19 (rides stepped by hand, one on real physics ticks, one through the real sensor), `slice3_tuning_params_test.gd` +3; all under 1 s. A ride's end allows 0.0001 s of float drift (180 ticks of 1/60 s fall short of 3 s). Mutations caught: locked stops in the menu, a trip to \"(here)\", the talk not unlocking, an unlocked coachman still greeting, no fade, the region not checking the trip, a locked bottom riding, the top not unlocking, a rider hurt, the funicular on the lift time, a ride never letting go, \"(here)\" closing the menu, an unlock not saved, a sprite per first name, the menu on the wrong rig, shortcut flags not saved, the ride time not read live, a trip resting, the style ignored, a same-scene trip leaving the region stuck.*

*Chunk 9 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `CitizenBrain` in `src/core/` (pure: WALK, PAUSE, SCATTER; `step(pos, delta, awake_enemy_positions)` returns the motion, `hear_hit`, `alarm`, `try_line`, `pause_for`); `Citizen` in `src/npcs/` (a `CharacterBody2D` on layer 8 `npcs`, masking `world` only, in `citizens` and `poi`); `District` in `src/world/` (id, name, rect; group `districts`; a faint floor tint); `CitizenTuning` (`src/data/citizen_tuning.gd` and `citizen_tuning.tres`, loaded as `Tuning.citizens`, read live every tick). In the Lab: the district `lab_street` (`Rect2(640, 760, 640, 280)`) and five citizens with placeholder lines.*
- *Values (section 4.9): wander 50 px/s, pauses 1 to 3 s, scatter radius 200 px, scatter speed 140 px/s, calm 3 s, ambient radius 60 px, one line per 20 s. Not in the plan: a line stays in its bubble 3 s (`ambient_line_time`). F1 heading Citizens with every `citizen_tuning.tres` value (keys `citizens/<field>`, a new `extra[\"citizens\"]`); Print values adds a `[citizen_tuning.tres]` block.*
- *Waypoints are the citizen's `Marker2D` children, read once and pinned where they were placed (`top_level`), each in `poi` (rule 9). The district is found by `district_id`; waypoints and every motion are clamped into its rect, so a citizen never leaves it, even running. Without a district it is not kept to an area. Pauses follow a golden-ratio sequence shifted by `spread_seed` (no RNG).*
- *Scatter: an awake enemy (alive, not dormant, not leashed home, not asleep) within 200 px, or a player attack landing within 200 px (`Enemy.receive_hit` calls `notice_hit(at)` on the `citizens` group with the hit enemy's position, killing hits included). It runs straight away from the threat until it is 200 px from it, then stands; the 3 s of calm count only while no awake enemy is within range, and a new hit starts them over; then it walks on to the waypoint it was heading for. A yellow \"!\" shows while it runs.*
- *Never hurt or targeted: no hurtbox and no `receive_hit`; no attack masks `npcs` (a test collects every player and enemy hitbox mask, the Gunslinger's bullet and the enemy bullet); enemies only ever pick from `players`. Ambient lines use the Slice 2 `SpeechBubble`, never the dialogue box; citizens are not `interactables`. Sleep: beyond `sim_radius` from every player it does nothing, timers included, and ignores hits.*
- ***Veto 1, the Lab got a district before chunk 11:** section 3 rule 6's `District` node (id, name, rect) is added now because citizens need one; chunk 11 builds the map on it. It draws a faint yellow tint (placeholder).*
- ***Veto 2, a bleed tick is not an attack:** only hits through `Enemy.receive_hit` alarm citizens, so a bleeding enemy far from a fight does not scatter people as it ticks.*
- ***Veto 3, scattering stops at the edge of the radius:** a citizen runs until it is 200 px from the threat, then stands (cowering) until 3 s of calm, rather than running for the whole 3 s. An enemy that keeps chasing keeps it running.*
- ***Veto 4, no ambient line while scattering,** and a line needs a player within 60 px at the moment the cooldown allows it; lines are said in order, looping.*
- ***Veto 5, players walk through citizens:** the player body masks `world` only, so citizens never block a street fight or a doorway. Citizens are stopped by walls.*
- *Tests: `test/unit/citizen_brain_test.gd` 16, `test/scene/citizen_test.gd` 18, `slice3_tuning_params_test.gd` +3, `slice3_tuning_test.gd` (the citizens resource loads and does not leak edits), `lab_test.gd` +2 (the street and its citizens; a Spawn Heavy in the street scatters exactly the citizens within 200 px); all under 1 s. Mutations caught: awake enemies ignored, no clamp, calm counting while a threat is near, no line cooldown, landed hits not reported, no sleep, dormant enemies scaring, no pause spread, scatter at wander speed, lines while scattering, markers not pinned, the hit radius ignored, the wrong layer, a sleeping citizen hearing hits.*

*Chunk 8 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `QuestState` and `QuestRules` in `src/core/` (pure); `QuestCatalog` (`src/data/quest_catalog.gd` and `quest_catalog.tres`, the list of every quest) and `quest_lab_errand.tres`; `QuestDirector` and `QuestArea` in `src/quests/`; `dialogue/lab_errand.dialogue`; the Lab Clerk (`LabClerk`, `npc_id` `lab_clerk`) and the shelf (`LabShelf`, a `QuestArea` with `area_id` `lab_shelf`) in `scenes/lab.tscn`.*
- *`QuestState` is the save's own `quests` dictionary (shared, not copied): -1 before a quest starts, then the index of the stage to do; after the last stage `done` is true and the stage is one past the last. `QuestRules` (data, state, defs by id in catalog order) takes events through `notify(objective, target_id)`, completes every matching current stage, applies its on-complete data and returns how many stages completed. Flags set and items given by a completing stage are queued as FLAG and COLLECT events, so one quest can move another. It emits `stage_completed`, `quest_completed`, `paid` and `hero_recruited`. A saved quest the catalog does not know is kept and never runs.*
- *Rewards: Cores and Shards into the wallet (Shards convert as always), key items given (never twice) and taken, flags set, a recruit added to the roster (known heroes, once), a stamp through `QuestRules.give_stamp` (only while the slip has fewer than 3 and once per source; chunk 12's `StampBook` takes this rule over). Paid exactly once because a stage only completes while it is current and completing it moves on; a test reloads the save through `SaveCodec` and replays every event.*
- *`GameState` owns `quests` (rebuilt on New Game and Continue; `set_quest_defs` for tests) and gains `quest_event` (saves when a stage completed), `advance_quest`, `set_flag` (a FLAG event), `give_key_item` (a COLLECT event), `take_key_item`, `has_key_item`, `errand_lines` and `wire_dialogue`. It still emits only `wallet_changed` (now also when a stage pays) and `upgrades_changed`.*
- *Every `Region` makes a `QuestDirector` in `_ready`: `Talkable.talked` is TALK, `QuestArea.reached` is REACH, `cluster_cleared` is CLEAR (patrols too), a node in the `quest_bosses` group with a `defeated(boss_id)` signal is DEFEAT (for chunk 13); `wire_node` wires something added later. `Talkable.interact` calls `GameState.wire_dialogue`, so `advance_quest` in dialogue runs through `QuestRules` (chunk 7 veto 2's "starts at stage 0" is kept) and a flag set in dialogue is a FLAG event. Dialogue still pays nothing (rule 2 search test unchanged and green on the new file). `Talkable` gained `dialogue_resource`, a compiled dialogue used instead of `dialogue_file` (tests).*
- *F2: "Quests: quest_lab_errand 2/3" (each active quest, current stage 1-based of its count), only while a quest is active, so camp's exact-lines test is unchanged.*
- ***Veto 1, how a quest starts:** its first stage's objective happening starts it and completes that stage at once (talking to the Lab Clerk the first time starts the errand and moves it to stage 2 of 3), so a first stage's Errands text never shows. Dialogue's `advance_quest` on a quest that has not started only starts it at stage 0. If a quest should start without completing its first stage, start it with `advance_quest` in the giver's dialogue and make stage 0 the first real task.*
- ***Veto 2, a TALK completes when the conversation ends,** whatever branch it took. A stage should use either a TALK objective or `advance_quest` in that NPC's dialogue, not both, or one conversation moves two stages.*
- ***Veto 3, FLAG and COLLECT stages already met** (the flag is set or the item held when the stage becomes current) complete at once, and so can chain.*
- ***Veto 4, the Ledger:** the main row is now *Ledger* (planned). It opens on the Audit Ledger page with an *Errands* row; the Errands page has an *Audit Ledger* row; Back returns to the main page from either. An Errands line reads "Quest name: current stage text"; the key items held follow on one line ("Key items: Appointment Slip, Foreclosure Seal", names from the ids); "No errands." when there is nothing. Slice 1 and 2 ledger tests now pick "Ledger" instead of "Audit Ledger" (planned, not weakened).*
- ***Veto 5, feedback and the Lab quest:** a completed stage slams a green "ERRAND NOTED" stamp over every player ("ERRAND DONE" for the last stage) and a paying stage flashes the wallet; the plan gives no feedback. The Lab errand ships in the real catalog (it can only be started in the Lab): talk to the clerk, reach the shelf (gives `lab_kettle`), talk again (takes it, 1 Core, flag `lab_errand_done`).*
- *Tests: `test/unit/quest_state_test.gd` 6, `quest_rules_test.gd` 35 (with the catalog and the Lab errand's data), `test/scene/quest_test.gd` 21 (in the Lab with a real GameState: every source, dialogue flags and `advance_quest`, rewards once across Continue, the recruit on the Party page, the stamps, the Ledger pages, the Lab errand end to end through real talks, F2); all under 0.5 s. Mutations caught: the target ignored, no on-complete, no already-met check, `advance` paying on start, no COLLECT event for a given item, no recruit, no stamp cap, a quest never done, no save on an event, dialogue not wired, talks not wired, no Errands page, items not taken, no start on the first objective, no flags set, done quests on the Errands page, no `wallet_changed`, the director not wired.*

*Chunk 7 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `TypeWriter` in `src/core/` (pure: 40 characters per second, `plain_text` strips BBCode); `DialogueContext` and `Talkable` in `src/quests/`; `DialogueBox` and `TalkBubble` in `src/ui/`; `dialogue/lab_npc.dialogue` and the Lab Tester (`LabTester`, `npc_id` `lab_tester`) in `scenes/lab.tscn`. The typing speed is a constant (`TypeWriter.DEFAULT_RATE`), not an F1 slider (section 4.15 does not list it).*
- *`DialogueContext` (section 3 rule 3): `active_hero` (a String, so `if active_hero == "brute"` reads naturally), `party`, `roster`, `flag`, `set_flag`, `quest_stage` (-1 before the quest starts), `quest_done`, `advance_quest`, `has_item`, `stamps()`, plus `in_party` and `recruited`. It holds the live `SaveData` (or its own empty one). It has no wallet, upgrade, key-item, stamp or recruit function (a test checks the method list).*
- *Rule 2 search test (`test/unit/dialogue_reward_search_test.gd`): every `.dialogue` file under `dialogue/`, `test/fixtures/`, `scenes/` and `src/` is searched line by line for wallet, upgrade, key-item, stamp, recruit and reward calls, and for any autoload access (`GameState`, `Tuning.`, `using`), since Dialogue Manager can reach autoloads by name.*
- *`DialogueBox`: opens in the HUD of the rig that interacted and is that rig's modal (an open menu is closed first); lines come from Dialogue Manager's `get_next_dialogue_line` with the context as the only extra state. Choices show once the line is typed; choices whose condition fails are hidden. Dialogue Manager's inline features inside a line (`[wait]`, `[speed]`, inline mutations) are not run; BBCode shows. Signals `line_shown` and `finished`.*
- *`Talkable`: an `Area2D` on layer 8 `npcs`, in `interactables`, `talkables` and `poi`; exports `npc_id`, `speaker_name`, `dialogue_file`, `start_title`, `prompt_radius` (56 px), `draw_body`, `body_color`. A \"Talk\" label shows while a player who has no menu open is within `prompt_radius`. Signals `talk_started` and `talked(npc_id, player)` (for chunk 8's TALK objectives). The player rig's `InteractSensor` now masks `triggers` and `npcs` (192), so the nearest-interactable rule picks NPCs too.*
- ***Veto 1, Dash shows the rest of the line and never advances** (the plan's \"Dash skips to the end of the current line\"). Interact does the same on its first press and advances on its second, so Dash is the safe mash: it can never skip a line you have not read. If Dash should skip to the next line, call `_fetch(line.next_id)` in `press_dash`.*
- ***Veto 2, `advance_quest` on a quest that has not started starts it at stage 0,** and until chunk 8 it only bumps the saved stage (`{"stage": n, "done": false}`), paying nothing. Chunk 8 sets `DialogueContext.quest_handler` so the stage change runs through `QuestRules`.*
- ***Veto 3, who gets the \"…\" bubble:** the NPC when the line's speaker is its `speaker_name`; the player when it is the active hero's name (Brute, Gunslinger, Vampire); nobody for any other speaker (a third character or narration).*
- ***Veto 4, no way out of a conversation:** there is no cancel; you read to the end. A box only closes early when another menu opens on that rig.*
- ***Veto 5, a finished conversation saves the game** (through the region's `GameState`), so flags set in dialogue survive a quit right away.*
- *Tests: `test/unit/type_writer_test.gd` 7, `dialogue_context_test.gd` 9, `dialogue_reward_search_test.gd` 3, `test/scene/dialogue_test.gd` 22, `lab_test.gd` +1 (talk to the Lab Tester through the real sensor; the flag is saved), `test/input/dialogue_input_test.gd` 1 (the player is held still); all under 0.4 s. A test must not call the box after it has closed and a frame has passed (it is freed; Godot 4.7.2 crashes instead of erroring), so tests watch `finished`. Mutations caught: typing rate, Interact skipping the typing, Dash advancing, failed choices shown, the box outside the HUD, the NPC on the wrong layer, no `talked`, no bubble over the player, `set_flag` doing nothing, the prompt for a busy player, an old modal left open, the sensor not masking `npcs`, the context ignoring the active hero.*

*Chunk 6 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `PatrolPath` (with its `Cursor`), `LeashRule` and `SimRadius` in `src/core/` (pure). `ClusterState.go_dormant` and its `slept` signal; `ChallengeRules.on_cluster_slept` (a running challenge fails). Every value is read live from `Tuning.globals` (`patrol_speed_mult`, `leash_radius`, `leash_return_speed_mult`, `sim_radius`, from chunk 0).*
- *Patrol groups: an `EncounterCluster` with a `Line2D` child is a patrol (`is_patrol()`); the line is read once into world space and hidden; `closed` loops, open goes back and forth. Its members walk the path while dormant, each with its own cursor starting at its nearest point; aggro, clear and reset are unchanged. `Region` records a patrol clear for the session (it stays gone until a rest) but `GameState.clear_cluster(..., pays = false)` neither pays the base material nor saves it. An `AuditChallenge` on a patrol refuses with an error and stays inert. Kills count through the `LootDirector` as before.*
- *Leash: every cluster member gets a home (`Enemy.set_home`: where it was placed, or its patrol path); enemies outside a cluster have none and never leash. All per-frame enemy logic now runs through `Enemy.process_tick(delta)` (sleep, bleed, walk home, patrol walk, else the unchanged `step`, then the leash check); `step` itself is untouched, so every Slice 1 and 2 test that drives it is unaffected. Past 900 px from home (strictly), an awake enemy shows a grey \"Hmph.\" puff, drops its attack (`_cancel_actions`: the melee cycle, the Heavy's cycle, the Shooter's glow), walks straight home at 1.5x speed, is untargetable and ignores hits (hurtbox off). At home: full HP, hurtbox on, dormant (a patrol member re-projects onto its path and walks on). The Loot Runner keeps its own `_physics_process` and neither sleeps nor leashes.*
- *Sleep: `SimRadius.awake` (inclusive). A sleeping enemy skips the whole frame (no movement, attacks, bleed or brain timers); the cluster's aggro check still runs, so a player arriving wakes it normally. `Enemy.sleeping` feeds the F2 line.*
- *F1: heading \"Patrols, leash and sleep\" with the four globals (printed in the global block); a button the plan does not list, **Spawn Patrol**. F2: \"Sleeping enemies: n of m\" wherever the region has enemies (camp shows nothing, so its exact-lines test is unchanged).*
- ***Veto 1, a blocked walk home ends at home:** there is no pathfinding, so a leashed enemy whose straight line home runs into a wall or slides round another body would be stuck and untargetable for good. If it has not come 0.5 px closer than ever before for 1 s (`LeashRule.STUCK_LIMIT`, a constant), it is put home.*
- ***Veto 2, a leash clears the bleed:** stacks would otherwise keep ticking on an untargetable enemy, could kill it on the way home, and it heals at home anyway.*
- ***Veto 3, partial leashes:** a member home while the rest of its cluster still fights stands dormant and wakes on its own (a player within 200 px of it, or a hit on it); the whole cluster only goes dormant (and fails its notice) once every living member is home. Dead members do not count.*
- ***Veto 4, nothing sleeps when there are no players** in the scene (editor previews, scene tests without rigs).*
- ***Veto 5, patrol details:** members of one patrol walk at 70% of their own speeds, so a mixed patrol spreads out; a member placed off the line (or pushed) catches up at 1.5x the patrol step. **Spawn Patrol** puts two Walkers (no kill count, no loot) on a 480 px north-south line centred on the Lab's `EnemySpawns/Far` marker (1600, 640), more than 900 px from the Lab start, so the leash can be seen.*
- *Tests: `test/unit/patrol_path_test.gd` 11, `test/unit/leash_sleep_rules_test.gd` 13, `test/scene/patrol_leash_test.gd` 25, `test/scene/patrol_region_test.gd` 4 (in the Test Field with a real GameState), `slice3_tuning_params_test.gd` +3, `lab_test.gd` +1 (Spawn Patrol), `debug_tools_test.gd` +1 (the sleeping line); all under 1 s. Mutations caught: patrol speed not applied, no turn at the end, never leashing, targetable while returning, no heal at home, not dormant at home, the cluster never sleeping, the notice ignoring it, never sleeping, bleed ticking while asleep, a patrol paying, return speed not applied, the patrol home at the placed point, no re-wake by damage, no re-wake by range, the bleed kept on a leash, the Heavy's wind-up or the Shooter's glow kept, no stuck rescue, the sim radius made exclusive.*

*Chunk 5 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `GarlicRules` in `src/core/` (pure: the `Kind` enum NONE, RING, BULLETS, CENSER; `affects`, `inside_any`, and per-rig state: `in_ring`, `in_cloud`, `bleed_block_remaining`, `update`, `tick`, `bullet_hit`, `lifesteal_mult`, `damage_taken_mult`, `bleed_blocked`, `effects`, `reset`). `GarlicSource` in `src/entities/` (the component, group `garlic_sources`, `centers(tree)`), `GarlicIcons` in `src/entities/`, `GarlicCenserMonk` in `src/enemies/` with `scenes/garlic_censer_monk.tscn` (the Walker scene, its own script). Every value is read live from `Tuning.garlic`.*
- *`Enemy.garlic` (exported enum, so cluster resets keep it): `_ready` adds a `GarlicSource` child. A source acts only while its carrier is alive, so a ring or cloud disappears with it; cluster respawns bring it back with the new member. The Monk is a Walker (enemy id, stats and matchups `walker`) with `garlic = CENSER`, a lilac body and a hood (placeholder).*
- *Each `Player` owns a `GarlicRules` and re-reads every ring and cloud centre each tick (`refresh_garlic`, plain distance, no physics), and again inside `receive_hit` and at a bite. Ring: `VampireKit.try_bite` passes `garlic_lifesteal_mult()` into `LifeSteal.apply`. Censer: `Player.receive_hit` multiplies the raw hit by `censer_damage_taken_mult` before the taken matchup (like `dash_bullet_mult`, so the number keeps its matchup tint). Bullets: `Hitbox.garlic` (set by a garlic Shooter on its `EnemyBullet`, drawn yellow); a landed one calls `bullet_hit`; `Enemy.add_bleed` asks the applying rig `garlic_bleed_blocked(hero_id)` and adds nothing while blocked, so the claw and the dash-strike are both covered; stacks already on enemies keep ticking. Rest and wipe clear the rig's garlic.*
- *Icons: a `GarlicIcons` child over the head (ring outline, crossed-out drop, little cloud), only while the Vampire is the active hero. F1: heading Garlic with every `garlic_tuning.tres` value (`TuningParam.of("garlic", ...)`, keys `garlic/<field>`, a new `extra["garlic"]`), Print values adds a `[garlic_tuning.tres]` block, and a button the plan does not list, **Spawn Garlic Group**. F2: one `P<n> garlic: ...` line per player who has the Vampire in the party.*
- ***Veto 1, the bleed block belongs to the rig and keeps running while he is benched:** a garlic bullet on the Vampire blocks his bleed for 3 s even if you swap out and back; a bullet on a starter blocks nothing. A new garlic bullet restarts the 3 s.*
- ***Veto 2, a garlic bullet through the dash still blocks:** it lands at half damage (section 4.3), and a landed garlic bullet blocks. Only a fully dodged one (swap-in, dash-strike) does not.*
- ***Veto 3, the censer multiplies every hit he takes inside a cloud,** melee, slams and bullets alike, and stacks with the matchup and the dash half (Vampire vs Shooter in a cloud: 8 x 1.2 x 1.2).*
- ***Veto 4, the ring is checked where the Vampire stands when the bite lands,** not where the bitten enemy stands; biting a plain enemy while inside another enemy's ring heals nothing.*
- ***Veto 5, Spawn Garlic Group** drops a ring Walker, a garlic Shooter and a Monk around the Spawn Shooter spot (no kill count, no loot). The rings and clouds are true circles of 72 and 96 px (the rule measures plain distance), drawn flat, not as floor ellipses.*
- *Tests: `test/unit/garlic_rules_test.gd` 13, `test/scene/garlic_test.gd` 26 (all under 0.1 s), `slice3_tuning_params_test.gd` +3, `lab_test.gd` +1 (Spawn Garlic Group). Mutations caught: the bite ignoring the ring, the censer not applied, the bleed block ignored, garlic affecting every hero, garlic lingering after its carrier dies, the Shooter not firing garlic, a garlic bullet not recorded, a rest keeping the block, the ring using the cloud radius, the block never expiring in play, the censer depending on the ring, no component added, icons for starters, the group without a Monk.*

*Chunk 4 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `HeavyCycle` in `src/core/` (pure: CHASE, WINDUP, SLAM, STAGGER); `Heavy` in `src/enemies/` with `scenes/heavy.tscn` (the Walker's layout with a bigger body, 16 px, and hurtbox, 18 px; its hitbox is the slam circle). `HeavyCycle.configure(stats)` reads the live `heavy_stats` every tick, so F1 edits apply at once. Wind-up = `windup` (0.9 s), slam damage = `damage` (22), interval = `attack_interval` (2.5 s, wind-up start to wind-up start, like `MeleeCycle`), the slam's hitbox sits `slam_offset` (30 px) ahead along the facing locked when the wind-up starts, with radius `slam_radius` (60 px). At 60 ticks/s: wind-up on tick 1, slam live on tick 55, next wind-up on tick 151. The wind-up commits: a player who steps out of the circle is not hit. Telegraph: the body flashes red and a red circle on the ground fills in; the slam flashes yellow.*
- *Knockback: `Enemy.receive_hit` skips the push when `stats.knockback_immune` (the Heavy), for every hit including the charged wave's own knockback. Damage numbers and matchups are unchanged.*
- *Stagger: a new `Hitbox.staggers` flag, set by `BruteKit.fire_shockwave` on the charged wave only. `Enemy.receive_hit` calls a new virtual `Enemy.stagger()` when a staggering hit lands and the enemy survives (after bleed, as before); the base does nothing, the Heavy staggers for `stagger_time` (1.2 s, read live): a wind-up in progress is cancelled (no slam), a live slam window is closed, it stands still and takes normal damage, shows "STAGGER" and circling stars. Shield cover still applies: a Heavy sheltered behind an intact Shielded is not hit, so not staggered.*
- *F1 (section 4.15, the Heavy's part): heading Heavy with `max_hp`, `move_speed`, `attack_range`, `windup`, `damage`, `attack_interval`, `slam_radius`, `slam_offset`, `stagger_time` (keys `heavy/<field>`), heading Heavy matchups with `dealt`/`taken` for the Brute and Gunslinger (the Vampire's, bleed x1.5 included, are under his heading). `knockback_immune` is a yes/no and has no slider. Print values adds a `[heavy_stats.tres]` block. `tuning_params_test`'s printed dealt table now expects 8 + 6 + 2 + 2 rows (planned, not weakened). `TuningPanel.spawn_shooter` became a shared `_spawn_enemy(scene)`.*
- ***Veto 1, the interval keeps counting through a stagger:** a stagger does not push the next slam back; a Heavy staggered 0.3 s into a wind-up can wind up again 2.5 s after that cancelled wind-up began (about 1 s after the stagger ends). If a stagger should also restart the 2.5 s, call `interval.start()` in `HeavyCycle.stagger`.*
- ***Veto 2, the slam window** is the shared `attack_active` (0.12 s), as for every melee enemy; the plan gives none. The dash dodges it fully (it is melee, not a bullet).*
- ***Veto 3, a new stagger refreshes, it does not add:** a charged Shockwave on a staggered Heavy sets the time left back to 1.2 s.*
- ***Veto 4, a stagger mid-slam** closes the slam window; a hit the slam already landed stays.*
- ***Veto 5, an F1 button the plan does not list, Spawn Heavy,** drops an awake Heavy 320 px right of player 1 (no kill count, no loot), like Spawn Shooter. Its body size (16 px) is a placeholder.*
- *Tests: `test/unit/heavy_cycle_test.gd` 13, `test/scene/heavy_test.gd` 22 (all under 0.25 s; slam hits wait 2 physics frames after the slam goes live, because a hitbox that just switched on needs a frame before its overlaps are reported), `slice3_tuning_params_test.gd` +3, `lab_test.gd` +1 (Spawn Heavy). Mutations caught: knockback immunity off, the charged wave not staggering, the tap wave staggering, a stagger keeping the wind-up, a stagger resetting the interval, the facing not locked, the slam at the centre, the slam radius or damage not live, moving while staggered, a stagger not refreshed, the stagger time not live, no stagger hook in `Enemy`, the cycle not reset on death. Equivalent: staggering on a killing hit (`Heavy.stagger` refuses a dead Heavy).*

*Chunk 3 implementation notes (no rule changes; five choices the plan left open are flagged for veto):*

- *Files: `ShooterBrain` in `src/core/` (pure); `Shooter` in `src/enemies/` with `scenes/shooter.tscn` (the Walker's layout; its melee hitbox is never switched on); `EnemyBullet` in `src/entities/` (a `Hitbox` on `enemy_attacks` masking `players` only, `monitorable` off). The bullet flies on a `ProjectileFlight` (180 px/s, 400 px), ends on the first player hurtbox it overlaps, on a wall (direct shape query on `world`, like the Gunslinger's bullet) or at the end of its range, and is freed. It is added next to the Shooter, so it outlives it. Bullets pass through enemies.*
- *The brain reads the live `shooter_stats` every tick (`configure`), so F1 edits apply at once. Glow = `windup`, bullet damage = `damage`, interval = `attack_interval`. While glowing it stands still and faces the aim point; the aim point is the player's position on the glow's first tick; the shot is exactly one bullet at the end of the glow (at 60 ticks/s: glow on tick 1, shot on tick 31). Death or `reset` drops a glow in progress.*
- *Dash and bullets: `Hitbox.enemy_bullet` marks a bullet. `Player.receive_hit` lets a bullet through when `bullet_halved_by_dash()` and scales its raw damage by `dash_bullet_mult` before the taken matchup (so the Brute dashing takes 8 x 0.5 x 1.2 = 4.8, and the number keeps its matchup tint); `PartyState.apply_damage(amount, through_dash)` and `is_dash_only_invulnerable()` carry it. Melee and every other hit are still fully dodged.*
- *Nothing a player does touches a bullet: player attacks mask only `enemies`, and the bullet is not monitorable. A test fires a charged Shockwave and a Gunslinger bullet across one and it flies on.*
- *F1 (section 4.15, the Shooter's part): a new `TuningParam` source `enemy` (`TuningParam.enemy`, keys `shooter/<field>`, read and written through `extra["enemies"]`, which `TuningParams.extra_from` now adds). Heading Shooter: every `shooter_stats.tres` value plus the global `dash_bullet_mult`; heading Shooter matchups: `dealt`/`taken` for the Brute and Gunslinger against the Shooter (the Vampire's are under his heading). Print values adds a `[shooter_stats.tres]` block. `tuning_params_test`'s printed dealt table now expects 8 + 6 + 2 rows (planned, not weakened).*
- *`Enemy._knockback_motion(delta)` is the base step's knockback, pulled out so the Shooter shares it; the base step is unchanged in behaviour.*
- ***Veto 1, when it shoots:** a glow starts only while the nearest player is within `keep_max` (240 px, in the band or closer), so a Shooter closing in from afar does not shoot until it reaches its band. If it should shoot at anything within bullet range (400 px), compare with `bullet_range` instead.*
- ***Veto 2, the interval restarts at the glow's start,** so a Shooter that keeps you in range fires every 2.2 s exactly ("from shot to shot"); the glow is inside the 2.2 s, not added to it.*
- ***Veto 3, the strafe:** 30 px/s sideways (chunk 0's placeholder), and it changes side after every shot, so the drift is deterministic (no RNG).*
- ***Veto 4, only the dash halves a bullet:** the half rule applies when the dash is the hero's only protection. The swap-in invulnerability and the Vampire's dash-strike still dodge bullets fully (the dash-strike cancels the dash anyway). If a swap-in should also take half, widen `bullet_halved_by_dash()`.*
- ***Veto 5, a bullet ends on the first hero it touches,** even one whose invulnerability turns the hit into 0 (it does not fly on through). And an F1 button the plan does not list, **Spawn Shooter**, drops an awake Shooter 320 px right of player 1 (no kill count, no loot) so the manual check has something to dodge; later chunks can replace it with a Lab spawner.*
- *Tests: `test/unit/shooter_brain_test.gd` 12, `test/scene/shooter_test.gd` 24 (all under 1 s; bullets are stepped by hand except where a hit must land), `slice3_tuning_params_test.gd` +3, `lab_test.gd` +1 (Spawn Shooter). A test never touches a bullet after it is spent: it is freed, so tests watch `expired`. Mutations caught: no half damage, bullets fully dodged, melee halved too, swap-in ignored, no shot interval, aim not locked at the glow start, shooting from afar, no step back, walls ignored, a bullet piercing the hero, a bullet masking enemies. Equivalent: dropping the kit check in `bullet_halved_by_dash` (the dash-strike cancels the dash) and the `alive` check before firing (death resets the brain first).*

*Chunk 2 implementation notes (no rule changes; four choices the plan left open are flagged for veto):*

- *Files: `BleedState` and `LifeSteal` in `src/core/` (pure); `TargetPicker.nearest` (the bite's target); `VampireKit` in `src/heroes/` (`HeroKits.create(&"vampire")`).*
- *Bleed lives on the enemy: `Enemy.bleed` (a `BleedState`, made on the first stack), `add_bleed(stacks, hero_stats, source, source_id)`, `bleed_stacks()` and `tick_bleed(delta)`, called from `Enemy._physics_process` (and the Loot Runner's) before `step`. A tick deals stacks x `bleed_dps_per_stack` x `bleed_tick`, times the hero's `dealt` matchup and `MatchupTable.bleed` (the Heavy's x1.5), never touches a shield, shows a bleed-red number, emits `damaged` (so it wakes a cluster like any hit) and sets `last_hit_source` to the bleeding rig, so a bleed kill is the Vampire's kill for barks, quips and `last_killer`. The first tick comes one `bleed_tick` after the first stack; a new stack refreshes the duration and keeps the tick rhythm; a tick due exactly at the end still lands (one stack alone deals 12). Death clears the bleed. Hits carry bleed through two new `Hitbox` fields, `bleed_stacks` and `bleed_stats`; `Enemy.receive_hit` applies them only when the hit landed and the enemy survived, so a burrowed Digger or a killing claw gets none. Red drops over the head show the stacks (placeholder).*
- *Claw: the Brute's punch pattern (`StrikeCycle`, `AttackTrigger`, `TargetPicker.pick` with the 70 degree / 44 px arc and `punch_max_targets` 1, filtered hitbox), plus one bleed stack. A front shield absorbs the claw (9 x 0.85 x 0.4 on a Shielded) but its bleed ticks land in full.*
- *Signature: `ChargeState` with `charge_time` = `strike_hold_time`; let go before 0.4 s = bite, at 0.4 s or later = dash-strike (at 60 ticks/s: 23 held ticks bite, 24 strike). The shared `skill_cooldown` starts on the release tick of a bite that lands or of a strike.*
- *Bite: `TargetPicker.nearest` within `bite_range` (inclusive), ties to the smallest angle to the aim. The kit hands its `bite_hit` hitbox (a child that is never activated) to the enemy's `receive_hit`, sums the `damaged` results and heals through `LifeSteal.apply` (`LifeSteal.amount(dealt, fraction, mult)`; `mult` is for chunk 5's garlic ring). The bite adds no bleed.*
- *Dash-strike: a `DashState` (distance `strike_distance`, duration `strike_duration`, no cooldown of its own). `HeroKit` gained `controls_motion()`, `forced_motion(delta)` and `is_invulnerable()`; `Player.step` moves by the kit while it controls motion (move and dash input ignored, a dash in progress cancelled) and `Player.is_invulnerable()` includes the kit. The strike hitbox (radius 20 px, hits each enemy once) rides along and is switched off on the tick after the lunge ends, so the last position is polled. A swap, rest or wipe cancels the lunge.*
- *Live dash tuning: `Player._sync_tuning` now copies every party hero's `dash_distance`, `dash_duration` and `dash_cooldown` into its `DashState` each tick, so F1 edits apply to the next dash (unchanged at the shipped values).*
- *F1 (section 4.15, the Vampire's part): `TuningParams.slice3()` after `slice2()`, headings Vampire (every section 4.2 value of `vampire_stats.tres`, keys `vampire/<field>`) and Vampire matchups (`dealt/vampire/<enemy>`, `taken/vampire/<enemy>` for all six enemies, and `bleed/vampire/heavy`, a new matchup side "bleed"). Print values adds `[vampire_stats.tres]` and a `bleed = {...}` block. Slice 1 and 2 keys and order are unchanged; `tuning_params_test`'s printed dealt table now expects 8 + 6 rows (planned, not weakened).*
- ***Veto 1, what the bite heals on:** the damage the bite dealt after matchups and any front shield, not capped at the enemy's remaining HP (biting a 3 HP Walker still heals 8). If overkill should not count, heal on the HP actually removed.*
- ***Veto 2, the bite reaches all round:** nearest within 56 px in any direction, the aim only breaks ties ("aim-assisted" in the plan). If it should bite only in front, pick with an arc instead.*
- ***Veto 3, the dash-strike's width:** it hits enemies whose hurtbox comes within 20 px of his path (`VampireKit.STRIKE_HIT_RADIUS`, a constant; the plan gives none). Its direction is the aim-assisted aim, locked on release.*
- ***Veto 4, no claw while holding the signature,** as the Brute cannot punch while charging; he walks at full speed while holding.*
- *Tests: `test/unit/bleed_state_test.gd` 13, `life_steal_test.gd` 11 (with `TargetPicker.nearest`), `slice3_tuning_params_test.gd` 6, `test/scene/vampire_kit_test.gd` 31 (all under 1 s; only ticks that need a hit to land wait for a physics frame; the Flyer and Heavy matchups use a Walker with their `enemy_id`, since the Heavy has no scene until chunk 4). Mutations caught: bleed not credited, no bleed multiplier, no dealt matchup on bleed, no stack cap, no refresh, the tick at expiry dropped, heal on full damage, heal before matchups, cooldown without a bite, strike not invulnerable, claw hitting several, claw or strike without bleed, claw while holding, wrong hold time, move input during the lunge, bite range ignored. "A killing claw adds bleed" is equivalent (`add_bleed` refuses a dead enemy).*

*Chunk 1 implementation notes (no rule changes; two choices the plan left open are flagged for veto):*

- *`RosterState` (`src/core/roster_state.gd`, pure): `recruited`, `party` (0 to 2 while editing, 1 or 2 once confirmed), cleaned like a save (only recruited, no repeats, at most 2, empty takes the first recruited heroes). `recruit`, `press`, `order_only`, `can_confirm(down_ids)`.*
- ***Veto 1, what Interact does on the Party page** (the plan's "toggles it in or out" and "a second press on a selected hero moves it to the front" overlap): a hero **outside** the party joins at the back (refused when the party is full); a hero **second** in the party moves to the front; the hero **at the front** leaves. With only 2 heroes recruited the front hero cannot leave (swap order only). So Vampire + Brute from the default party is: Gunslinger, Gunslinger, Vampire, Vampire. Rows read `[1] Brute`, `[2] Gunslinger`, `[ ] Vampire`, plus `(down)` at 0 HP; a hint line explains the presses.*
- ***Veto 2, a party of one is allowed:** the plan says 1 to 2, so confirming a single living hero works (no partner: no swap, no auto-tag, the HUD's partner portrait is an empty frame, that hero's fall is a wipe). If 1P should always field two when two are alive, `can_confirm` can require it.*
- *Dash or `ui_cancel` on the Party page confirms and returns to the **main** Campfire page (not closing the whole menu), or stays and shows "Pick at least one hero who can fight." Nothing changes until the confirm. On confirm the first hero is active; if it is down, the first living one is (as an auto-tag would).*
- *`PartyState.from_slots` builds a party around existing `HeroSlot`s; `has_partner`, and `stowed_slot`/`stowed_index` return null/-1 in a party of one. `PartyState.new(a, b)` still works for every Slice 1 and 2 test.*
- *`Player.roster_slots` holds one `HeroSlot` per roster hero (`slot_for`), so HP and cooldowns follow a hero in and out of the party; `set_lineup(roster, party)` (a region calls it on arrival from the save), `change_party`, `party_ids`, `down_heroes`. `rest()` and the wipe respawn heal and reset every roster hero. `party_snapshot` carries every roster hero's HP across scene changes, so a benched hero keeps its HP until a rest.*
- *`GameState`: `roster_state(index)`, `party_for(index)`, `set_party(index, ids)` (player 1's party is the saved `party`; other players' parties are session-only in `parties`, cleared by New Game and Continue), `recruit_hero(id)` (known heroes only, saves).*
- *Travel: the menu row, its page and `Region.travel_to` are gone. `SceneRouter.travel_to_campfire` stays because the wipe respawn uses it. Retired from `test/scene/world_test.gd` (rule change, approved): `test_travel_lists_only_discovered_campfires`, `test_travel_lands_at_the_chosen_campfire_in_another_scene`, `test_travel_to_the_campfire_you_are_at_does_nothing`. The two router tests (`test_travel_does_not_rest_or_move_the_respawn_point`, `test_travel_within_the_same_scene_moves_the_party`) stay. The menu row stays **"Audit Ledger"** until chunk 8 turns it into *Ledger* with the Errands page; *Map* arrives with chunk 11.*
- *F1: **Recruit Vampire** (`TuningPanel.recruit_vampire`). He has no kit until chunk 2, so he can move, dash and swap but not attack. His placeholder colour is plum.*
- *Tests: `test/unit/roster_state_test.gd` 16, `test/unit/party_state_test.gd` +4, `test/scene/party_selection_test.gd` 17 (all in the Lab). Mutations caught: bench not rested, party not capped, order-only ignored, downed heroes ignored on confirm, player 2 overwriting the saved party, a party change healing, slots not shared, lineup not applied on arrival, the confirm not applying the party. The commit also adds the `.uid` files Godot generates for the `test/slow` suites (they were missing).*

*Chunk 0 implementation notes (no rule changes, for the next thread; the planned Slice 2 rule change on flags is applied here; three choices the plan left open are flagged for veto):*

- *Branching: `slice3` starts from `slice2` / `main` at `c5bafc7` (Slice 2 chunk 11 tests included), not from the `slice2-economy` tag: that tag sits on the earlier commit and was never pushed (the session proxy refuses tag pushes). Baseline before chunk 0: 1431 green in 11 min.*
- *Godot 4.7.2 (official build, `4.7.2.stable.official.ed1daf0bf`), headless.*
- *Dialogue Manager: **v3.10.5**, the latest 3.x (a 4.x line exists, v4.2.0, not used, since the plan says 3.x). Installed unmodified in `addons/dialogue_manager/`, enabled in Project Settings, with its `DialogueManager` autoload registered last. Proven on 4.7.2 headless with gdUnit4 (`test/scene/dialogue_addon_test.gd`, 5 tests): the plugin is enabled and its autoload runs; `test/fixtures/probe.dialogue` is compiled by `--import`; a line chosen by `if active_hero == "brute"` and a `do set_flag(...)` mutation run through an extra game-state object, for both branches; text compiled at runtime also runs. **The fallback runner is not needed.** Side effects: the plugin lists every `.dialogue` file under `internationalization/locale/translations_pot_files` in `project.godot` (its default; harmless), the first import after enabling prints leak messages at exit (harmless, exit code 0), and the addon ships a C# file the non-.NET build ignores. `docs/TESTING.md` now says to re-import after adding a `.dialogue` file.*
- *Resources (`src/data/`): `vampire_stats.tres` (a `HeroStats`; `HeroStats` gained a Vampire group: `claw_bleed_stacks`, `bleed_dps_per_stack`, `bleed_duration`, `bleed_max_stacks`, `bleed_tick`, `bite_range`, `bite_damage`, `bite_heal_fraction`, `strike_hold_time`, `strike_distance`, `strike_duration`, `strike_damage`, `strike_bleed_stacks`; the claw is the existing basic-attack fields, the shared 5 s cooldown is `skill_cooldown`). `shooter_stats.tres` and `heavy_stats.tres` (`EnemyStats` gained Shooter and Heavy groups: `keep_min`, `keep_max`, `strafe_speed`, `bullet_speed`, `bullet_range`; `slam_radius`, `slam_offset`, `knockback_immune`, `stagger_time`). The Shooter's glow is its `windup` and its bullet damage its `damage`; the Heavy's wind-up and slam damage likewise. `GarlicTuning` (`garlic_tuning.tres`), `TaxCollectorStats` (`tax_collector_stats.tres`, every section 4.11 value; phase thresholds as HP fractions, phase 3 as `phase3_speed_mult` 1.2, suction every 3rd action), `QuestDef` with `QuestStageDef` sub-resources, `CarriageStyle` (`carriage_style_camp.tres`, `carriage_style_citadel.tres`; ids, names and colours only, a test enforces it). `GlobalTuning` gained a Slice 3 world group: `dash_bullet_mult` 0.5, `leash_radius` 900, `leash_return_speed_mult` 1.5, `patrol_speed_mult` 0.7, `sim_radius` 1600.*
- ***Veto 1, placeholders the plan does not give:** the Shooter's `strafe_speed` is 30 px/s (plan: "strafes slowly"); the Heavy starts its slam at `attack_range` 70 px (its slam reaches 90 px); the Vampire's bark and two poop quips are placeholders (\"Thin blood in these streets.\", \"How utterly common.\", \"My cape. My good cape.\").*
- *`Tuning` loads the Vampire, Shooter and Heavy through `HERO_IDS` / `ENEMY_IDS`, plus `garlic` and `tax_collector`, as private deep copies like everything else. Garlic-Censer Monks and Militia Walkers use the Walker's stats (section 4.5: Walker base), so they have no file.*
- *Matchups: rows for the Vampire against all six enemies and for both starters against the Shooter and Heavy (18 dealt, 18 taken). The Heavy's bleed ×1.5 is a new `MatchupTable.bleed` dictionary (`get_bleed`, `set_bleed`, default 1.0), applied on top of `dealt`; only `vampire/heavy` has a row. Bosses and the Runner have no rows (1.0).*
- *`QuestDef.validate(known_heroes)` returns one line per problem: empty id, name or stage list, a stage without a target or Errands text, a negative reward, a recruit of an unknown hero, and taking a key item the quest has not given or collected by then (each item taken at most once). The stand-in Vampire rescue from section 4.8, built in code, is valid. No quest `.tres` ships yet (chunks 8 and 18).*
- *Layer 8 `npcs` in Project Settings and `CollisionLayers.NPCS` (128).*
- *Save version 2 (`SaveData.VERSION` = 2): `roster`, `party`, `quests` (id → `{"stage": int, "done": bool}`, read by chunk 8's `QuestState`), `key_items`, `stamps`, `carriage_stops_unlocked`, `districts_visited`, and `flags` as an open dictionary. Constants: `STARTER_HEROES`, `HERO_IDS`, `PARTY_MAX` 2, `STAMP_SLOTS` 3, `CAMP_STOP`. Reading rules, in the Slice 2 spirit (bad values take defaults): the starters are always in the roster and unknown hero ids are dropped; the party keeps only recruited heroes, at most 2, and an empty party takes the default; the slip keeps the first 3 unique stamps; camp's stop is always unlocked; quests with a bad stage or done flag take 0 / false and entries that are not objects are skipped; flags with a value that is not true/false are dropped (a known flag takes its default).*
- *Migration: a version 1 file decodes with every new key at its default and `file_version` 1; the file stays version 1 on disk until the next save, which writes version 2 (`save_migration_test.gd` runs this through `GameState` and `SaveStore`). `test/fixtures/slice2_save_v1.json` is a Slice 2 save with every Slice 2 field set; `SaveFixture.slice2_save()` is the same data in code. Version 3 is refused.*
- *Slice 1 and 2 tests updated, not weakened (planned changes): the Slice 1 matchup test now checks the sixteen Slice 1 values are all present instead of a size of 8 (the full table size is checked in `slice3_tuning_test.gd`); the missing-matchup test uses an id with no row (`vampire/runner`), since `vampire/walker` now has one; `save_data_test` expects version 2; `save_codec_test`'s unknown-keys test now expects an unknown flag to be kept (the approved rule change) and every other unknown key still ignored; the codec's schema and missing-key tests cover the new keys.*
- *The Lab (`scenes/lab.tscn`, scene and region id `lab`, 60 × 40 tiles, not a combat region, so it adds no region to the save and has no loot): the Lab Campfire (id `lab`, spawn `lab_fire`), spawn `lab_start`, four enemy spawn markers under `EnemySpawns` (`Near`, `Far`, `North`, `South`, all more than 200 px from `lab_start`), a west gate to camp's Campfire, the F1 panel and F2 overlay. `WorldMap` gained `LAB`, `LAB_START_SPAWN` and `LAB_CAMPFIRE`. The carriage stop and the short shortcut come with chunk 10, the districts with chunk 11. Nothing in camp leads to the Lab.*
- *F1: **Go to Lab** (`TuningPanel.go_to_lab`, deferred `go_to(lab, lab_start)`): like a gate, HP carries, nothing rests, the respawn point stays. The other section 4.15 sliders and buttons arrive with the chunks that add their values; `TuningParams` is unchanged.*
- ***Veto 2, the Lab Campfire is a real Campfire:** resting there makes it the respawn point and it joins Slice 2's Travel list until chunk 1 removes Travel. If the Lab should never become a respawn point, make it a stub Campfire (no id) instead.*
- ***Veto 3, F1 Go to Lab does not rest:** it moves the party as a gate does. If the Lab should always start at full HP, rest at the Lab Campfire on arrival.*
- *Tests: 62 new (`slice3_tuning_test.gd` 15, `quest_def_test.gd` 8, `save_v2_test.gd` 22, `save_migration_test.gd` 3, `dialogue_addon_test.gd` 5, `lab_test.gd` 9; the layer test gained the `npcs` assertions); 1493 green in total (the full CLI run: 1492 green in 10 min 56 s, then the one test added after it, in `save_v2_test.gd`, green on its own). 17 of 17 targeted mutations caught (unknown flags dropped again, open flags not written, starters not forced into the roster, party not capped at 2, party not limited to the roster, stamps not capped, camp stop not forced, version left at 1, quest stage not normalised, districts not read, a missing Vampire matchup row, bleed ×1.5 lost, garlic not loaded, the Heavy not knockback-immune, Go to Lab going elsewhere, the quest take-item check removed, the `npcs` bit wrong). The party cap first survived (the test's roster held only two heroes); a test with three recruited heroes now catches it.*
