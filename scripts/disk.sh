#!/usr/bin/env bash
# Keeps this project's build output and caches from piling up.
#
#   scripts/disk.sh            show what the project stores and where
#   scripts/disk.sh prune      shrink each Rust build folder that is over its budget:
#                              first drop incremental-compilation caches (the part
#                              that grows without limit), then `cargo clean` if it
#                              is still over. Run by .local-ci after every check.
#   scripts/disk.sh clean-all  delete every build folder and cache listed below
#                              (keeps the repo itself and the OpenJK reference build)
#
# Budget per build folder: SWJKJA_TARGET_BUDGET_MB (default 3072).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
budget_mb=${SWJKJA_TARGET_BUDGET_MB:-3072}
# The Windows folders exist only on a Windows PC (WSL).
work=
if command -v cmd.exe >/dev/null; then
	win_home=$(wslpath "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')")
	work="$win_home/.swjkja"
fi

# name|path|what it is
places=("Linux build|$ROOT/target|cargo output (Linux)")
[ -z "$work" ] || places+=(
	"Windows build|$work/target-msvc|cargo output (MSVC)"
	"OpenJK reference|$work/openjk|benchmark reference engine (bench/build-openjk.sh)"
	"OpenJK runtime|$work/openjk-home|benchmark config, logs, demos"
	"Reference shots|$work/reference-shots|reference screenshots (bench/capture-reference.sh)"
	"Comparisons|$work/ours|new renderer's views and compare/ composites"
	"Image reference|$work/venv|Python + Pillow for image decoder comparisons"
)
places+=(
	"OpenJK source|$HOME/.cache/swjkja-ref|pinned reference source (git clone)"
	"local-ci logs|$HOME/.cache/local-ci/cmprssd/swjkja|one log per checked commit"
)

size_mb() { if [ -e "$1" ]; then du -sm "$1" | cut -f1; else echo 0; fi; }

status() {
	local total=0 entry name path what mb
	for entry in "${places[@]}"; do
		IFS='|' read -r name path what <<<"$entry"
		mb=$(size_mb "$path")
		total=$((total + mb))
		printf '%6s MB  %-17s %s\n' "$mb" "$name" "$path"
	done
	printf '%6s MB  total\n' "$total"
}

prune_target() { # name dir cargo-cmd...
	local name=$1 dir=$2; shift 2
	local mb
	mb=$(size_mb "$dir")
	[ "$mb" -le "$budget_mb" ] && return 0
	echo "$name: ${mb} MB is over the ${budget_mb} MB budget; dropping incremental caches"
	rm -rf "$dir"/*/incremental "$dir"/*/*/incremental
	mb=$(size_mb "$dir")
	if [ "$mb" -gt "$budget_mb" ]; then
		echo "$name: still ${mb} MB; cargo clean"
		"$@" clean
	fi
	echo "$name: now $(size_mb "$dir") MB"
}

case "${1:-status}" in
	status) status ;;
	prune)
		prune_target "Linux build" "$ROOT/target" cargo
		[ -z "$work" ] || prune_target "Windows build" "$work/target-msvc" "$ROOT/scripts/cargo-msvc.sh"
		;;
	clean-all)
		(cd "$ROOT" && cargo clean)
		if [ -n "$work" ]; then
			"$ROOT/scripts/cargo-msvc.sh" clean
			rm -rf "$work/openjk-home" "$work/openjk-src" "$work/openjk-build" "$work/venv" \
				"$work/reference-shots" "$work/ours" "$work/compare"
		fi
		rm -rf "$HOME/.cache/local-ci/cmprssd/swjkja"
		status
		;;
	*) echo "usage: scripts/disk.sh [status | prune | clean-all]" >&2; exit 2 ;;
esac
