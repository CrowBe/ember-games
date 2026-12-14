#!/usr/bin/env bash
# Linux check for both targets. With ld64.lld installed, also link arm64 executables.
# These are temporary build checks. Xcode still compiles the asset catalogs and signs the apps.
set -euo pipefail
sdk=${1:-${EG_IOS_SDK:-}}
if [[ -z $sdk ]]; then
	sdk=$(printf '%s\n' "$HOME"/.cache/ember-games/sdk/repo/iPhoneOS*.sdk | sort -V | tail -1)
fi
[[ -d "$sdk" ]] || { echo "Pass the path to an iPhoneOS SDK or set EG_IOS_SDK" >&2; exit 1; }
sdk=$(cd "$sdk" && pwd)
cd "$(dirname "$0")/.."
echo "SDK: $sdk"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
flags=(-target arm64-apple-ios15.0 -isysroot "$sdk" -fobjc-arc -fmodules
	-Wall -Wno-unused-function -Wno-gnu-folding-constant -Wdeprecated-declarations
	-Werror=unguarded-availability-new -ISources/Core -Iappstore/Sources)
if command -v ld64.lld >/dev/null; then
	version=$(python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))["Version"])' "$sdk/SDKSettings.plist")
	# Link the same frameworks as project.yml explicitly, without Clang's implicit imports.
	flags+=(-fno-autolink)
else
	echo "ld64.lld unavailable, checking compilation only"
fi
for app in Games Play; do
	mkdir "$tmp/$app"
	for src in Sources/Core/*.m appstore/Sources/*.m Sources/"$app"/*.m; do
		clang "${flags[@]}" -I"Sources/$app" -c "$src" -o "$tmp/$app/$(basename "$src").o"
	done
	echo "Compiled Ember$app"
	if [[ -n ${version:-} ]]; then
		ld64.lld -arch arm64 -platform_version ios 15.0 "$version" -syslibroot "$sdk" \
			"$tmp/$app"/*.o -lSystem -lobjc -framework Foundation -framework UIKit \
			-framework CoreGraphics -framework QuartzCore -framework SpriteKit -framework AVFoundation \
			-o "$tmp/Ember$app"
		echo "Linked Ember$app for arm64"
	fi
done
