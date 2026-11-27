#!/usr/bin/env bash
# Build Ember Games and/or Ember Play and install on the USB-connected iPad (needs AppSync Unified).
#   ./install.sh        Ember Games (default)
#   ./install.sh play   Ember Play
#   ./install.sh all    both
set -euo pipefail
cd "$(dirname "$0")"
export THEOS="${THEOS:-$HOME/theos}"
IDI="$(command -v ideviceinstaller || echo "$HOME/.local/bin/ideviceinstaller")"

install_app() { # dir bundle-id
	local dir=$1 id=$2
	make -C "$dir" clean >/dev/null
	make -C "$dir" package
	local ipa
	ipa=$(ls -t "$dir"/packages/*.ipa | head -1)
	echo "Installing $ipa"
	"$IDI" install "$ipa"
	"$IDI" list -b "$id"
}

./tools/patch-sdk.sh >/dev/null
case "${1:-games}" in
games) install_app . com.ember.games ;;
play) install_app play com.ember.play ;;
all) install_app . com.ember.games; install_app play com.ember.play ;;
*) echo "usage: $0 [games|play|all]" >&2; exit 1 ;;
esac
