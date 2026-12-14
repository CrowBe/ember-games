# Ember Games

Ember Games and Ember Play are offline educational games built with Objective-C, UIKit and SpriteKit.

**For iPadOS 15 and later**, open [EmberGames.xcodeproj](appstore/EmberGames.xcodeproj)
in Xcode and choose the EmberGames or EmberPlay scheme. See the
[build and release guide](appstore/README.md) for simulator testing, signing and App Store distribution.

The original Linux and Theos instructions below target a jailbroken first-generation
iPad mini (iPad2,5, iOS 9.3.5, armv7) over USB.

- **Snowflake Count**: numbers up to 20. Each round has five short tasks:
  - count the snowflakes, or catch a given number of them;
  - write a number: a snowflake glides along each stroke first, then she drags it along
    the path and the numeral fills with coloured snow;
  - pick the sled with more penguins, or the one with fewer;
  - say how many penguins (or mittens, or trees) there are;
  - find a numeral.

  Each solved task builds part of a snowman, and the finished snowman, wearing an ice
  tiara, dances. Wrong taps get a hint that teaches: the game counts the set together,
  names the numeral she tapped, or shows each sled's number and its extra penguins.
  "Fewer" has its own introduction: it is first modelled on the "more" sleds, then asked
  on its own. Difficulty adapts smoothly per skill through EGSkill (`eg.skill.snow.*`).
  Tracing goes from 1, 7 and 4 up to 8, then 10 to 20. See `docs/design/snow.md`.
  Effects: `uv run tools/sounds_snow.py`. Tracing test:
  `cc -ISources/Games tools/test_snow_trace.c -lm -o /tmp/tt && /tmp/tt`.
