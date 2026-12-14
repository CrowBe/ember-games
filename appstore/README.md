# Ember Games and Ember Play for iPad

Open [EmberGames.xcodeproj](EmberGames.xcodeproj) in Xcode on a Mac.
Choose **EmberGames** for counting, fish, harbour and letters, or **EmberPlay**
for doctor and shop. Select an iPad simulator and press Run. Each scheme builds
a separate landscape app for iPadOS 15 or later. Both use the existing SpriteKit
sources and bundled audio. No Theos installation or voice generation is needed.

## Check a build

From the repository root on a Mac with a current stable Xcode, run the following
for each scheme. The first command builds for a device without signing. The
second launches the menu and each game in Simulator and saves screenshots in
`appstore/build/screenshots/`.

```sh
xcodebuild build -project appstore/EmberGames.xcodeproj -scheme EmberGames \
  -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
appstore/screenshots.sh EmberGames
```

Set `EG_SIM_DEVICE` to part of an installed iPad simulator name if needed.
Inspect every screenshot for orientation, blank frames and any debug overlays.
Use `EG_SHOT_WAIT` to adjust the capture delay in seconds.

On a real iPad, check both landscape orientations and a resized window where
available. Try the smallest and largest screens you plan to support. Open Privacy
and dismiss it. Enter every game, tap and drag near the edges, return home, and
check that prompts resume after an audio interruption and after backgrounding.
Relaunch and verify saved difficulty. Check memory during repeated scene changes.

On Linux, `tools/check-appstore-sdk.sh /path/to/iPhoneOS.sdk` compiles both
targets with Clang and links them when LLVM's `ld64.lld` is on PATH. This check
does not run UIKit, process asset catalogs or validate Apple signing.

## Prepare a release

1. Set `EG_TEAM_ID` and a bundle prefix you control in [Shared/Config.xcconfig](Shared/Config.xcconfig).
   The default prefix is a placeholder. Register the corresponding IDs ending in
   `.games` and `.play` and create an App Store Connect record for each app you intend to ship.
   Set the marketing version and increase the build number for subsequent uploads.
2. Verify distribution rights for the bundled voice recordings and artwork.
   Review the child-facing content, including the fixed name Ember in the letters game.
   Complete the age rating and privacy answers for each app. Review the
   [privacy manifest](Shared/PrivacyInfo.xcprivacy) against the release build.
   Both games have a local Privacy button. Publish the reviewed [privacy page](privacy.html)
   and a support page with contact details, then supply their public URLs in App Store Connect.
   Check [Apple's review guidelines](https://developer.apple.com/app-store/review/guidelines/)
   including sections 1.3 and 5.1 before selecting the Kids Category.
3. Select a generic iOS device in Xcode, choose Product → Archive, then validate
   the archive in Organizer. Distribute to App Store Connect for TestFlight.
   Test that build before submitting it for review with screenshots and store metadata.

### Optional automation

The [GitHub Actions workflow](../.github/workflows/appstore.yml) builds both
schemes unsigned on matching pushes and pull requests. A manual run can capture
screenshots or upload **both** apps. Upload requires repository secrets
`APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` (the complete
private key), plus the variable `EG_BUNDLE_PREFIX` if overriding the config.
Restrict access to release credentials and run uploads only from trusted code.

For a local automated archive, set `ASC_KEY_PATH` to the absolute path of a
private App Store Connect team key with provisioning access, set `ASC_KEY_ID`
and `ASC_ISSUER_ID`, then run `appstore/release.sh EmberGames` or
`appstore/release.sh EmberPlay`. It exports locally under `appstore/build/`.
Set `EG_UPLOAD=1` to upload instead. The script uses a timestamp for the build
number unless you provide `EG_BUILD_NUMBER`. Keep keys outside the repository.

### Project maintenance

The project and shared schemes are included. After adding sources or changing
target settings, update [project.yml](project.yml), run
`(cd appstore && xcodegen generate)` and include the regenerated project with
your changes. The two Sounds directories must remain folder references so the
audio files are available under `Sounds/` in each bundle.
