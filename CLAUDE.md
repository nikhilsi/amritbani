# AmritBani: start here

For the Claude session that opens this repo cold. Boot CenterEye's `amritbani` area first: its cards hold Nikhil's rules, the accounts and the devices, and they win over this file. Then read [NOW.md](NOW.md), which says what's active.

AmritBani is a free Gurbani reader and listening app for iPhone, iPad and Android. Native SwiftUI (iOS 17 and later) and native Kotlin with Compose (Android 8 and later), with the same features and words in both. No accounts, no tracking, no server of its own beyond files on R2.

## Where each fact lives

One home per fact. Change it there, and link to it from anywhere else.

| What | Where |
|---|---|
| What's active, what's in review, what to do the day a version goes live | [NOW.md](NOW.md) |
| What shipped, newest first | [CHANGELOG.md](CHANGELOG.md) |
| What the app does and why | [docs/spec.md](docs/spec.md) |
| A feature's own spec and its approved words | docs/[listen](docs/listen-spec.md), [family-voice](docs/family-voice-spec.md), [record-shabad](docs/record-shabad-spec.md), [learn](docs/learn-spec.md)-spec.md |
| Where Android differs, and its own words | [docs/android-spec.md](docs/android-spec.md) |
| Every feature and how it's tested, and what still needs a person | [docs/testing/test-plan.md](docs/testing/test-plan.md) |
| Releasing | iPhone: [scripts/appstore/README.md](scripts/appstore/README.md). Android: [docs/android-release.md](docs/android-release.md) |
| What a release holds, in full | docs/release-*.md |
| Findings and their answers | docs/reviews/, one file per review, by date |
| Store texts and pictures | appstore/ and playstore/, metadata and screenshots in each |
| Store texts checked against the code | docs/testing/promise-check-*.md |
| Measurements behind a choice | scripts/trials/, a README in each |
| Mistakes in the source texts to report | [docs/data-notes.md](docs/data-notes.md) |

Dated files (reviews, promise checks, trials, phone-tests, docs/android/, docs/research/) say what was true that day. Don't bring them up to date. Three more are records of November's wording: docs/app-text-for-review.md, docs/app-text-review-*.json and docs/intro-text.md.

