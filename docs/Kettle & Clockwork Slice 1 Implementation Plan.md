# Kettle & Clockwork: Slice 1 Implementation Plan

*Paste this document at the start of a new thread. It is self-contained: the implementing thread needs nothing else except the Master Design Document and the Design Decision Log if it wants background. Every number and rule below is a decision, not a suggestion. Where a value is "tunable", it is a default that lives in a data resource and can change without touching code.*

## 1. What we are building

Slice 1 is a **proof of concept (PoC)**: a combat and keyboard toybox in a single test arena. Two heroes (Brute, Gunslinger), four enemy archetypes (Walker, Shielded, Flyer, Digger), Quick-Swap, cooldown skills, Dash, 8-way aim with soft aim-assist, and a small tuning panel.

**The fun loop to prove (Thread 1):** you face a group with one shielded enemy. The Brute smashes the shield, you Quick-Swap to the Gunslinger, and ricochets chain through the crowd. This is the ideal play, never forced: the Brute alone can clear everything, and the Gunslinger alone can clear everything (the shield absorbs damage but never blocks it entirely).

**Definition of done for Slice 1:**

1. All chunks below are complete and the full automated test suite is green from the command line.
2. The 10-second combo above works in the test arena, and each hero can also clear every cluster alone.
3. The tuning panel can change every value in section 4.
4. The architecture checks for later 2P split-screen (section 3, rule 8) all pass.
5. The playtest checklist in chunk 11 is filled in.

**Out of scope (deliberately deferred, not open questions):** loot, Shards, Cores, poop gag, Loot Runner, camp hub, merchants, quests, bosses, other heroes and regions, split-screen rendering, gamepad bindings, audio, final art, gaps and gap-failure rules (Slice 3 decides these), save files, and mini challenges.

## 2. Technical decisions

| Topic | Decision |
| --- | --- |
| Engine | **Godot 4.7.2** (latest stable found at time of writing). Use the newest 4.7.x patch; do not use 4.8 dev builds. |
| Language | **Typed GDScript** everywhere (`var x: int`, typed function signatures, `class_name` on reusable classes). |
| Rendering | Pure 2D: `Node2D` + `CharacterBody2D` + `TileMapLayer`. Arena root has `y_sort_enabled = true` so entities sort by Y. |
| Physics | Default 60 ticks. Top-down: `CharacterBody2D` with `motion_mode = MOTION_MODE_FLOATING`, no gravity. |
| Test framework | **gdUnit4 6.x** (installed under `addons/gdUnit4`). Third-party verification shows gdUnit4 6.2.3 passing against Godot 4.7.2. Fallback if it fails to install in chunk 0: **GUT 9.7.1**; the test design below works for either. |
| Art | Placeholder only. Entities draw themselves with `_draw()` (colored shapes, ellipse shadow, facing line). A script generates the placeholder tileset PNG. No external art. |
| Version control | Git from chunk 0, one commit per chunk minimum. |

**Collision layers** (set names in Project Settings):

| Layer | Name |
| --- | --- |
| 1 | world |
| 2 | players |
| 3 | enemies |
| 4 | player\_attacks |
| 5 | enemy\_attacks |
| 6 | pickups (reserved) |
| 7 | triggers |

**Folder layout:**

```
res://addons/gdUnit4/
res://src/core/        pure logic, RefCounted only, no node access
res://src/data/        Resource scripts and .tres tuning files
res://src/autoload/    Tuning, InputSetup
res://src/entities/    Player, Enemy bases, projectiles, hitboxes
res://src/heroes/      BruteKit, GunslingerKit
res://src/enemies/     Walker, Shielded, Flyer, Digger
res://src/ui/          HUD, tuning panel, damage numbers
res://scenes/          .tscn files
res://test/unit/       pure-logic tests
res://test/scene/      scene and integration tests
res://tools/           editor scripts (tile generator)
res://docs/            TESTING.md, this plan
```

## 3. Architecture rules (the implementing thread must follow these)

1. **Logic lives in pure `RefCounted` classes under `src/core/`** (cooldowns, damage math, aim, ricochet targeting, party state). Nodes are thin and call into them. This is what makes the code unit-testable without a scene.
2. **Time is injected.** Every stateful class has `tick(delta: float)`. Tests call `tick` directly; no test waits on real time.
3. **Randomness is injected.** Use a seeded `RandomNumberGenerator` passed in, never global `randf()`.
4. **Tuning values come from resources**, never magic numbers in scripts. Autoload `Tuning` loads `HeroStats`, `EnemyStats`, `MatchupTable` and `GlobalTuning` from `src/data/*.tres`. The tuning panel edits these loaded resources at runtime.
5. **Input is per player.** Actions are named `p1_move_left`, `p1_aim_up`, `p1_attack`, and so on. Code reads actions through the player's prefix string, never hardcoded `p1_`.
6. **Signals up, calls down.** Components emit signals (`died`, `damaged`, `cluster_cleared`); parents wire them. No autoload signal bus in Slice 1.
7. **Collision filtering via layers and masks only**, as defined above.
8. **2P-readiness rules** (checked by tests in chunk 11): no `get_first_node_in_group("players")` assumptions (enemies target the nearest node in group `players`); camera and HUD are children of a `PlayerRig` scene (Player + Camera2D + HUD `CanvasLayer`), not global singletons; nothing assumes exactly one player exists.

## 4. Gameplay specification and tuning defaults (all resolved)

### 4.1 Controls (1P, keyboard)

| Action | Key | Notes |
| --- | --- | --- |
| Move | W A S D | 8-way, normalized |
| Aim | I J K L | Combined keys give diagonals (8-way). If no aim key is held, aim = last move direction. |
| Basic attack | Space | Tap = normal. Hold behavior is hero-specific. |
| Signature skill | E | Tap/hold supported by the input layer. The Gunslinger ignores hold. |
| Dash | Left Shift |  |
| Interact | F |  |
| Quick-Swap | Q |  |

All actions are registered in code by autoload `InputSetup` (so they are testable). `p2_*` action names are reserved but not bound in Slice 1.

**Aim-assist:** aim is snapped to 8 directions; then if an enemy lies inside a cone of **30° half-angle** and within **320 px**, the aim direction rotates to the enemy with the smallest angle (ties: nearest). Untargetable enemies (burrowed Diggers) are ignored. Applies to the Brute's punch direction, **both Brute shockwaves (tap and charged)** and the Gunslinger's shots.

### 4.2 Heroes

| Value | Brute | Gunslinger |
| --- | --- | --- |
| Max HP | 140 | 80 |
| Move speed (px/s) | 150 | 190 |
| Dash | 90 px over 0.15 s, cooldown 1.2 s, invulnerable for the whole dash (both heroes) | same |
| Basic attack | Arc punch: 90° arc, radius 56 px, wind-up 0.10 s, active 0.12 s, damage 18, attack interval 0.45 s, knockback 120 | Shot: projectile speed 420 px/s, range 360 px, damage 10, interval 0.30 s |
| Signature skill | **Shockwave** (see below), cooldown 6.0 s | **Fan Volley**: 5 shots in a 60° fan, damage 8 each, each can ricochet, cooldown 7.0 s |

