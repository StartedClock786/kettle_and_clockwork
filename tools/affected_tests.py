#!/usr/bin/env python3
"""Lists the input and slow test files that belong to the code you changed.

    python3 tools/affected_tests.py [--wide] [base]

Used by `tools/test.sh changed`. Changed = committed since the branch left
`base` (default origin/main), plus uncommitted and new files. The files go to
stdout, one per line; every decision to leave something out goes to stderr.

A test belongs to a changed file when it names it: its class_name, its
autoload name, its res:// path, or its file name (bridge.gd: bridge_slow_test).
When no input or slow test names a file, the files that use it are looked up
instead, up to three steps away.

Two things are left out, always with a message:
- a file that more than BROAD tests use (Region, Player, ...) only selects the
  tests named after it or after a file that uses it directly; --wide selects
  them all;
- the PLAYTHROUGHS, which take minutes each, unless the test itself changed.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BROAD = 12
STEPS = 3
PLAYTHROUGHS = {
    "test/slow/slice2_acceptance_test.gd",
    "test/slow/slice3_acceptance_test.gd",
    "test/slow/slice3_lab_acceptance_test.gd",
    "test/slow/slice4_acceptance_test.gd",
    "test/slow/slice4_5_acceptance_test.gd",
    "test/slow/tax_collector_solo_slow_test.gd",
}
CODE = {".gd", ".tscn", ".tres", ".dialogue", ".gdshader", ".json"}
GAME = ("src/", "scenes/", "dialogue/", "test/fixtures/")


def git(*args):
    done = subprocess.run(["git", "-c", "core.quotepath=off", *args], cwd=ROOT,
                          capture_output=True, text=True)
    if done.returncode:
        sys.exit(f"affected_tests: git {args[0]}: {done.stderr.strip()}")
    return done.stdout.splitlines()


def say(text):
    print(text, file=sys.stderr)


def changed_files(base):
    fork = git("merge-base", base, "HEAD")[0]
    # --no-renames: a moved file counts under its old and its new name.
    found = git("diff", "--name-only", "--no-renames", fork)
    return sorted(set(found + git("ls-files", "--others", "--exclude-standard")))


def read_texts():
    texts = {}
    for name in git("ls-files", "--cached", "--others", "--exclude-standard"):
        path = ROOT / name
        if path.suffix in CODE and not name.startswith("addons/") and path.is_file():
            text = path.read_text(encoding="utf-8", errors="replace")
            if path.suffix == ".gd":  # a class named in a comment is not a use
                text = re.sub(r"(?m)^\s*#.*$", "", text)
            texts[name] = text
    return texts


def autoloads():
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    return {path: name for name, path in
            re.findall(r'(?m)^(\w+)="\*?res://([^"]+)"', text)}


def users_of(name, texts, names):
    """The files that name `name` in their text."""
    words = [re.escape("res://" + name) + r"(?![\w.])"]
    declared = re.search(r"(?m)^class_name\s+(\w+)", texts.get(name, ""))
    if declared:
        words.append(rf"\b{declared[1]}\b")
    if name in names:
        words.append(rf"\b{names[name]}\b")
    pattern = re.compile("|".join(words))
    return {other for other, text in texts.items()
            if other != name and pattern.search(text)}


def is_test(name):
    return name.startswith(("test/input/", "test/slow/")) and name.endswith("_test.gd")


def named_after(name, tests):
    stem = Path(name).stem
    return {t for t in tests if f"_{stem}_" in f"_{Path(t).stem}_"}


def pick_for(name, texts, names, tests):
    """The tests of one changed file, and all that use it if those are too many."""
    own = named_after(name, tests)
    seen, layer = {name}, {name}
    script = str(Path(name).with_suffix(".gd"))
    if name.endswith(".tres") and script in texts:  # stats and their numbers
        layer.add(script)
    for _ in range(STEPS):
        users = set().union(*(users_of(n, texts, names) for n in layer)) - seen
        found = {u for u in users if u in tests}
        # A test driver or helper counts through the tests that extend it.
        if found or own:
            if len(found) <= BROAD:
                return own | found, set()
            for near in layer - {name}:
                own |= named_after(near, tests)
            return own, found
        seen |= users
        layer = {u for u in users if not u.startswith(("test/unit/", "test/scene/"))}
        if not layer:
            break
    return own, set()


def main():
    args = sys.argv[1:]
    wide = "--wide" in args
    rest = [a for a in args if a != "--wide"]
    if len(rest) > 1 or any(a.startswith("-") for a in rest):
        sys.exit("usage: affected_tests.py [--wide] [base]")
    texts, names = read_texts(), autoloads()
    tests = {n for n in texts if is_test(n)}
    picked, touched, art = set(), set(), 0
    for name in changed_files(rest[0] if rest else "origin/main"):
        name = name.removesuffix(".uid").removesuffix(".import")
        if name in touched:
            continue
        touched.add(name)
        if name in tests:
            picked.add(name)
        elif name.startswith("assets/"):
            art += 1
        elif name == "project.godot" or name.startswith("addons/"):
            say(f"! {name} can affect every test: think about which ones to run")
        elif name.startswith(GAME + ("test/slow/", "test/input/")):
            found, broad = pick_for(name, texts, names, tests)
            if broad and wide:
                found |= broad
            elif broad:
                say(f"! {name}: {len(broad)} input and slow files use it, taking "
                    f"{len(found)} by name (--wide takes all)")
            elif not found:
                say(f"! {name}: no input or slow test taken for it")
            picked |= found
    if art:
        say(f"! {art} art files: art_catalog_test in dev checks them")
    skipped = (picked & PLAYTHROUGHS) - touched
    if skipped:
        say("! long playthroughs left out, run them only when needed:")
        for name in sorted(skipped):
            say(f"!   tools/test.sh slow res://{name}")
    for name in sorted(picked - skipped):
        print(name)


if __name__ == "__main__":
    main()
