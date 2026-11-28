#!/usr/bin/env bash
# Off-device checks of Ember's Shop (Sources/Play/EGShop*.h, plain C).
#
# Usage: tools/test_shop.sh [orders per level step]    run every check
#        tools/test_shop.sh --script [count|find|money|<rung>] [low|high]
#                                                       print what the shop says, with times and gaps
#
# The checks:
#  - orders (tools/test/shop_orders.c): builds orders at every rung and level, plays them with perfect,
#    careless and greedy shoppers, and checks that every voice clip the model can ask for (for the
#    helper and both customer voices) is in tools/voice/play/shop.txt.
#  - pacing (tools/test/shop_script.c): runs the real speech queue and beat scripts for sample customers
#    of every rung at a low and a high level, with the real lengths of the WAV files, and checks that
#    every clip exists and is level, clips never overlap, gaps are as designed (about 0.15 s inside a
#    sentence, 0.5 between sentences, 0.7 when the speaker changes), no sentence has more than 8 words,
#    no more than 3 sentences are said before she can act, and the queue's interruption rules hold.
#  - no part of the scene says a clip except through the queue (one [EGSound say:] in Sources/Play/EGShop*.m).
#  --script prints the same simulation as a transcript: speaker, text, start time and gap for each line.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
warn=(-std=gnu11 -O1 -Wall -Wextra -Wno-unused-function -ISources/Play)
sounds=play/Resources/Sounds

if [[ ${1:-} == --script ]]; then
	shift
	cc "${warn[@]}" -o "$tmp/script" tools/test/shop_script.c -lm
	"$tmp/script" tools/voice/play/shop.txt "$sounds" print "$@"
	exit
fi

grep -v '^#' tools/voice/play/shop.txt tools/voice/play/common.txt | sed 's/^[^:]*://' | cut -d'|' -f1 | grep . > "$tmp/names.txt"
cc "${warn[@]}" -o "$tmp/test" tools/test/shop_orders.c -lm
"$tmp/test" "$tmp/names.txt" "${1:-300}"
cc "${warn[@]}" -o "$tmp/script" tools/test/shop_script.c -lm
"$tmp/script" tools/voice/play/shop.txt "$sounds" check
# Everything the shop says goes through the speech queue: the only direct [EGSound say:] is the one that
# plays a clip the queue has started. Anything else could cut a request off.
direct=$(grep -c '\[EGSound say:' Sources/Play/EGShop*.m | awk -F: '{ n += $2 } END { print n }')
if [[ $direct -ne 1 ]]; then
	echo "FAIL $direct direct [EGSound say:] calls in Sources/Play/EGShop*.m, expected 1 (use the speech queue)"
	exit 1
fi
