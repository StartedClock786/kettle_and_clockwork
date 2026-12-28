#!/usr/bin/env bash
# Runs the gdUnit4 tests headless. See docs/TESTING.md.
#
#   tools/test.sh dev              test/unit + test/scene: after EVERY change (under 2 min)
#   tools/test.sh changed [base]   only the input and slow tests of the code changed
#                                  since base (default: origin/main); --list only shows them
#   tools/test.sh input [path]     test/input, or one file or folder
#   tools/test.sh slow [path]      test/slow, or one file or folder
#   tools/test.sh all              everything, 2 hours or more: ONLY when the user asks for it
#
# Extra arguments after the mode go to gdUnit4 (for example -c).
# $GODOT_BIN is the path to the Godot 4.7.2 binary (default: godot).
# $TEST_JOBS is how many Godots `dev` and `changed` use side by side (default: one
# per core, at most 4; always 1 outside Linux).
set -u

cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
mode="${1:-}"
shift || true

# gdUnit4 empties user://tmp after every suite, so two runs that share a data
# folder delete each other's saves mid-test. On Linux each Godot gets its own
# (it reads XDG_DATA_HOME there); elsewhere, one at a time.
jobs=1
if [[ "$(uname -s)" == Linux ]]; then
	jobs="${TEST_JOBS:-$(nproc)}"
	(( jobs > 4 )) && jobs=4
	(( jobs < 1 )) && jobs=1
	data="$(mktemp -d)"
	trap 'rm -rf "$data"' EXIT
	trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
fi

run_godot() { # <job number> <gdUnit4 arguments...>
	local job="$1"
	shift
	if [[ -n "${data:-}" ]]; then
		mkdir -p "$data/$job"
		export XDG_DATA_HOME="$data/$job"
	fi
	"$GODOT_BIN" --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 \
		res://addons/gdUnit4/bin/GdUnitCmdTool.gd "$@" --ignoreHeadlessMode
}

# Deals the suites in `files` out over the jobs and runs them side by side.
# Extra gdUnit4 arguments are in "$@".
run_files() {
	local n=$jobs job i pids=() args=()
	(( ${#files[@]} < n )) && n=${#files[@]}
	if (( n == 1 )); then
		for i in "${files[@]}"; do args+=(-a "res://$i"); done
		run_godot 0 "${args[@]}" "$@"
		return
	fi
	mkdir -p reports
	for (( job = 0; job < n; job++ )); do
		args=()
		for (( i = job; i < ${#files[@]}; i += n )); do args+=(-a "res://${files[i]}"); done
		run_godot "$job" "${args[@]}" -rd "res://reports/job_$job" "$@" \
			> "reports/$mode-$job.log" 2>&1 &
		pids+=($!)
	done
	local code=0 result
	for (( job = 0; job < n; job++ )); do
		wait "${pids[job]}"
		result=$?
		if (( result != 0 )); then
			code=$result
			cat "reports/$mode-$job.log"
		else
			grep -a "Overall Summary" "reports/$mode-$job.log"
		fi
		echo "job $((job + 1)) of $n: exit $result (reports/$mode-$job.log)"
	done
	return $code
}

start=$(date +%s)
case "$mode" in
	dev)
		mapfile -t files < <(find test/scene test/unit -name '*_test.gd' | LC_ALL=C sort)
		run_files "$@"
		;;
	changed)
		pick=()
		list=0
		while [[ $# -gt 0 && "$1" != -c ]]; do
			[[ "$1" == --list ]] && list=1 || pick+=("$1")
			shift
		done
		picked="$(python3 tools/affected_tests.py ${pick[@]+"${pick[@]}"})" || exit 2
		files=()
		[[ -n "$picked" ]] && mapfile -t files <<< "$picked"
		(( ${#files[@]} )) && printf '  %s\n' "${files[@]}"
		if (( list || ${#files[@]} == 0 )); then
			echo "tools/test.sh changed: ${#files[@]} input and slow files, none run"
			exit 0
		fi
		run_files "$@"
		;;
	input|slow)
		path="res://test/$mode"
		if [[ $# -gt 0 && "$1" == res://* ]]; then
			path="$1"
			shift
		fi
		run_godot 0 -a "$path" "$@"
		;;
	all)
		run_godot 0 -a res://test "$@"
		;;
	*)
		sed -n '2,14p' "$0"
		exit 2
		;;
esac
code=$?
echo "tools/test.sh $mode: exit $code in $(( $(date +%s) - start )) s"
exit $code
