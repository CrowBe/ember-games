# Ember Games

Toddler games for a jailbroken 1st-gen iPad mini (iPad2,5, iOS 9.3.5, armv7). The app is
native Objective-C with UIKit and SpriteKit, built on Linux with Theos and installed over USB.

- **Snowflake Count**: tap falling snowflakes to count 1 to 10. Each pop adds a piece to a
  snowman, and at ten the snowman, wearing an ice tiara, dances.
- **Feed the Fish**: tap fish to feed them. A bubble at the top shows (and a voice names) the
  color to look for. Every fish is happy to be fed.
- **Ship Harbor**: drag each boat to the dock with the same color and shape. Tapping a boat
  toots its horn. A boat dropped anywhere else floats home.
- **Animal Sounds**: early letters. Each tree has an uppercase letter sign and hides an animal
  whose name starts with that letter. "Find the letter C!" Tap the right tree and the cow jumps
  out: "C! C is for cow!" A wrong tree's animal names its own letter, and then the right tree
  glows. Higher levels add first-sound trials ("Which animal starts with D?", "What does pig
  start with?") and rhyme trials. The game starts with E, for Ember. Levels adapt, and weak
  letters come back more often. Progress is saved under the `eg.animals.*` defaults keys. See
  `docs/design/animals.md`.

The games have no words to read (Animal Sounds shows single letters), no timers, and no fail states. Touch targets are 120 pt or larger.
All art is drawn in code and rendered once into textures. Sound effects are synthesized,
and the spoken prompts come from Piper TTS. No network access is used.

## Build and install

Prerequisites (one-time):

- Theos in `~/theos` with the Linux toolchain and the iPhoneOS 10.3 and 9.3 SDKs:
  ```sh
  git clone --recursive https://github.com/theos/theos.git ~/theos
  curl -sL https://github.com/L1ghtmann/llvm-project/releases/latest/download/iOSToolchain-x86_64.tar.xz \
    | tar -xJf - -C ~/theos/toolchain/
  THEOS=~/theos ~/theos/bin/install-sdk iPhoneOS10.3
  THEOS=~/theos ~/theos/bin/install-sdk iPhoneOS9.3   # used only to check symbols
  ```
- `ideviceinstaller` (this machine has it in `~/.local/bin`, built from
  github.com/libimobiledevice/ideviceinstaller).
- AppSync Unified on the iPad (from Cydia). It lets the fakesigned IPA install.

To build and install with the iPad plugged in:

```sh
./install.sh
```

This patches the SDK if needed, builds `packages/com.ember.games_<version>.ipa`, installs it
with `ideviceinstaller install`, and lists the installed bundle. To build only, run
`make package`.

### Why the 10.3 SDK, patched

The theos/sdks iPhoneOS9.3 SDK cannot link: `liblaunch.tbd` is missing. The 10.3 SDK still has
armv7 slices, and we build against it with deployment target 9.0. `tools/patch-sdk.sh`
(idempotent) fixes two problems in its old `.tbd` stubs for ld64-609:

- It removes the i386/x86_64 archs, which made ld64 treat the stubs as "iOS Simulator".
- It adds back `memset`, `memcpy`, and the other `libsystem_platform` routines that the stubs
  omit.

`make package` then runs `tools/check-ios9-symbols.py`. This check fails the build if the
binary imports any symbol that the iOS 9.3 SDK does not export, for example a call to an
iOS 10-only API.

## Debugging on the device (no SSH needed)

Mount the iOS 9.3 Developer Disk Image once per reboot. A copy is in
github.com/iGhibli/iOS-DeviceSupport, at `DeviceSupport/9.3.zip`:

```sh
ideviceimagemounter DeveloperDiskImage.dmg DeveloperDiskImage.dmg.signature
```

After that:

```sh
idevicedebug -- run com.ember.games                          # launch
idevicedebug -- run com.ember.games -EGStartScene EGFishScene # open one game directly
idevicedebug -- run com.ember.games -EGShowFPS YES            # FPS/node/draw overlay
idevicedebug -- run com.ember.games -EGAutoPlay YES           # soak test: plays every game
idevicescreenshot shot.png                                   # portrait framebuffer; rotate 90°
idevicesyslog --syslog-relay -m EGAutoPlay                   # autoplay memory/FPS reports
idevicecrashreport -k -e crashes/                            # pull crash logs
```

Put `--` before the run arguments, or idevicedebug parses `-EG...` as its own options.
Stopping `idevicedebug` also kills the app.

## Project layout

```
Makefile, control, entitlements.plist   Theos app; IPA packaging, ldid fakesign
Sources/EGScene.{h,m}       base scene: home button, touch routing, sparkle pool, helpers
Sources/EGArt.{h,m}         texture cache and shared drawing (snowflake, castle, eyes, ...)
Sources/EGSound.{h,m}       preloaded AVAudioPlayers; sfx_* overlap, vo_* share one channel
Sources/EGMenuScene.m       home menu; the games list lives here
Sources/EG*Scene.m          one file per game
Resources/Sounds/           generated WAVs (committed)
tools/gen_sounds.py         synthesizes sfx_*.wav       (uv run tools/gen_sounds.py)
tools/sounds_animals.py     sfx_animals_*.wav (calls)   (uv run tools/sounds_animals.py)
tools/gen_voice.sh          Piper TTS for vo_*.wav      (./tools/gen_voice.sh)
tools/gen_icons.py          app icons and launch image  (uv run tools/gen_icons.py)
```

## Adding a game

1. Create `Sources/EGFooScene.h`, declaring `@interface EGFooScene : EGScene <EGGame>`.
2. In `Sources/EGFooScene.m`, implement:
   - `+menuTileOfSize:`, which draws the menu picture with `EGArt` and caches it under a
     unique key.
   - `+menuVoice`, which returns the name of a `vo_<name>.wav` spoken when the tile is tapped.
   - `-buildScene`, which builds the scene. Call `[self setBackground:...]` with an opaque
     `EGArt backgroundNamed:` texture.
   - `-touchBegan:at:`, which returns YES when something was hit. Taps that return NO get a
     default twinkle. Implement `-touchMoved:at:` and `-touchEnded:at:` for dragging.
   - Optionally `-update:`, using `[self frameDelta:now]`, and `-autoPlayStep` for the soak
     test.
3. Add `[EGFooScene class]` to `+games` in `Sources/EGMenuScene.m`. The menu lays out 4 tiles
   as a 2x2 grid and 5 or 6 tiles as a 3x2 grid.
4. For new spoken lines, add `name|Text` to `tools/gen_voice.sh`, then run it. For new
   effects, edit `tools/gen_sounds.py`.
5. Run `./install.sh`.

Guidelines: keep the node count small and reuse nodes. Draw every texture once through
`EGArt`. Use the helpers for feedback: `burstAt:`, `bounce:`, `wiggle:`, and `confetti`.
Keep targets large and add no fail states. Use `after:run:` and `say:after:` for delays.
They are scene actions, so they stop when the child leaves the game.
