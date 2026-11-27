#!/usr/bin/env bash
# Build Ember Games and install it on the USB-connected iPad (needs AppSync Unified on the device).
#   ./install.sh          build + install
#   ./install.sh --launch also launch it (needs the iOS 9.3 Developer Disk Image mounted; see README)
set -euo pipefail
cd "$(dirname "$0")"
export THEOS="${THEOS:-$HOME/theos}"
IDI="$(command -v ideviceinstaller || echo "$HOME/.local/bin/ideviceinstaller")"

./tools/patch-sdk.sh >/dev/null
make clean >/dev/null
make package
ipa=$(ls -t packages/*.ipa | head -1)
echo "Installing $ipa"
"$IDI" install "$ipa"
"$IDI" list -b com.ember.games
if [[ "${1:-}" == "--launch" ]]; then
	idevicedebug run com.ember.games &
	pid=$!
	sleep 6
	kill "$pid" 2>/dev/null || true # detach; the app keeps running
fi
