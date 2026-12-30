# Now

**Last Updated:** December 28, 2026

What's active and what governs the next steps. What shipped is in [CHANGELOG.md](CHANGELOG.md).

## Phase: 1.0 live on the App Store; paused Dec 7 for other priorities

- **Paused on December 7, 2026** while Nikhil focuses elsewhere. Everything is committed and pushed, and the full test pass was green that morning: 8 of 8 on iPhone, 3 of 3 on iPad. To resume, read this file, docs/release-1.1.md and the latest amritbani checkpoint.

- AmritBani 1.0 (build 6) passed App Review and went live on December 6, 2026, at 2:38 PM PT, in 174 countries: https://apps.apple.com/app/id6840794868. Search on the App Store may take a day to find it; the link works now. Nikhil has a text with the link for the friend.
- Build 6 is also in TestFlight for Family Testers and Nikhil's group.

## Active

- **Android (#675), started December 28, 2026.** Kotlin and Compose, Google Play only, com.omspark.amritbani, matching the iPhone app on main with the 1.1 fixes. The plan is docs/android-spec.md (version 2, reviewed); the code is android/AmritBani.
  - Decided (Nikhil, Dec 28): full parity in one release; the speech features on LiteRT, Google's on-device model library; bugs found on the way get fixed in both apps; and, before bed, "continue as far along as possible", for a small app made with love.
  - Built, tested and reviewed: steps 1 to 6, the whole app. How to run the checks is in docs/testing/test-plan.md, Android. The speech model is on R2 (models/kirtan-android-v1, 139.7 MB).
  - Step 7, checks: done on the emulators (Android 8 and 17, a tablet, a 16 KB phone, three languages, double text size, the shrunk release build). The test version is on Nikhil's Pixel 8a since December 30: "good enough".
  - **Live on Google Play since December 30, 2026** (https://play.google.com/store/apps/details?id=com.omspark.amritbani). Version 1.1.0 (1), sent for review at 1:07 PM PT and published within half an hour. Every answer given is in docs/android-release.md. Left: the Google Play link on amritbani.app (Nikhil's OK on the words first).
  - The iPhone bugs found on the way are fixed for 1.1 (docs/release-1.1.md). Left for his words: search stopping at 200 results without saying so, and the nearest-length button that was never built.
  - Left as they are, for both apps (Nikhil, Dec 30: edge cases, not worth the complexity): a recording the app can hardly follow lights a few lines at the wrong time, and on the iPhone a recording is lost if the app is force-closed or crashes in the middle.

- **The next release (1.1):** docs/release-1.1.md lists the fixes made since 1.0. They ship together when Nikhil calls it; nothing goes to the store before then.

- The friend's test pass on build 6 (he has the text, Dec 6). Anything he finds gets fixed right away. As of Dec 7, 6:30 AM PT: 5 installs and 4 sessions of build 6 in TestFlight, no crashes and no feedback.
- App Store search finds the app for "AmritBani" since Dec 7 (7th in the US, 5th in Canada, not yet in India's top 10; behind similarly named apps). Not yet in the top 10 for "Gurbani Paath". New apps usually climb with downloads.

Deep testing (#714) is set up and closed on Dec 6. Before each build: the logic tests, the UI tests and sweeps on the Simulators "AB iPhone 17" and "AB iPad 13" (and a brand-new one now and then), the longest titles on "AB iPhone SE", a look at every sweep screenshot at the two largest sizes, a run on Nikhil's iPhone, the promise check, and an independent review. The details are in docs/testing/test-plan.md. The shared CenterEye card ios-testing carries the lessons to the other iPhone apps. ShirdiVani's own setup is its #719.

## Waiting

- #676: the translation a tester flagged. Waiting on a screenshot of the line. The Gurbani translations come from BaniDB under named translators.
- Idea: Bhai Gurdas Ji's vaaran and Bhai Nand Lal Ji's bani in Find by listening's search (#695).

## Open

- A tester asked whether the app follows the iPhone's own text size. It does (checked in the sweeps at three sizes, Dec 5 and 6), and build 6's text asked him to try it with large text.
- The Gurmukhi reader planned for library.json was replaced on Dec 6 by checks against BaniDB's own text (docs/testing/library-check-2026-12-06.md, scripts/check_library.py): the 17 Dasam Granth start pages, the groups and the sets are right. Bani 67's English name was imprecise and is fixed for 1.1.

## Decided

- Name and site: AmritBani, amritbani.app. A reader with Play at every level; the line being recited lights up; it remembers where you stopped; speed control.
- All books in: Sri Guru Granth Sahib Ji and the Dasam Granth, with the banis as lists pointing into them. Text from BaniDB only, used exactly as it is. Audio from Khalis Foundation for the daily banis, Master Darshan Singh Ji and Prof Satnam Singh Sethi for the books. Licensing is Nikhil's call.
- iPhone first, iOS 17 for everything. Find by listening, family-voice timing and Learn all use the kirtan model on Core ML. Native SwiftUI; Android later (#675).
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
- Still a check with Nikhil right before it: an App Store submission, and website text. Anything paid needs his go.

## Notes for later steps

- The String Catalog (`Localizable.xcstrings`) holds English, Punjabi and Hindi. Command-line builds don't write new keys into it: `xcodebuild -exportLocalizations` does (it also reformats the file; restore it if no key changed). A new key needs its Punjabi and Hindi before a build goes out. Names from the data are manual keys.
- App text for new screens gets drafted for Nikhil's OK in plain, short words. Text that describes the app (store listing, README, website, tester notes) gets checked against the spec's whole feature list first.
- Before a build goes to testers or the store, check what Nikhil has told testers against what's in the build.
- Every change gets an independent review; findings and answers go in `docs/reviews/`.
- Keep CenterEye tasks, this file, CHANGELOG.md, the README and checkpoints current as work lands.
- `docs/data-notes.md` lists BaniDB and Khalis data issues to report.
- Audio tools on this Mac (not in the app): ffmpeg, the Swift transcriber (`scripts/tools/transcribe.swift`), whisper.cpp (model in `data/raw/tools/`), and yt-dlp (for the kirtan trials).
- Raw data backup: the private repo nikhilsi/amritbani-backup, in Git LFS. Run `python3 -I scripts/archive_raw.py push` after changing data/raw.
- Builds and uploads: bump CURRENT_PROJECT_VERSION, archive Release, then `xcodebuild -exportArchive` with an app-store-connect, upload ExportOptions plist and `-allowProvisioningUpdates`. Build 6 is the latest.
- Store screenshots: `tools/store-screenshots/take.sh` on a Simulator (iPhone at 1206x2622, iPad 13 inch). Clear test leftovers first: launch once with `-ABFavorites ""` (the sweep saves two favorites), and retake Find by listening if the microphone pill shows at the top.

## Tests

- `python3 -m unittest discover -s scripts/tests`: the audio pipeline and the word times (29 tests).
- `python3 -I scripts/word_timings.py` after any change to line timings, then build_app_data.py. The validator fails a recording with lit lines and no word times.
- `python3 scripts/validate_app_data.py` after every data build.
- `python3 -I scripts/check_library.py` after any change to scripts/data/library.json: the Dasam Granth start pages and the groups against BaniDB's text (about a minute).
- `cd ios/AmritBaniTests && swift test`: the app's logic, the bundled data, the timing and search ports against Python, and Learn's scorer (74 tests).
- `python3 scripts/check_theme_contrast.py`: text, highlight, pause-mark and button colors in all four themes.
- `cd ios/AmritBani && xcodebuild test -project AmritBani.xcodeproj -scheme AmritBani -destination 'id=<Simulator or iPhone>'`: the UI walk-throughs and sweeps (about 50 minutes on a Simulator; the phone runs the walk-throughs only). See docs/testing/test-plan.md for reading the results.
