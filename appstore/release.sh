#!/usr/bin/env bash
# Archive one app and export it or upload to App Store Connect (macOS with Xcode; used by CI too).
#
#   appstore/release.sh EmberGames|EmberPlay
#
# Needs an App Store Connect API key (Users and Access > Integrations > Team Keys, Admin role so
# Xcode can create the distribution certificate and profile itself):
#   ASC_KEY_ID, ASC_ISSUER_ID   the key's ID and the issuer ID shown above the key list
#   ASC_KEY_PATH                path to AuthKey_<id>.p8
#   EG_TEAM_ID                  your team ID (or set it in Shared/Config.xcconfig)
# Optional: EG_BUILD_NUMBER (default: a timestamp, so every upload is higher than the last),
#           EG_BUNDLE_PREFIX (overrides Shared/Config.xcconfig), EG_UPLOAD=1 (upload instead of exporting locally).
set -euo pipefail
cd "$(dirname "$0")"
app=${1:?usage: $0 EmberGames|EmberPlay}
: "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_PATH:?}"
case "$app" in
	EmberGames|EmberPlay) ;;
	*) echo "unknown app $app" >&2; exit 1 ;;
esac
build=${EG_BUILD_NUMBER:-$(date -u +%s)}
[[ -r "$ASC_KEY_PATH" ]] || { echo "Cannot read ASC_KEY_PATH" >&2; exit 1; }
mkdir -p build

auth=(-allowProvisioningUpdates -authenticationKeyPath "$ASC_KEY_PATH"
	-authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
overrides=(CURRENT_PROJECT_VERSION="$build")
[ -n "${EG_TEAM_ID:-}" ] && overrides+=(EG_TEAM_ID="$EG_TEAM_ID")
[ -n "${EG_BUNDLE_PREFIX:-}" ] && overrides+=(EG_BUNDLE_PREFIX="$EG_BUNDLE_PREFIX")

rm -rf "build/$app.xcarchive" "build/$app-export"
xcodebuild archive -project EmberGames.xcodeproj -scheme "$app" -configuration Release \
	-destination 'generic/platform=iOS' -archivePath "build/$app.xcarchive" "${auth[@]}" "${overrides[@]}"

opts=build/ExportOptions-$app.plist
cp ExportOptions.plist "$opts"
team=${EG_TEAM_ID:-$(sed -n 's/^EG_TEAM_ID *= *//p' Shared/Config.xcconfig)}
[ -n "$team" ] && /usr/libexec/PlistBuddy -c "Add :teamID string $team" "$opts"
[ "${EG_UPLOAD:-0}" = 1 ] && /usr/libexec/PlistBuddy -c "Set :destination upload" "$opts"

xcodebuild -exportArchive -archivePath "build/$app.xcarchive" -exportOptionsPlist "$opts" \
	-exportPath "build/$app-export" "${auth[@]}"
if [ "${EG_UPLOAD:-0}" != 1 ]; then
	echo "$app build $build exported to appstore/build/$app-export"
else
	echo "$app build $build uploaded; it shows up in App Store Connect > TestFlight after processing"
fi
