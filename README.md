# AmritBani

A free Gurbani app for iPhone, iPad and Android. No ads, no sign-in, no tracking. The whole app works in English, Punjabi or Hindi.

Read along while the paath plays. The line being recited lights up, word by word.

## What it does

**Read**
- Sri Guru Granth Sahib Ji, the Dasam Granth and over a hundred banis, all in the app. Reading works offline.
- Browse Sri Guru Granth Sahib Ji by raag or ang, and the Dasam Granth by composition.
- Roman or Hindi letters and a translation under each line, from several translators in English, Punjabi and Hindi, or Punjabi word meanings.
- Pause marks (visraam), text size that follows the iPhone's, and four color themes.

**Listen**
- Play a shabad, a bani, the morning Nitnem or a whole book. Sri Guru Granth Sahib Ji's Play all is a Sehaj Paath you can stretch over weeks.
- Several reciters for most daily banis, and two for Sri Guru Granth Sahib Ji.
- Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at each tradition's length (SGPC, Medium, Taksal, Buddha Dal).
- Keeps playing with the phone locked, in the background and in the car. Remembers where you stopped, down to the line. Speed from 0.25x to 2x.
- Follow scrolls the page and lights the line and word; turn it off to read on your own.
- Download any reciter or a whole book to listen offline.

**Find, record and learn**
- Find by listening: hold the phone near kirtan and tap the shabad being sung. A kirtan-trained speech model runs on the phone.
- Search by first letters, Roman letters or English.
- Family voices: record anyone reciting a bani, and it plays as a voice with its lines lit, timed on the phone.
- Record a shabad (from version 1.2): record live kirtan or a recitation of any shabad, and play it back with its lines and words lit as they're sung.
- Learn: hear a line, recite it, and see each word marked, then once from memory.
- Favorites, sharing a line as a picture, and today's Hukamnama from Sri Harmandir Sahib.

## Status

On the [App Store](https://apps.apple.com/app/id6840794868) for iPhone and iPad since December 6, 2026, and on [Google Play](https://play.google.com/store/apps/details?id=com.omspark.amritbani) since December 30. [CHANGELOG.md](CHANGELOG.md) says what shipped in which version, [NOW.md](NOW.md) what's active, and [docs/spec.md](docs/spec.md) is the spec. [CLAUDE.md](CLAUDE.md) is the way in for Claude Code.

## Sources

- Gurbani text, transliterations and translations: [BaniDB](https://www.banidb.com/), from the Khalis Foundation.
- Recitations of the daily banis: the Khalis Foundation's recordings, by Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh.
- Recitations of the whole books: Master Darshan Singh Ji. Also Prof Satnam Singh Sethi for Sri Guru Granth Sahib Ji.
- Dukh Bhanjani Sahib: Bhai Manjit Singh Bedi.

## Setting up on a new Mac

1. Clone this repo.
2. Restore the raw sources: `python3 -I scripts/archive_raw.py pull`. They live in the private repo nikhilsi/amritbani-backup, so this needs access to it, plus `gh` and Git LFS. It leaves out what can be downloaded again: the speech models and the kirtans the tests listen to ([CLAUDE.md](CLAUDE.md) says how to get both). Without access, fetch the text again with `python3 scripts/fetch_banidb.py`. BaniDB's text may have changed since.
3. Build the app's data: `python3 scripts/build_app_data.py`, then check it with `python3 scripts/validate_app_data.py`.
4. Open `ios/AmritBani/AmritBani.xcodeproj` in Xcode and run it. The commands for every kind of test are in [CLAUDE.md](CLAUDE.md), and what they cover is in [docs/testing/test-plan.md](docs/testing/test-plan.md). For Android, open `android/AmritBani` in Android Studio; [docs/android-release.md](docs/android-release.md) says how it's built.

The recordings the app plays are on Cloudflare R2, at audio.amritbani.app. The raw audio is needed only to time or encode the books again. After changing anything in data/raw, run `python3 -I scripts/archive_raw.py push`.

## Related

AmritBani follows [GitaVani](https://gitavani.app), a free Bhagavad Gita app by the same builder.

## License

App code: MIT (see [LICENSE](LICENSE)).
