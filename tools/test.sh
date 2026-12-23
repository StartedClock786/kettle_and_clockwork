#!/usr/bin/env bash
# Runs the gdUnit4 suite headless. See docs/TESTING.md.
#
#   tools/test.sh dev            test/unit + test/scene (use while coding)
#   tools/test.sh input [path]   test/input, or one file or folder
#   tools/test.sh slow [path]    test/slow, or one file or folder
#   tools/test.sh all            everything: "suite green" for chunk acceptance
#
# Extra arguments after the mode go to gdUnit4 (for example -c).
# $GODOT_BIN is the path to the Godot 4.7.2 binary (default: godot).
set -u

cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
mode="${1:-}"
shift || true

case "$mode" in
	dev)
		paths=(-a res://test/unit -a res://test/scene)
		;;
	input|slow)
		if [[ $# -gt 0 && "$1" == res://* ]]; then
			paths=(-a "$1")
			shift
		else
			paths=(-a "res://test/$mode")
		fi
		;;
	all)
		paths=(-a res://test)
		;;
	*)
		sed -n '2,11p' "$0"
		exit 2
		;;
esac

# gdUnit4 empties user://tmp after every suite, so two runs that share a data
# folder delete each other's saves mid-test. On Linux each run gets its own
# (Godot reads XDG_DATA_HOME there); elsewhere, run one at a time.
if [[ "$(uname -s)" == Linux ]]; then
	XDG_DATA_HOME="$(mktemp -d)"
	export XDG_DATA_HOME
	trap 'rm -rf "$XDG_DATA_HOME"' EXIT
fi

start=$(date +%s)
"$GODOT_BIN" --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 \
	res://addons/gdUnit4/bin/GdUnitCmdTool.gd "${paths[@]}" --ignoreHeadlessMode "$@"
code=$?
echo "tools/test.sh $mode: exit $code in $(( $(date +%s) - start )) s"
exit $code
