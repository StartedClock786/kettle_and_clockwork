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

## Layout

- `test/unit/`: pure-logic tests (`src/core/`).
- `test/scene/`: scene-runner and integration tests that do not simulate input.
- `test/input/`: tests that press real actions (`simulate_action_*`,
  `simulate_key_*`, `simulate_mouse_*`, `Input.action_press`/`action_release`,
  `parse_input_event`), including the scripted-input combo in
  `slice1_acceptance_input_test.gd`. A suite that has both kinds is split in
  two: `foo_test.gd` in `test/scene/` and `foo_input_test.gd` here. The
  `InputMap` binding tests simulate nothing and stay in `test/unit/`.
- Reports are written to `reports/` (git-ignored).

## Fast loop while developing

`tools/test.sh` wraps the command above (set `$GODOT_BIN` first):

```bash
tools/test.sh dev            # everything except test/input/ (while coding)
tools/test.sh input          # the input tests
tools/test.sh input res://test/input/player_input_test.gd   # one file
tools/test.sh all            # everything: "suite green" for chunk acceptance
```

Extra arguments after the mode go to gdUnit4 (for example `-c`). While coding,
run `dev` and the input files for the system you are touching. Before the
commit that closes a chunk, run `all`. New tests that simulate input go in
`test/input/`.

Measured 8 Dec 2026 (test split, step 1): `all` 1493 tests in 9 min 0 s;
`dev` 1465 tests in 8 min 40 s; `input` 28 tests in 19 s. The input tests are
a small share of the time: most of it goes to long simulated runs, led by
`slice2_acceptance_test.gd` (about 108 s, one 20-seed economy test alone
54 s), `gunslinger_kit_test.gd` (70 s), `loot_runner_test.gd` (61 s),
`challenge_test.gd` (54 s) and `brute_kit_test.gd` (40 s).