**Brute Shockwave:** tap releases a small shockwave (cone 120°, radius 80 px, damage 20, no shield break). Hold up to 0.8 s to charge (slowed to 50% speed while charging); releasing at full charge fires a large shockwave, **also a cone: 120° (`charge_cone_deg`), radius 130 px, damage 35**, that **breaks shields**. It is **not a ring**: enemies behind the Brute or outside the cone are not hit. Both waves point in the aim-assisted aim direction, locked on release. While charging, a faint cone outline in the current aim direction shows where the wave will go (placeholder line drawing). Releasing earlier than 0.8 s is a tap. The cooldown starts on release. Shields stop both waves for enemies behind them (see Shield rules, section 4.4).

**Ricochet rules (Gunslinger):**

- A shot that hits an enemy spawns a bounce to the nearest valid enemy within **140 px** (`bounce_range`), at **80%** of the previous hit's damage (`bounce_damage_mult`).
- Default `max_bounces = 1` (the design's later upgrades make it 2 and 3; both values must be tested but only 1 is the default).
- Valid target: alive, targetable, not already hit by this same shot chain, not the enemy just hit.
- **Shielded enemies do not chain** when hit on the shield's front arc (the bullet ends there). Hit from the back or side, or with a broken shield, they chain normally.
- Bounce travel is instant-visual (a fast 0.05 s tween on a bullet sprite); damage applies on arrival.

### 4.3 Party and Quick-Swap

- Party of 2 per player. Each hero has its own HP and its own cooldowns (skill, dash, attack interval).
- **Cooldowns tick in the background** for the stowed hero.
- Quick-Swap cooldown: **2.0 s**, shared by the party. Swap is instant with 0.15 s of invulnerability on the incoming hero.
- Active hero reaching 0 HP: partner auto-tags in **ignoring the swap cooldown**, and the swap cooldown is set to 2.0 s. The fallen hero stays at 0 HP until rest.
- Both heroes at 0 HP: party wipe. Fade out, reset to arena start, heal both to full, reset all clusters (stand-in for the Campfire reset).
- **Both heroes low while swap is on cooldown:** there is **no panic button** in Slice 1. The tension is intentional; auto-tag at 0 HP is the safety net.
- **Campfire stub:** Interact at the stub heals both heroes to full and resets all clusters.

### 4.4 Enemies

All enemies telegraph melee with a **red wind-up flash**. Damage numbers appear on every hit.

| Enemy | HP | Speed | Behavior | Attack |
| --- | --- | --- | --- | --- |
| Walker | 40 | 70 | Walks straight at the nearest player | Melee, wind-up 0.40 s, damage 10, interval 1.2 s |
| Shielded | 60 | 50 | Walks toward the player; the shield faces the player and turns at 180°/s | Melee, wind-up 0.50 s, damage 12, interval 1.4 s |
| Flyer | 25 | 90 | Hovers (sprite 14 px above a ground shadow; the body and hitbox are at the shadow position, so melee can hit it) and swoops | Swoop, wind-up 0.50 s, damage 8, interval 1.6 s |
| Digger | 35 | 110 underground | Burrowed: invulnerable and untargetable, shown as a moving mound. Within 48 px of the target it stops and shows a 0.5 s mound telegraph, then surfaces. Surfaced for 2.5 s (can attack once, damage 14), then re-burrows. Only vulnerable while surfaced. | Pop-up strike |

**Shield rules:**

- Front arc is **±60°** of the shield facing. Damage from the front arc is reduced by **60%** (`shield_absorb`). Hits from outside the arc are unreduced.
- Shield state: **intact** or **broken**. The Brute's charged shockwave sets it broken for **6.0 s**; while broken, absorb is 0 and chaining works.
- **The breaking hit is fully absorbed:** when the charged shockwave hits an intact shield on its front arc, the Shielded enemy takes **0 damage** from that hit (the shield soaks all of it while it shatters), the shield breaks for 6.0 s, and knockback still applies. Instead of a "0", the damage number shows a **"BREAK"** text. If the charged wave hits from the side or back (outside the front arc), the enemy takes the full damage and the shield still breaks. The tap shockwave and all other attacks keep the normal 60% front-arc absorb.
- **Shield cover against shockwaves:** an intact shield also protects the enemies standing behind it. For each enemy inside a shockwave's cone, the wave does not reach it if a Shielded enemy with an intact shield lies between the Brute and that enemy, and the Brute is inside that shield's front arc. "Between" means: the Shielded enemy is closer to the Brute than the target, and its centre is within **24 px** (`shield_block_half_width`) of the straight line from the Brute to the target's centre. A covered enemy takes no damage, no knockback and shows no number. Cover applies to the tap and the charged shockwave, and **also during the breaking hit**: the wave that shatters a shield still does not pass through it. A broken shield gives no cover; neither does a shield facing away from the Brute. Punches and bullets are unchanged (bullets already stop on a front-arc shield).
- Shielded enemies are sparse: at most **1 per cluster**, except cluster C in the arena (see chunk 9).
- **Opportunity cue:** when the swap partner's skill is ready and an intact-shield enemy is within 400 px of the active player, the partner's HUD portrait flashes and the shield glows (pulsing outline) in the world. Both cues disappear when the shield breaks or the skill is used.

**Encounter clusters:** a cluster is a named group with an aggro radius of **200 px**. When any member notices a player (within the radius) or takes damage, the whole cluster aggros. When all members die it emits `cluster_cleared` once. A Campfire reset respawns the members and re-arms the cluster. Clusters are the design unit; there are no rooms.

### 4.5 Matchup table ("different, never bad")

Multipliers on damage **dealt by the hero to the enemy** and damage **taken by the hero from the enemy**. All are within the design's \~15–25% band.

| Hero | vs | Dealt | Taken |
| --- | --- | --- | --- |
| Brute | Walker | 1.00 | 0.85 |
| Brute | Shielded | 1.00 | 1.00 |
| Brute | Flyer | 0.80 | 1.20 |
| Brute | Digger | 1.00 | 1.00 |
| Gunslinger | Walker | 1.00 | 1.20 |
| Gunslinger | Shielded | 1.00 | 1.00 |
| Gunslinger | Flyer | 1.20 | 0.90 |
| Gunslinger | Digger | 1.15 | 1.15 |

**Tell (so the player can feel it):** damage numbers are tinted green when the matchup multiplier is above 1.0, grey when below, white when 1.0. The enemy archetype's own visual cue (shield, shadow, mound, red wind-up) is the other tell.

### 4.6 Tuning panel

A debug overlay toggled with **F1**. It exposes sliders for: `shield_absorb`, `shield_break_duration`, `shield_block_half_width`, `charge_cone_deg`, `bounce_range`, `bounce_damage_mult`, `max_bounces`, `swap_cooldown`, `aim_cone_half_angle`, `aim_assist_range`, and every matchup multiplier. A "Print values" button writes the current values to the Output log so they can be pasted back into the `.tres` files. Changes are runtime only and are not saved.

## 5. Test strategy

- **Pyramid:** many fast unit tests on `src/core/` classes, a smaller set of scene tests with gdUnit4's scene runner (simulating frames and input), and one full-arena integration test.
- **Every chunk ships its tests in the same commit as its code.** A chunk is not done until its listed tests pass and the full suite is green.
- **CLI is the source of truth.** Chunk 0 must find the exact headless gdUnit4 command from the installed addon's own documentation, run it, and record it in `docs/TESTING.md`. All later acceptance checks use that command.
- **Input tests** use the scene runner to simulate actions (`p1_attack`, and so on) rather than raw keys, plus one test per action proving the `InputSetup` binding exists.
- **No real-time waits.** Use `tick(delta)` or scene-runner frame stepping.
- **Regression rule:** a bug found in playtest gets a failing test first, then the fix.

## 6. Implementation chunks

Each chunk lists goal, deliverables, tests, and acceptance. Do them in order; do not start a chunk while the previous suite is red.

### Chunk 0: Project bootstrap and test harness

**Goal:** an empty, runnable, testable project.

- Create the Godot 4.7.x project, git repo, `.gitignore` (`.godot/`, exports), the folder layout, layer names, and `docs/TESTING.md`.
- Install gdUnit4 6.x into `addons/` and enable it.
- Autoload `InputSetup` registering all `p1_*` actions per section 4.1.
- **Tests:** a smoke test (`assert_bool(true)`); one test that every `p1_*` action exists in `InputMap`.
- **Acceptance:** the headless CLI command runs the suite and exits 0; the command is recorded in `TESTING.md`; the project opens and runs an empty scene.

### Chunk 1: Core logic library (pure)

**Goal:** all math and state that needs no nodes.

- `Cooldown` (`duration`, `start()`, `tick`, `is_ready()`, `fraction()`).
- `Health` (`max`, `current`, `damage()`, `heal()`, `is_dead()`).
- `AimUtil`: `snap_8(v)`, `assist(origin, dir, candidates, cone_deg, range)`.
- `ShieldState`: `facing`, `broken_remaining`, `tick`, `absorbs(hit_dir)`.
- `DamageCalc.resolve(...)` returning a result with `final`, `absorbed`, `matchup_mult`, `tint`.
- `RicochetPlanner.next_target(from, hit_ids, candidates, range)`.
- Resource scripts `HeroStats`, `EnemyStats`, `MatchupTable`, `GlobalTuning`, the `.tres` files with section 4 defaults, and autoload `Tuning`.
- **Tests:** cooldown start/tick/ready/never-negative; health clamp at 0 and max; `snap_8` for all 8 directions and edge angles; aim-assist in/out of the cone, ties, range limit, ignoring untargetable; shield front arc boundaries (exactly ±60°), absorb 60%, broken shield absorbs 0, break timer expiry; damage with every matchup row; ricochet picks nearest, skips already-hit, returns null out of range; `Tuning` loads all defaults.
- **Acceptance:** suite green; no file in `src/core/` references `Node`.

### Chunk 2: Player movement, dash, camera, arena shell

**Goal:** a controllable placeholder hero in an arena.

- `PlayerRig` scene (Player `CharacterBody2D` + `Camera2D` with smoothing + HUD layer placeholder), `player_index`/input prefix, 8-way movement, aim vector (last-move fallback), Dash with i-frames and cooldown.
- Test arena scene with a `TileMapLayer` (placeholder tileset generated by `tools/make_placeholder_tiles.gd`), wall collision, Y-sort.
- **Tests:** movement speed and normalization (diagonal not faster); aim fallback to last move direction; dash distance 90 px ±2, i-frame window, dash cooldown blocks re-dash; player blocked by wall; scene-runner input test for `p1_move_*` and `p1_dash`.
- **Acceptance:** suite green; manual: walk and dash around the arena.

### Chunk 3: Party and Quick-Swap

**Goal:** two heroes per player with swap rules.

- `PartyState` (pure): two hero health/cooldown sets, active index, swap cooldown, `request_swap()`, `apply_damage()`, auto-tag, wipe detection, `tick`.
- Player integration: swap changes active hero stats, color, and kit slot; incoming 0.15 s invulnerability; Campfire stub with Interact.
- **Tests:** swap succeeds when ready, rejected on cooldown (2.0 s); background cooldowns keep ticking while stowed; auto-tag ignores swap cooldown and sets it to 2.0 s; fallen hero is not swappable-in; wipe when both at 0; Campfire heals and resets; scene test `p1_swap`.
- **Acceptance:** suite green; manual: swap between two colored placeholders.

### Chunk 4: Combat plumbing and the Walker

**Goal:** hit/hurt system and the first enemy.

- `Hitbox` and `Hurtbox` components on the layers in section 2; `DamageCalc` integration; floating damage numbers with matchup tint; enemy base class (`Health`, wind-up telegraph, target selection = nearest node in group `players`); the Walker.
- **Tests:** hitbox hits only the correct layer; one hit per target per attack activation; Walker targets the nearest of two players; Walker wind-up then damage timing; player damage applies the Brute/Gunslinger taken multiplier; enemy death emits `died` once; damage-number tint per multiplier.
- **Acceptance:** suite green; manual: a Walker chases, telegraphs, and hurts you.

### Chunk 5: Brute kit

**Goal:** punch and shockwave.

- `BruteKit`: arc punch with aim-assist; Shockwave tap/hold charge (0.8 s), 50% move slow while charging, cooldown on release; armor-break call into `ShieldState.break()` (no shielded enemy yet; test with a stub target).
- **Tests:** punch arc hits inside 90°/56 px and misses outside; attack interval; tap vs hold threshold at 0.8 s; charged release breaks a stub shield for 6.0 s; tap does not break; charge slow factor; skill cooldown starts on release and ticks in the background after swap.
- **Acceptance:** suite green; manual: the Brute clears a Walker group.

### Chunk 6: Gunslinger kit and ricochet

**Goal:** shots, chain, fan volley.

- `GunslingerKit`: projectile scene, range limit, aim-assist, ricochet via `RicochetPlanner` (80% damage, `max_bounces` from tuning), Fan Volley skill.
- **Tests:** projectile despawns at 360 px; bounce reaches the nearest other enemy within 140 px; never the same target twice in a chain; `max_bounces` of 1, 2 and 3 produce 1, 2, 3 bounces with decaying damage 0.8, 0.64, 0.512 of base; no bounce when out of range; fan volley spawns 5 projectiles across 60°; fire interval 0.30 s.
- **Acceptance:** suite green; manual: bullets chain through a Walker cluster.

### Chunk 7: Shielded enemy and the opportunity cue

**Goal:** the core loop's centerpiece.

- Shielded enemy with turning shield, front-arc absorb, shield glow when the cue applies; hero-vs-shield rules; Gunslinger bullets end on a front-arc shield hit but chain from the back, side or broken shield.
- Opportunity cue logic (pure function: partner skill ready + intact shield within 400 px) driving a portrait flash signal and the shield glow.
- **Tests:** front hit reduced by 60%, side/back unreduced; shield turns at 180°/s; charged shockwave breaks it for 6 s then it restores; no chain from front hit, chain after break; cue true/false across all four combinations (skill ready/not, shield present/broken/absent/out of range); **solo-clear tests:** a scene test where only the Brute and only the Gunslinger (never swapping) kill a Shielded enemy within 30 s of simulated time.
- **Acceptance:** suite green; manual: break the shield with the Brute, swap, and chain with the Gunslinger.

### Chunk 8: Flyer and Digger

**Goal:** the remaining archetypes.

- Flyer: hover offset, ground shadow, swoop; hitbox at the shadow position.
- Digger: burrow state machine (burrowed, telegraph, surfaced, re-burrow), untargetable and invulnerable while burrowed, mound visual and telegraph.
- **Tests:** a melee hit at the shadow position damages the Flyer; Digger takes zero damage while burrowed and is skipped by aim-assist and ricochet; state timings (0.5 s telegraph, 2.5 s surfaced); Digger attack happens at most once per surfacing; matchup rows verified for Flyer and Digger.
- **Acceptance:** suite green; manual: each archetype behaves and reads clearly.

### Chunk 9: Encounter clusters and the arena layout

**Goal:** the test arena as designed content.

- `EncounterCluster` (aggro radius 200 px, group aggro, `cluster_cleared`, reset).
- Arena layout, left to right: **Start area** with the Campfire stub and a training dummy; **Cluster A:** 3 Walkers + 1 Shielded; **Cluster B:** 2 Walkers + 2 Flyers; **Cluster C:** 1 Shielded + 2 Diggers + 1 Walker. Wipe and Campfire reset restore everything.
- **Tests:** one member noticing triggers the whole cluster; damage triggers aggro; `cluster_cleared` emits exactly once; reset respawns all and re-arms; wipe resets clusters.
- **Acceptance:** suite green; manual: clear all three clusters with each hero alone and with swapping.

### Chunk 9b: Shockwave cone and shield cover (rule change of 6 Dec 2026)

**Goal:** the charged shockwave becomes a cone, shields absorb the whole breaking hit, and shields shelter the enemies behind them from shockwaves (section 4.2 and Shield rules in section 4.4). This replaces chunk 5 note (e), where the charged wave was a full ring.

- Set `HeroStats.charge_cone_deg` to **120** (was 360) and point the charged wave along the aim-assisted aim direction, locked on release; the tap wave also becomes aim-assisted. Faint cone outline while charging.
- Pure `ShieldCover.blocks(origin, target_pos, shield_pos, shield_facing, front_arc_deg, half_width) → bool` in `src/core/`, plus a helper that filters a shockwave's targets through every intact shield. New `GlobalTuning.shield_block_half_width` = **24**.
- `DamageCalc` (or the Shielded enemy's hit handling) treats a charged, shield-breaking hit on the front arc of an intact shield as fully absorbed: 0 damage, shield broken, knockback kept, "BREAK" text instead of a number.
- **Tests:** charged wave hits an enemy at 0° and at ±60° from the aim direction within 130 px, misses at ±61°, behind the Brute and at 131 px; charged wave follows aim-assist toward a target inside the 30° assist cone; `ShieldCover.blocks` true for an enemy straight behind a front-facing intact shield, true at exactly 24 px off the line, false at 25 px, false when the target is closer than the shield, false when the Brute is outside the shield's front arc, false when the shield is broken; with several Shielded enemies, any one of them covering is enough; tap wave and charged wave both respect cover; the breaking charged wave hits the Shielded enemy for 0 (HP unchanged), breaks the shield for 6.0 s, applies knockback, shows "BREAK", and still does not reach a Walker directly behind it; a charged wave from the side or back deals full 35 damage and breaks the shield; after the shield is broken, a second wave (after the cooldown) reaches the Walker behind it; punches and bullets are unaffected by cover; the Brute-only solo-clear test from chunk 7 still kills a Shielded enemy within 30 s; F1 panel sliders for `charge_cone_deg` and `shield_block_half_width` change the next wave.
- **Acceptance:** suite green; Slice 1 tests updated (not weakened) where they assumed a ring or damage on the breaking hit; manual: in Cluster A, a charged wave aimed at the Shielded enemy breaks its shield, shows "BREAK", and leaves the Walkers huddled behind it untouched, while Walkers beside it are hit.

### Chunk 10: HUD and tuning panel

**Goal:** the minimum interface, and the tuning loop.

- HUD per `PlayerRig`: active hero HP bar, partner portrait with HP, skill-ready pips for skill and dash, swap cooldown indicator, opportunity-cue flash. Kept deliberately tiny.
- F1 tuning panel per section 4.6 including "Print values".
- **Tests:** HUD reflects `PartyState` (HP changes, swap, cooldown fractions); cue flash fires and clears; every panel slider writes through to `Tuning` and the live gameplay value changes (for example, raising `shield_absorb` changes the next damage result); "Print values" output contains every tuned key.
- **Acceptance:** suite green; manual: tweak `bounce_range` live and see the difference.

### Chunk 11: Slice 1 acceptance

**Goal:** prove the PoC and the 2P-readiness rules.

- **2P-readiness tests:** two `PlayerRig` instances run in one scene without errors; each reads only its own `p1_`/`p2_` prefixed input; enemies target the nearest of two players; each rig has its own camera and HUD; no code path calls `get_first_node_in_group("players")` (a search test over `src/`).
- **Full-arena integration test:** scripted inputs run the 10-second combo (Brute charge, shockwave, swap, volley) and assert: shield broken, the Shielded enemy took 0 damage from the breaking wave, at least one chain bounce, Cluster A cleared.
- Fill in the playtest checklist below, tag the commit `slice1-poc`.
- **Acceptance:** all tests green from the CLI; checklist filled; Definition of Done in section 1 satisfied.

**Playtest checklist (answer yes/no and write one line of what you changed in tuning, if anything):**

1. Does the Brute-then-Gunslinger combo feel good and visibly faster or safer than solo?
2. Can each hero clear every cluster alone without it being tedious? (If shields feel tedious, lower `shield_absorb` before touching enemy counts.)
3. Does ricochet trivialize Cluster A or B? (If yes, lower `bounce_range` or `bounce_damage_mult` first.)
4. Can you notice the matchup difference, for example the Brute against Flyers and the Gunslinger against Walkers, from the tinted numbers alone?
5. Is "always swap" optimal, or do you stay on one hero for stretches? (Tune `swap_cooldown` between 1.5 s and 3.0 s.)
6. Do you ever get both heroes low with swap on cooldown, and does it feel tense rather than unfair?
7. Is the aim-assist cone invisible when it works and never annoying when it doesn't?
8. Does the cone shockwave make aiming and positioning matter, and does shield cover read clearly (you can see why the Walkers behind the shield were not hit) rather than feeling like a whiff? (If cover feels unfair, lower `shield_block_half_width` before widening `charge_cone_deg`.)

## 7. Rules for the implementing thread

1. Work chunk by chunk, in order. Commit tests and code together.
2. If a rule in this document seems wrong while implementing, **do not silently change it**: stop, state the conflict and a proposed fix, and wait for a decision. Any approved change is added to a "Changes" log at the end of this document.
3. Keep placeholder art trivial. Do not spend time on visuals beyond readability of telegraphs and shadows.
4. After each chunk, update the status table below.

**Chunk status**

| Chunk | Status |
| --- | --- |
| 0 Bootstrap and test harness | **Done** (Godot 4.7.2, gdUnit4 6.2.3, 20 tests green; CLI in `docs/TESTING.md`) |
| 1 Core logic library | **Done** (97 tests green in total; mutation-checked) |
| 2 Movement, dash, camera, arena | **Done** (146 tests green in total; the manual walk-and-dash check in a window is still yours, I could only run headless) |
| 3 Party and Quick-Swap | **Done** (211 tests green in total; the manual swap check in a window is still yours, press Q and watch the colour change) |
| 4 Combat plumbing and Walker | **Done** (273 tests green in total; the manual check in a window is still yours: run the project, walk right and let the Walker reach you) |
| 5 Brute kit | **Done** (350 tests green in total; mutation-checked. The manual check in a window is still yours: run the project, punch with Space, tap and hold E, and clear the three Walkers) |
| 6 Gunslinger kit and ricochet | **Done** (408 tests green in total; mutation-checked. The manual check in a window is still yours: run the project, press Q to swap to the Gunslinger, shoot with Space and press E for the Fan Volley, and watch bullets chain through the three Walkers) |
| 7 Shielded enemy and cue | **Done** (commit `d5663ed`; this row was not updated at the time and was filled in during chunk 9) |
| 8 Flyer and Digger | **Done** (531 tests green in total; mutation-checked. The manual check in a window is still yours: run the project and walk right; the purple Flyer hovers above its shadow and dives when it swoops, and the brown Digger mound tunnels toward you, flashes red, pops up to strike, and can only be hit while it is up) |
| 9 Clusters and arena layout | **Done** (576 tests green in total; mutation-checked. The manual check in a window is still yours: run the project, try the training dummy, then clear Clusters A, B and C with the Brute alone, the Gunslinger alone, and with swapping; rest at the Campfire to bring them back) |
| 9b Shockwave cone and shield cover | **Done** (614 tests green in total; mutation-checked. The manual check in a window is still yours: run the project, walk to Cluster A, hold E aimed at the Shielded enemy until the cone outline turns orange, release: "BREAK" pops, the shield arc breaks, and Walkers straight behind it are untouched while Walkers beside it are hit) |
| 10 HUD and tuning panel | **Done** (679 tests green in total; mutation-checked. The manual check in a window is still yours: run the project, watch the HUD top-left while you take hits, dash, swap and use E; walk toward Cluster A's Shielded with the partner's skill ready and the partner portrait blinks; press F1, raise `bounce_range` and see bullets chain further) |
| 11 Slice 1 acceptance | **Done** (698 tests green in total; 9 of 9 targeted mutations caught. The automated combo clears Cluster A in 3.7 s of simulated time with 11 ricochet bounces. Declared final by the user on 6 Dec 2026 and tagged `slice1-poc` at commit `0861fa2`) |

**Changes log**

*Approved rule changes:*

- *6 Dec 2026, **Brute shockwave and shields** (new chunk 9b). (1) The charged shockwave is a 120° cone (`charge_cone_deg`), radius 130 px, along the aim-assisted aim direction, not a full ring; this supersedes chunk 5 note (e). The tap wave is now aim-assisted too. (2) An intact shield whose front arc faces the Brute covers the enemies behind it (within 24 px of the line, `shield_block_half_width`) from both shockwaves, including the wave that breaks it. (3) The charged hit that breaks a shield on its front arc deals 0 damage to the Shielded enemy (the shield absorbs all of it), keeps knockback and shows "BREAK"; from the side or back it deals full damage and still breaks the shield. Punches, bullets and the normal 60% absorb are unchanged.*
- *6 Dec 2026, **cluster distances** (no Slice 1 code change). Slice 2 now measures every distance to a cluster from its nearest living member, matching chunk 9 note (a). `EncounterCluster` keeps its per-member aggro; it does not switch to a centre check.*

*Chunk 0 implementation notes (not decisions, for the next thread):*

- *The CLI needs two flags beyond the addon's `runtest.sh`: `--headless` (engine) and `--ignoreHeadlessMode` (gdUnit4). Full command is in `docs/TESTING.md`. Because headless Godot delivers no real `InputEvent`s, later input tests must simulate actions, as section 5 already says.*
- *gdUnit4 parameterized tests evaluate parameters as text, so `KEY_*` constants do not resolve (the test passes vacuously). Use strings or literals in parameter sets.*
- *Chunk 1 naming notes (no rule changes): `ShieldState.break()` is named `break_shield(duration)` because `break` is a reserved word in GDScript; `DamageCalc.resolve` returns a `DamageResult` whose field is `final_damage` (avoids any clash with a possible `final` keyword). `AimUtil` and `RicochetPlanner` take a small pure `TargetInfo` (id, position, targetable, alive) instead of raw positions, so untargetable and dead enemies can be tested without a scene. `Cooldown.fraction()` is the fraction still remaining (1.0 just started, 0.0 ready), which is what the HUD in chunk 10 will want. `ShieldState.absorbs(hit_dir)` takes the direction from the shield owner toward the attacker; the +/-60 degree boundary counts as front. `Tuning` hands out private deep copies of each `.tres`, so panel edits never touch files on disk or leak between instances.*
- *Chunk 2 notes (no rule changes). (a) The `PlayerRig` scene's root is the `Player` body itself (`CharacterBody2D`), with `Camera2D` and the HUD `CanvasLayer` as its children. That keeps rule 8 (each rig owns its camera and HUD) and keeps Y-sorting correct, because a separate parent at the origin would sort every player as y = 0. (b) New folder `res://assets/tiles/` holds the generated placeholder PNG (the folder layout in section 2 did not list one); the `TileSet` is built in code by `PlaceholderTileset`, and `TestArena` fills the tiles at runtime from constants (64x22 tiles of 32 px, border walls plus three pillars). Chunk 9 builds the real layout on top of this. (c) `InputSetup` now also creates the `p2_*` action names, still unbound, so a second rig can read its own prefix without errors. (d) Movement and dash use `move_and_collide` with a manual slide, so the distance moved depends only on the injected delta. The dash cooldown counts from the first dash tick (1.2 s start to start). Aim falls back to the last move direction, starting facing right. (e) Testing gotchas: `physics_frame` fires before nodes process that tick, so input tests hold an action for two frames; and `Tuning` is a shared live autoload, so tests must never edit it without resetting (the scene tests reset it in `after_test`).*
- *Chunk 3 notes (no rule changes, but a few gaps the plan left open were decided here). (a) Per-hero state lives in a pure `HeroSlot` (HP, skill, attack and dash cooldowns); `PartyState` owns two slots, the shared swap cooldown and the invulnerability timer. `PartyState.tick` ticks every cooldown of both heroes, so `DashState` was split into `advance` (motion only) and `step` (tick plus advance), and gained `cancel`. The chunk 2 `hero_id`/`apply_stats` on `Player` are replaced by `hero_ids` and `party`. (b) An auto-tag also gives the incoming hero the 0.15 s invulnerability; the plan only said this for a normal swap. (c) A Quick-Swap cancels the outgoing hero's active dash. (d) `rest()` (Campfire) heals, revives and resets every cooldown including the swap cooldown, and keeps the active hero; a wipe uses `reset_to_start()`, which is a rest plus the first hero (Brute) active again, and puts the player back at its spawn point. (e) Not done yet: the wipe fade (the player respawns instantly) and the cluster reset on wipe or rest; both wait for the pieces they need. `Player.wiped` and `Campfire.rested` are the signals chunk 9 will wire to the clusters. (f) The Campfire stub is an `Area2D` on the triggers layer at tile (5, 11); the player finds it through a child `InteractSensor` area and uses the nearest interactable. (g) Swap cooldown and swap invulnerability are read from `Tuning.globals` every tick, so the F1 panel will apply live. (h) The "kit slot" from the chunk text is the active `HeroSlot` (its skill and attack cooldowns); the kits plug into it in chunks 5 and 6. (i) Regression found by a test: ticking a 6.0 s `Cooldown` 360 times at 1/60 s left ~1e-14, so it was ready one tick late. `Cooldown.tick` now snaps values under 1e-6 to zero.*
- *Chunk 4 notes (no rule changes; the plan gave no numbers for some melee details, so these are my defaults, all in `EnemyStats` and tunable without code). (a) Hit/hurt: a `Hitbox` is off until `activate()` and hits each overlapping `Hurtbox` once per activation; which side it can hit is decided only by layer and mask (enemy attacks: layer `enemy_attacks`, mask `players`; player attacks, chunk 5: layer `player_attacks`, mask `enemies`). Hurtboxes are `Area2D`s on the owner's own layer (`players` or `enemies`) and never detect anything. (b) New melee fields: `attack_range` 34 px (distance at which the attack starts), `attack_active` 0.12 s (strike window), `hitbox_reach` 18 px and `hitbox_radius` 20 px (the strike area sits in front of the enemy, in the direction it faced when the wind-up began). The attack interval counts from the start of one attack to the start of the next, and an attack commits: if the player steps away during the wind-up the Walker still swings, which is what makes it dodgeable. (c) The pure `MeleeCycle` (chase, wind-up, strike) holds all attack timing; the `Enemy` base class is a thin wrapper, and `Walker` only sets its id and colour. Enemies block each other and the walls but not players, and chase in a straight line (no pathfinding in Slice 1). (d) Matchups apply both ways through `DamageCalc`: `Enemy.receive_hit` uses the hero's "dealt" value, `Player.receive_hit` uses the active hero's "taken" value. Damage numbers are tinted by the multiplier and shown for every hit that lands; nothing is shown (and nothing applied) while the player is invulnerable. (e) A dead enemy emits `died` once, switches off its hitbox and collision and hides; its owner frees it (the arena does this for now). (f) The arena now holds one Walker at tile (20, 11) as a placeholder; it chases from the start, because aggro radius and clusters arrive in chunk 9. (g) Found by mutation testing, now covered: an enemy killed mid-swing used to keep a live hitbox, and a Walker kept walking into the player between attacks.*
- *Chunk 5 notes (no rule changes; the plan left a few Brute details open, so these are my defaults, all tunable without code). (a) Kits: `HeroKit` is a `Node2D` base class; the Player builds one kit per party slot (`Player.kits`, same index as `party.slots`) through `HeroKits.create(hero_id)`. Only the active hero's kit is stepped. The Gunslinger has no kit until chunk 6 (it can move, dash and swap, not attack). `Player.step` gained two optional arguments, `attack_held` and `skill_held` (button levels); kits find presses and releases themselves. (b) Pure logic added to `src/core/`: `ArcUtil.contains` (arc and cone geometry, edges count as inside, 360 degrees = full ring), `ChargeState` (tap/hold), `StrikeCycle` (wind-up then active window). (c) Holding Space repeats the punch at the 0.45 s interval (the plan says hold behaviour is hero-specific but did not give one for the Brute). The punch direction is aim-assisted and locked when the punch starts. The Brute cannot punch while charging. (d) Arc checks use the target's centre: an enemy whose centre is 60 px away is not punched even though its body overlaps the 56 px circle. (e) **Charged Shockwave shape:** the plan gives only the radius (130 px), so it is a full ring around the Brute (new `HeroStats.charge_cone_deg` = 360). The tap wave uses the plain aim direction without aim-assist (section 4.1 lists assist for the punch and shots only). Each wave's hitbox is on for 0.1 s (new `HeroStats.skill_active`). **Superseded on 6 Dec 2026 by chunk 9b: the charged wave is a 120° cone and both waves are aim-assisted.** (f) **Charge timing:** the press tick counts, so holding 48 ticks (0.8 s) is charged and 47 is a tap. Holding longer keeps the full charge until release. A charge starts only on a fresh press while the skill is ready (holding E through the cooldown does nothing). (g) **Knockback:** 120 is read as a push speed in px/s lasting `GlobalTuning.knockback_duration` (new, 0.2 s), about 24 px. (h) Shield break: hitboxes carry `breaks_shield` and `shield_break_duration` (taken from `Tuning.globals` when the wave fires). The `Enemy` base gained an optional `shield: ShieldState`, ticked in `step` and broken by such a hit; the chunk 5 stub target is a Walker given a shield. Absorption is not applied yet (chunk 7). (i) A swap, auto-tag, rest or wipe cancels the outgoing kit: a charge is dropped without starting the skill cooldown, and a punch in progress switches its hitbox off. Cooldowns that already started keep ticking in the background. (j) `Enemy.is_targetable()` and `target_info()` feed aim-assist; the Digger overrides `is_targetable` in chunk 8. (k) The arena now holds three Walkers for the manual check (chunk 9 replaces them with clusters). (l) The repository had no `.gitignore`; added one for `.godot/` and `reports/`.*
- *Chunk 6 notes (no rule changes; the plan left a few Gunslinger details open, so these are my defaults). (a) Pure logic added to `src/core/`: `ProjectileFlight` (straight flight; the last step is clamped so a bullet stops at exactly 360 px), `RicochetChain` (one shot's chain: hit list, bounce count, damage `base * mult^n`; picks targets through `RicochetPlanner`), `FanUtil.directions` (evenly spread, outer shots on the edges, so 5 across 60 degrees are 15 degrees apart). (b) `Projectile` (`scenes/projectile.tscn`) is a `Hitbox` subclass on `player_attacks`, mask `enemies` + `world`, so enemies take bullet hits through the normal Hurtbox path and matchups. A bullet hits one enemy (the nearest it touches), then bounces or ends. Bullets live in the player's parent (the arena), not under the player, and keep flying after a swap. (c) **Walls stop bullets.** The plan only gave a range limit; a bullet that reaches a wall ends there. The wall check is a direct shape query against the `world` layer, because an `Area2D` armed before it enters the tree did not report static bodies in Godot 4.7.2 (enemy hurtboxes, which are areas, are reported fine). (d) Shots fire at once (no wind-up), aim-assisted, one per 0.30 s; holding Space repeats, like the Brute. The Fan Volley fires on the press of E (hold ignored), centred on the aim-assisted direction, does not use or start the attack interval, and each of its 5 bullets has its own chain. A skill button still held when the Gunslinger swaps in does not fire until pressed again. (e) Ricochet values (`max_bounces`, `bounce_range`, `bounce_damage_mult`) are read from `Tuning.globals` when the bullet is fired. The 0.05 s hop is a timer in `Projectile.step`, not a Tween, so it follows injected time; damage lands on arrival at the target's current position, and the chain ends if the target died or became untargetable during the hop. Bullets pass over dead and untargetable enemies (burrowed Diggers in chunk 8). Bounce damage is the raw value (8, 6.4, 5.12) before the matchup. (f) Hook for chunk 7: `Enemy.stops_ricochet(hit_from)` returns false; the Shielded enemy overrides it for front-arc hits on an intact shield. (g) Testing gotcha: signals with two arguments (`Projectile.bounced`) need a two-argument lambda in tests, or the connection errors and the test silently counts nothing.*
- *Chunk 8 notes (no rule changes; the plan left a few Flyer and Digger details open, so these are my defaults). (a) **Digger pop-up strike:** the 0.5 s mound telegraph is the Digger's red wind-up, and the strike happens the moment it surfaces (hitbox on for `attack_active`, 0.12 s, placed `hitbox_reach` toward the target, direction locked when the telegraph starts). It then stays up, still and vulnerable, for 2.5 s without attacking again, so "at most once per surfacing" holds by construction. Because of this the Digger's `windup` and `attack_interval` fields are not used; `telegraph_time`, `surfaced_time` and `surface_trigger_distance` drive it, read from live tuning every tick. (b) The rhythm lives in the pure `BurrowCycle` (`src/core/`): burrowed until within 48 px (inclusive), telegraph, surfaced, burrowed. A telegraph always runs to the end even if the player leaves (so it is dodgeable), and a Digger that re-burrows next to the player telegraphs again at once; there is no minimum time underground. (c) **Burrowed and telegraphing count as burrowed:** no damage, no knockback, no damage number, not targetable. `Digger.is_targetable()` is true only while surfaced, so aim-assist, bullets (which fly over it) and ricochets all skip it through the existing `TargetInfo` path. A ricochet hop toward a Digger that burrows mid-hop ends the chain. (d) The Digger does not use the base `MeleeCycle`; it overrides `step`, and the underground mound still collides with walls and other enemies like any enemy body. (e) **Flyer:** body, collision shape and Hurtbox sit at the node origin (the shadow); only the sprite is drawn `hover_height` (14 px) up. The swoop is the base `MeleeCycle` attack (wind-up 0.5 s, damage 8, interval 1.6 s); the sprite rises up to 1.5x the hover height during the wind-up and drops onto the shadow for the strike. It does not fly over obstacles: it collides with walls like the Walker. New base hooks `Enemy._body_offset()` and `_shadow_scale()` handle the drawing. (f) The arena now holds one Flyer at (1408, 224) and one Digger at (1600, 512) for the manual check; chunk 9 replaces these with Clusters B and C.*
- *Chunk 9 notes (no rule changes; the plan left a few cluster details open, so these are my defaults). (a) **Aggro is measured per member:** a cluster wakes when any living member is within `cluster_aggro_radius` (200 px, inclusive, read live from `Tuning.globals`) of any player, as section 4.4 says ("when any member notices a player"). Slice 2 also speaks of a radius around the cluster centre; with compact clusters the two are close, and `EncounterCluster` can switch to a centre check if Slice 2 wants it. Once awake, a cluster stays awake until a reset, even if every player walks away (no leashing). **Resolved 6 Dec 2026: Slice 2 now uses per-member distances too; no centre check.** (b) The rules live in the pure `ClusterState` (`src/core/`); `EncounterCluster` (`src/entities/`) is a thin `Node2D` that owns its member enemies as children, with `y_sort_enabled` so they still sort with the players. Signals: `cluster_aggroed(cluster)` and `cluster_cleared(cluster)`, each once per arming. (c) **Dormant enemies:** the `Enemy` base gained `dormant` (default false, so enemies placed outside a cluster behave as before). A dormant enemy has no target: it stands still, does not attack, the Shielded does not turn its shield and the Digger stays burrowed in place. (d) **Reset respawns rather than revives:** on `reset()` the cluster frees what is left and instantiates every member again from its scene, at its placed position, with its exported values (so a Shielded keeps its `initial_facing`). Dead members are freed by their cluster at once; the arena no longer frees enemies itself. (e) **Training dummy** (`TrainingDummy`, `scenes/training_dummy.tscn`): an `Enemy` with its own fixed stats (1000 HP, no speed, no damage) through a new `Enemy._load_stats()` hook, so it needs no tuning file and does not appear in the F1 panel. It never moves, attacks or takes knockback, refills instead of dying, has no matchup entries (every hit at 1.0, white numbers), is targetable by aim-assist and ricochets, and belongs to no cluster. (f) **Arena layout:** the arena is now 80 x 22 tiles (was 64). Start area: player (112, 368), Campfire (176, 368), dummy (320, 368). Cluster A centred at (800, 368), B at (1440, 368), C at (2080, 368). Members of different clusters are more than 400 px apart, so no spot is inside two aggro radii, and the start area is outside all of them (both checked by tests). Pillars moved into the gaps as cover. (g) A Campfire rest or a party wipe resets **every** cluster (the arena wires `Campfire.rested` and `Player.wiped`). (h) **Wipe fade:** the reset stays instant (chunk 3), and the wiping player's screen now drops to black and fades back in over 0.6 s (`WipeFade`, a `ColorRect` in that player's HUD layer, stepped with injected time). (i) Four older arena tests were updated, not weakened: they now find enemies inside the clusters, count 2 Shielded / 2 Flyers / 2 Diggers per the new layout, and the wall test wakes its Walker and asserts it actually walked.*
- *Chunk 9b notes (no further rule changes; the change itself is in the log above, and these are the defaults for what it left open). (a) **Shield cover** is the pure `ShieldCover` (`src/core/`): `blocks(...)` takes the shield's front-arc *half*-angle (60, as `ShieldState` uses), plus an optional `intact` flag (false never covers); `covered(...)` checks a list of `ShieldInfo` and never lets a shield cover its own owner. Besides "closer than the target" and "within 24 px of the line", the shield must also be in front of the Brute along that line (a shield behind his back never covers). `ShieldInfo` gained `facing` and `arc_half_angle_deg`. (b) **Cover is checked in `Hitbox`**: a new `shield_cover` flag (on only for the two shockwaves) snapshots every intact shield when the hitbox activates, and skips sheltered targets for the whole 0.1 s activation (no damage, knockback or number). The snapshot is why the wave that breaks a shield still does not pass through it, whichever target the physics engine reports first. The line runs from the Brute (the hitbox's source) to each target's centre. (c) **Breaking hit:** `Enemy.receive_hit` now checks the front arc *before* breaking the shield. A breaking hit on the intact front arc resolves with absorb 1.0 (so `DamageResult.final_damage` is 0 and `absorbed` is the whole hit), still breaks the shield and still pushes, and shows "BREAK" (`DamageNumber.spawn_text`, orange) instead of a number. From the side or back it lands in full. (d) **Knockback:** the plan says the breaking hit "still applies" knockback, but the waves had none (chunk 5 set it to 0). New `HeroStats.charge_knockback` = 120 (the punch's value) for the charged wave; the tap wave stays at 0. (e) **Aim:** both waves now use `BruteKit.wave_direction(aim)`, the aim bent by aim-assist (or the last punch direction with no aim), locked on release. While charging, the kit keeps `charge_aim` updated and draws a thin cone outline that grows with the charge and turns orange when full (before full it shows the tap cone, which is also 120 degrees). (f) Three older tests were updated, not weakened: the charged-ring test is now a cone test (ahead and at 60 degrees hit; behind, at 90 degrees and past 130 px missed), the stub-shield break test moved its stub in front of the Brute (it stood behind him), and the Shielded break test now expects 0 damage from the breaking hit. The Brute and Gunslinger solo-clear tests pass unchanged. (g) The two F1 sliders this chunk lists (`charge_cone_deg`, `shield_block_half_width`) are in chunk 10's panel. 16 of 17 targeted mutations caught; the survivor is the self-cover check in `ShieldCover.covered`, which is redundant by construction (a shield is never closer to the Brute than its own owner).*
- *Chunk 10 notes (no rule changes; the plan left some HUD and panel details open, so these are my defaults). (a) **HUD:** each `PlayerRig` builds a `PlayerHud` (`src/ui/`, a `Control` drawn with `_draw()`) inside its own HUD `CanvasLayer`, before the `WipeFade`, so the fade covers it. Top-left: the active hero's HP bar in the hero colour (red at 25 % or below) with "HP / max"; under it the partner portrait (hero colour and initial, a small HP bar, greyed and crossed out when down); then three round pips, E (active hero's skill), Sh (active hero's dash) and Q (Quick-Swap), bright when ready and filling clockwise while cooling down. The Q pip shows "a swap would work now", so it stays grey while the partner is down even when the cooldown is over. (b) All HUD rules are in the pure `HudModel` (`src/core/`), a snapshot built from the `PartyState`; the Player calls `refresh_hud()` after every step, hit, rest, respawn and swap, so it never lags a frame. (c) **Cue flash:** the HUD follows `Player.opportunity_cue_changed`; while the cue is on, a white outline around the partner portrait blinks every 0.25 s (stepped with injected time, starting lit). Each rig flashes only for its own cue. (d) **Tuning panel:** `TuningPanel` (`src/ui/`, a `CanvasLayer` on layer 100) lives in `main.tscn` next to the arena, not in a rig, because it is global debug tooling. Hidden by default; toggled by a new debug action `debug_tuning_panel` bound to F1 in `InputSetup` (not per player, so it is not in the `p1_`/`p2_` list). It has one slider per value of section 4.6: nine globals, the Brute's `charge_cone_deg`, and all sixteen matchup multipliers (dealt and taken). The key table, ranges, clamping and print format live in the pure `TuningParams` (`src/core/`), which handles globals, matchups and hero stats. Ranges: shield_absorb 0 to 1, shield_break_duration 0 to 15 s, shield_block_half_width 0 to 60 px, charge_cone_deg 30 to 360 degrees (360 is a full ring), bounce_range 0 to 400 px, bounce_damage_mult 0 to 1.5, max_bounces 0 to 5 (whole numbers), swap_cooldown 0 to 5 s, aim cone 0 to 90 degrees, aim range 0 to 600 px, matchups 0.5 to 1.5 in 0.05 steps. (e) Sliders write into whatever `Tuning.globals` / `Tuning.matchups` / `Tuning.heroes` are at that moment (never a cached copy), and every system already reads them at use time, so the next hit, shot, wave, swap or aim uses the new value; this includes the two chunk 9b sliders, tested here against the next charged wave. Opening the panel moves the sliders to the live values without writing anything. (f) **Print values** writes one block per file in the `.tres` format itself (`[global_tuning.tres]` and `[brute_stats.tres]` with `key = value` lines, then `[matchups.tres]` with the `dealt = {...}` and `taken = {...}` dictionaries), so the lines paste straight back into `src/data/`. Other tuning fields (knockback, cue range, aggro radius, shield arc, other hero stats) are not on the panel, as section 4.6 does not list them. (g) Chunk 10 was first built before chunk 9b and then rebased onto it; the branch history shows only the rebased commit. 23 of 23 targeted mutations caught.*
- *Chunk 11 notes (no rule changes). (a) All acceptance tests are in `test/scene/slice1_acceptance_test.gd`. **2P readiness** runs the real arena with a second `PlayerRig` (`player_index` 2) added before the arena enters the tree, the way a 2P session would build it. It checks: both rigs run with separate parties and kits; `p1_*` and `p2_*` move, aim, dash and swap only their own player; an awake Walker targets the nearer rig and switches when the other comes closer; either player wakes a cluster; each rig has its own camera, HUD layer, `PlayerHud` and wipe fade; the arena sets camera limits on both; each HUD shows only its own party; a wipe fades only that player's screen, and either player's wipe resets the clusters. (b) **Source scans** over every `.gd` in `src/`: no `get_first_node_in_group`; no indexing of the `players` group (`[0]`, `.front()`, `.back()`, `.pick_random()`); no `"p1_"`/`"p2_"` literal outside `InputSetup` (rule 5). A guard test proves the scan patterns do match an offender, so they cannot pass vacuously. No source change was needed: the code was already 2P-clean. (c) **Full-arena combo** uses simulated input actions only, with every node on its own physics processing: walk right to Cluster A (wakes it), hold E aimed at the Shielded for a full charge and release, Quick-Swap, Fan Volley at the nearest enemy, then hold attack aimed at the nearest enemy (backing off when one is within 90 px) until the cluster is cleared. It asserts: shield broken, exactly one hit on the Shielded from the wave with 0 final damage and 35 absorbed, HP still 60, a "BREAK" label; at least one ricochet bounce; `cluster_cleared` exactly once; no wipe; Clusters B and C never woke; and Cluster A cleared within 10 s of simulated time from the start of the charge (measured: 3.7 s, 11 bounces). (d) **Known limit, not a Slice 1 requirement:** `TestArena` wires players (wipe signal, camera limits) once in `_ready`, so a rig that joins after the arena is in the tree is not wired. A 2P drop-in would need `child_entered_tree` wiring; left for the split-screen slice. (e) **Tagged 6 Dec 2026:** the user declared Slice 1 final and the commit `0861fa2` (`main`) was tagged `slice1-poc`. The playtest checklist answers were not recorded here; any tuning they bring goes in as Slice 2 changes.*