The code: `ios/AmritBani` (the app and its UI tests), `ios/AmritBaniTests` (a Swift package for the logic, linked to the app's own files: a new logic file needs a symlink in Sources/AmritBaniCore), `android/AmritBani`, `scripts` (the data and audio pipeline, in Python), `data/timings` (line and word times, in git), `data/raw` and `data/app` (not in git; README says how to get them). The website is in the private repo nikhilsi/websites, folder amritbani, published by hand.

## Commands

Run each from the repo's root: a `cd` in one line isn't meant for the next. A `<folder>` or `<file>` is a full path, outside the repo: the scripts change folders. `adb` is at ~/Library/Android/sdk/platform-tools/adb, not on the PATH.

Logic and data, after every change:

```bash
cd ios/AmritBaniTests && swift test --parallel           # add --filter <Class> while working
cd android/AmritBani && JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew testDebugUnitTest
python3 -m unittest discover -s scripts/tests            # the pipeline
python3 scripts/validate_app_data.py                     # after every data build
python3 scripts/check_theme_contrast.py                  # colors, both apps
python3 -I scripts/check_library.py                      # after changing scripts/data/library.json
```

Data: `python3 scripts/build_app_data.py` builds data/app. After a change to line timings run `python3 -I scripts/word_timings.py` first. After changing data/raw run `python3 -I scripts/archive_raw.py push`: it backs up to the private repo nikhilsi/amritbani-backup, in Git LFS.

Audio tools on this Mac, none of them in the apps: ffmpeg, yt-dlp, whisper.cpp (its model is in data/raw/tools) and a Swift transcriber on Apple's recognizer (scripts/tools/transcribe.swift).

Screens:

```bash
# iPhone: build once, then run on several Simulators at the same time. Give each its own tests or languages.
xcodebuild build-for-testing -project ios/AmritBani/AmritBani.xcodeproj -scheme AmritBani -destination 'generic/platform=iOS Simulator' -derivedDataPath <folder>
TEST_RUNNER_SWEEP_LANGUAGES=pa,hi xcodebuild test-without-building -xctestrun <folder>/Build/Products/*.xctestrun \
  -destination 'id=<Simulator>' -resultBundlePath <file>.xcresult -only-testing:AmritBaniUITests/SweepTests/testSweep
# the walk-throughs: -only-testing:AmritBaniUITests/WalkThroughTests, or one of them with /<test>
xcrun xcresulttool export attachments --path <file>.xcresult --output-path <folder>     # the pictures

# Android: one emulator at a time, port 5576 only
scripts/android-emulator.sh start ab-api37-pixel8a       # ab-api26-pixel2, ab-api37-tablet, ab-api37-16k
scripts/android-test.sh [Class[#test] ...]
scripts/android-sweep.sh <en|pa|hi> <theme> <text size> <folder>
scripts/android-emulator.sh stop
```

TEST_RUNNER_SWEEP_SCREENS ("Home,My recordings") sweeps only those screens after a small change.

On real phones, whenever something that listens, records or plays in the background changes. Ask Nikhil first. Each plays a kirtan from the Mac's speakers, runs its tests on the phone beside it and copies the recordings back:

```bash
scripts/phone-recording-tests.sh <iPhone UDID> <folder> [test ...]
scripts/android-phone-recording-tests.sh <serial> <folder> [test ...]
```

**The test kirtans** are in data/raw/kirtan-youtube, not in git. Without iPmq5zZn4g8.wav (Thir Ghar Baiso, Ang 201) the phone scripts stop, and the walk-throughs that listen are skipped. To get it again:

```bash
yt-dlp -x --audio-format wav --postprocessor-args "-ac 1 -ar 16000" -o 'data/raw/kirtan-youtube/%(id)s.%(ext)s' 'https://www.youtube.com/watch?v=iPmq5zZn4g8'
```

It has to come out as 16 kHz mono, 535 seconds. The other four are listed in scripts/trials/2026-12-01-kirtan/youtube.py.

**The speech model** that finds kirtan, times recordings and listens in Learn is in data/raw/tools, not in git or the backup. The apps download it from audio.amritbani.app: on a Simulator or an emulator, tap Download in Find by listening. The Mac's tests that need it are skipped without data/raw/tools/kirtan-model. The headers of scripts/upload_kirtan_model.py and scripts/trials/2026-12-01-kirtan/coreml_convert.py say where it came from and how it was made.

## Test switches

Debug builds only. A release build ignores every -AB argument and every extra.

iPhone, as launch arguments: `-ABOpen <screen>` (the list is in ContentView.swift: settings, help, about, downloads, recordings, recording:<track>, favorites, hukamnama, line:<id>, bani:<id>, set:<key>, page:<G|D>:<n>, raag:<id> and more), `-ABPlay <seconds>`, `-ABQuery <text>`, `-ABOptions`, `-ABListen`, `-ABListenFile <16 kHz mono wav>` (heard in place of the microphone), `-ABAddVoice`, `-ABLearn`, `-ABRecord`, `-ABAddRecording <file> <line ID> <name>`, `-ABSampleRecordings`, `-ABClearRecordings`, `-ABFailFirstSave`, `-ABHukamnama <date:first-last>` (pins the day), `-ABFavorites <ids>` ("" clears them), `-ABBaseURL <url>`. Any saved setting works too, in a release build as well: `-hasSeenOnboarding YES`, `-selectedTheme dusk`, `-AppleLanguages "(pa)"`. The rest: `grep -rn '"-AB' ios/AmritBani/AmritBani`.

Android, as intent extras (TestLaunch.kt): `adb -s emulator-5576 shell am start -n com.omspark.amritbani.debug/com.omspark.amritbani.MainActivity --es open bani:2 --es theme dusk`. On a new install add `--es onboarding seen`, or `open` closes the app behind the welcome. Also language, size, favorites, hukamnama, query, play, baseUrl, listenFile, failNextSave.

The debug copies are their own apps, "AmritBani (test)", beside the store's: com.nikhilsi.AmritBani.debug and com.omspark.amritbani.debug.

## Rules in this repo

- **It's public.** The friend who asked for the app and the testers are never named, in files or commit messages: "a friend". No device IDs, keys or account details.
- **Gurbani text** comes from BaniDB and is never edited by hand. Licensing is Nikhil's call and never a blocker.
- **New words** on a screen are short and plain, and get Nikhil's OK before they ship, unless he has waived that for the work at hand. Punjabi and Hindi go in with the English.
- **Text that describes the app** (store pages, README, website, tester notes) is checked line by line against the spec's whole feature list, not written from the day's work. Words on the website get Nikhil's OK before they're published.
- **Before a build goes out,** what Nikhil has told testers about it is checked too. Ask him for it.
- **Commits and pushes** need no asking: one change each, saying why. No AI attribution. Neither do tests on Simulators and emulators, downloads for the build, uploads to R2, a TestFlight upload, and publishing the website once its words are approved (Nikhil, November 28).
- **A store submission** gets his go right before it. So does anything paid, and a test on his phones. Only he can upload the Android bundle: it's too big for Claude's browser.
- **Every change** gets one independent review (an Opus agent that reads it cold). Every finding is fixed or answered in docs/reviews/.
- **A bug found is fixed now,** and looked for on the other platform the same day.
- **When work lands,** NOW.md, the spec, the test plan, the CenterEye task and a checkpoint change with it.

## Traps

**Words.** The String Catalog (ios/AmritBani/AmritBani/Localizable.xcstrings) is the one source of words, and Android's build reads it too. A text taken out of it that Android still shows goes into android/AmritBani/strings-android.json. Command-line builds don't write new keys into it. `xcodebuild -exportLocalizations` does, and also touches AmritBani-InfoPlist.xcstrings, which has to be put back.

**Simulators and emulators.** Other sessions on this Mac have their own. AmritBani's are named AB and ab-. Nothing may be left playing. A used Simulator and a fresh one show different screens, so a release is swept on both. Simulator walk-throughs play sound: never run them during a phone recording test.

**What only a real phone shows.** On December 31, 2026, two phones found in one evening what no Simulator or emulator had: a recording started over after a call, a microphone refused for five seconds, a recording 24 dB too soft, and a microphone left on in the background.
- iOS: AVAudioRecorder starts its file over when it's resumed after an interruption. Record with LiveMicrophone, whose file stays open.
- iOS: an interruption posts twice, when it begins and when it ends. Act on the first only.
- iOS: never let go of an AVAudioEngine inside its own configuration-change message. Make a new engine for each take: an old one keeps the microphone's old format, and a tap in the wrong format closes the app.
- Android: a coroutine of a Compose screen doesn't run while the screen is hidden. Act on leaving the app with a LifecycleEventObserver on ON_STOP (`WhenLeft` in Sheet.kt).

**Tests that prove nothing.** One passed because the phone had ignored what it was asked to do. One left the app for too short a time to show the fault. Three scripts went on with the old app after a failed build, until December 31. The test plan lists the tests that check less than their names say. Break the code and see the test fail. Have a test on a phone write down that the thing it tests really happened.

**Play Console.** A store listing counts only after Save on its review step. Publishing overview must list every change before anything is sent.
