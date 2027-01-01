# Now

**Last Updated:** December 31, 2026

What's active and what governs the next steps. What shipped is in [CHANGELOG.md](CHANGELOG.md).

## Where it stands

- **iPhone and iPad:** 1.1 (build 7) is on the App Store since December 30, 2026: https://apps.apple.com/app/id6840794868.
- **Android:** 1.1.0 is on Google Play since December 30, 2026: https://play.google.com/store/apps/details?id=com.omspark.amritbani.
- **Website:** amritbani.app links both stores.

## Active

Two features a friend asked for on December 31, 2026. The first goes out on iPhone as 1.2 ([what's in it](docs/release-1.2.md)), then on Android (Nikhil's go for both, December 31):

- **Record on any shabad, live kirtan included (#804), first.** The one open question was lighting the lines, since kirtan repeats them. The trial says yes: 99% of the time on the right line in clean recordings and 81 to 84% in a computer-made noisy hall, with the word lit too ([results](scripts/trials/2026-12-31-kirtan-lines/README.md)). Nikhil approved the lighting, every screen and the words the same day. Spec: [docs/record-shabad-spec.md](docs/record-shabad-spec.md). The iPhone version is built on main: 108 logic tests, 28 walk-throughs on iPhone and iPad, the sweeps, tests on a real iPhone with kirtan in the room, and independent reviews with their findings fixed ([answers](docs/reviews/2026-12-31-record-shabad-review.md)). iPhone 1.2 (build 8) was submitted to Apple on December 31 at 6:45 PM PT and goes live by itself when approved. When it does: CHANGELOG, README, spec, the website's home page, this file. Now: Android.
- **A bug in the released iPhone 1.1, fixed on main:** in Add a family voice, Resume after a call starts the recording over, and what was recorded before the call is lost (found on a real iPhone, December 31). 1.1 also deletes a family recording whose save fails, on a full phone. It goes out in iPhone 1.2, with the recordings.
- **A family member's voice for the whole Sri Guru Granth Sahib Ji (#803), after that.** Starts with a short listening test.

Waiting for a release:

- **The next Android version** has two small changes on main that Google Play's 1.1.0 doesn't: the line at the end of a search that stops at 200 results, and every text naming the tablet instead of a phone (the welcome pages, Home, Help, About). The tablet pictures in playstore/ show the old row. No date; they go out with the next Android change that needs a release.

## Settled, so it isn't asked again

- Two family voice edge cases stay as they are in both apps (Nikhil, December 30): a recording the app can hardly follow lights a few lines at the wrong time, and on the iPhone a recording is lost if the app is force-closed or crashes in the middle. The second one is fixed on main since December 31 (#804): it's saved at the next launch.
- No button for the nearest tradition length: the length picker is on the same screen (December 30).
- The translation a tester asked about in November was closed on December 6. The translations come from BaniDB under named translators.

## Testing, before every build

The logic tests, the walk-throughs and sweeps on AB iPhone 17 and AB iPad 13 (and a brand-new Simulator now and then), long titles on AB iPhone SE, a look at every sweep picture at the two largest text sizes, the promise check, and an independent review. Android has its own list. All of it is in [docs/testing/test-plan.md](docs/testing/test-plan.md).

## Decided

- Name and site: AmritBani, amritbani.app. A reader with Play at every level; the line being recited lights up; it remembers where you stopped; speed control.
- All books in: Sri Guru Granth Sahib Ji and the Dasam Granth, with the banis as lists pointing into them. Text from BaniDB only, used exactly as it is. Audio from Khalis Foundation for the daily banis, Master Darshan Singh Ji and Prof Satnam Singh Sethi for the books. Licensing is Nikhil's call.
- iPhone first, iOS 17 for everything. Find by listening, family-voice timing and Learn all use the kirtan model on Core ML. Native SwiftUI on iPhone, native Kotlin and Compose on Android (since Dec 28), with the same features in both.
- Two kinds of text: Gurbani lines in Gurmukhi first; names and menus in English first (spec 3.1). The app language is English, Punjabi or Hindi through iOS's per-app language. Testers' feedback is the check on the translations (Nov 29).
- Testers get one complete build at a time, with one short note, and no date on a drop (Dec 1). Tester feedback that comes in before a release is fixed before it goes out (Dec 5).
- Follow on scrolls the page and lights the line and word; Follow off does neither (Dec 5, #712).
- Downloads use Wi-Fi only, and each daily-bani voice downloads as a whole (Nov 29).
- Website on Cloudflare since Dec 4: files in nikhilsi/websites, folder amritbani, published by hand. Google Analytics on the site only.
- App Store: free, all countries but China mainland, automatic release (Dec 5).
- Bugs and fixes get fixed now, not filed for later, unless Nikhil says to defer one (Dec 5).

## Approvals (Nikhil, Nov 28)

- Commits, pushes and testing in this repo, without stopping to ask.
- The steps Claude can't take alone: downloads for the build, the R2 bucket and uploads, the website deploy and its DNS, and TestFlight uploads.
- Still a check with Nikhil right before it: an App Store submission, and website text. He gave his go for 1.1's submission on December 30. Anything paid needs his go.

## Notes for later steps

- The String Catalog (`Localizable.xcstrings`) holds English, Punjabi and Hindi. Command-line builds don't write new keys into it: `xcodebuild -exportLocalizations` does (it also reformats the file; restore it if no key changed). A new key needs its Punjabi and Hindi before a build goes out. Names from the data are manual keys.
- App text for new screens gets drafted for Nikhil's OK in plain, short words. Text that describes the app (store listing, README, website, tester notes) gets checked against the spec's whole feature list first.
- Before a build goes to testers or the store, check what Nikhil has told testers against what's in the build.
- Every change gets an independent review; findings and answers go in `docs/reviews/`.
- Keep CenterEye tasks, this file, CHANGELOG.md, the README and checkpoints current as work lands.
- `docs/data-notes.md` lists BaniDB and Khalis data issues to report.
- Audio tools on this Mac (not in the app): ffmpeg, the Swift transcriber (`scripts/tools/transcribe.swift`), whisper.cpp (model in `data/raw/tools/`), and yt-dlp (for the kirtan trials).
- Raw data backup: the private repo nikhilsi/amritbani-backup, in Git LFS. Run `python3 -I scripts/archive_raw.py push` after changing data/raw.
- iPhone builds and uploads: scripts/appstore/README.md. Android: docs/android-release.md.
- Store screenshots: `tools/store-screenshots/take.sh` on a Simulator (iPhone at 1206x2622, iPad 13 inch). Clear test leftovers first: launch once with `-ABFavorites ""` (the sweep saves two favorites), and retake Find by listening if the microphone pill shows at the top.

## Tests

- `python3 -m unittest discover -s scripts/tests`: the audio pipeline and the word times (29 tests).
- `python3 -I scripts/word_timings.py` after any change to line timings, then build_app_data.py. The validator fails a recording with lit lines and no word times.
- `python3 scripts/validate_app_data.py` after every data build.
- `python3 -I scripts/check_library.py` after any change to scripts/data/library.json: the Dasam Granth start pages and the groups against BaniDB's text (about a minute).
- `cd ios/AmritBaniTests && swift test`: the app's logic, the bundled data, the timing and search ports against Python, a recording's loudness, and Learn's scorer (108 tests).
- `python3 scripts/check_theme_contrast.py`: text, highlight, pause-mark and button colors in all four themes.
- `cd ios/AmritBani && xcodebuild test -project AmritBani.xcodeproj -scheme AmritBani -destination 'id=<Simulator or iPhone>'`: the UI walk-throughs and sweeps (about 50 minutes on a Simulator). On a phone add `-only-testing:AmritBaniUITests/WalkThroughTests`. See docs/testing/test-plan.md for reading the results.
- `scripts/phone-recording-tests.sh`: recording on a real iPhone, with kirtan from the Mac's speakers. Ask Nikhil first.
