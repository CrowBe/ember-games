#!/usr/bin/env bash
# Off-device checks of the Doctor game, with no iPad and no SpriteKit:
#   - the model (Sources/Play/EGDoctorModel.h): body parts reachable, visits valid at every level, spots spaced;
#   - the script (Sources/Play/EGDoctorScript.h): the speech queue's gaps and what it never talks over, the
#     hint ladder and how it scores, no burst of more than three lines, every clip the builders can ask
#     for exists with a WAV and the voice the script says;
#   - every clip name written as a literal in the Doctor sources.
#
# Usage: tools/test_doctor.sh                  run the checks
#        tools/test_doctor.sh --script [--ailment bump|sniffles|fever|spots|tummy|break|ear]
#               [--reason 1.2] [--scenario quick|wrong|quiet|demo] [--seed N]
#           print a transcript of sample visits: every line with speaker, text, start and end time (from
#           the real WAV lengths) and the gap before it, through the door, arrival, question and each rung
#           of the hint ladder. Use it to review pacing.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
build() { clang -std=gnu11 -O1 -Wall -Wextra -Wno-unused-parameter -ISources/Play -o "$tmp/$1" "tools/test/$1.c" -lm; }
build doctor_script
if [[ ${1:-} == --script ]]; then
	shift
	"$tmp/doctor_script" tools/voice/play/doctor.txt play/Resources/Sounds --script "$@"
	exit
fi
build doctor_visits
"$tmp/doctor_visits"
"$tmp/doctor_script" tools/voice/play/doctor.txt play/Resources/Sounds
# Names written as literals in the Doctor sources: effects ([EGSound play:@"doctor_x"]) must exist as
# sfx_doctor_x.wav, everything else must be a voice clip in tools/voice/play/doctor.txt.
python3 - <<'PY'
import glob, os, re
voices = {l.split("|")[0] for l in open("tools/voice/play/doctor.txt") if l.startswith("doctor_")}
src = "".join(open(f).read() for f in glob.glob("Sources/Play/EGDoctor*.m"))
sfx = set(re.findall(r'play:@"(doctor_[a-z0-9_]+)"', src))
bad = [f"missing effect sfx_{n}.wav" for n in sorted(sfx) if not os.path.exists(f"play/Resources/Sounds/sfx_{n}.wav")]
# A literal that ends in "_" is a prefix the code completes ("doctor_demo_" + key); the script test covers the expansions.
lits = {n for n in set(re.findall(r'@"(doctor_[a-z0-9_]+)"', src)) - sfx if not n.endswith("_")}
bad += [f"missing voice {n}" for n in sorted(lits) if n not in voices]
for b in bad: print("FAIL", b)
raise SystemExit(1 if bad else 0)
PY
