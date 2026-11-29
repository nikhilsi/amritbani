# Now

**Last Updated:** November 29, 2026

## Phase: building, steps 1 to 9 built; phone testing round by round (rounds 1 to 7 passed)

Nikhil tests on his iPhone one card at a time ([results](docs/phone-tests/results.md)); fixes go in between rounds.

The spec ([docs/spec.md](docs/spec.md)) is approved and was revised after an independent review ([answers](docs/reviews/2026-11-28-spec-review.md)). The build steps (spec section 6) are CenterEye tasks #636 to #647 in the amritbani area. There's no deadline: the app is ready when it's ready (Nikhil, Nov 28).

| Step | What | State |
|---|---|---|
| 1 (#636) | Text pipeline: fetch, line IDs, build, validate | Done Nov 28 |
| 2 (#637) | App shell: themes, settings, onboarding, Sant Lipi | Done Nov 28, checked on Nikhil's iPhone |
| 3 (#638) | Reader: banis, sets, angs, Dasam Granth pages, letters, translations | Done Nov 28, reviewed ([answers](docs/reviews/2026-11-28-reader-review.md)), read on Nikhil's iPhone |
| 4 (#639) | Audio for the daily banis: Khalis fetch, timing calibration, import, R2 upload | Done Nov 28, reviewed ([answers](docs/reviews/2026-11-28-audio-pipeline-review.md)): 27 tracks on R2, 92.7% of lines proved by their own audio |
| 5 (#640) | Japji Sahib end to end: the lit line, lock screen, Continue, speed | Built and reviewed Nov 28 ([answers](docs/reviews/2026-11-28-player-review.md)); passed phone rounds 1 to 3 Nov 29, after fixing the voice choice and the slider |
| 6 (#641) | Play at every level: sets back to back, Previous and Next, voices, downloads | Built and reviewed twice Nov 28 ([answers](docs/reviews/2026-11-28-sets-review.md)); passed phone rounds 1 and 2 Nov 29 |
| 7 (#642) | Audio for the whole books: download, convert, place, time, upload | Done Nov 29: every ang and Dasam Granth page has a start in every voice; 98.4% of lines lit in both Sri Guru Granth Sahib Ji voices, 96.4% in the Dasam Granth (results in spec 4.4). Master Darshan Singh Ji is 128 kbps stereo on R2; the 64 kbps copies are deleted |
| 8 (#643) | Book playback: Play all, Continue by ang, voices, the page turning with the recitation, whole-book downloads | Built and reviewed twice Nov 28 ([answers](docs/reviews/2026-11-28-book-playback-review.md), [downloads](docs/reviews/2026-11-28-downloads-review.md)); Sri Guru Granth Sahib Ji passed round 3, the separate Sehaj Paath place round 4, the Dasam Granth round 7. Whole-book downloads not phone-tested yet |
| 9 (#644) | The rest of the library: search, favorites, share card, Hukamnama, Downloads, Dukh Bhanjani Sahib | Built and reviewed Nov 28 ([answers](docs/reviews/2026-11-29-library-review.md)); passed round 4. Getting around reworked after it: a house, a heart and a gear on every screen, the Options panel, the search bar with its choices above it ([answers](docs/reviews/2026-11-29-navigation-review.md)); rounds 5 to 7 passed |
| 10 (#645) | Learn | Spec section drafted Nov 29 for Nikhil ([docs/learn-spec.md](docs/learn-spec.md)); the iPhone trial comes before any screen |
| 11 (#646) | Website at amritbani.app | Pages drafted Nov 29 in [site/](site/) for Nikhil's OK; hosting, analytics and publisher to decide ([site/README.md](site/README.md)) |
| 12 (#647) | TestFlight | To do |

## Decided (Nov 28)

- Name and site: AmritBani, amritbani.app (registered at Cloudflare).
- A reader like GitaVani with Play at every level. The line being recited lights up. It remembers where you stopped. Speed control.
- All books in: Sri Guru Granth Sahib Ji and the Dasam Granth, with the banis as lists pointing into them.
- The first cut is the full app. iPhone first, iOS 17 minimum with Learn on iOS 27, as in GitaVani. Downloads at run time are fine.
- Text from BaniDB only. Audio from Khalis Foundation first. Licensing is Nikhil's call.
- Two kinds of text: Gurbani lines in Gurmukhi first; names and menus in English first, with the Gurmukhi beside them (spec 3.1).
- App language in English, Punjabi and Hindi through iOS's per-app language. Names follow it. Translations come just before TestFlight, checked by native readers (spec 3.1).
- The spec's nine open questions are answered (spec section 8).
- Nikhil asks the friend about his recordings once a beta is in his hands.
- Downloads (Nov 29): whole downloads use Wi-Fi only, and each daily-bani voice downloads as a whole, not bani by bani, for now.

## Approvals (Nikhil, Nov 28)

- Commits, pushes and testing in this repo, without stopping to ask.
- The steps Claude can't take alone: downloads for the build, the R2 bucket and uploads, the website deploy and its DNS, and the TestFlight upload.
- Still a check with Nikhil right before it: the App Store submission. Anything paid needs his go.

## Notes for later steps

- The String Catalog (`Localizable.xcstrings`) is in the app but empty: command-line builds don't write extracted strings back into it. Fill it from Xcode (or `xcstringstool`) before the Punjabi and Hindi translations.
- App text for new screens gets drafted for Nikhil's OK (CenterEye writing-rules, rule 28). Steps 5 and 6's text and the drafted Help entries are listed in [docs/app-text-for-review.md](docs/app-text-for-review.md).
- Every step gets an independent review before Nikhil tests it; findings and answers go in `docs/reviews/`.
- Keep CenterEye tasks, this file and checkpoints current as each piece of work lands (Nikhil, Nov 28).
- The library file's English names, groups and Dasam Granth start pages get checked by a Gurmukhi reader in the friend's family before launch.
- `docs/data-notes.md` lists BaniDB and Khalis data issues to report.
- Audio tools on this Mac (not in the app): ffmpeg, the Swift transcriber (built from `scripts/tools/transcribe.swift`), and whisper.cpp (`brew install whisper-cpp`, model `ggml-large-v3-turbo.bin` in `data/raw/tools/`). Step 7 uses Apple's recognizer first and whisper where Apple's check fails (`data/timings/calibration.json`).
- Raw data backup (a private R2 archive bucket) is task #648, P3.

## Tests

- `python3 -m unittest discover -s scripts/tests`: the audio pipeline (18 tests), including reruns of the real mapping on the cached transcripts.

- `python3 scripts/validate_app_data.py` after every data build.
- `cd ios/AmritBaniTests && swift test`: the app's models decode every bundled file, every bani resolves at every length, and the reader rules and the launch clean-up's list (51 tests).
- `python3 scripts/check_theme_contrast.py`: text, highlight and pause-mark colors in all four themes.
