#!/usr/bin/env bash
# Build Ember Games and install it on the USB-connected iPad (needs AppSync Unified on the device).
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
