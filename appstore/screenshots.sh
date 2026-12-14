#!/usr/bin/env bash
# App Store screenshots from the iOS Simulator (macOS with Xcode).
#
#   appstore/screenshots.sh EmberGames|EmberPlay [out-dir]
#
# Opens each game directly with the -EGStartScene dev hook, waits for it to settle, and saves a
# PNG. The default device is the 13" iPad Pro, whose screenshots (2752x2064 landscape) App Store
# Connect accepts for every iPad size. Override with EG_SIM_DEVICE="iPad Air 13-inch (M3)" etc.
# Look through them before uploading: they catch whatever moment the game is at.
set -euo pipefail
cd "$(dirname "$0")"
app=${1:?usage: $0 EmberGames|EmberPlay [out-dir]}
out=${2:-build/screenshots/$app}
case $app in
EmberGames) scenes="EGMenuScene EGSnowScene EGFishScene EGHarborScene EGAnimalScene" ;;
EmberPlay) scenes="EGMenuScene EGDoctorScene EGShopScene" ;;
*) echo "unknown app $app" >&2; exit 1 ;;
esac
wait=${EG_SHOT_WAIT:-8}

pattern=${EG_SIM_DEVICE:-iPad Pro 13-inch}
udid=$(xcrun simctl list devices available | grep -F "$pattern" | head -1 | grep -oE '[0-9A-F-]{36}') ||
	{ echo "no available simulator matching '$pattern'" >&2; xcrun simctl list devices available | grep iPad >&2; exit 1; }
echo "Simulator: $(xcrun simctl list devices | grep "$udid" | sed 's/^ *//')"

xcodebuild build -project EmberGames.xcodeproj -scheme "$app" -configuration Debug \
	-destination "id=$udid" -derivedDataPath build/sim CODE_SIGNING_ALLOWED=NO -quiet
bundle=build/sim/Build/Products/Debug-iphonesimulator/$app.app
bid=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$bundle/Info.plist")

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl install "$udid" "$bundle"
mkdir -p "$out"
i=1
for scene in $scenes; do
	xcrun simctl terminate "$udid" "$bid" 2>/dev/null || true
	xcrun simctl launch "$udid" "$bid" -EGStartScene "$scene" >/dev/null
	sleep "$wait"
	shot="$out/$(printf %02d $i)-$scene.png"
	xcrun simctl io "$udid" screenshot "$shot" >/dev/null
	# The simulator stays in portrait while the app draws in landscape; turn the image upright.
	w=$(sips -g pixelWidth "$shot" | awk '/pixelWidth/{print $2}')
	h=$(sips -g pixelHeight "$shot" | awk '/pixelHeight/{print $2}')
	[ "$h" -gt "$w" ] && sips -r "${EG_SHOT_ROTATE:-90}" "$shot" >/dev/null
	echo "$shot"
	i=$((i + 1))
done
xcrun simctl terminate "$udid" "$bid" 2>/dev/null || true
