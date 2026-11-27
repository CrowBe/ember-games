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
# Names written as literals in the Doctor sources: effects ([EGSound play:@"doctor_x"]) must exist as
# sfx_doctor_x.wav, everything else must be a voice clip in tools/voice/play/doctor.txt.
python3 - "$tmp/voices.txt" <<'PY'
import glob, re, os, sys
voices = set(open(sys.argv[1]).read().split())
src = "".join(open(f).read() for f in glob.glob("Sources/Play/EGDoctor*.m"))
sfx = set(re.findall(r'play:@"(doctor_[a-z0-9_]+)"', src))
bad = [f"missing effect sfx_{n}.wav" for n in sorted(sfx) if not os.path.exists(f"play/Resources/Sounds/sfx_{n}.wav")]
lits = set(re.findall(r'@"(doctor_[a-z0-9_]+)"', src)) - sfx
bad += [f"missing voice {n}" for n in sorted(lits) if n not in voices]
# Prefixes the code completes at run time ("doctor_demo_" + key, "doctor_thanks_%d") are checked by their expansions.
bad = [b for b in bad if not re.search(r"voice doctor_(demo_|thanks_%d|bye_%d|better_%d)$", b)]
for n in ["demo_plaster", "demo_tissue", "demo_thermo", "demo_dose", "demo_dab", "demo_steth", "demo_xray", "demo_scope",
          "thanks_1", "thanks_2", "thanks_3", "bye_1", "bye_2", "better_1", "better_2", "better_3"]:
    if "doctor_" + n not in voices: bad.append("missing voice doctor_" + n)
for b in bad: print("FAIL", b)
sys.exit(1 if bad else 0)
PY
