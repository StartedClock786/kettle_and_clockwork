# Kettle & Clockwork: Slice 2 Implementation Plan

*Paste this document at the start of a new thread, together with the Slice 1 Implementation Plan (its architecture rules, technical decisions and Changes log still apply). Every number and rule below is a decision, not a suggestion. Where a value is "tunable", it is a default that lives in a data resource and can change without touching code.*

## 0. Prerequisite gate

Slice 2 starts only after Slice 1 is done: chunks 7 to 11 (including 9b) complete, the suite green from the CLI, the playtest checklist filled in, and the commit tagged `slice1-poc`. Slice 1 tuning changes from the playtest are expected and do not change this plan. Slice 2 reuses Slice 1's `EncounterCluster`, `Enemy` base, `PlayerRig`, `PartyState`, Campfire stub, kits, `Tuning` and the F1 panel.

*Gate passed 6 Dec 2026: the user declared Slice 1 final, and `main` at `0861fa2` was tagged `slice1-poc`.*

*Slice 2 closed 7 Dec 2026: chunks 0 to 10 done, chunk 11 first accepted by the user without its tests and tagged `slice2-economy`; the chunk 11 tests were then built the same evening (see the status table). The playtest checklist is still open; the kill-count measurement was recorded from the chunk 11 scripted run on 12 Dec 2026 (user, Slice 3 gate 2 waived), see below.*

## 1. What we are building

Slice 2 is the **economy and home-base slice**. It proves that combat pays out, that the payout can be spent, and that the anti-grind cap reads as a joke, not a wall. It opens with one combat change from Slice 1 play: basic attacks stop being autopilot.

**Scope (from the Master Design Document, section 6, plus the scope answers of 6 Dec 2026):**

1. **Basic attack rework:** one press of Space = one punch or one shot (holding does not repeat), and a punch hits one enemy at a time (section 4.10).
2. **Mini Camp Hub** (its own scene): the empty kettle spot, a Campfire waypoint, and the Gunsmith stall.
3. **Test Field** (its own scene): a larger combat region with 8 encounter clusters, a Campfire, and a gate back to camp.
4. **Graduated loot curve** for kills 1 to 100 and beyond: Shards, Health, poop, plus random material drops, with **luck smoothing** so every region pays a predictable Shard total.
5. **Full economy loop:** Shards → Cores (10:1, automatic), materials (one guaranteed base material per cluster, random kill drops), and **2 mini challenges** with Audit Notices paying 5 Shards (tunable) plus a bonus material.
6. **Once-per-region Loot Runner** (the Panicked Tax Auditor).
7. **Gunsmith with 4 Gunslinger upgrades** bought with Cores plus materials.
8. **Minimal save file** (one slot, JSON) holding everything that must survive a quit, especially the lifetime kill count per region.
9. **Cap legibility:** Campfire audit ledger, kill-90 bark, first-poop "OVER QUOTA" beat, hero poop quips.

**The loop to prove:** fight through the Test Field → Shards pop out and become Cores → catch the Auditor → beat an Audit Notice → walk back to camp → buy Ricochet II at the Gunsmith → go back out and *feel* the second bounce. Keep fighting past kill 100 and laugh at the poop.

**Definition of done for Slice 2:**

1. All chunks below are complete and the full suite (Slice 1 plus Slice 2 tests) is green from the CLI.
2. A player can play from a New Game to owning all three required upgrades (section 4.6) in one sitting, without editing values, using one thorough pass of the Test Field plus the Loot Runner, with or without challenges. Luck smoothing makes this hold for every RNG seed.
3. Quitting and continuing restores the wallet, upgrades, kill counts, Shard tallies, cleared-cluster rewards, challenge results and Runner state exactly.
4. The tuning panel can change every value in sections 4.2 to 4.5 and 4.10.
5. The playtest checklist and the kill-count measurement in chunk 11 are filled in.

**Out of scope (deliberately deferred):** the other five merchants and their upgrades, the Gunsmith rescue quest (Slice 3; the Gunsmith is simply present here), signature capstones, other heroes and real regions, the Overworld hub, Foreclosure Seals and gates, quests and dialogue trees, bosses and mini-bosses, bounties, the wizard-head challenge, a separate stamp collectible, hero idle activities in camp, 2P split-screen rendering, gamepad bindings, multiple save slots, a settings menu, audio and final art.

## 2. Decisions taken in this plan (veto any before chunk 0)

These close items the Design Decision Log left open. Each is the log's own suggestion where it had one.

| Open item (log thread) | Decision for Slice 2 |
| --- | --- |
| Shard per drop (T2, T3) | **One Shard drop = 1 Shard.** |
| Base material respawn (T2) | **Once per cluster per save**, like the challenge payout. Later clears pay only normal kill drops. |
| Ledger scope (T3) | **Every Campfire shows every region** the save has visited. Slice 2 has only one region, but the UI lists all. |
| Barks (T3) | **One bark per region per save**, spoken by the active hero when the region's kill count reaches 90. |
| First-poop beat (T3) | A world-space **"OVER QUOTA"** stamp, **once per save** (the first poop in any region). |
| Stamp physicality (T1) | **No separate collectible.** Completion is saved per cluster and shown as an "APPROVED" stamp on the notice post and as a count in the ledger. Revisit in Slice 3. |
| Respawn interaction (T1, T3) | Confirmed: cleared clusters reset on Campfire rest and their kills keep paying under the curve. |
| Cores | **Shards convert to Cores automatically** at 10 Shards (remainder kept). No conversion step at a merchant. |
| Challenge payout | **5 Shards (half a Core) plus 1 Wax Seal**, kept deliberately modest so optional challenges never feel mandatory. The Shard amount is the tunable `challenge_shards`; if playtesting shows challenges feel not worth attempting, raise it to 10 (one full Core) first. |
| Luck (RNG swing in Shards) | **No extra Shard cap per region** (kill 101 already ends Shard drops). Instead, **luck smoothing in both directions** (section 4.2) keeps each region's Shard total within ±3 of the expected amount: every region pays 52 to 58 Shards from kills, so always 5 Cores. Without it, 1 player in 100 would get 44 or fewer and 1 in 100 would get 65 or more. Lucky players are not made overpowered and unlucky ones do not fall behind ("afford everything"). |
| Distances to a cluster | **Always measured to individual enemies, never to a cluster centre**, matching Slice 1 (chunk 9 note a: a cluster wakes when any living member is within 200 px of any player). Slice 2 uses no cluster centre anywhere: the Audit Notice and cluster spacing (section 4.5) both measure to the nearest living member. |
| Basic attacks (Slice 1 play, 6 Dec 2026) | **Holding Space was autopilot**, so: **one press = one attack** for both heroes (no auto-repeat on hold), and **a punch hits one enemy**, not everything in its arc. Crowd damage stays with the skills (Shockwave cone, Fan Volley) and the Gunslinger's ricochet. Section 4.10, chunk 0b. |
| Dropped loot never lost | Shards, materials and Cores on the ground **never despawn**. Rest, wipe or leaving the region **sweeps** them into the wallet, so the supply maths in Thread 2 holds. |
| Gunsmith recruitment | A save flag `merchant_gunsmith_recruited` exists and **defaults to true** in Slice 2. Slice 3's rescue quest will default it to false. |

## 3. Architecture additions

All Slice 1 rules (section 3 of the Slice 1 plan) still apply. Additions:

1. **New pure classes under `src/core/`:** `LootCurve`, `Wallet`, `RegionState`, `UpgradeState`, `StatResolver`, `ChallengeRules`, `RunnerBrain`, `SaveData`, `SaveCodec`, `AttackTrigger`, `TargetPicker`. None of them reference `Node`.
2. **Two new autoloads, both data services, not event buses:**
   - `GameState` owns the live `SaveData` (wallet, upgrades, region states, discovered Campfires, flags) plus **session-only** data (party HP, clusters cleared since the last rest, Runner presence). Scenes read from it and call methods on it. It emits only `wallet_changed` and `upgrades_changed`, which the HUD and stat resolver listen to.
   - `SceneRouter` changes scenes: `go_to(scene_id, spawn_id)`. It writes session state to `GameState` before unloading and places each `PlayerRig` at the named spawn marker after loading.
3. **Upgrades never edit the `.tres` files or `Tuning`.** Gameplay code reads upgradeable values through `StatResolver.get(key)` = base value from `Tuning` + bonuses from owned upgrades. The F1 panel keeps editing the base; bought upgrades stack on top.
4. **Save I/O is isolated** in `SaveStore` (the only node touching `FileAccess`). It writes atomically: write `save_slot_1.json.tmp`, then rename over `save_slot_1.json`. Tests point it at a temporary directory.
5. **Randomness for loot is injected** (one `RandomNumberGenerator` owned by `GameState`, seeded at launch, replaceable in tests). RNG state is not saved.
6. **Kill counting is opt-in on the enemy:** the `Enemy` base gains `counts_for_loot: bool = true`. The Loot Runner and any future boss, mini-boss or challenge-spawned target set it to false.
7. **Cluster distances are per member.** Anything that asks "how close is a player to this cluster?" uses one helper, `EncounterCluster.distance_to_nearest_member(position)`, over living members only. It is the same measure Slice 1's aggro check uses; `EncounterCluster` keeps its Slice 1 per-member aggro and does not switch to a centre check.
8. **2P-readiness (extends Slice 1 rule 8):** the wallet and kill count are shared per save; pickups go to whichever player touches them; the magnet pulls toward the nearest player; barks and quips come from the triggering player's active hero; the Audit Notice shows once (Thread 1 note); the Runner flees from the nearest player. Nothing assumes one player.

**New folders:** `res://src/economy/` (LootDirector, pickups, Gunsmith shop), `res://src/world/` (SceneRouter, Campfire, gates, spawn markers, kettle spot), `res://src/save/` (SaveStore), `res://scenes/regions/` (`camp_hub.tscn`, `test_field.tscn`), `res://scenes/ui/` (title, ledger, shop).

**Collision:** layer 6 `pickups` is now used. Pickups are `Area2D` on `pickups`, masking `players`. The Runner is on `enemies` (so heroes can hit it) but is never in a cluster.

## 4. Gameplay specification and tuning defaults

### 4.1 World and flow

- **Title screen:** *Continue* (only if a save exists) and *New Game* (asks to confirm if a save exists; deletes it). **New Game is the only thing that resets kill counts** (Thread 3).
- **Camp Hub** (about 40 × 24 tiles): player spawn, the **empty kettle spot** (a plinth; Interact shows a placeholder line, for example *"Here sat the Eternal Campfire Kettle. Repossessed. Three copper."*), the **Camp Campfire**, the **Gunsmith stall**, and an **east gate** to the Test Field.
- **Test Field** (about 120 × 40 tiles, region id `test_field`): west entrance gate back to camp, the **Field Campfire** near the entrance, 8 clusters (section 4.5), 3 possible Runner spawn points.
- **Campfire menu** (Interact): *Rest*, *Audit Ledger*, *Travel*. A Campfire is **discovered** the first time you interact with it; *Travel* lists discovered Campfires and moves you there (across scenes via `SceneRouter`).
- **Rest:** heals and revives both heroes, resets all cooldowns (Slice 1 rule), resets every cluster in the current region, clears failed-challenge states in the region, respawns the Runner, sweeps ground loot, saves the game, and records this Campfire as the respawn point.
- **Wipe:** sweeps ground loot, then behaves like a Rest at the last rested Campfire (in another scene if needed). Kill counts are never touched.
- **Scene changes:** party HP carries over within a session. Clusters cleared since the last rest **stay cleared** when you leave and come back; only a rest resets them.
- **Saving:** on Rest, on a purchase, on every scene change, and on quit (`NOTIFICATION_WM_CLOSE_REQUEST`). Loading puts you at the last rested Campfire with full HP and all clusters reset.

### 4.2 Loot curve (resource `LootTuning.tres`)

Every kill of an enemy with `counts_for_loot = true` increments the region's kill count `k` (first kill is k = 1), then decides **exactly one primary drop**:

