# Now

**Last Updated:** December 5, 2026

What's active and what governs the next steps. What shipped is in [CHANGELOG.md](CHANGELOG.md).

## Phase: 1.0 pulled from App Review to ship with this round's fixes; deep testing (#714, #710)

- Build 5 was submitted to the App Store on December 5 at about 1:30 PM PT. Nikhil pulled it back at about 3:20 PM ("I think I rushed it"). The listing, screenshots, privacy answers, price and countries stay set in App Store Connect.
- Fixed since build 5 and committed: the search box's sound-wave button (#713), the About screen's privacy text (#715), and the accessibility audit's findings (deeper accents in Sattva, Parchment and Lotus, readable button labels, full-size tap areas, the player at large text sizes). The test build with all of it is on Nikhil's iPhone.
- Build 5 is with the TestFlight testers. Next comes build 6, to testers and the App Store, on Nikhil's go after the testing below.

## Active

**Deep testing (#714).** Nikhil, Dec 5: the testing has been weak. Set it up here, learn from it, then write an iOS testing card the other iPhone apps use; ShirdiVani's full test pass comes next.

1. A test plan, docs/testing/test-plan.md: every feature in the spec and how it's tested (automatically, by Claude exploring, or by Nikhil on the phone). It doubles as the current feature list.
2. AXe installed, and labels (accessibility identifiers) on the app's controls.
3. A UI test target with the first five walk-through tests, on the Simulator.
4. The same tests on Nikhil's iPhone. No typing in device runs until Apple fixes its typing bug.
5. Sweeps: the four themes, Punjabi and Hindi, the largest text sizes, iPad, with Apple's accessibility audit; one script and a short report.
6. The iOS testing card, then ShirdiVani.

Kept alongside: the logic tests, the data validator, the independent code review, and a smaller phone round for what needs a person.

## Waiting

- #676: the translation a tester flagged. Waiting on a screenshot of the line. The Gurbani translations come from BaniDB under named translators.
- Ideas: Android (#675), and Bhai Gurdas Ji's vaaran and Bhai Nand Lal Ji's bani in Find by listening's search (#695).

## Open

- R2 still holds the unused kirtan-v1 model files; deleting them needs Nikhil's OK.
- A tester asked whether the app follows the iPhone's own text size. It does in the Simulator (checked Dec 5); he'll try again.
- Planned before launch and not done: a Gurmukhi reader in the friend's family checking the library's English bani names, groups and Dasam Granth start pages. The family has used the app since November 30.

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
- Builds and uploads: bump CURRENT_PROJECT_VERSION, archive Release, then `xcodebuild -exportArchive` with an app-store-connect, upload ExportOptions plist and `-allowProvisioningUpdates`. Build 5 is the latest.
- Store screenshots: `tools/store-screenshots/take.sh` on a Simulator (iPhone at 1206x2622, iPad 13 inch).

## Tests

- `python3 -m unittest discover -s scripts/tests`: the audio pipeline and the word times (29 tests).
- `python3 -I scripts/word_timings.py` after any change to line timings, then build_app_data.py. The validator fails a recording with lit lines and no word times.
- `python3 scripts/validate_app_data.py` after every data build.
- `cd ios/AmritBaniTests && swift test`: the app's logic, the bundled data, the timing and search ports against Python, and Learn's scorer (74 tests).
- `python3 scripts/check_theme_contrast.py`: text, highlight and pause-mark colors in all four themes.
