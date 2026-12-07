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
- `test/scene/`: scene-runner and integration tests.
- Reports are written to `reports/` (git-ignored).