| Kills | Shard | Health | Poop |
| --- | --- | --- | --- |
| 1–50 | 0.70 | 0.30 | 0 |
| 51–100 | linear 0.70 → 0.10: `0.70 − 0.60 × (k − 50) / 50` | `1 − shard` | 0 |
| 101+ | 0 | 0.70 | 0.30 |

At k = 51 the Shard chance is 0.688; at k = 100 it is 0.10. Expected Shards over kills 1–100 ≈ 54.7 (about 5.5 Cores), matching Thread 3.

**Luck smoothing** (applies to the Shard-or-Health decision only, kills 1–100):

- Each region tracks `shards_dropped` (S, Shards dropped by kills so far; challenge Shards do not count) and the expected total `E(k)` = the sum of `shard_chance(1..k)`, computed from the curve.
- Before rolling kill k, compute `ahead = S − E(k − 1)` (with `E(0) = 0`):
  - `ahead > luck_band` → the drop is **Health**, no roll.
  - `ahead < −luck_band` and `shard_chance(k) > 0` → the drop is a **Shard**, no roll.
  - otherwise → the normal random roll from the table.
- `luck_band` default **3**; `0` turns smoothing off (pure random, used by the rate tests).
- Simulated with 100,000 seeded regions: kills 1–100 always pay **52 to 58 Shards** (unsmoothed: 36 to 73), and the 42 kills of one Test Field pass always pay **26 to 32** (expected 29.4).
- From kill 101 the Shard chance is 0, so smoothing never forces a Shard past the cap, and the poop roll is untouched.

**Material kill drop:** a separate, independent roll at **0.05** per kill for kills 1–100, **0** from 101 on. Drops 1 Brass Scrap. Not smoothed (materials have guaranteed sources).

**Shards to Cores:** every Shard from any source (kill drops, challenge payouts) goes into one Shard count in the wallet. Whenever it reaches 10, it immediately becomes 1 Core and the remainder carries over. The player never converts anything by hand.

Tunable keys: `shard_chance_early` (0.70), `shard_chance_late` (0.10), `taper_start` (50), `cap` (100), `poop_chance_capped` (0.30), `material_chance` (0.05), `bark_kill` (90), `challenge_shards` (5), `luck_band` (3).

### 4.3 Pickups

| Pickup | Effect | Despawn | Look (placeholder) |
| --- | --- | --- | --- |
| Shard | +1 Shard (auto-converts at 10) | never; swept | small cyan diamond |
| Core | +1 Core | never; swept | large gold gear |
| Brass Scrap | +1 material | never; swept | bronze bolt |
| Wax Seal | +1 material (challenges only) | n/a, paid directly | red disc |
| Health | heals the active hero for **15% of its max HP** | 15 s, blinks the last 3 s | red cross |
| Poop | nothing (gag) | **4 s** | brown steaming blob, clearly not a cross |

- Drops pop out from the death position with a short hop (0.2 s, up to 24 px, injected time).
- **Magnet:** within 72 px of a player, pickups fly to that player at 360 px/s; collected within 16 px. Health is not magnetised when the toucher's active hero is at full HP (it stays on the ground for later).
- **Wallet flash:** on any wallet change, a small Shard/Core/material counter fades in at the top corner of the triggering rig's HUD for 2 s. No permanent counter (low HUD clutter).

### 4.4 Cap legibility

- **Audit Ledger** (Campfire menu): one row per visited region: name, phase (**Plentiful** for k ≤ 50, **Thinning** for 51–100, **Picked Clean** for 101+), Auditor (*at large* / *apprehended*), Audit Notices approved (*n of m*). Never shows the raw number.
- **Kill-90 bark:** when k reaches `bark_kill` in a region for the first time in the save, the active hero says a line in a speech bubble for 2.5 s. Placeholders: Brute *"Pockets feel lighter round here."*, Gunslinger *"Slim pickings. These folks are tapped out."*
- **First poop of the save:** a world-space **"OVER QUOTA"** stamp slams onto the poop (1.2 s), once per save.
- **Poop quip:** walking over a poop triggers a line from the toucher's active hero (2 placeholder lines per hero, picked by the loot RNG), at most one quip every 6 s. The poop squishes and despawns.

### 4.5 Test Field clusters, base material and mini challenges

Clusters reuse Slice 1's `EncounterCluster` unchanged: **aggro is per member** (a cluster wakes when any living member is within 200 px of any player, or when a member takes damage), no leashing, at most 1 Shielded each.

| Cluster | Enemies | Count | Challenge |
| --- | --- | --- | --- |
| 1 | 3 Walkers | 3 | none |
| 2 | 4 Walkers, 1 Shielded | 5 | none |
| 3 | 2 Walkers, 3 Flyers | 5 | none |
| 4 | 2 Walkers, 2 Diggers | 4 | **Time limit: clear within 25 s** |
| 5 | 5 Walkers, 1 Shielded | 6 | none |
| 6 | 2 Walkers, 3 Flyers, 1 Shielded | 6 | **Gunslinger only** |
| 7 | 2 Walkers, 2 Diggers, 1 Shielded | 5 | none |
| 8 | 6 Walkers, 2 Flyers | 8 | none |
| **Total** |  | **42** |  |

**Spacing:** every member of one cluster is placed at least **400 px** (twice the aggro radius) from every member of any other cluster, so a player standing anywhere can never be within aggro range of two clusters at once. Measured member to member, not between cluster centres.

**Base material:** the first time each cluster is ever cleared (saved per cluster), it pays **1 Brass Scrap** directly to the wallet. 8 clusters guarantee 8 Brass Scrap, more than the 7 the required upgrades need.

**Mini challenges** (pure `ChallengeRules`; three templates implemented, two placed):

| Template | Fails when | Placed |
| --- | --- | --- |
| `TimeLimit(seconds)` | the timer, started at cluster aggro, runs out before `cluster_cleared` | cluster 4, 25 s |
| `HeroOnly(hero_id)` | from aggro until cleared, no player has `hero_id` active at some moment (1P: the active hero is not `hero_id` at aggro or at any moment after; an auto-tag counts). In 2P it is enough that one player holds that hero at all times (Thread 1, decision 5). | cluster 6, Gunslinger |
| `NoDamage` | the party takes any damage after aggro (hits absorbed by invulnerability do not count) | unit-tested only |

Any template also fails on a wipe. States: `IDLE → ARMED (notice seen) → RUNNING (aggro) → SUCCEEDED | FAILED`.

- **Audit Notice:** a post prop at the cluster edge. When a player comes within **320 px of the nearest living member** of the cluster and the challenge is not completed, a notice card shows at top centre for 3 s (for example *"AUDIT NOTICE: Clear within 25 s."*). It shows again only after that player has been more than 400 px from every living member and comes back. Because aggro also triggers at 200 px from a member, the notice always appears about 120 px before the nearest enemy would notice you, so the player can swap heroes before engaging. Members that move (Diggers underground, dormant enemies do not move) are measured at their current position.
- **While running:** the TimeLimit countdown shows small under the notice area; nothing for the other templates.
- **Success:** a world-space "APPROVED" stamp on the post; **`challenge_shards` Shards (default 5, half a Core) and 1 Wax Seal** paid directly into the wallet, where the Shards count toward the next automatic Core like any others (they do not count toward `shards_dropped` or luck smoothing); saved as completed; the notice never shows again. Kills in the cluster still count and drop normally.
- **Failure:** a "VOID" stamp; pays nothing; retryable after a Campfire rest.
- **Note on the 25 s time limit:** it was set before the basic attack rework (section 4.10). Re-check it in the chunk 7 manual test and the playtest; tune it, not the attack rules, if it becomes unfair.

### 4.6 Gunsmith and upgrades (resource `UpgradeCatalog.tres`)

| Id | Name | Effect (via `StatResolver`) | Cost | Requires | Kind |
| --- | --- | --- | --- | --- | --- |
| `gs_ricochet_2` | Ricochet II | `gunslinger.max_bounces` +1 (1 → 2) | 1 Core, 2 Brass Scrap | none | required |
| `gs_ricochet_3` | Ricochet III | `gunslinger.max_bounces` +1 (2 → 3) | 1 Core, 3 Brass Scrap | `gs_ricochet_2` | required |
| `gs_heavy_rounds` | Heavier Rounds | `gunslinger.shot_damage` × 1.2 (10 → 12) | 1 Core, 2 Brass Scrap | none | required |
| `gs_wide_volley` | Wide Volley | `gunslinger.volley_count` +2 (5 → 7), `gunslinger.volley_fan_deg` +20 (60 → 80) | 1 Core, 1 Wax Seal | none | **optional** |

- Wax Seal (the challenge material) is used **only** by the optional upgrade, so skipping challenges never blocks a required upgrade (Thread 2).
- **Supply check for one thorough pass (42 kills, `challenge_shards` = 5, `luck_band` = 3):** kills pay 26 to 32 Shards (guaranteed by smoothing), plus 1 Core from the Runner.
  - With both challenges: 36 to 42 Shards = 3 or 4 Cores, plus the Runner = **4 or 5 Cores**, enough for 3 required + 1 optional.
  - With one challenge: 31 to 37 Shards = 3 Cores + Runner = **4 Cores**.
  - Without challenges: 2 or 3 Cores + Runner = **3 or 4 Cores**, always enough for the 3 required upgrades.
  - A second pass after a rest (kills 43 to 84) adds about 22 Shards (about 2 Cores). Brass Scrap: 8 guaranteed + about 2 random, against 7 needed.
  - At `challenge_shards` = 10, one full pass with both challenges yields 5 or 6 Cores.