- **Feed the Fish**: a voice asks for a fish and she taps it. The prompts climb a ladder in
  small steps: less-common colours, near colours, light/dark, big/small, stripes and spots,
  then combined descriptions ("Feed the fish, with red stripes!", "Feed the yellow fish, with
  red stripes!", "Feed the big yellow fish, with red stripes!"), and two-step instructions
  ("Feed the big fish, then the spotty fish!"). Distractors share all but one attribute with
  the target, so she has to use every word. Counting ("Feed three spotty fish!"), sorting
  rounds (by colour, size, pattern, and finally colour and pattern together), and colour mixing
  with an octopus join along the way. Difficulty uses four `EGSkill` handicaps: `fish.find`,
  `fish.count`, `fish.sort`, and `fish.mix`. A wrong fish still munches happily while the voice
  names what she picked ("That fish has blue stripes!"). Hints then escalate to a picture in
  the bubble and a glow on the right fish. Six tasks fill the pearls by the treasure chest,
  which then opens. Design and sources: `docs/design/fish.md`. Generator check:
  `tools/test_fish.sh`.
- **Ship Harbor**: shapes, patterns, sizes and position words, played with boats. Four short
  rounds take turns. In Docks, drag each cargo boat to the dock with the same shape, and later
  the same shape and color. In Parade, add the boat that comes next in a pattern. In Sizes,
  line the boats up from small to big. In Seagull, put the seagull in, on, under, next to or
  behind things. Each activity has its own EGSkill (`harbor.docks`, `harbor.parade`,
  `harbor.sizes`, `harbor.seagull`), and its rules unlock gradually as the level rises. A new
  rule is taught as "I do, we do, you do". A hand plays one example while the voice explains
  ("Watch me! Let's say the pattern."), she then tries it with strong hints, and the round stays
  on that rule for more practice. Patterns are read aloud ("red, blue, blue ... red, blue,
  blue"), and successes repeat the key word ("Behind! The seagull is behind the lighthouse.").
  A wrong drop floats home while the voice re-explains the rule and the right spot glows. After
  two misses, the hand shows the way. Rules already taught are saved in `eg.harbor.taught`.
  Design notes and sources are in `docs/design/harbor.md`.
- **Ember's Letters** (was Animal Sounds): uppercase letters, her name, and first sounds, in five
  short activities that take turns, three to a round. Spell E-M-B-E-R by putting ice-block
  letters on a sled. Find the lettered tree and its animal pops out ("C! C is for cow!"). Pop
  every B balloon. Feed a hungry pig the letter it starts with. Match mittens on a line, B to B
  and later B to little b. Wrong picks are named kindly ("That one is D.") and the right answer
  glows. Each activity has its own `EGSkill` (`eg.skill.letters.*`), and weak letters come back
  more often (`eg.letters.*`). E always adds "E, like Ember!". See `docs/design/animals.md`.

The games have no words to read (Ember's Letters shows single letters), no timers, and no fail states. Touch targets are 120 pt or larger.
All art is drawn in code and rendered once into textures. Sound effects are synthesized,
and the spoken prompts come from Kokoro TTS. No network access is used.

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

(`./install.sh play` and `./install.sh all` are covered under Ember Play.) This patches the SDK
if needed, builds `packages/com.ember.games_<version>.ipa`, installs it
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

## Voice

The spoken prompts are generated offline with [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M)
(Apache-2.0), voice `af_heart`, and shipped as `Resources/Sounds/vo_<name>.wav`
(22.05 kHz mono 16-bit, about 40 KB per line).

```sh
tools/gen_voice.sh             # regenerate every group in tools/voice/
tools/gen_voice.sh snow fish   # regenerate only tools/voice/snow.txt and fish.txt
```

The first run installs the engine into `~/.cache/ember-games/<engine>` with `uv` and downloads
the model (about 350 MB for Kokoro). After that, no network is needed.

Each line in `tools/voice/<group>.txt` is `name|Text`. The game plays it with
`[EGSound say:@"name"]`. To tune one line, add a third field, for example
`one|One!|speed=0.8`. The keys are `speed` (1 is normal, lower is slower), `pitch` (1.03 is 3%
higher, and also 3% faster), `gap` (pause in seconds between sentences), and for Chatterbox
only, `exag` and `cfg`. Each sentence is synthesized on its own, so "C! C is for cow." gets a
clear pause after the letter. Write lines the way you would say them to a toddler: short
sentences, "!" for praise, "?" for real questions, and spelled-out numbers ("Fourteen!").
If a word is mispronounced, add a respelling to `tools/voice_lexicon.txt`.

To switch voices, set `VOICE=engine:voice`, or change the default at the top of
`tools/gen_voice.sh`:

```sh
VOICE=kokoro:af_bella tools/gen_voice.sh            # brighter Kokoro voice
VOICE=piper:en_US-amy-medium tools/gen_voice.sh     # the original Piper voice
VOICE=chatterbox tools/gen_voice.sh                 # slow on CPU; chatterbox:ref.wav clones a voice
```

`docs/voice-samples/` has the same ten lines in each candidate voice, with notes.

## Project layout

```
Makefile, control, entitlements.plist   Theos app; IPA packaging, ldid fakesign
Sources/Core/               engine shared by both apps: AppDelegate, EGScene (home button, touch
                            routing, sparkle pool, helpers), EGArt (texture cache, shared drawing),
                            EGSound (lazy AVAudioPlayers; sfx_* overlap, vo_* share one channel), EGSkill,
                            and EGMenuScene.h (each app supplies its own EGMenuScene.m)
Sources/Games/              Ember Games: EGMenuScene.m (the games list lives here), one EG*Scene.m
                            per game (Ship Harbor also has EGHarbor{Art,Docks,Parade,Sizes,Seagull}.m)
Sources/Play/               Ember Play: EGMenuScene.m, EGDoctor*.{h,m}, EGShop*.{h,m}
play/                       Ember Play Theos app: Makefile, control, entitlements.plist, Resources/
Resources/Sounds/           Ember Games generated WAVs (committed)
play/Resources/Sounds/      Ember Play generated WAVs (committed)
tools/gen_sounds.py         synthesizes sfx_*.wav       (uv run tools/gen_sounds.py)
tools/sounds_*.py           per-game sfx_<game>_*.wav  (uv run tools/sounds_snow.py, ...; EG_SOUNDS_OUT=dir redirects)
tools/gen_voice.sh          offline TTS for vo_*.wav    (./tools/gen_voice.sh; lines in tools/voice/)
tools/gen_icons.py          app icons and launch image  (uv run tools/gen_icons.py [play])
```

## Ember Play

A second app for pretend play: a doctor game and a shop game, for a toddler who loves both.
It shares the engine in `Sources/Core/` with Ember Games but is its own app (bundle id
`com.ember.play`, binary `EmberPlay`, warm red-and-yellow icon).

- **Doctor**: toy animals knock on the clinic door with a problem. The problems are a bump, the
  sniffles, a fever, spots, a tummy ache, a broken arm or leg, or a ladybird in the ear. Eight
  tools sit on the tray, and every one works on every patient for pretend play: a heartbeat, a
  rising thermometer, or an X-ray window that shows the skeleton as she drags it. Treating the
  problem makes the patient better, and its sticker flies to a chart. Three `EGSkill`s adapt:
  `doctor.body` teaches body parts from tummy and arm, through elbow and chin, to wrist, heel
  and two plasters at once. `doctor.count` counts spoons of medicine and spots of cream, up to
  numerals on the bottle. `doctor.reason` asks her to pick the tool from a symptom ("I feel
  hot"), with the glow hint fading as she improves. See `docs/design/doctor.md`. Test:
  `tools/test_doctor.sh`. Art preview without the iPad: `tools/preview_doctor.sh`.
- **Shop**: she is the shopkeeper. Animal customers ask for things out loud and show a picture
  bubble. She drags the goods to the counter, scans each one (beep), counts the coins into the
  till, and the goods hop into the bag. A wrong item hops back to its shelf while the customer
  says what they wanted. Three `EGSkill`s adapt: `shop.count` covers how many, two kinds, and
  numerals past ten. `shop.find` covers colour, size, kind ("something to drink"), and
  combinations. `shop.money` grows from one coin to totals of two prices. See
  `docs/design/shop.md`. Test: `tools/test_shop.sh`. Voice lines are generated by
  `tools/gen_shop_lines.py`.

```sh
./install.sh play        # build and install Ember Play on the iPad
./install.sh all         # Ember Games and Ember Play
make -C play package     # build only: play/packages/com.ember.play_<version>.ipa
```

Its sources are in `Sources/Play/` (the menu is `EGMenuScene.m`, the games are `EGDoctor*` and
`EGShop*`) and its sounds in `play/Resources/Sounds/`. Debugging works as above with the other
bundle id, for example `idevicedebug -- run com.ember.play -EGStartScene EGShopScene`.

- Voice lines live in `tools/voice/play/*.txt`. `tools/gen_voice.sh play` regenerates them all
  into `play/Resources/Sounds` (`tools/gen_voice.sh play/menu` for one group). Groups in
  `tools/voice/` itself still go to `Resources/Sounds`.
- Effects use the same scripts with `EG_SOUNDS_OUT=play/Resources/Sounds`. `gen_sounds.py` also
  takes the names to write: `EG_SOUNDS_OUT=play/Resources/Sounds uv run tools/gen_sounds.py tap whoosh sparkle fanfare`.
  A game's own effects go in a `tools/sounds_<game>.py` like the others.
- Icons: `uv run tools/gen_icons.py play`.

## Adding a game

(For Ember Play, put the files in `Sources/Play/` and use the Play menu and voice groups above.)

1. Create `Sources/Games/EGFooScene.h`, declaring `@interface EGFooScene : EGScene <EGGame>`.
2. In `Sources/Games/EGFooScene.m`, implement:
   - `+menuTileOfSize:`, which draws the menu picture with `EGArt` and caches it under a
     unique key.
   - `+menuVoice`, which returns the name of a `vo_<name>.wav` spoken when the tile is tapped.
   - `-buildScene`, which builds the scene. Call `[self setBackground:...]` with an opaque
     `EGArt backgroundNamed:` texture.
   - `-touchBegan:at:`, which returns YES when something was hit. Taps that return NO get a
     default twinkle. Implement `-touchMoved:at:` and `-touchEnded:at:` for dragging.
   - Optionally `-update:`, using `[self frameDelta:now]`, and `-autoPlayStep` for the soak
     test.
3. Add `[EGFooScene class]` to `+games` in `Sources/Games/EGMenuScene.m`. The menu lays out 4 tiles
   as a 2x2 grid and 5 or 6 tiles as a 3x2 grid.
4. For new spoken lines, add `name|Text` to `tools/voice/<game>.txt`, then run `tools/gen_voice.sh <game>`. For new
   effects, edit `tools/gen_sounds.py`.
5. Run `./install.sh`.

Guidelines: keep the node count small and reuse nodes. Draw every texture once through
`EGArt`. Use the helpers for feedback: `burstAt:`, `bounce:`, `wiggle:`, and `confetti`.
Keep targets large and add no fail states. Use `after:run:` and `say:after:` for delays.
They are scene actions, so they stop when the child leaves the game.
