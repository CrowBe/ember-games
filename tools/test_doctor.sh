#!/usr/bin/env bash
# Off-device check of the Doctor game's model (Sources/Play/EGDoctorModel.h): body parts reachable,
# ailments and levels turn into valid visits, spots well spaced, and every voice clip the game can
# ask for is in tools/voice/play/doctor.txt.
#
# Usage: tools/test_doctor.sh
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat tools/voice/play/*.txt 2>/dev/null | grep -v '^#' | cut -d'|' -f1 | grep . > "$tmp/voices.txt" || true
clang -std=gnu11 -O1 -Wall -Wextra -Wno-unused-parameter -ISources/Play -o "$tmp/test" tools/test/doctor_visits.c -lm
"$tmp/test" "$tmp/voices.txt"
# Clips named by literal in the Doctor sources must exist too.
missing=0
for v in $(grep -ohE '@"doctor_[a-z0-9_]+"' Sources/Play/EGDoctor*.m 2>/dev/null | sed -E 's/@"(.*)"/\1/' | sort -u); do
	grep -qx "$v" "$tmp/voices.txt" || { echo "FAIL missing voice $v"; missing=1; }
done
exit $missing
