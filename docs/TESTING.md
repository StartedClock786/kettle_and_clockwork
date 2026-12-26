# Testing

Framework: **gdUnit4 v6.2.3** (`addons/gdUnit4`), Godot **4.7.2**.

## The command (source of truth)

Run from the project root. `$GODOT_BIN` is the path to the Godot 4.7.2 binary.

```bash
$GODOT_BIN --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 \
  res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test --ignoreHeadlessMode
```

Exit code `0` = all green, `100` = test failures, anything else = harness error.

This is the same invocation `addons/gdUnit4/runtest.sh` uses (documented in
the addon's `cmd.md`), plus two additions:

- `--headless` (engine flag, before the script). `runtest.sh` does not pass it,
  so on a machine without a display it fails with "Unable to create DisplayServer".
- `--ignoreHeadlessMode` (script flag). gdUnit4 otherwise refuses to run
  headless and exits 103. See the caveat below.

`--remote-debug tcp://127.0.0.1:0` stops Godot's interactive debugger from
looping on script parse errors. The two "remote port number" lines it prints
at startup are expected and harmless.

### Useful variants

```bash
# one suite
... -a res://test/unit/input_setup_test.gd
# keep going after the first failure
... -a res://test -c
```

## First run on a fresh checkout

`.godot/` is git-ignored, so import the project once before running tests:

```bash
$GODOT_BIN --headless --path . --import
```

Run it again after adding or renaming a `.dialogue` file: the Dialogue
Manager addon (`addons/dialogue_manager`, v3.10.5, enabled in Project
Settings with its `DialogueManager` autoload) compiles `.dialogue` files when
they are imported, and tests load the compiled resource. The first import
after the plugin is enabled may print "resources still in use" and leak
messages at exit; they are harmless and do not change the exit code.

## Headless caveat for input tests

Godot does not deliver real `InputEvent`s in headless mode. Per the plan,
input tests simulate **actions** (e.g. `p1_attack`) through the scene runner
and separately assert that each `InputMap` binding exists. They never rely on
raw key events being delivered.

## gdUnit4 gotcha: parameterized tests

Parameter sets are evaluated as text, so constants such as `KEY_E` do not
resolve and silently become errors that still pass. Use literals or strings
(see `input_setup_test.gd`, which passes key *names* and resolves them with
`OS.find_keycode_from_string`).

## One run at a time (except through `tools/test.sh` on Linux)

gdUnit4 empties `user://tmp` after every suite, and the tests keep their saves
there. Two runs sharing a data folder delete each other's saves, which shows up
as a save "read back as empty" in whichever test is longest. `tools/test.sh`
gives each run its own data folder on Linux; elsewhere (Windows, macOS) run
one at a time.

## Acceptance runs

`test/slow/main_path_driver.gd` holds the scripted player and the steps of the
main path, and `test/slow/placed_driver.gd`, on top of it, what the runs do by
placement: talks, rests, purchases, single blows (neither has a test of its
own). `slice4_acceptance_test.gd` extends them:
the main path with the starters, the same quitting and continuing at every
quest stage, and with the Vampire followed by 100%. About 25 minutes on the
2-core cloud machine. `slice3_acceptance_test.gd` keeps the Slice 2 save test.

`slice4_5_acceptance_test.gd` (under a minute) uses the placed driver: one clear
of the Citadel buys the whole Citadel list, quitting after every purchase, and
a finished Slice 4 save continues. That save, `test/fixtures/slice4_save_v3.json`,
was written by Slice 4's own build (`e17604e`) at the end of its 100% run; do
not edit it by hand.

## Art (Slice 5)

Headless Godot draws nothing, so whether art looks good is judged in the
running game. What the tests check: every `ArtCatalog` entry against its files
(`art_catalog_test.gd`), what the sprites show, with stand-in pictures made in
memory (`test/fixtures/test_art.gd`, `actor_art_test.gd`), and that a scripted
fight per enemy type is identical, tick for tick, with art and without
(`test/slow/art_changes_nothing_test.gd`). A test that swaps the table with
`ArtCatalog.use` must call `ArtCatalog.reset()` in `after_test`: the table is
static and would leak into the next suite. The Python art scripts have their
own tests: `python3 tools/sprites/test_tools.py`; one of them rebuilds all art
from `tools/sprites/source/` and compares it with `assets/`. `test/slow/wharf_fronts_test.gd` checks the building fronts.

## Layout

- `test/unit/`: pure-logic tests (`src/core/`).
- `test/scene/`: scene-runner and integration tests that do not simulate input
  and take under 0.2 s each.
- `test/input/`: tests that press real actions (`simulate_action_*`,
  `simulate_key_*`, `simulate_mouse_*`, `Input.action_press`/`action_release`,
  `parse_input_event`), including the scripted-input combo in
  `slice1_acceptance_input_test.gd`. A suite that has both kinds is split in
  two: `foo_test.gd` in `test/scene/` and `foo_input_test.gd` here. The
  `InputMap` binding tests simulate nothing and stay in `test/unit/`.
- `test/slow/`: tests that took 1 s or more each in the 8 Dec 2026 timing
  (long simulated runs: economy loops, Loot Runner escapes, cooldowns ticked
  through real seconds, challenge clears). Split the same way:
  `foo_slow_test.gd` here, the rest in `test/scene/foo_test.gd`;
  `slice2_acceptance_test.gd` moved whole.
  On 16 Dec 2026 the cut was lowered to **0.2 s**: 630 more tests moved here
  from 44 suites. A suite whose tests were all that slow moved whole under its
  own name (`after_boss`, `cap_legibility`, `citadel`, `collateral`, `lab`,
  `loot`, `patrol_region`, `test_field_content`, `vampire_rescue`); the rest
  were split into `foo_slow_test.gd`, appended to it if it already existed.
  Each scene file names its slow half in its header.
- Reports are written to `reports/` (git-ignored).

## Fast loop while developing

`tools/test.sh` wraps the command above (set `$GODOT_BIN` first):

```bash
tools/test.sh dev            # test/unit + test/scene (while coding)
tools/test.sh input          # the input tests
tools/test.sh input res://test/input/player_input_test.gd   # one file
tools/test.sh slow           # the slow tests (or one file, like input)
tools/test.sh all            # everything: "suite green" for chunk acceptance
```

Extra arguments after the mode go to gdUnit4 (for example `-c`). While coding,
run `dev` and the input and slow files for the system you are touching.
Before the commit that closes a chunk, run `all`. New tests that simulate
input go in `test/input/`; a new test that takes **0.2 s or more** goes in
`test/slow/` (check the times in the report under `reports/`). A whole new
scene suite that loads a region in `before_test` will usually land there.

Measured 8 Dec 2026 on the test-split branch: `dev` 1340 tests in 2 min 24 s;
`input` 28 tests in 19 s; `slow` 125 tests in 6 min 9 s; together 1493, the
same as before the split (`all` was 9 min 0 s).

Measured 16 Dec 2026 after the 0.2 s cut (2-core cloud machine, slower than a
desktop): `dev` 1879 tests in **48 s** (was 2509 tests in 8 min 16 s on the
same machine). Expect it to be quicker on a desktop.
