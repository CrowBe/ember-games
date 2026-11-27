#!/usr/bin/env bash
# Off-device check of Feed the Fish's task generator. Compiles the plain-C model section of
# Sources/Games/EGFishScene.m on the host and builds thousands of tasks at every level, checking that
# each prompt has exactly the intended number of right fish, every sorting fish belongs to one
# shell, patterns contrast with their bodies, and every voice clip the game can play is listed in
# tools/voice/*.txt. Prints per-rung statistics.
#
# Usage: tools/test_fish.sh [tasks per level step]
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed -n '/^\/\/ BEGIN MODEL/,/^\/\/ END MODEL/p' Sources/Games/EGFishScene.m > "$tmp/model.inc"
cat tools/voice/*.txt | grep -v '^#' | cut -d'|' -f1 | grep . > "$tmp/voices.txt"
clang -std=gnu11 -O1 -Wall -Wno-unused-function -Wno-gnu-folding-constant -I"$tmp" -o "$tmp/test" tools/test/fish_tasks.c -lm
"$tmp/test" "$tmp/voices.txt" "${1:-1000}"
# Fixed lines the scene names directly (prompts and labels are checked by the test above).
missing=0
for v in $(grep -oE '(speak|sayClips):@"[a-z0-9_]+"|@"(yum|yay|great_job|thank_you|wow)"' Sources/Games/EGFishScene.m \
		| sed -E 's/.*@"([a-z0-9_]+)"/\1/' | sort -u); do
	grep -qx "$v" "$tmp/voices.txt" || { echo "FAIL missing voice $v"; missing=1; }
done
exit $missing
