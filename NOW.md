# Now

**Last Updated:** December 5, 2026

## Phase: AmritBani 1.0 submitted to the App Store, waiting for Apple (#710)

Nikhil tests on his iPhone one card at a time ([results](docs/phone-tests/results.md)); fixes go in between rounds.

The spec ([docs/spec.md](docs/spec.md)) is approved and was revised after an independent review ([answers](docs/reviews/2026-11-28-spec-review.md)). The build steps (spec section 6) are CenterEye tasks #636 to #647 in the amritbani area. There's no deadline: the app is ready when it's ready (Nikhil, Nov 28).

| Step | What | State |
|---|---|---|
| 1 (#636) | Text pipeline: fetch, line IDs, build, validate | Done Nov 28 |
| 2 (#637) | App shell: themes, settings, onboarding, Sant Lipi | Done Nov 28, checked on Nikhil's iPhone |
| 3 (#638) | Reader: banis, sets, angs, Dasam Granth pages, letters, translations | Done Nov 28, reviewed ([answers](docs/reviews/2026-11-28-reader-review.md)), read on Nikhil's iPhone |
| 4 (#639) | Audio for the daily banis: Khalis fetch, timing calibration, import, R2 upload | Done Nov 28, reviewed ([answers](docs/reviews/2026-11-28-audio-pipeline-review.md)): 27 tracks on R2, 92.7% of lines proved by their own audio |
| 5 (#640) | Japji Sahib end to end: the lit line, lock screen, Continue, speed | Built and reviewed Nov 28 ([answers](docs/reviews/2026-11-28-player-review.md)); passed phone rounds 1 to 3 Nov 29, after fixing the voice choice and the slider |
| 6 (#641) | Play at every level: sets back to back, Previous and Next, voices, downloads | Done Nov 29: reviewed twice ([answers](docs/reviews/2026-11-28-sets-review.md)); passed phone rounds 1, 2, 8 (downloads) and 9 (a length change while playing) |
| 7 (#642) | Audio for the whole books: download, convert, place, time, upload | Done Nov 29: every ang and Dasam Granth page has a start in every voice; 98.4% of lines lit in both Sri Guru Granth Sahib Ji voices, 96.4% in the Dasam Granth (results in spec 4.4). Master Darshan Singh Ji is 128 kbps stereo on R2; the 64 kbps copies are deleted |
| 8 (#643) | Book playback: Play all, Continue by ang, voices, the page turning with the recitation, whole-book downloads | Done Nov 29: reviewed twice ([answers](docs/reviews/2026-11-28-book-playback-review.md), [downloads](docs/reviews/2026-11-28-downloads-review.md)); passed rounds 3, 4 (the Sehaj Paath place), 7 (the Dasam Granth), 8 (a whole-book download) and 9 (Continue after closing the app) |
| 9 (#644) | The rest of the library: search, favorites, share card, Hukamnama, Downloads, Dukh Bhanjani Sahib | Done Nov 29: reviewed ([answers](docs/reviews/2026-11-29-library-review.md)); passed round 4; getting around reworked after it ([answers](docs/reviews/2026-11-29-navigation-review.md)); rounds 5 to 9 passed, including the Hukamnama offline |
| 10 (#645) | Learn | Built Dec 1 for build 4 ([spec](docs/learn-spec.md), [trial](scripts/trials/2026-12-01-learn/README.md), [review](docs/reviews/2026-12-01-learn-review.md)); the iPhone trial is in phone round 11 |
| 11 (#646) | Website at amritbani.app | Done Nov 29: live on GitHub Pages (omsparkllc/amritbani-site) with HTTPS enforced; text approved by Nikhil |
| 12 (#647) | TestFlight | Done Nov 30: build 1.0 (3), with Punjabi and Hindi (#657), passed Beta App Review at 6:36 AM. All four Family Testers were invited that day. At 7:37 AM Nikhil sent the friend the tester message with the public link to share with his network. He also texted it to a few more people that morning ([text](appstore/metadata/tester_public_link_message.txt)). The link takes up to 100 people. Builds 1 and 2 never reached testers. App Store Connect app AmritBani (Apple ID 6840794868, bundle com.nikhilsi.AmritBani) |

## Next (Dec 5)

Build 4 is built and passed phone round 11: every feature, every review answered, every line of text approved by Nikhil. What's left is the release steps.

**Where to pick up:** phone round 11 passed on Dec 5 ([results](docs/phone-tests/results.md)). The website's privacy page for the microphone and family voices went live on Dec 5 (nikhilsi/websites 0595a59, in plain words Nikhil approved). The tester note is approved (appstore/metadata/testflight_what_to_test.txt). Build 1.0 (4) was uploaded on Dec 5 at 11:52 AM and was in testing for Family Testers and the public link by about 12:15 PM (#660 closed). AmritBani 1.0 (build 5) was submitted for App Review on Dec 5, 2026, about 1:30 PM PT, set to release automatically once approved; Apple says up to 48 hours. Build 5 is build 4 plus the friend's two fixes, Follow off stopping the highlight (#712) and Find by listening's row on Home (#711), both reviewed. Listing: appstore/metadata and appstore/screenshots; free in 174 countries (all but China mainland); 4+; Data Not Collected. Next: Apple's answer; then text the friend the App Store link. Build 5 also went to the TestFlight testers on Dec 5 (about 1:45 PM), at Nikhil's call, since he had told the friend a new build was coming.

The friend's first feedback came in on Nov 30. What build 4 holds:

1. Word-by-word highlight (#673): the word being recited lights inside the lit line, in every voice, the books included (90.3% of lit lines have word times). Reviewed ([answers](docs/reviews/2026-12-01-word-highlight-review.md)); passed Nikhil's by-ear check in round 10; text approved. Done.
2. Find by listening (#689, [spec](docs/listen-spec.md)): hold the phone near kirtan and tap the shabad being sung. A kirtan-trained speech model (MIT) on Apple's own Core ML, downloaded once from R2 (128 MB, Wi-Fi, a background session like whole books), with Kirtan Saathi's search (MIT) ported to Swift. Mac trials ([README](scripts/trials/2026-12-01-kirtan/README.md)): the right shabad first in 81% of checks on the public benchmark. Two reviews answered ([answers](docs/reviews/2026-12-01-find-by-listening-review.md)). Passed round 11 on the iPhone, with a real kirtan; the phone stayed cool.
3. Family voices (#667, [spec](docs/family-voice-spec.md)): a family member's paath as a voice. Record with the text on screen or choose a recording; it joins the bani's voices; the phone times it with the kirtan model and the pipeline's own steps ported to Swift; saved before its timing, in iCloud backup; Share, and Send to Nikhil in test builds. Timed in the Simulator: Japji Sahib 336 lines lit, median 0.20 s from Khalis's hand-made starts. Reviewed ([answers](docs/reviews/2026-12-01-family-voices-review.md)). Passed round 11: recorded from a speaker, timed on the iPhone in 1.7 s for 36 s of paath, shared. No sample is coming from the family.
4. Learn (#645, [spec](docs/learn-spec.md)): hear a line in the chosen voice (a family voice too), recite it, see each word marked Right, Slipped or Not checked, then once from memory; progress remembered. Listens with the kirtan model, so iOS 17 too. Mac trial ([README](scripts/trials/2026-12-01-learn/README.md)): 90% of correct words Right, 88% of wrong and 97% of skipped words caught. Reviewed ([answers](docs/reviews/2026-12-01-learn-review.md)). Passed round 11 (one take, no false Slipped); the 0.45 bar stays.
5. The Language row hint, always shown under the Language row (the app can't tell when it's needed).
6. The search choices in one box (Dec 5, from Nikhil at the start of round 11): First letters, Roman, English, the microphone and the example line sat on the page's color above the bottom search field and read as page content. They now sit in one rounded box in the search field's own glass (a frosted material on iOS 17 and 18). Apple has no native spot for search choices beside the bottom field. Committed 56b57d5; the independent review found no must-fix, and its answers are in ec71a63 ([answers](docs/reviews/2026-12-05-search-box-review.md)). On Nikhil's iPhone in the test build since Dec 5, 11:20 AM.

After the phone round, for build 4 (#660): fix what it finds; the website's privacy page for the microphone and family recordings (draft in a comment on #660) for Nikhil's OK; the tester note for his OK; then the TestFlight upload (pre-approved) and Apple's beta review. One drop, no date (Nikhil, Dec 1: respect testers' time).

Also open:

- The translation a tester flagged (#676). Nikhil texted the friend on Dec 1 asking for a screenshot of the line; waiting. The Gurbani translations come from BaniDB under named translators; only the app's menus and labels were drafted by AI.
- Ideas: Android (#675, after the iPhone beta as decided Nov 28); Bhai Gurdas Ji's vaaran and Bhai Nand Lal Ji's bani in Find by listening's search (#695).
- R2 still holds the unused kirtan-v1 model files; deleting them needs Nikhil's OK.

BaniDB approved the use of its public API for this project on Dec 1 (spec 4.1).

## Decided (Nov 28)

- Name and site: AmritBani, amritbani.app (registered at Cloudflare).
- A reader like GitaVani with Play at every level. The line being recited lights up. It remembers where you stopped. Speed control.
- All books in: Sri Guru Granth Sahib Ji and the Dasam Granth, with the banis as lists pointing into them.
- The first cut is the full app. iPhone first, iOS 17 minimum with Learn on iOS 27, as in GitaVani. Downloads at run time are fine.
- Text from BaniDB only. Audio from Khalis Foundation first. Licensing is Nikhil's call.
- Two kinds of text: Gurbani lines in Gurmukhi first; names and menus in English first, with the Gurmukhi beside them (spec 3.1).
- App language in English, Punjabi and Hindi through iOS's per-app language. Names follow it (spec 3.1). The translations went in on Nov 29 (#657), moved up from P4 because the friend's following is largely Punjabi. No native reader checks them first: the testers' feedback is the check (Nikhil, Nov 29).
- The spec's nine open questions are answered (spec section 8).
- Nikhil asks the friend about his recordings once a beta is in his hands.
- Website (Nov 29; on Cloudflare since Dec 4, files in nikhilsi/websites folder amritbani, published by hand; the old repo omsparkllc/amritbani-site is archived), DNS in the OmSpark Cloudflare account, Google Analytics property amritbani.app, OmSpark LLC as publisher.
- TestFlight (Nov 29): builds 1 and 2 are English only; build 3 adds Punjabi and Hindi (#657). Build 2 came out of beta review unreviewed and build 3 went in instead, so the family testers and the public link start with Punjabi and Hindi. Learn comes after TestFlight. Testers: the friend and his family first, by email invite. More people join through the public link.
- Downloads (Nov 29): whole downloads use Wi-Fi only, and each daily-bani voice downloads as a whole, not bani by bani, for now.

## Approvals (Nikhil, Nov 28)

- Commits, pushes and testing in this repo, without stopping to ask.
- The steps Claude can't take alone: downloads for the build, the R2 bucket and uploads, the website deploy and its DNS, and the TestFlight upload.
- Still a check with Nikhil right before it: the App Store submission. Anything paid needs his go.

## Notes for later steps

- The String Catalog (`Localizable.xcstrings`) holds English, Punjabi and Hindi. Command-line builds don't write new keys into it: `xcodebuild -exportLocalizations` does. A new key needs its Punjabi and Hindi before a build goes out. Names from the data (sets, groups, reciters, translators, Dasam Granth compositions, raags) are manual keys.
- App text for new screens gets drafted for Nikhil's OK (CenterEye writing-rules, rule 28). Steps 5 and 6's text and the drafted Help entries are listed in [docs/app-text-for-review.md](docs/app-text-for-review.md).
- Every step gets an independent review before Nikhil tests it; findings and answers go in `docs/reviews/`.
- Keep CenterEye tasks, this file and checkpoints current as each piece of work lands (Nikhil, Nov 28).
- The library file's English names, groups and Dasam Granth start pages get checked by a Gurmukhi reader in the friend's family before launch.
- `docs/data-notes.md` lists BaniDB and Khalis data issues to report.
- Audio tools on this Mac (not in the app): ffmpeg, the Swift transcriber (built from `scripts/tools/transcribe.swift`), and whisper.cpp (`brew install whisper-cpp`, model `ggml-large-v3-turbo.bin` in `data/raw/tools/`). Step 7 uses Apple's recognizer first and whisper where Apple's check fails (`data/timings/calibration.json`).
- Raw data backup (done Nov 29, #648): the private repo nikhilsi/amritbani-backup holds the BaniDB snapshot, the original recordings and the transcripts, with audio in Git LFS. Run `python3 -I scripts/archive_raw.py push` after changing data/raw. The account's Git LFS budget is $5 a month.

## Tests

- `python3 -m unittest discover -s scripts/tests`: the audio pipeline and the word times (29 tests), including reruns of the real mapping on the cached transcripts.

- `python3 -I scripts/word_timings.py` after any change to line timings (import_timings.py or align_book_audio.py), then build_app_data.py. The validator fails a recording with lit lines and no word times.
- `python3 scripts/validate_app_data.py` after every data build.
- `cd ios/AmritBaniTests && swift test`: the app's models decode every bundled file, every bani resolves at every length, the reader rules (including the English fallback for a missing translation), the launch clean-up's list, and every bundled word time against its line in Swift's own word split (59 tests).
- `python3 scripts/check_theme_contrast.py`: text, highlight and pause-mark colors in all four themes.
