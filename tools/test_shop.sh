#!/usr/bin/env bash
# Off-device check of Ember's Shop model (Sources/Play/EGShopModel.h, plain C). Builds orders at every
# rung and level, plays them with perfect, careless and greedy shoppers, and checks that every voice
# clip the model can ask for (for the helper and both customer voices) is in tools/voice/play/shop.txt.
# It also checks that no part of the scene says a clip except through the speech queue.
#
# Usage: tools/test_shop.sh [orders per level step]
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
grep -v '^#' tools/voice/play/shop.txt tools/voice/play/common.txt | sed 's/^[^:]*://' | cut -d'|' -f1 | grep . > "$tmp/names.txt"
cc -std=gnu11 -O1 -Wall -Wextra -Wno-unused-function -ISources/Play -o "$tmp/test" tools/test/shop_orders.c -lm
"$tmp/test" "$tmp/names.txt" "${1:-300}"
# Everything the shop says goes through the speech queue: the only direct [EGSound say:] is the one that
# plays a clip the queue has started. Anything else could cut a request off.
direct=$(grep -c '\[EGSound say:' Sources/Play/EGShop*.m | awk -F: '{ n += $2 } END { print n }')
if [[ $direct -ne 1 ]]; then
	echo "FAIL $direct direct [EGSound say:] calls in Sources/Play/EGShop*.m, expected 1 (use the speech queue)"
	exit 1
fi
