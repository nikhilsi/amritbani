# Changelog

What shipped, newest first. [NOW.md](NOW.md) holds what's active.

## iPhone 1.1

Live on the App Store since December 30, 2026, 9:27 PM PT: https://apps.apple.com/app/id6840794868. Build 7, submitted at 3:06 PM PT the same day, released automatically on approval. About 30 fixes, most of them found by reading the iPhone code while building the Android app. The full list: [docs/release-1.1.md](docs/release-1.1.md). The ones people will notice:

- Play starts from the ang you're on, and a finished set or book starts over.
- The Sehaj Paath keeps its place when you tap a line somewhere else.
- Downloads shows progress while files arrive, and says how many recordings didn't download.
- Searching in English finds words with an apostrophe, and a list that stops at 200 lines says so.
- A shared line shows in full, with Hindi letters when they're on. Lines of today's Hukamnama can be saved and shared.
- Long bani names are no longer cut off at the top.
- On iPad, Go to an ang opens with one tap, and every text says iPad.

Checked by 94 logic tests, 23 walk-throughs on iPhone and iPad, sweeps in three languages, three text sizes and four themes, a [promise check](docs/testing/promise-check-2026-12-30.md) and an [independent review](docs/reviews/2026-12-30-iphone-1.1-review.md).

## Android 1.1.0

Live on Google Play since December 30, 2026: https://play.google.com/store/apps/details?id=com.omspark.amritbani. The first Android release, free, in 178 countries. It does what the iPhone app does, with the iPhone's 1.1 fixes already in: both books and 104 banis, every reciter, Find by listening, family voices and Learn, in English, Punjabi and Hindi, for Android 8 and later. The speech features need a phone with 3 GB of memory. Plan and decisions: [docs/android-spec.md](docs/android-spec.md). Reviews: docs/reviews/2026-12-28-android-*.md.

## 1.0

Live on the App Store since December 6, 2026, 2:38 PM PT: https://apps.apple.com/app/id6840794868. Submitted with build 6 at about 10:11 AM PT the same day, released automatically on approval. Build 5 went in on December 5 and was pulled back that afternoon to ship with the fixes below. Free in 174 countries (all but China mainland), rated 4+, Data Not Collected. The listing is in [appstore/metadata](appstore/metadata) and [appstore/screenshots](appstore/screenshots) (retaken December 6).

### Build 6 (December 6, 2026): App Store, and TestFlight testers

The first deep test pass (#714) and what it found, all fixed ([test plan](docs/testing/test-plan.md), [reviews](docs/reviews/2026-12-05-sweep-fixes-review.md)):

- Colors easier to read: deeper accents in Sattva, Parchment and Lotus; darker headings and notes; button labels that stay readable and keep their dimmed look when switched off.
- Bigger tap areas: the player's controls, About's links, Settings' Translation choice, Downloads' buttons, onboarding's Skip.
- Large text: screen titles shrink to fit instead of being cut off; Downloads stacks its buttons under the words; About's name grows; the player and Follow fit at every size.
- The search box's sound-wave button for Find by listening (#713), and Help's matching icon.
- With search open, leaving Home and coming back no longer turns search back on.
- About's privacy text names family voices and the model download (#715); the share card's app name is easier to read.

Checked by six UI walk-throughs, sweeps of fifteen screens in three languages, three text sizes and four themes on iPhone and iPad, a run on Nikhil's iPhone, and independent reviews.

### Build 5 (December 5, 2026): App Store, and TestFlight testers

Two things a tester raised on build 4, fixed before the submission:

- Follow off now stops the highlight too, not only the page moving. Turning Follow back on goes straight to the line being recited (#712, [review](docs/reviews/2026-12-05-follow-and-home-row-review.md)).
- Find by listening has its own row on the home screen, with a sound-wave icon and "Hold your phone near kirtan" (#711).

### Build 4 (December 5, 2026): TestFlight

Everything the friend asked for after build 3, in one drop:

- The word being recited lights up inside the lit line, in every voice and the books (#673, [review](docs/reviews/2026-12-01-word-highlight-review.md)).
- Find by listening: hold the phone near kirtan and tap the shabad being sung. A kirtan-trained speech model on Apple's Core ML, downloaded once (128 MB), with Kirtan Saathi's search ported to Swift (#689, [spec](docs/listen-spec.md), [review](docs/reviews/2026-12-01-find-by-listening-review.md)).
- Family voices: record anyone reciting a bani, or choose a recording, and it plays as a voice with its lines lit, timed on the phone (#667, [spec](docs/family-voice-spec.md), [review](docs/reviews/2026-12-01-family-voices-review.md)).
- Learn: hear a line, recite it, see each word marked, then once from memory; progress remembered (#645, [spec](docs/learn-spec.md), [review](docs/reviews/2026-12-01-learn-review.md)).
- A hint under Settings' Language row on adding Punjabi or Hindi to the iPhone first.
- The search choices sit in one rounded box in the search field's glass ([review](docs/reviews/2026-12-05-search-box-review.md)).

Phone round 11 passed on Nikhil's iPhone ([results](docs/phone-tests/results.md)). The website's privacy page was updated for the microphone and family voices the same day.

### Build 3 (November 30, 2026): the first build testers got

The app in English, Punjabi and Hindi through the iPhone's per-app language (#657, [review](docs/reviews/2026-11-29-language-review.md)). Passed Beta App Review on November 30, 6:36 AM. The friend's family were invited by email, and a public link (up to 100 people) went out the same morning.

### Builds 1 and 2 (November 29, 2026)

English only. They never reached testers: build 2 was taken out of beta review so build 3 could go in with Punjabi and Hindi.

### The first version (November 28 to 29, 2026)

Built in the twelve steps of [spec section 6](docs/spec.md), each a CenterEye task (#636 to #647), each independently reviewed ([docs/reviews](docs/reviews)) and checked on Nikhil's iPhone in phone rounds 1 to 9 ([results](docs/phone-tests/results.md)).

| Step | What |
|---|---|
| 1 (#636) | Text pipeline: BaniDB fetch, line IDs, build, validator |
| 2 (#637) | App shell: themes, settings, onboarding, the Sant Lipi font |
| 3 (#638) | Reader: banis, sets, angs, Dasam Granth pages, letters, translations |
| 4 (#639) | Audio for the daily banis: 27 Khalis tracks on R2, 92.7% of lines proved by their own audio |
| 5 (#640) | Japji Sahib end to end: the lit line, the lock screen, Continue, speed |
| 6 (#641) | Play at every level: sets back to back, Previous and Next, voices, downloads |
| 7 (#642) | Audio for the whole books: every ang and Dasam Granth page timed in every voice (98.4% of lines lit in Sri Guru Granth Sahib Ji, 96.4% in the Dasam Granth) |
| 8 (#643) | Book playback: Play all, Continue by ang, the page turning with the recitation, whole-book downloads |
| 9 (#644) | Search, favorites, the share card, the Hukamnama, Downloads, Dukh Bhanjani Sahib |
| 10 (#645) | Learn (built December 1, shipped in build 4) |
| 11 (#646) | The website at amritbani.app (on Cloudflare since December 4) |
| 12 (#647) | TestFlight |