- **Shop UI:** Interact at the stall. Move up/down selects; Interact buys; Dash or `ui_cancel` closes. Each row shows name, effect text, cost, and state (*available*, *can't afford*, *locked: needs Ricochet II*, *owned*). Buying spends, applies at once, saves, and flashes the wallet.
- **Slice 1 code change (planned, not a rule conflict):** the Gunslinger kit and `Projectile` read `max_bounces`, shot damage, volley count and volley fan through `StatResolver` instead of `Tuning` directly.

### 4.7 Loot Runner: the Panicked Tax Auditor (resource `RunnerStats.tres`)

| Value | Default |
| --- | --- |
| HP | 30 (matchup multipliers 1.0 for both heroes) |
| Spot radius | 220 px from the nearest player |
| Flee speed | 175 px/s (Brute walks 150, Gunslinger 190; the Brute catches him with Dash or during a stumble) |
| Flee rhythm | runs 2.2 s, then **stumbles** 0.9 s (stops, pants, fully hittable) |
| Escape | 14 s after first being spotted, he vanishes in a puff of paperwork |
| Attack | none; he never fights back |

- **Movement:** flees directly away from the nearest player, sliding along walls; corners trap him (intended).
- **Spawn:** at region load (if not escaped since the last rest) and on every rest, at one of 3 spawn points picked by the loot RNG. Spawn points sit at least 400 px from every cluster member. Idle wander within 60 px of the spawn point until spotted.
- **Cue:** a gold glint until he is caught for the first time in the region (diegetic "he's worth something" tell).
- **Drops:** first catch in a region (saved): **1 Core pickup**. Later catches: 1 Health + 1 Poop (Thread 3 / master doc).
- **Not counted** toward the kill count or `shards_dropped` (`counts_for_loot = false`), not in any cluster, ignored by enemies, never triggers cluster aggro. He is a valid aim-assist and ricochet target, and a valid punch target.
- **Escaped:** gone until the next rest.

### 4.8 Save file

`user://save_slot_1.json`, schema:

```json
{
  "version": 1,
  "wallet": { "shards": 0, "cores": 0, "materials": { "brass_scrap": 0, "wax_seal": 0 } },
  "upgrades_owned": [],
  "flags": { "merchant_gunsmith_recruited": true, "first_poop_seen": false, "kettle_spot_seen": false },
  "campfires_discovered": ["camp"],
  "respawn_campfire": "camp",
  "regions": {
    "test_field": {
      "kill_count": 0,
      "shards_dropped": 0,
      "bark_fired": false,
      "runner_caught": false,
      "clusters_first_cleared": [],
      "challenges_completed": []
    }
  }
}
```

- `shards` is always 0 to 9 in a valid save (anything at 10 or more has already become Cores).
- `shards_dropped` is the luck-smoothing tally S for the region; `E(k)` is recomputed from the curve, never saved.
- `SaveCodec` converts to and from `SaveData`; unknown keys are ignored, missing keys take defaults, and a `version` higher than the game knows refuses to load (shows a message, never overwrites).
- A corrupt file (bad JSON) is renamed to `save_slot_1.corrupt.json` and the title screen offers New Game only.
- Session-only data (party HP, clusters cleared since last rest, Runner escaped, failed challenges) is **not** saved.

### 4.9 Tuning panel additions (F1)

New sliders: every key in `LootTuning` (including `challenge_shards`, range 0 to 20, and `luck_band`, range 0 to 10), every `RunnerStats` value, the challenge time limit, the Audit Notice radius (320 px), Health heal percent, magnet radius, and the basic attack values from section 4.10 (`attack_buffer`, `punch_max_targets`). New buttons: **Set kill count** (numeric field, current region; also sets `shards_dropped` to the rounded expected value for that kill count, so smoothing does not fire a burst of forced drops), **+1 Core**, **+5 Brass Scrap**, **+1 Wax Seal**, **Reset save**, and **Print values** extended to the new resources. A debug-only **F2 overlay** shows the raw kill count, current Shard chance, `shards_dropped` against the expected value, and the wallet. Neither is visible in normal play.

### 4.10 Basic attack rework (from Slice 1 play, 6 Dec 2026)

**Why:** holding Space auto-repeated punches and shots, which made combat autopilot. Each attack should be a decision.

**One press = one attack (both heroes):**

- Pressing Space starts exactly one punch (Brute) or fires exactly one shot (Gunslinger). **Holding Space does nothing more**; to attack again, release and press again.
- The minimum gap between attacks stays as in Slice 1: **0.45 s** for the punch, **0.30 s** for the shot (`attack_interval`). There is no visible cooldown in the HUD for basic attacks; the gap is just the attack's own rhythm.
- **Input buffer:** a press made during the last **0.10 s** (`attack_buffer`, `GlobalTuning`) of the gap is remembered and the attack starts the moment the gap ends. Presses earlier than that are ignored (so mashing is not faster than clean timing). The buffer is cleared by a swap, auto-tag, rest or wipe.
- Unchanged: the Brute still cannot punch while charging the Shockwave; the Fan Volley and both Shockwaves already fire once per press; the charged Shockwave still uses hold-to-charge.

**A punch hits one enemy (Brute):**

- The punch keeps its 90° arc and 56 px reach as the area in which it can connect, but when the hitbox becomes active it hits **only one** enemy: among the targetable, living enemies whose centre is inside the arc, the one with the **smallest angle to the punch direction** (ties: the nearest). This is the same order aim-assist uses, so the enemy aim-assist turned toward is normally the one punched.
- Damage (18), knockback (120) and matchup multipliers apply to that one enemy only. Other enemies in the arc are untouched and show no number.
- The rule is the tunable `HeroStats.punch_max_targets`, default **1** (raise it on the F1 panel to compare).
- The Shielded enemy, the training dummy and the Loot Runner are all valid punch targets. Shield absorb (60% from the front) is unchanged.
- The Gunslinger's shot already hits one enemy and then ricochets; that stays. Crowd damage for the Brute now comes from the Shockwave cone.

**Supersedes in Slice 1:** chunk 5 note (c) ("holding Space repeats the punch at the 0.45 s interval") and chunk 6 note (d) ("holding Space repeats, like the Brute"); and the punch part of `ArcUtil` hit selection (the arc still decides *who can* be hit, `TargetPicker` decides *who is*).

## 5. Test strategy

Same as Slice 1 (pyramid, tests in the same commit, CLI as source of truth, no real-time waits, regression test first). Additions:

- **Statistical tests are seeded and deterministic:** with `luck_band = 0`, simulate 10,000 kills with a fixed seed and assert observed rates within ±0.02 of the curve; with `luck_band = 3`, simulate 10,000 seeded regions and assert every total stays inside the smoothing bounds; assert expected-Shards maths exactly from the formula.
- **Save tests** use a temporary directory injected into `SaveStore`; never `user://` directly.
- **Scene-change tests** run `SceneRouter` in the scene runner and assert state after the new scene is ready.
- **Input tests for basic attacks** simulate press and release separately (holding an action for many frames, then releasing), never a single "pressed" pulse, so the no-repeat rule is really exercised.
- **Economy integration test** (chunk 11) drives the whole loop through pure classes plus one scene pass, without real time.

## 6. Implementation chunks

Do them in order; do not start a chunk while the suite is red.

### Chunk 0: Branch, resources and layers

- Branch `slice2` from `slice1-poc`. Add resource scripts and `.tres` defaults: `LootTuning` (including `challenge_shards` = 5 and `luck_band` = 3), `RunnerStats`, `UpgradeCatalog` (with `UpgradeDef` sub-resources), `ChallengeDef`. Extend `Tuning` to load them. Enable layer 6 `pickups`. Add `counts_for_loot` to the `Enemy` base. Add `EncounterCluster.distance_to_nearest_member(position)` (living members only), reusing whatever per-member check Slice 1's aggro already does.
- **Tests:** `Tuning` loads every new default; every catalog entry has a valid id, cost and `requires` reference; standard enemies default to `counts_for_loot = true`; `distance_to_nearest_member` returns the distance to the closest living member, ignores dead ones, and agrees with the Slice 1 aggro check at exactly 200 px.
- **Acceptance:** suite green; Slice 1 tests untouched and green.

### Chunk 0b: Basic attack rework

- Pure `AttackTrigger` in `src/core/` (press edge detection, minimum gap from `attack_interval`, `attack_buffer` window, `clear()`), used by both kits instead of the Slice 1 hold-to-repeat logic. Pure `TargetPicker.pick(origin, dir, candidates, arc_deg, radius, max_targets)` (smallest angle to `dir`, ties nearest, only targetable and alive, centres inside the arc). New `GlobalTuning.attack_buffer` = 0.10 and `HeroStats.punch_max_targets` = 1 (Brute).
- Brute punch: on activation, damage and knockback only the picked enemy (or enemies, if `punch_max_targets` > 1). Gunslinger: one shot per press; ricochet unchanged.
- **Tests:** holding Space for 2.0 s produces exactly one punch and exactly one shot; release then press after the gap produces a second; a press at 0.36 s after a punch (inside the 0.10 s buffer) starts the next punch at exactly 0.45 s; a press at 0.30 s is ignored and no punch follows; same for the shot at 0.21 s (buffered) and 0.15 s (ignored); swap, auto-tag, rest and wipe clear a buffered press; three Walkers inside the arc: only the one closest in angle to the punch direction takes 18 damage and knockback, the others keep full HP and show no number; equal angles → the nearer one; an enemy centred outside 90°/56 px is never picked even if it is the only one near; untargetable (burrowed Digger) and dead enemies are skipped; `punch_max_targets` = 3 hits three (in pick order); the Brute still cannot punch while charging; Fan Volley and both Shockwaves unchanged; the Slice 1 Brute-only solo-clear test (Shielded within 30 s) and the chunk 11 combo test still pass with scripted presses instead of a held button.
- **Acceptance:** suite green; Slice 1 tests that relied on hold-to-repeat or multi-target punches are updated, not weakened (they now press repeatedly and assert one target per punch); manual: holding Space in front of Cluster A punches once and stops; tapping in rhythm feels responsive; a punch into a group knocks back one Walker.

### Chunk 1: Core economy logic (pure)

- `LootCurve` (`shard_chance(k)`, `expected_shards(k)`, `decide(k, shards_dropped, rng) → SHARD | HEALTH | POOP` with luck smoothing, `material_roll(k, rng)`, `phase(k)`), `Wallet` (add Shards with auto-convert, add Cores and materials, `can_afford(cost)`, `spend(cost)`), `RegionState` (including `shards_dropped`), `UpgradeState` (`can_buy(id, wallet)` with requires and owned checks, `buy`), `StatResolver`.
- **Tests:** curve boundary values at k = 1, 50, 51, 100, 101; `expected_shards(100)` ≈ 54.7 and `expected_shards(42)` = 29.4; with `luck_band = 0`, seeded 10,000-roll rates within ±0.02 per band; smoothing: forced Health when `ahead` is just above the band, forced Shard when just below, normal roll exactly at ±band, never a forced Shard from kill 101; with `luck_band = 3`, 10,000 seeded regions all pay 52 to 58 Shards over kills 1–100 and 26 to 32 over kills 1–42; material chance zero from 101; phase names at each boundary; Shards 9 + 1 → 1 Core 0 Shards, 25 Shards → 2 Cores 5 Shards, 7 Shards + a 5-Shard challenge payout → 1 Core 2 Shards; spend fails atomically when any ingredient is short; Ricochet III locked without II, owned upgrades not rebuyable; resolver returns base with nothing owned, 2 and 3 bounces with II and III, 12 damage with Heavier Rounds, 7 shots and 80° with Wide Volley; resolver follows a changed base value from the F1 panel.
- **Acceptance:** suite green; no `src/core/` file references `Node`.

### Chunk 2: Save system and GameState

- `SaveData`, `SaveCodec`, `SaveStore` (atomic write, temp-dir injectable), `GameState` autoload, title screen (Continue / New Game with confirm).
- **Tests:** round-trip every field (including `shards_dropped`); missing keys take defaults; unknown keys ignored; higher version refused without overwrite; corrupt JSON renamed and reported; atomic write leaves the old file intact if writing the temp file fails (simulated); New Game resets kill counts and Shard tallies; Continue hidden without a save.
- **Acceptance:** suite green; manual: New Game, quit, Continue lands at camp.

### Chunk 3: Scene routing, Camp Hub, Test Field shell, Campfires

- `SceneRouter`, spawn markers, gates, both region scenes (tiles via the Slice 1 placeholder generator, no clusters yet), Campfire upgraded from the stub (discover, Rest, Travel, Ledger placeholder), kettle spot, wipe → last rested Campfire, party HP carry-over, save triggers on scene change and rest.
- **Tests:** gate moves the rig to the named spawn in the other scene; HP carries across a scene change; Campfire discovery saved; Travel lists only discovered Campfires and lands at the right one; Rest saves and sets the respawn point; wipe in the Test Field after resting at the Camp Campfire respawns at camp; two rigs both arrive at the spawn (2P-readiness).
- **Acceptance:** suite green; manual: walk camp → field → camp, rest, travel.

### Chunk 4: Drops and pickups

- `LootDirector` per region scene (listens to `died` from counted enemies, increments `RegionState`, calls `LootCurve.decide` with the region's `shards_dropped`, updates the tally, spawns pickups), pickup scenes, magnet, despawn timers, sweep on rest/wipe/exit, wallet flash HUD.
- **Tests:** counted kills increment by exactly 1; `counts_for_loot = false` never increments, drops or changes `shards_dropped`; each death spawns exactly one primary drop plus at most one material; every Shard drop increments `shards_dropped` by 1; with a forced RNG, every drop kind spawns its pickup; magnet pulls to the nearest of two players; Health heals 15% of the active hero's max HP and is not magnetised at full HP; Health despawns at 15 s and poop at 4 s; Shards never despawn and are swept into the wallet on rest, wipe and region exit; picking up the 10th Shard turns it into a Core at once; wallet flash appears on the triggering rig only.
- **Acceptance:** suite green; manual: Shards pop out of Walkers and fly into you.

### Chunk 5: Cap legibility

- Ledger UI, kill-90 bark, first-poop "OVER QUOTA" stamp, poop quips and their 6 s throttle, speech bubble component.
- **Tests:** ledger phase per region at k = 50, 51, 100, 101 and never shows the number; bark fires once at k = 90, never again after reload; OVER QUOTA only on the first poop of the save, also across regions and reloads; quip comes from the toucher's active hero and is throttled.
- **Acceptance:** suite green; manual: F1 *Set kill count* to 99, kill two Walkers, read the stamp.

### Chunk 6: Test Field content and base material

- Place the 8 clusters from section 4.5 (left to right, rising difficulty, every member at least 400 px from every member of another cluster), first-clear Brass Scrap, session-cleared persistence across scene changes, reset on rest.
- **Tests:** composition matches the table (42 counted enemies, at most 1 Shielded per cluster); spacing check over every pair of members from different clusters (at least 400 px, member to member); walking along the main path wakes the clusters one at a time and never two at once; first clear pays 1 Brass Scrap once per save, never again after rest or reload; cleared clusters stay cleared after leaving and returning, reset after rest.
- **Acceptance:** suite green; manual: clear all 8 clusters with swapping.

### Chunk 7: Mini challenges

- `ChallengeRules` (pure, three templates), Audit Notice post and notice card, countdown, stamps, payouts, fail/retry, saved completion.
- **Tests:** each template's success and every failure path (timer expiry, wrong hero at aggro, swap mid-fight, auto-tag, damage taken, invulnerable hit not counted, wipe); notice shows when a player comes within 320 px of the nearest living member, also when approaching the cluster from its far side or along its long axis, and always before that cluster aggros; it does not show again until the player has been more than 400 px from every living member; completed notice never shows again, also after reload; success pays exactly `challenge_shards` Shards (5 by default, and 10 when the tunable is set to 10) + 1 Wax Seal, once, and those Shards trigger the automatic Core conversion but leave `shards_dropped` unchanged; failure pays nothing and re-arms only after rest; with two rigs, the notice shows once, and HeroOnly succeeds while at least one player holds the Gunslinger the whole time and fails the moment no player does; a scripted run with one-press-per-attack input clears cluster 4 inside the 25 s limit.
- **Acceptance:** suite green; manual: win cluster 4 on time (tapping, not holding) and fail cluster 6 by swapping.

### Chunk 8: Loot Runner

- `RunnerBrain` (pure: idle, fleeing, stumbling, escaped, caught; flee direction from nearest player), the Runner scene, spawn points, glint, drops, saved first catch.
- **Tests:** spotted at 220 px, not at 221; flees away from the nearest of two players; run/stumble timings 2.2 s / 0.9 s; escapes at 14 s and stays gone until rest; never increments the kill count or `shards_dropped` and never aggros a cluster; spawn points at least 400 px from every cluster member; first catch drops a Core pickup and sets `runner_caught`; later catches drop Health + Poop; respawns on rest at one of the 3 points (seeded); valid aim-assist, punch and ricochet target; a solo-Brute scene test catches him within 30 s of simulated time from a scripted chase using one press per punch.
- **Acceptance:** suite green; manual: catch him with each hero.

### Chunk 9: Gunsmith and upgrade integration

- Shop UI and stall, purchase flow, `StatResolver` wired into the Gunslinger kit and `Projectile` (planned Slice 1 code change, section 4.6).
- **Tests:** rows show the correct state for every combination of owned, locked, affordable; buying spends exactly the cost, applies the effect immediately and saves; a fired bullet after Ricochet II bounces twice and after III three times; shot damage 12 with Heavier Rounds; Fan Volley 7 bullets across 80° with Wide Volley; F1 base edits still apply under owned upgrades; scene-runner test buys with simulated `p1_interact`.
- **Acceptance:** suite green; manual: buy Ricochet II and see the second bounce in the field.

### Chunk 10: Tuning panel and debug tools

- F1 additions and F2 overlay from section 4.9.
- **Tests:** every new slider writes through to live values; changing `challenge_shards` changes the next challenge payout; setting `luck_band` to 0 turns smoothing off for the next kill; changing `attack_buffer` and `punch_max_targets` changes the next attack; *Set kill count* updates the ledger phase and the next drop decision, and sets `shards_dropped` to the rounded expected value; debug buttons change the wallet and save; *Reset save* returns to the title screen; *Print values* includes every new key; neither overlay is visible by default.
- **Acceptance:** suite green.

### Chunk 11: Slice 2 acceptance

- **Economy integration test:** from New Game, scripted play (one press per attack) clears all 8 clusters, wins both challenges, catches the Runner, returns to camp, and buys all three required upgrades plus Wide Volley; run it with at least 20 different loot seeds (smoothing guarantees the outcome for every seed); assert final wallet and owned upgrades.
- **No-challenge variant:** the same run without challenges buys all three required upgrades for every one of those seeds.
- **Persistence test:** the same run, quitting and continuing between every step, ends in the identical state.
- **Cap test:** with the kill count set to 95, ten kills produce the bark at 90 already fired, the phase change at 101, zero Shards and zero materials from kills 101–105, and the OVER QUOTA beat once.
- **2P-readiness:** two rigs share one wallet, one kill count and one Shard tally; extend the Slice 1 search test to `src/economy/` and `src/world/`; a search test that no Slice 2 file computes a cluster centre (all cluster distances go through `distance_to_nearest_member`); a search test that no kit repeats a basic attack while the button is held.
- Fill in the checklist and measurement below; tag `slice2-economy`.

**Playtest checklist (yes/no plus one line of tuning changed):**

1. Does a Shard pop feel rewarding, and does the automatic Core conversion read clearly?
2. Is the Ricochet II purchase visibly felt in the next fight?
3. Did one natural pass afford the three required upgrades? (If not, raise `shard_chance_early` before adding enemies.)
4. Did you notice the taper before the cap? Did the bark land?
5. Did the first poop make you laugh, and did you understand it as the cap, not a bug?
6. Is catching the Auditor exciting rather than annoying? (Tune flee speed and stumble before the escape timer.)
7. Did the Audit Notice give you time to decide and swap before aggro, and did the challenges feel worth attempting? (If the notice comes too late, raise the notice radius; if not worth it, raise `challenge_shards` from 5 to 10 before changing anything else; if they start to feel mandatory, lower it again.)
8. Did you ever check the ledger, and did it answer "was that a bug?"
9. Did drops still feel random, or did you notice the smoothing (for example long Health streaks after a lucky run)? (If it shows, widen `luck_band` to 4 or 5 before turning it off.)
10. Does one-press-per-attack make fights feel active rather than autopilot, without tiring your hand? Does the single-target punch make the Brute rely on the Shockwave for groups without feeling weak? (If tapping feels sluggish, raise `attack_buffer` to 0.15 s before shortening `attack_interval`; if the Brute feels weak in crowds, shorten the Shockwave cooldown before raising `punch_max_targets`.)

**Kill-count measurement (answers the Thread 3 open item):** record kills on your first thorough clear of the Test Field, kills per cluster, time taken, and Cores at the end. Extrapolate to a full region: if a thorough real-region clear would land well under 80 kills, raise cluster density in the Slice 3 Castle Outskirts rather than changing the curve.

*Recorded 12 Dec 2026 from the chunk 11 scripted run, not a hand-played clear (the user waived Slice 3's gate 2 rather than play it): **42 kills** on a thorough clear (clusters 1 to 8: 3, 5, 5, 4, 6, 6, 5, 8), Shard tally 26 to 32, **Cores at the end** (the Runner's included, before the shop) **4 or 5** with both challenges, **3 or 4** without. **Time: not measured**, left to the playtest. Extrapolation: the Test Field is one small region; the Slice 3 Citadel holds 91 counted enemies, inside the 80 to 100 target, so no density change. Its own scripted thorough clear (Slice 3 chunk 17) gives 91 kills and 6 Cores.*

## 7. Rules for the implementing thread

Slice 1 section 7 applies unchanged: chunk by chunk, tests and code together, never silently change a rule (stop, state the conflict, propose a fix, wait), keep placeholder art trivial, update the status table after each chunk. Approved changes go in the Changes log below.

**Chunk status**

| Chunk | Status |
| --- | --- |
| 0 Branch, resources, layers | **Done** (commit `e4aa214` on branch `slice2`; 24 new tests, 781 green in total; 6 of 6 targeted mutations caught) |
| 0b Basic attack rework | **Done** (branch `slice2`; 46 new tests, 828 green in total; 11 of 11 targeted mutations caught. The manual check in a window is still yours: hold Space in front of Cluster A and the Brute punches once and stops; tap in rhythm; punch into a group and only one Walker is knocked back) |
| 1 Core economy logic | **Done** (done ahead of 0 and 0b at the user's request, on branch `slice2-chunk1-economy` from `main`; 59 new tests, 757 green in total; 15 of 15 targeted mutations caught) |
| 2 Save system and GameState | **Done** (commit `980bf67` on branch `slice2`; 90 new tests, 918 green in total; 14 of 14 targeted mutations caught. The manual check in a window is still yours: run the project, New Game, close the window, run again, Continue; you land in the test arena, which stands in for camp until chunk 3) |
| 3 Scene routing, camp, field, Campfires | **Done** (commit `aeccf56` on branch `slice2`; 44 new tests, 962 green in total; 15 of 15 targeted mutations caught. The manual check in a window is still yours: New Game lands at the Camp Campfire; walk east through the gate into the Test Field and back; Interact at each Campfire, Rest, then Travel between them) |
| 4 Drops and pickups | **Done** (commit `579ef3f` on branch `slice2`; 66 new tests, 1028 green in total; 15 of 15 targeted mutations caught. The manual check in a window is still yours: there are no enemies in the Test Field until chunk 6, so check it in chunk 6 or by dropping a Walker into the field in the editor: Shards pop out and fly into you, the counter fades in top right) |
| 5 Cap legibility | **Done** (commit `ea10a99` on branch `slice2`; 74 new tests, 1102 green in total; 14 of 14 targeted mutations caught. The manual check in a window has to wait: the Test Field has no enemies until chunk 6 and *Set kill count* arrives with chunk 10. The scene test `test_kill_count_99_then_two_kills_shows_the_stamp_and_picked_clean` runs the same steps in script) |
| 6 Test Field content and base material | **Done** (commit `e98f3a0` on branch `slice2`; 34 new tests, 1136 green in total; 13 of 13 targeted mutations caught. The manual check in a window is still yours: from the Field Campfire, walk the middle lane east, step up or down into each cluster in turn and clear all 8 with swapping; each first clear flashes +1 Brass Scrap. Also the chunk 4 check: Shards pop out and fly into you) |
| 7 Mini challenges | **Done** (commit `9b740e5` on branch `slice2`, also on `main`; 101 new tests, 1237 green in total; 16 of 16 targeted mutations caught. The manual check in a window is still yours: from the Field Campfire walk east and step down toward cluster 4; the notice card shows before anything wakes; win it on time by tapping Space, not holding; then at cluster 6 start as the Gunslinger and swap mid-fight to see VOID) |
| 8 Loot Runner | **Done** (commit `5a726c7` on branch `slice2`, also on `main`; 67 new tests, 1304 green in total; 18 of 18 targeted mutations caught. The manual check in a window is still yours: from the Field Campfire walk toward one of the field's corners (top left, top right or bottom right) until the gold-glinting clerk bolts; catch him once as the Brute (Dash, or punch while he stumbles) and once as the Gunslinger; the first catch drops a gold Core, later ones Health and a poop; the ledger then says *apprehended*) |
| 9 Gunsmith and upgrades | **Done** (commit `0c9fdbe` on branch `slice2`, also on `main`; 43 new tests, 1347 green in total; 13 of 13 targeted mutations caught, a 14th was equivalent and its redundant check was removed. The manual check in a window is still yours: in camp, walk to the Gunsmith stall up and right of the Campfire, Interact; with 1 Core and 2 Brass Scrap buy Ricochet II; then in the field shoot a Walker standing next to two others and watch the shot bounce twice) |
| 10 Tuning panel and debug tools | **Done** (commit `1ffb339` on branch `slice2`, also on `main`; 69 new tests, 1416 green in total; 14 of 14 targeted mutations caught. The manual check in a window is still yours: in the Test Field press F1, scroll to Debug, Set kill count to 99, kill two Walkers and read the OVER QUOTA stamp (the chunk 5 check); press F2 and watch the kill count and Shard chance change as you fight) |
| 11 Slice 2 acceptance | **Tests done** (7 Dec 2026, after the earlier acceptance without them; 15 new tests, 1431 green in total; 9 of 9 targeted mutations caught. The test work found and fixed one bug, see the chunk 11 notes. **Still yours:** the playtest checklist below, which needs a real play session. The kill-count measurement was recorded from the scripted run on 12 Dec 2026 (Slice 3 gate 2 waived by the user), time left to the playtest. The `slice2-economy` tag stays on the earlier commit; move it if it should include these tests) |

**Changes log**

*No rule changes so far. Plan edits before implementation (6 Dec 2026):*

- *The challenge Shard payout became the tunable `challenge_shards` (default 5); the automatic 10-Shards-to-1-Core conversion is spelled out for every Shard source.*
- *Luck smoothing added (`luck_band` = 3, per-region `shards_dropped` tally in the save) instead of a separate per-region Shard cap.*
- *Cluster distances now match Slice 1 (chunk 9 note a): everything measures to the nearest living member, never a cluster centre. The Audit Notice triggers at 320 px from the nearest member; cluster spacing is at least 400 px member to member; Runner spawn points keep 400 px from every member. `EncounterCluster` keeps its per-member aggro and gains `distance_to_nearest_member`.*
- *`HeroOnly` in 2P now follows the Design Decision Log (Thread 1, decision 5): one player holding the required hero at all times is enough. The earlier wording required it of every player.*
- *Basic attack rework added as chunk 0b (section 4.10): one press = one attack for both heroes (0.10 s input buffer, no hold-to-repeat) and the punch hits one enemy (`punch_max_targets` = 1). Supersedes Slice 1 chunk 5 note (c) and chunk 6 note (d).*

*Chunk 1 implementation notes (no rule changes, for the next thread):*

- *Order: chunk 1 was built before chunks 0 and 0b, at the user's request, on branch `slice2-chunk1-economy` from `main` (the `slice1-poc` tag is still waiting on the Slice 1 playtest). It does not depend on them: every class is pure and takes plain values. When chunk 0 creates the `slice2` branch, base it on this branch (or merge it in).*
- *`LootCurve` holds the curve keys as plain fields with the section 4.2 defaults (`shard_chance_early`, `shard_chance_late`, `taper_start`, `cap`, `poop_chance_capped`, `material_chance`, `luck_band`). Chunk 0 or 4 copies them from `LootTuning` (or reads them at use time, so F1 edits apply). `bark_kill` and `challenge_shards` are not curve values and stay with chunks 5 and 7. `expected_shards` is closed form (exact, no summing drift). A forced (smoothed) drop consumes no random number; `material_roll` consumes none after the cap. `phase(k)` returns `LootCurve.Phase`; `LootCurve.phase_name()` gives "Plentiful", "Thinning", "Picked Clean".*
- *The smoothing bounds are proven, not just sampled: a test walks every reachable Shard tally after each kill and gets exactly 26 to 32 at kill 42 and 52 to 58 at kill 100, for any roll sequence. A guard test shows unsmoothed regions do leave that range. The guard `shard_chance(k) > 0` on forced Shards is tested by setting `shard_chance_late` to 0.*
- *Upgrades in pure form: `UpgradeSpec` (id, display name, effect text, cost, requires, optional, effects) and `StatMod` (key, add, mult). Chunk 0's `UpgradeDef` resources should convert to these (`to_spec()`), so `src/core/` stays free of resources. `StatResolver` result = (base + sum of adds) × product of mults.*
- *`StatResolver.get(key)` is named `value(key)` (plus `int_value(key)`, rounded, for bounces and bullet counts), because GDScript's `Object` already has `get`. The base comes from a `Callable(key) -> float` read on every call, so F1 edits show through under owned upgrades; chunk 9 maps stat keys such as `gunslinger.max_bounces` to `Tuning` fields (`GlobalTuning.max_bounces`, Gunslinger `attack_damage`, `fan_count`, `fan_spread_deg`).*
- *`Wallet` costs are Dictionaries of id to amount (`&"cores"`, `&"shards"`, or a material id such as `&"brass_scrap"`, `&"wax_seal"`). `add_shards` returns how many Cores it made (for the wallet flash). `spend` checks everything first, so it never half-spends. `UpgradeState.buy` and `Wallet` emit no signals; `GameState` (chunk 2) emits `wallet_changed` and `upgrades_changed`.*
- *`RegionState.record_kill()` returns the new k; `mark_cluster_cleared` and `complete_challenge` return true only the first time (when the base material or challenge reward is paid).*
- *Test fixture: `test/unit/gunsmith_catalog_fixture.gd` builds the four section 4.6 upgrades and the Slice 1 base values in code for the pure tests.*

*Chunk 0 implementation notes (no rule changes, for the next thread):*

- *Branching: `main` at `0861fa2` is tagged `slice1-poc` (Slice 1 declared final by the user on 6 Dec 2026). The `slice2` branch starts from `slice2-chunk1-economy` (which is `slice1-poc` plus chunk 1), so chunk 1 is already in it. The tag exists in the local clone; pushing it was refused by the session's network proxy (HTTP 403 on tag pushes, branch pushes work), so it still has to be pushed from a normal machine: `git tag -a slice1-poc 0861fa2 -m "Slice 1 proof of concept complete" && git push origin slice1-poc`.*
- *Files (all in `src/data/`): `LootTuning` (`loot_tuning.tres`; every section 4.2 key, grouped Curve / Luck smoothing / Cap legibility and challenges), `RunnerStats` (`runner_stats.tres`; `enemy_id` = `runner`, HP 30, spot 220 px, flee 175 px/s, run 2.2 s, stumble 0.9 s, escape 14 s, plus `wander_radius` = 60 px from section 4.7's idle wander), `UpgradeCatalog` (`upgrade_catalog.tres`) with `UpgradeDef` sub-resources whose effects are `StatModDef` sub-resources, and `ChallengeDef` (`challenge_test_field_c4.tres`: TIME_LIMIT 25 s on cluster `4`; `challenge_test_field_c6.tres`: HERO_ONLY `gunslinger` on cluster `6`). Each `ChallengeDef` carries `challenge_id` (the id saved in `challenges_completed`), `region_id`, `cluster_name`, `template`, `seconds`, `hero_id` and `notice_text`. Chunk 6 must name the Test Field clusters `1` to `8` so the `cluster_name` matches.*
- *`Tuning` gained `loot`, `runner`, `upgrades` and `challenges` (id → `ChallengeDef`, ids in `Tuning.CHALLENGE_IDS`, plus `Tuning.challenge(id)`), loaded as private deep copies like the Slice 1 resources (a test proves edits to nested upgrade costs and effects do not leak). The Runner's matchup multipliers come from the `MatchupTable` default of 1.0 for an unknown id; no matchup rows were added.*
- *Bridges to the pure classes: `LootTuning.apply_to(curve)` copies the seven curve values into a `LootCurve` (fresh one if none is passed); chunk 4 should call it before each decision so F1 edits apply to the next kill. `UpgradeDef.to_spec()` and `UpgradeCatalog.to_specs()` feed `UpgradeState`; a test checks the `.tres` matches `gunsmith_catalog_fixture.gd` field by field and that the resolved stats are 3 bounces, 12 damage, 7 shots and 80°. `UpgradeCatalog.validate()` returns one line per problem (empty or duplicate id, empty cost, unknown cost id, amount not a positive int, missing or self `requires`, effect without a key); the shipped catalog returns none. `for_merchant(&"gunsmith")` lists the Gunsmith's four in order. Display names and effect texts are placeholders.*
- *Layer 6 `pickups` was already named in Project Settings (and covered by `collision_layers_test.gd`) since Slice 1 chunk 0, with `CollisionLayers.PICKUPS`; nothing to change.*
- *`Enemy.counts_for_loot` is an `@export` (default true), so a scene can set it and `EncounterCluster.reset()` keeps it when respawning.*
- *`EncounterCluster.living_positions()` is now the one source of member positions, used by both the Slice 1 aggro `step()` and the new `distance_to_nearest_member(point)` (returns `INF` when no member is alive). The pure measure is `ClusterState.nearest_distance(positions, point)`, exactly consistent with `ClusterState.any_within`. Living means `alive`, not just "still in `members`": a member is briefly still listed while its `died` signal runs, and chunk 4 and 7 listeners on `died` must not see it (a test covers this; it was the one mutation the first tests missed).*

*Chunk 0b implementation notes (no rule changes, for the next thread):*

- *`AttackTrigger` (`src/core/`) does not own a timer: the gap is still the hero's `attack_cd` in its `HeroSlot` (so it keeps ticking in the background, as in Slice 1), and the kit passes `attack_cd.remaining` into `update(held, gap_remaining, buffer, can_fire)` every tick. It fires on a press edge when the gap is over, buffers a press made with at most `attack_buffer` left (inclusive) and fires it on the first tick the gap is over (even if the button is still held), and ignores earlier presses. `can_fire` false (the Brute charging or mid-punch) ignores a press and drops a buffered press that comes due. `clear()` drops the buffer and treats the button as held, so a button still down after a swap, auto-tag, rest or wipe needs a release first, the same rule the Gunslinger's skill press already followed. Both kits call it from `cancel()`, which the Player already calls on every one of those four events (auto-tag goes through `PartyState.swapped`).*
- *Timing at 60 ticks/s: the kit steps before `PartyState.tick`, so a 0.45 s punch gap ends on tick 27 and a 0.30 s shot gap on tick 18, exactly as in Slice 1. The plan's 0.36 s / 0.21 s presses are tested exactly in the pure test (0.01 s steps) and at the nearest 1/60 s tick in the scene test (tick 22 = 0.367 s, tick 13 = 0.217 s).*
- *`TargetPicker.pick` returns `TargetInfo`s in pick order. The Brute picks when the punch hitbox goes live (end of the 0.10 s wind-up), from the positions at that moment, and the `Hitbox` gained a target filter (`filter_targets`, `target_ids`: owner instance ids) so the physics overlap can hit only the picked enemies during the 0.12 s window. `BruteKit.punch_targets()` exposes the pick for tests and debugging. Damage numbers come from hits, so unpicked enemies show none.*
- *New tunables: `GlobalTuning.attack_buffer` = 0.10 (group Basic attack) and `HeroStats.punch_max_targets` = 1 (set in `brute_stats.tres`; the field's default is 1 for every hero but only the Brute reads it). Their F1 sliders are chunk 10.*
- *Slice 1 tests updated, not weakened (nine tests in five files): the punch-arc test is now two tests, one Walker each (ahead, and near the 45 degree edge); "three punches kill a Walker" presses three times; the 0.45 s and tuned-interval tests press with the buffer set to 0 and check that an early press is ignored and a press after the gap lands (the tuned one also checks that the same presses land only every other time at 0.45 s); the Gunslinger's 0.30 s rhythm test now mashes (a press every other tick) and still fires on ticks 0, 18, 36, 54; the interval-from-tuning test mashes for 1 s at 0.5 s and gets 2 shots; "punches ignore cover" moves the Shielded 3 px off the line (still inside the 24 px cover band) so the tucked Walker is the one-target pick; the two solo clears press every other tick; the Slice 1 full-arena combo presses `p1_attack` for 2 frames and releases for 2 instead of holding. All still meet their limits (solo clears within 30 s, combo within 10 s).*

*Chunk 2 implementation notes (no rule changes, for the next thread):*

- *Files: `SaveData`, `SaveCodec` and `SaveDecodeResult` (statuses `OK`, `CORRUPT`, `TOO_NEW`, `MISSING`) in `src/core/`; `SaveStore` in `src/save/`; the `GameState` autoload in `src/autoload/game_state.gd` (registered after `Tuning`); `TitleScreen` in `src/ui/title_screen.gd` with `scenes/ui/title.tscn`, now the project's main scene.*
- *`SaveStore` is a `RefCounted`, not a node; "the only node touching `FileAccess`" is enforced as "the only file under `src/` mentioning `FileAccess`" by a search test. `SaveStore.new(dir)` takes the directory; tests use gdUnit's `create_temp_dir` and never the real slot.*
- *`GameState` has no `class_name` (Godot forbids one equal to the autoload name). Tests `preload` the script, call `configure(SaveStore.new(temp_dir))` and add their own instance; `TitleScreen.game_state` is injectable the same way. The autoload saves only while `in_game` (between New Game / Continue and `end_game()`), so the test run never writes `user://`.*
- *Codec reading rules beyond the plan's wording (all "missing keys take defaults" in spirit): a wrongly typed value takes its default, negative counts become 0, a saved Shard count of 10 or more is converted to Cores on load, duplicate names are kept once, unknown flags and materials are dropped, and the respawn Campfire is always added to `campfires_discovered`. `GameState` drops owned upgrade ids the catalog no longer knows. Writing uses unsorted keys, so regions keep their first-visit order.*
- *Regions are created on first use (`SaveData.region(id)` / `GameState.region(id)`); a New Game save has none. "Has a region entry" is what "visited" means for the chunk 5 ledger, so chunk 3 or 4 should touch `GameState.region(id)` when a region scene loads.*
- *Too-new save: Continue is hidden, the title explains it, and neither `save()` nor quitting writes over it. **New Game is still offered behind the confirm and replaces it**, as an explicit player choice; veto this if "never overwrites" should also block New Game. Corrupt save: renamed to `save_slot_1.corrupt.json` (replacing an older one), Continue hidden, New Game starts without a confirm (no save is left).*
- *New Game deletes the save first, so it is gone even if writing the fresh save fails.*
- *`UpgradeState.owned` and `SaveData.upgrades_owned` are the same array, so a purchase is in the save at once. `GameState.buy_upgrade(id)` spends, emits both signals and saves (ready for chunk 9). `add_shards` / `add_cores` / `add_material` emit `wallet_changed` (no arguments yet; chunk 4's per-rig wallet flash may add the triggering rig).*
- *Session-only fields exist and are cleared by New Game and Continue (`reset_session()`): `party_hp` (player index → hero id → HP), `clusters_cleared` (region → cluster ids), `runner_escaped` (region → bool), `challenges_failed`. Chunk 3 fills them and calls `reset_session()` (or the relevant part) on rest.*
- *Save triggers now: New Game, purchase and quit (`NOTIFICATION_WM_CLOSE_REQUEST`). Rest and scene change are chunk 3. The title's `start_scene` is `res://scenes/main.tscn` (the test arena, with the Slice 1 Campfire stub) until chunk 3; chunk 3 should replace `_start()` with `SceneRouter.go_to` to the save's `respawn_campfire`.*
- *Test helpers: `test/unit/save_fixture.gd` (`SaveFixture.full_save()`, every field away from its default) and `test/unit/save_store_test_helper.gd` (`remove_tree`, `write_raw`). Failed temp writes are simulated by putting a directory where `save_slot_1.json.tmp` should go.*

*Chunk 3 implementation notes (no rule changes, for the next thread; two choices the plan left open are flagged for veto):*

- *Files: `WorldMap` (scene id → scene file and name; Campfire id → scene, spawn marker and name), `Region`, `SpawnMarker`, `RegionGate`, `KettleSpot` and the `SceneRouter` autoload (no `class_name`, registered after `GameState`) in `src/world/`; `CampfireMenu` in `src/ui/`; `scenes/regions/camp_hub.tscn` (40 × 24 tiles, scene and region id `camp`) and `test_field.tscn` (120 × 40, `test_field`). Campfire ids are `camp` and `field`; spawn markers `camp_fire`, `east_entry` (camp) and `field_fire`, `west_entry` (field). The Campfire script stayed at `src/entities/campfire.gd` so the Slice 1 scenes keep their references.*
- *Both region scenes include the F1 `TuningPanel`. The Gunsmith stall is not placed yet (chunk 9). `Region.clusters()` is empty until chunk 6, which places `EncounterCluster` children named `1` to `8`; the region already resets them on rest.*
- *`SceneRouter.go_to(scene_id, spawn_id)` asks the old `Region` for `before_exit()` (captures party HP; chunk 4 adds the loot sweep there), swaps the scene, places every rig at the marker (player 2 is 32 px below player 1), restores HP and saves. The autoload swaps the tree's current scene; tests give it a host node and their own `GameState` through `configure()`. Gates, menus and wipes call it deferred, because they fire inside physics or input callbacks. `start_game()` (title New Game / Continue) goes to the save's respawn Campfire without carrying anything from a scene already shown.*
- *Session carry-over: `GameState.store_party` / `party_snapshot` keep each player's HP per hero in `party_hp` and, added here, the active hero index in `party_active`, so walking through a gate does not swap you back to the Brute. A downed hero stays down. `GameState.player_count` (session, default 1) is how many rigs a region makes; tests set 2.*
- *Visiting a combat region (`is_combat_region`, Test Field only) creates its saved `RegionState`, so the chunk 5 ledger lists it; the Camp Hub gets none.*
- *Campfire: with an id inside a `Region` it has the menu; without (the test arena) it stays the Slice 1 stub and rests at once, so every Slice 1 Campfire test is unchanged. Interact discovers it (saved the first time) and opens a per-player `CampfireMenu` in that rig's HUD layer; while open, `Player.modal` holds the player still and the menu reads that player's input (move up/down, Interact, Dash or `ui_cancel` to go back or close). Travel lists discovered Campfires in discovery order, marks the current one "(here)" (choosing it does nothing) and does not rest or move the respawn point. The ledger page is a placeholder listing visited region names, never a number.*
- *Saves now happen on New Game, Campfire discovery, Rest, every scene change, purchase and quit.*
- ***Veto 1, rest in 2P:** a Rest (and so a wipe) heals every player in the region, not just the one who chose it, since it also resets the clusters for everyone. 1P is unaffected.*
- ***Veto 2, rest scope:** following the letter of section 4.1, a rest clears the session state (clusters cleared, Runner escaped, failed challenges) of **the region the Campfire is in** only, and all stored party HP. So wiping in the Test Field after resting at camp rests at camp and leaves Test Field clusters cleared this session still cleared until a rest at the Field Campfire or a reload. If a rest should reset every region, it is a one-line change in `GameState.rest_at`.*
- *Wipe: the Slice 1 respawn still runs first, then the region asks the router to go to the last rested Campfire (another scene if needed) and rest there; every rig's wipe fade plays. Kill counts and Shard tallies are untouched (tested).*
- *Kettle spot: Interact shows the placeholder line above the plinth for 3 s (time injected through `step`) and sets `kettle_spot_seen`.*
- *Title: `start_scene` is gone; New Game and Continue call `SceneRouter.start_game()` (deferred). The test arena (`scenes/main.tscn`) is no longer reachable from the title; it stays as the Slice 1 test bed.*

*Chunk 4 implementation notes (no rule changes, for the next thread; one choice the plan left open is flagged for veto):*

- *Files: `PickupRules` in `src/core/` (pure: kinds, hop, magnet, collecting, despawn and blink timers, Health heal); `Pickup` and `LootDirector` in `src/economy/`; `WalletFlash` in `src/ui/`. The Test Field scene has a `LootDirector` node; the Camp Hub has none. `Region.loot_director()` finds it and `Region.sweep_loot()` sweeps.*
- *New tunables in `LootTuning`, group Pickups (section 4.3 values): `magnet_radius` 72, `magnet_speed` 360, `collect_radius` 16, `health_heal_percent` 0.15, `health_lifetime` 15, `health_blink` 3, `poop_lifetime` 4, `hop_time` 0.2, `hop_distance` 24. `LootTuning.apply_pickups_to(rules)` copies them; the director re-applies curve and pickup values before every kill, so F1 edits (chunk 10) apply to the next kill.*
- *`LootDirector` watches every `Enemy` that enters its region (through `SceneTree.node_added`, so cluster members respawned by `reset()` are watched too) and ignores enemies elsewhere. On a counted death: `record_kill`, `LootCurve.decide` from the saved `shards_dropped`, `record_shard_drop` on a Shard, then `material_roll`. The loot RNG is used only for those two calls, in that order; drop landing spots come from a fixed golden-angle spread by kill number, not the RNG. It emits `kill_recorded(k, drop, material)` (chunk 5: bark at k = 90, first-poop beat) and `pickup_collected(pickup, player)` (chunk 5: poop quip). `spawn(kind, at, landing)` is public for the Runner's Core (chunk 8).*
- *Pickups are `Area2D` on `pickups` masking `players`, as section 3 says, but the rules are distances, not overlaps (deterministic with injected time). Monitoring starts off and `monitorable` goes on deferred, because kills happen inside physics callbacks. A real Brute punch kill in a scene test drops and collects without engine errors.*
- *Magnet and collecting go to the nearest **eligible** player within range. Poop is never pulled; walking onto it (16 px) squishes it with no effect (chunk 5 adds the quip and the OVER QUOTA stamp).*
- ***Veto 3, Health in 2P:** a player whose active hero is at full HP is not eligible for Health at all, so a hurt player 60 px away pulls it even when a full-HP player stands nearer. In 1P this is exactly section 4.3 (not pulled, not taken at full HP; it stays for later).*
- *Sweeps: rest (before healing, so the rest's save holds the wallet), wipe (in `Region._on_player_wiped`, before the router moves the party), leaving the region (`before_exit`), and quit (the director handles `NOTIFICATION_WM_CLOSE_REQUEST`, sweeps and saves again, because `GameState` saves first). A sweep credits Shards, Cores and Brass Scrap, removes Health and Poop without effect, and flashes every rig (it has no single toucher).*
- *Wallet flash: `GameState.wallet_changed` keeps no arguments; the director calls `Player.flash_wallet(wallet)` on the toucher only. `WalletFlash` sits top right in the rig's HUD layer, shows Shards n / 10, Cores and any material held, fades in 0.15 s and out over the last 0.5 s of its 2 s, and restarts on every change. Health pickups do not flash it.*
- *`Player` gained `can_take_pickup(kind)`, `heal_active_fraction(f)` (never overheals, nothing for a downed hero) and `flash_wallet(wallet)`.*

*Chunk 5 implementation notes (no rule changes, for the next thread; one choice the plan left open is flagged for veto):*

- *Files: `AuditLedger` and `CapRules` in `src/core/` (pure); `CapBeats` in `src/economy/` (a `Node` in `test_field.tscn` after the `LootDirector`, which it finds through `Region.loot_director()` and listens to); `SpeechBubble` and `WorldStamp` in `src/ui/`. Every rig now has a `SpeechBubble` (world space, above the head, so each 2P view sees it) and `Player.say(line, seconds)`.*
- *Ledger: `CampfireMenu.info_lines()` on the ledger page is now `AuditLedger.lines(...)`: per visited region, four lines: the name, then indented the phase (from `Tuning.loot.apply_to()`, so tuned `taper_start` / `cap` move the boundaries), `Auditor: at large / apprehended` (`runner_caught`) and `Audit Notices approved: n of m` (n = `challenges_completed`, m = the `Tuning` challenges whose `region_id` is that region; a region without notices says "none posted"). The placeholder line is gone; the menu is 300 px wide.*
- *Bark: fires on the kill whose number **equals** `bark_kill`, once per region (`bark_fired`). A kill count set past it (chunk 10's *Set kill count* to 95) therefore never barks late, which matches the chunk 11 cap test ("bark at 90 already fired"). Chunk 10 may still want *Set kill count* to set `bark_fired` when it jumps past `bark_kill`, for a tidy ledger of state. `bark_kill` = 0 turns it off.*
- *Who barks: `LootDirector.record_kill(at, killer)` sets `last_killer` before emitting `kill_recorded`. The killer is the player whose hitbox last hit the enemy (new `Enemy.last_hit_source`; every hero hitbox and bullet has the rig as `source`), else the nearest player to the kill.*
- *`bark_fired` and `first_poop_seen` are **saved at once** when they flip, so a crash after the beat never repeats it.*
- *OVER QUOTA: on the first POOP pickup spawned in any region (it listens to `pickup_spawned`, so the Runner's later-catch poop in chunk 8 counts too), a `WorldStamp` slams (2.2× to 1× over 0.15 s) onto where the poop lands and goes after `stamp_time`. `WorldStamp.create(text, at, duration, color)` is ready for chunk 7's APPROVED (green) and VOID stamps.*
- *Quips: walking onto a poop (the chunk 4 collect) makes the toucher's active hero say one of its `poop_quips`, chosen by the loot RNG (one random number per quip, none while throttled).*
- ***Veto 4, quip throttle in 2P:** the 6 s throttle is **per player**, so two players stepping in poop at once both quip. In 1P this is exactly section 4.4. One line in `CapRules.try_quip` makes it shared.*
- *Lines live in the hero data: `HeroStats.bark_line` and `HeroStats.poop_quips` (group Lines), set in `brute_stats.tres` and `gunslinger_stats.tres`. Barks are the plan's placeholders; quips are new placeholders (Brute: "That is not a Shard.", "Smells like overtime."; Gunslinger: "Wiping that off my boot.", "Even the varmints are broke.").*
- *New tunables in `LootTuning` (group Cap legibility and challenges): `speech_time` 2.5 s, `quip_interval` 6 s, `stamp_time` 1.2 s, read at use time. Their F1 sliders belong to chunk 10.*
- *Time is injected: `CapBeats.step(delta)` drives the quip clock and its stamps, `SpeechBubble.step(delta)` the bubble; each has `auto_step` for play.*

*Chunk 6 implementation notes (no rule changes, for the next thread):*

- *Layout (`scenes/regions/test_field.tscn`, 32 px tiles, 3840 × 1280 px): the 8 clusters sit in two lanes either side of a clear middle lane at y = 640. Odd clusters are in the top lane (centre y = 280), even ones in the bottom lane (y = 1000), 370 px apart in x from x = 760 (cluster 1) to x = 3350 (cluster 8). Members fill a 40 px grid within ±40 px in x and −80 to +40 px in y of the cluster position (mirrored in the bottom lane), so the top lane spans y 200 to 320 and the bottom lane 960 to 1080. Closest members of two clusters: 620 px (same lane) and 640 px (across lanes), against the 400 px rule. Each Shielded stands at the front of its cluster facing the middle lane.*
- *The middle lane is 320 px from every member, so walking it wakes nothing (tested every 8 px end to end); it is the safe corridor back to the Campfire. The **main path** is a hidden `Line2D` named `MainPath` in the scene: from the Field Campfire spawn along the middle lane, up or down into each cluster in turn, back to the middle, and on to the east end. The scene test walks it in 8 px steps, fights out each cluster where it wakes, and checks that they wake 1 to 8 in order and never two at once (42 kills, 8 Brass Scrap).*
- *Room for chunk 8: points at least 400 px from every member include (280, 160), (280, 1120), (3776, 160) and (3776, 640). *(Corrected in chunk 8: (3776, 1120) is only 394 px from cluster 8's member at (3390, 1040); a test caught it.)* Nothing in the middle lane qualifies (it is 320 px from the lanes), so the Runner's three spawn points should come from the ends of the field or the walls, unless chunk 8 moves a cluster.*
- *Clusters are named `1` to `8` (node name and `cluster_name`), matching the chunk 0 `ChallengeDef.cluster_name`. `EncounterCluster.cluster_id()` returns `cluster_name`, or the node name when it is empty; `Region.cluster(id)` finds one.*
- *First clear: `Region` connects every cluster's `cluster_cleared` to `GameState.clear_cluster(region_id, cluster_id)`, which adds the cluster to the session's `clusters_cleared` and, the first time ever (`RegionState.mark_cluster_cleared`), pays 1 Brass Scrap (`GameState.BASE_MATERIAL`, `BASE_MATERIAL_AMOUNT`, constants since the plan does not list them as tunable) and saves at once. The wallet flashes on the player credited with the last kill (`LootDirector.last_killer`), or on every rig if there is none.*
- *Staying cleared: when a region loads, every cluster in the session's `clusters_cleared` calls the new `EncounterCluster.clear_quietly()`: its members are freed without dying (no kill, no drop, no `cluster_cleared`) and `ClusterState.set_cleared()` marks it cleared without signals, so it never aggros. A rest in the region resets it as before (`reset()` respawns from the specs captured in `_ready`). A partly fought cluster is not cleared and comes back whole when you return. A reload (Continue) clears the session, so every cluster is back. Under chunk 3's veto 2, a rest at camp leaves the field's cleared clusters cleared (a test documents it).*
- *Slice 1 test bed unchanged. One chunk 3 assertion was the placeholder "the Test Field has no clusters yet"; it now expects 8 clusters in the field and none at camp.*

*Chunk 7 implementation notes (no rule changes, for the next thread; two choices the plan left open are flagged for veto):*

- *Files: `ChallengeRules` and `NoticeLatch` in `src/core/` (pure); `AuditChallenge` in `src/economy/` (the post prop and all the wiring); `AuditNoticeCard` in `src/ui/` (one per rig, in its HUD layer, stepped by `Player.step`). `ChallengeDef.to_rules()` builds the pure rules (the two `Template` enums share their order; a test checks it). The Test Field has two posts, `AuditPost4` at (1760, 920) for `test_field_c4` and `AuditPost6` at (2500, 900) for `test_field_c6`, each within 200 px of its own cluster and more than 320 px from every other cluster. `Region.challenges()` / `Region.challenge(id)` find them.*
- *Rules: a TIME_LIMIT clear at exactly the limit still succeeds; the clock fails the challenge on the first tick past it. HERO_ONLY checks the active heroes at aggro, on every `Player.swapped` (swap or auto-tag) and every step; in 2P one player holding the hero is enough. NO_DAMAGE listens to the new `Player.hurt(amount)`, emitted only for damage actually applied, so hits absorbed by dash or swap invulnerability never count. Any running challenge fails on any player's wipe.*
- *The time limit is `ChallengeDef.seconds` (the live `Tuning.challenges` copy), read until the clock starts, so the chunk 10 slider applies to the next attempt. New tunables in `LootTuning` (group Cap legibility and challenges): `notice_radius` 320, `notice_rearm_radius` 400, `notice_time` 3 s. The APPROVED / VOID stamps reuse `stamp_time`.*
- *Notice: one latch per challenge, shared by all players (a player within `notice_radius` of the nearest living member shows it; it re-opens only when every player is beyond `notice_rearm_radius`). That is section 4.5 in 1P and "the notice shows once" in 2P: the card goes on the triggering (nearest) rig and the others get a small "Audit notice posted" marker, as the Design Decision Log's Thread 1 note suggests. Seeing the notice arms the challenge (ARMED). No notice while running, failed or completed. The TIME_LIMIT countdown ("AUDIT: n s", rounded up) shows on every rig while it runs; each post hides only the countdown it put up.*
- *A cluster woken before anyone saw its notice (for example shot from beyond 320 px) still starts the challenge, and shows the notice at that moment to the nearest player.*
- *Payout: `GameState.complete_challenge(region_id, challenge_id, shards)` pays `challenge_shards` (read live) plus `GameState.CHALLENGE_MATERIAL_AMOUNT` (1) `CHALLENGE_MATERIAL` (Wax Seal) once per save, never touches `shards_dropped`, emits `wallet_changed` and saves at once. The wallet flashes on the player credited with the last kill (every rig if none). The post keeps "APPROVED" for good, and "VOID" while failed. Failures live in the session's `challenges_failed` (`GameState.fail_challenge`), are not saved, and are cleared by a rest in the challenge's region (chunk 3's `rest_at`); a rest at camp leaves a field failure in place (chunk 3, veto 2).*
- ***Veto 5, leaving mid-run:** walking out of the region (gate or Travel) while a challenge is running fails it (VOID, retry after a rest), so RUNNING always ends in SUCCEEDED or FAILED. The alternative is to drop it back to IDLE, since the cluster comes back whole anyway; one line in `ChallengeRules.on_abandon`.*
- ***Veto 6, failed means silent:** a failed challenge shows no notice until it is re-armed by a rest (showing a challenge the player cannot attempt would mislead). The post's VOID mark says why.*
- *Middle lane: cluster 6's Shielded stands exactly 320 px from the middle lane (y 960 against 640), so walking the lane past cluster 6 shows its notice (inclusive radius) without waking anything. Cluster 4's nearest member is 360 px from the lane, so its notice shows only when you step down toward it. Both are fine for the challenge (the notice comes early); move a member if the lane notice for cluster 6 feels noisy.*
- *Scripted clear of cluster 4 with one press per attack (the Brute only, walking down from the middle lane, pressing every other tick at the nearest targetable member): cleared in 5.2 s of simulated time, well inside 25 s, without a wipe. The 25 s limit looks generous after the attack rework; leave it for the playtest (section 4.5 note).*

*Chunk 8 implementation notes (no rule changes, for the next thread; one choice the plan left open is flagged for veto):*

- *Files: `RunnerBrain` in `src/core/` (pure); `LootRunner` in `src/enemies/` with `scenes/loot_runner.tscn`; `RunnerSpawner` in `src/economy/`. The Test Field has a `RunnerSpawner` node with three `Marker2D` spawn points: `SpawnWest` (280, 160), `SpawnEastTop` (3776, 160) and `SpawnEastBottom` (3776, 1200). Each is at least 400 px from every cluster member (closest: 418 px, cluster 8) and more than 220 px from every segment of the `MainPath`, so walking the main path never startles him. `Region.runner_spawner()` and `Region.loot_runner()` find them; the Camp Hub has none.*
- *Brain: idle, he ambles at 40 px/s between points at 0.75 × `wander_radius` from his spawn point (golden-angle spread, 0.8 s pause each; deterministic, no RNG), so he never leaves the 60 px circle. Spotting is inclusive (220 px spots, 221 does not), measured to the nearest player, and is final: he never goes back to idle. From the spotting tick he runs 2.2 s, stumbles 0.9 s (zero velocity), and so on; at 60 ticks/s the first stumble starts on tick 132 and the next run on tick 186. The 14 s escape clock starts at the spot and also cuts a stumble short. Flee direction is recomputed every tick from the nearest player; a player standing exactly on him keeps the last direction. Wander speed and pause are constants (the plan lists no tunable for them).*
- *`RunnerStats.apply_to(brain)` copies spot radius, flee speed, run and stumble times, escape time and wander radius; the Runner calls it every tick, so chunk 10's sliders apply at once. His 30 HP is read when he spawns.*
- *`LootRunner` extends `Enemy`, so aim-assist, the punch's `TargetPicker`, ricochet and knockback treat him like any enemy (tested: the Brute's punch picks him and deals 18, a ricochet off a Walker reaches him for 8, aim-assist bends toward him). He overrides `step` (no chase, no attack cycle; his hitbox never activates) and is in no cluster, so he never wakes one, also when he flees through one or dies inside its aggro radius (tested). On escape he goes out of play without dying (`alive` false, untargetable, hidden, no `died`), so nothing drops.*
- *Spawner: the spawn point is the loot RNG's `randi_range(0, 2)`, drawn at region load (unless he escaped since the last rest in the region) and on every rest there (`Region.rest_at` calls `after_rest` after GameState's rest), which replaces any Runner still about. Drops go through the region's `LootDirector.spawn`, so they hop, magnetise, flash and are swept like kill drops: the first catch ever (`GameState.catch_runner`, saves at once) drops a Core 24 px up; later catches drop Health to the left and a Poop to the right (the Poop also triggers the first-poop OVER QUOTA beat if it is the save's first). Escape: `GameState.escape_runner` (session only, cleared by a rest in the region) and a `*poof*` paper stamp (`WorldStamp`, `stamp_time`). The glint is on while `runner_caught` is false.*
- *One RNG draw more: entering the Test Field now consumes one loot random number (the spawn pick), before any kill. One Slice 2 test (`loot_test.gd`, the ten-kill reproducibility test) reseeds after entering; nothing else changed.*
- ***Veto 7, caught means back on re-entry:** following the letter of section 4.7, only an escape keeps him away until a rest. After a catch, leaving the field and coming back spawns him again (a later catch: Health + Poop only, so nothing to farm). If he should also stay gone until a rest once caught, it is a one-line change in `RunnerSpawner._on_runner_died` (call `escape_runner` there too, or a separate session flag).*
- *Scripted solo-Brute chases (one press per punch, every other tick in reach; Dash when 60 to 160 px away): from each spawn point he flees into the corner and is caught in 2.1 to 2.6 s; in the open middle lane, starting 200 px ahead, in 5.9 s, well inside his 14 s. The corners make him easy; if the playtest finds him too easy, move the spawn points off the walls before touching flee speed (checklist item 6).*

*Chunk 9 implementation notes (no rule changes, for the next thread; one choice the plan left open is flagged for veto):*

- *Files: `ShopRules` in `src/core/` (pure: `row_state` = OWNED, else LOCKED, else AVAILABLE or CANT_AFFORD, in that priority; `state_text`; `cost_text`, Cores first); `UpgradeStats` in `src/economy/` (the four stat keys and their base values, plus `resolver(hero, globals, upgrades)`); `GunsmithStall` in `src/economy/`; `GunsmithShop` in `src/ui/`. `Region.gunsmith_stall()` finds the stall.*
- *Stat keys map to the live tuning data: `gunslinger.max_bounces` to `GlobalTuning.max_bounces`, `gunslinger.shot_damage` to the Gunslinger's `attack_damage`, `gunslinger.volley_count` to `fan_count`, `gunslinger.volley_fan_deg` to `fan_spread_deg`. The base is read at every call, so F1 edits show through under owned upgrades (tested: base 2 bounces + Ricochet II = 3; base 20 damage + Heavier Rounds = 24). A test checks every catalog effect names a known key.*
- *`GunslingerKit.resolver()` builds the resolver on each shot from the hero's live stats, `Tuning.globals` and `owned_upgrades()`: an injected `upgrades` (tests), else the region's `GameState`, else the autoload. Shot damage, volley count and fan go through it; `Projectile.launch` gained an optional `max_bounces` (default −1 = `GlobalTuning.max_bounces`, so Slice 1 callers and tests are unchanged), and the kit passes the resolved value for every bullet, so Fan Volley bullets get the upgraded bounces too. Values are read when a bullet is fired: a bullet in the air keeps the bounces it left with.*
- ***Veto 8, Heavier Rounds and the Fan Volley:** following the letter of section 4.6, Heavier Rounds raises only the basic shot (`shot_damage`, 10 to 12); Fan Volley bullets stay at 8. If it should also raise the volley, add a `gunslinger.volley_damage` key (base `fan_damage`) and a second effect on the upgrade.*
- *Camp Hub: the stall stands at (864, 304), up and right of the Campfire, more than 120 px from the Campfire and the kettle spot, so the nearest-interactable rule never picks the wrong one. Placeholder art: awning, counter, a pistol, a GUNSMITH sign.*
- *Shop: one per player in its HUD layer, holding the player still through `Player.modal`, like the Campfire menu. Rows in catalog order (`UpgradeCatalog.for_merchant(&"gunsmith")`): name, cost, state, effect text; a top line shows Cores, Shards n/10, Brass Scrap and Wax Seal while open. Move up/down wraps; Interact buys the selected row through `GameState.buy_upgrade` (spends, emits `wallet_changed` and `upgrades_changed`, saves) and flashes the buyer's wallet; Dash or `ui_cancel` closes. The press of Interact that opens the shop never buys: the shop ignores Interact until it has seen it released once.*
- *Empty stall: when `merchant_gunsmith_recruited` is false (never in Slice 2; ready for Slice 3's rescue quest), Interact opens nothing and the player says a placeholder line ("An empty stall. Whoever worked here left in a hurry.").*

*Chunk 10 implementation notes (no rule changes, for the next thread; one choice the plan left open is flagged for veto):*

- *Files: `DebugReadout` in `src/core/` (pure: the F2 lines); `DebugOverlay` in `src/ui/` (a hidden `CanvasLayer` node in `camp_hub.tscn`, `test_field.tscn` and the Slice 1 `main.tscn`, next to the `TuningPanel`; F2 toggles it; while open it re-reads every frame). New input action `InputSetup.DEBUG_OVERLAY` (`debug_overlay`, F2).*
- *Slider table: `TuningParam` gained `source` ("loot", "runner", "challenge"), `challenge_id` and `group` (panel heading), plus `TuningParam.of(...)` and `TuningParam.challenge(...)`; `TuningParam.hero` takes `is_int`. `TuningParams.all()` is now `slice1()` (unchanged keys and order) followed by `slice2()`. `read`, `write` and `print_text` take an optional fifth argument, `extra` = `TuningParams.extra_from(Tuning)` (loot, runner, challenges); without it Slice 2 values read 0 and are not written, so Slice 1 callers are unchanged. Slice 2 keys: `attack_buffer`, `brute/attack_interval`, `gunslinger/attack_interval`, `brute/punch_max_targets`, `loot/<field>` for all 24 `LootTuning` fields, `runner/<field>` for the 7 `RunnerStats` values, and `challenge/test_field_c4/seconds`. Headings: Basic attack, Loot curve, Pickups, Cap legibility, Challenges and Audit Notice, Loot Runner. The attack intervals are not named in section 4.9 but are section 4.10 values (definition of done 4), so they are on the panel too.*
- *Print values adds `[loot_tuning.tres]`, `[runner_stats.tres]` and `[challenge_test_field_c4.tres]` blocks, and prints whole-number fields as ints (hero blocks now print the stored value, so `punch_max_targets = 1`, not `1.0`).*
- *Every slider is live: the director, cap beats, challenges and Runner already read `Tuning.loot` / `Tuning.runner` / the shared `ChallengeDef` at use time (chunks 4 to 8), so a change applies to the next kill, payout, attempt or tick (tested for `challenge_shards`, the time limit, `luck_band`, `attack_buffer`, `attack_interval`, `punch_max_targets` and the Runner).*
- *Fix in the Slice 1 panel: `TuningPanel.set_value` now writes even when the slider already shows the value. Sliders sit at their minimum until the panel is first opened, so setting a value to the minimum before opening (for example `luck_band` 0) used to do nothing. In play the panel is always opened first, so nothing changed for a player.*
- *Set kill count (SpinBox, default 99, and button): only in a combat region (does nothing at camp). `RegionState.set_kill_count(k, curve, bark_kill)` sets the count, sets `shards_dropped` to the rounded expected value under the live curve, and sets `bark_fired` exactly when k has reached `bark_kill` (as chunk 5 suggested: a jump past 90 never barks late, matching chunk 11's cap test). **Veto 9:** a jump back below `bark_kill` clears `bark_fired`, so the bark can be re-tested; if the bark should stay fired once fired, make it `bark_fired or ...`. `GameState.set_kill_count` saves at once.*
- *+1 Core, +5 Brass Scrap, +1 Wax Seal go through `GameState.add_cores` / `add_material` (so `wallet_changed` fires) and save. No wallet flash (no toucher).*
- *Reset save: `GameState.reset_save()` deletes the save, clears live data and the session and stops saving (`in_game` false); then `SceneRouter.go_to_title()` (new, deferred because the panel goes with the scene) swaps in `scenes/ui/title.tscn` with the router's GameState injected. The title then offers New Game only.*
- *F2 overlay lines: "Region: Test Field", "Kill count: 42 (Plentiful)", "Next kill 43: Shard chance 0.700", "Shards dropped: 29 / expected 29.4 (ahead -0.4, band 3.0)", and the wallet. Outside a combat region only the region name ("(no loot)") and the wallet.*
- *Known gap, not fixed: the cluster 4 notice card text is the `ChallengeDef.notice_text` string ("Clear within 25 s."), so after moving the time limit slider the card still says 25 s while the countdown uses the new value. Harmless for tuning; if it matters, build the text from `seconds` for TIME_LIMIT notices.*

*Chunk 11 implementation notes (no rule changes, for the next thread):*

- *File: `test/scene/slice2_acceptance_test.gd`. The loop runs in the real region scenes through `SceneRouter`: New Game at camp, the east gate, the Field Campfire menu (Rest), each cluster approached from the middle lane until it wakes (notices and aggro checked every 4 px), the Audit posts, the Runner spawner, back to camp, and the Gunsmith shop (`interact`, `select_id`, `choose`). Time is stepped by hand. Kills go through each enemy's real death path, credited to the player (`last_hit_source`); the one-press-per-attack combat that lands them is already proven per enemy type by the chunk 0b, 7 and 8 scripted fights, and a full real-input pass would cost about a minute of real time per seed. Pickups are collected by walking onto them; Health at full HP stays and goes on leaving.*
- *Economy integration: 20 seeds with both challenges won (the Brute swaps to the Gunslinger when the cluster 6 notice shows) end owning all four upgrades; the same 20 without challenges (cluster 4 left to run past 25 s, cluster 6 met as the Brute, both VOID) own the three required ones. Every end state is checked against what the loot actually paid: kill count 42, Shard tally 26 to 32, 8 first clears, the Runner caught, Cores = (tally + 5 per challenge) / 10 + 1 − purchases, Shards = the remainder, Brass Scrap = 8 + random drops − 7, Wax Seal = challenges − Wide Volley, and the file on disk equals the live state. Cores before the shop: 4 or 5 with challenges (5 for 4 of 20 seeds), 3 or 4 without (4 for 4 of 20), exactly as section 4.6 predicts.*
- *Persistence: the run is split into 14 steps (into the field and rest, 8 clusters, the Runner, 4 purchases). The loot RNG is reseeded from (seed, step) at the start of every step, because its state is not saved (section 3 rule 5); with that, the run that quits (the close request to GameState and down the region, then a fresh GameState continues from the file) ends in exactly the save of the uninterrupted run, for one seed with and one without challenges. Each Continue is also checked to restore exactly what the quit saved. A further test checks a Continue lands at the last rested Campfire with full HP and every cluster back.*
- *Cap: kill count set to 95 (as the F1 button does), seed 1111, ten kills. No bark (fired by the jump), Thinning in the ledger to kill 100 and Picked Clean from 101, kills 101 to 105 drop no Shard and no material and leave the Shard tally alone, four poops and exactly one OVER QUOTA stamp; the ledger never shows a kill number.*
- *2P-readiness: two rigs, each clearing a cluster and picking up half the loot, share one kill count, one Shard tally and one wallet. The Slice 1 single-player scans now run explicitly over `src/economy`, `src/world` and `src/save`. A centre scan over all of `src/` (centroid, cluster centre, average position, a cluster node's own position, member positions divided by their count) finds nothing, and the per-member helper is used by the Audit post and the cluster. A kit scan checks that both kits start a basic attack only through `trigger.update(attack_held, ...)` and never read input themselves. Each scan has a test that feeds it offending samples.*
- *Bug found and fixed: on quit the engine passes the close request down the tree, and while the `LootDirector` handles it its children are locked, so the quit sweep's `remove_child` on each pickup failed with an engine error (the wallet was still credited and saved; the chunk 4 test only called the director directly). `Pickup.remove(detach)` and `LootDirector.sweep(detach)` now take a flag; the quit sweep frees pickups without detaching them. Regression test in `loot_test.gd`: `test_quitting_through_the_tree_sweeps_without_engine_errors` (gdUnit's `assert_error(...).is_success()`).*
- *Mutations caught: the quit sweep detaching again; luck smoothing off; a challenge paying one Shard short; the save codec dropping `shards_dropped`; the codec dropping `kill_count`; a material drop past the cap; OVER QUOTA on every poop; the Gunslinger firing while the button is held.*
