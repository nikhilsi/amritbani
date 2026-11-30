# AmritBani

A free Gurbani app for iPhone. No ads, no accounts, no tracking.

Read Sri Guru Granth Sahib Ji, the Dasam Granth and the daily banis while the paath plays. The line being recited is highlighted.

- Tap Play on a shabad, a bani, the whole morning Nitnem or a whole book.
- The app remembers where you stopped. Next time you pick up from there.
- Slow the recitation down or speed it up. The voice keeps its natural pitch.

## Status

The first TestFlight build is out to a small group of testers (November 29, 2026). [NOW.md](NOW.md) has the details, and [docs/spec.md](docs/spec.md) is the spec.

## Sources

- Gurbani text, transliterations and translations: [BaniDB](https://www.banidb.com/), from the Khalis Foundation.
- Recitations of the daily banis: the Khalis Foundation's recordings, by Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh.
- Recitations of the whole books: Master Darshan Singh Ji. Also Prof Satnam Singh Sethi for Sri Guru Granth Sahib Ji.
- Dukh Bhanjani Sahib: Bhai Manjit Singh Bedi.

## Setting up on a new Mac

1. Clone this repo.
2. Restore the raw sources: `python3 -I scripts/archive_raw.py pull`. They live in the private repo nikhilsi/amritbani-backup, so this needs access to it, plus `gh` and Git LFS. Without access, fetch the text again with `python3 scripts/fetch_banidb.py`. BaniDB's text may have changed since.
3. Build the app's data: `python3 scripts/build_app_data.py`, then check it with `python3 scripts/validate_app_data.py`.
4. Open `ios/AmritBani/AmritBani.xcodeproj` in Xcode and run it. The logic tests run with `cd ios/AmritBaniTests && swift test`.

The recordings the app plays are on Cloudflare R2, at audio.amritbani.app. The raw audio is needed only to time or encode the books again. After changing anything in data/raw, run `python3 -I scripts/archive_raw.py push`.

## Related

AmritBani follows [GitaVani](https://gitavani.app), a free Bhagavad Gita app by the same builder.

## License

App code: MIT (see [LICENSE](LICENSE)).
