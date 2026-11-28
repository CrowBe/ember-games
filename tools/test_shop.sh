#!/usr/bin/env bash
# Off-device check of Ember's Shop model (Sources/Play/EGShopModel.h, plain C). Builds orders at every
# rung and level, plays them with perfect, careless and greedy shoppers, and checks that every voice
# clip the model can ask for (for the helper and both customer voices) is in tools/voice/play/shop.txt.
# It also checks that every helper line the scene names directly with H(@"...") exists.
#
# Usage: tools/test_shop.sh [orders per level step]
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
grep -v '^#' tools/voice/play/shop.txt tools/voice/play/common.txt | sed 's/^[^:]*://' | cut -d'|' -f1 | grep . > "$tmp/names.txt"
cc -std=gnu11 -O1 -Wall -Wextra -Wno-unused-function -ISources/Play -o "$tmp/test" tools/test/shop_orders.c -lm
"$tmp/test" "$tmp/names.txt" "${1:-300}"
# Fixed helper lines the scene names directly: H(@"watch_me") is the clip shop_watch_me.
missing=0
for v in $(grep -ohE '\bH\(@"[a-z0-9_]+"\)' Sources/Play/EGShop*.m | sed -E 's/H\(@"([a-z0-9_]+)"\)/shop_\1/' | sort -u); do
	grep -qx "$v" "$tmp/names.txt" || { echo "FAIL missing voice $v"; missing=1; }
done
exit $missing
