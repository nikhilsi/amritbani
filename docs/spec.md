# AmritBani: Spec

**Status:** Approved by Nikhil on Nov 28, with all nine open questions answered. Revised the same day after an independent review. Every finding has a written answer in [reviews/2026-11-28-spec-review.md](reviews/2026-11-28-spec-review.md)  
**Date:** November 28, 2026  
**Repo:** nikhilsi/amritbani · **Site:** amritbani.app · **Tracking:** CenterEye area amritbani, tasks #636 to #647 (one per build step in section 6), idea #513 for history

---

## 1. What it is

AmritBani is a free Gurbani app for iPhone, iPad and Android. You read along while the paath plays. The line being recited lights up.

It is made first for Nikhil's friend, a Sikh who listens to Nitnem every morning while getting ready. Testers came next, through TestFlight from Nov 30, 2026. [CHANGELOG.md](../CHANGELOG.md) says what went out when. It is a gift: no ads, no accounts, no tracking, no in-app purchases.

It is derived from GitaVani (nikhilsi/gitavani, live on the App Store). GitaVani's themes, settings, about, onboarding and help screens are the starting point. Three big parts are new code:

- **The player.** GitaVani plays one bundled verse at a time with AVAudioPlayer. It has no background audio, no lock-screen controls and no speed control.
- **The reader that follows the voice.** GitaVani shows one verse per screen with swipes. AmritBani shows a long page that scrolls with the recitation.
- **The timing pipeline.** GitaVani times verses by their silences. AmritBani needs the recognizer-based tool from the Nov 28 trials (4.4).

## 2. How the scripture is organized

The app follows three sources.

- **Sri Guru Granth Sahib Ji.** 1,430 pages (angs), the same layout in every printed copy. An opening section (angs 1 to 13: Japji Sahib, the evening hymns, Kirtan Sohila), 31 raag sections (angs 14 to 1352) and a closing section (angs 1353 to 1430). Hymns are called shabads.
- **The Dasam Granth.** Guru Gobind Singh Ji's writings. Jaap Sahib, Tav-Prasad Savaiye and Chaupai Sahib come from here.
- **The gutka (prayer book).** The daily banis, each one a list of lines. Some are one continuous piece (Japji Sahib). Others are gathered from across a book (Dukh Bhanjani Sahib: 34 shabads from angs 191 to 825). Rehras Sahib mixes both books. A few lines exist only in a bani, such as titles, headings and most of Ardas.

**One ID per line.** Every book line keeps its BaniDB book verse ID: 1 to 60,403 for Sri Guru Granth Sahib Ji, and 74,212 onward for the Dasam Granth. BaniDB numbers a bani's lines differently. Japji Sahib's first line is ID 12 in the bani and ID 1 on ang 1, with the same text. So the pipeline maps every bani line to its book line (4.2). Lines that exist only in a bani get IDs from a separate range. Favorites, saved places and timings all use these IDs.

## 3. What the app does

Written as the first version's plan in November 2026, and kept up since.

Nikhil's call (Nov 28): the first cut is the full app. There is no cut-down version first.

### 3.1 The library

Two kinds of text, each with its own rule (Nikhil, Nov 28). Gurbani lines show Gurmukhi first, with the chosen letters and translation under each line (3.2). Everything else (names, menus, labels) shows English first, with the Gurmukhi beside or under it where there's room. Not every tester reads Gurmukhi, the friend included (he says most Sikhs do, and his family does). Gurmukhi readers still see the names they know. The home screen's title is "AmritBani", with ਅੰਮ੍ਰਿਤ ਬਾਣੀ as the heading under it; a set row shows its one bani's name or its count of banis ("Morning · 5 banis", after phone round 5); raag rows read "Sri Raag  ਸਿਰੀ ਰਾਗੁ  Angs 14 to 93". English bani names come from a hand-made list in the library file for the banis people use most. BaniDB has only lowercase transliterations ("japujee saahib").

App language (Nikhil, Nov 28): English, Punjabi and Hindi, through the iPhone's own per-app language, with a Language row in Settings that opens it. A note under the row says to add Punjabi or Hindi to the iPhone first, since iOS shows the choice only then (build 4). A phone set to Punjabi or Hindi opens AmritBani in that language. Names follow the app language, menus and bani names alike: in Punjabi, ਜਪੁਜੀ ਸਾਹਿਬ comes first; in Hindi, जपुजी साहिब. BaniDB has every bani name in Gurmukhi and Hindi letters. Raag names come in Gurmukhi and English; in Hindi each raag shows its Gurmukhi heading in Hindi letters, converted letter by letter with BaniDB's own rules (the same conversion gives all 104 of BaniDB's Hindi bani names exactly). All app text is in one String Catalog. The Punjabi and Hindi translations went in on Nov 29, before the wider TestFlight, because the friend's following is largely Punjabi and many aren't at ease in English (Nikhil, Nov 29). Claude drafted them; GPT and Gemini cross-checked the key words. No native reader checks them first: testers tell us what reads wrong. Word choices: Sikh terms in their usual spelling (ਤੁਕ for a line, ਮਰਯਾਦਾ for tradition, ਪਦ ਅਰਥ for word meanings, ਵਿਸਰਾਮ ਚਿੰਨ੍ਹ for pause marks); phone words as people see them on their phones (ਸੈਟਿੰਗਾਂ, ਡਾਊਨਲੋਡ). Reciters and translators are written in each script. Until the reader chooses, the choices under each line follow the app language: the translation is in the app's language, Hindi letters start on in Hindi, and Roman letters start on only in English. A line with no translation in the chosen language shows the English one (BaniDB has no Hindi on the Dasam Granth). Short rows that name a line (Continue, search results, favorites) use the reader's letters: Roman in English, Hindi letters in Hindi, Gurmukhi in Punjabi. This is separate from the translation under each Gurbani line (3.2), which has its own setting.

Four ways in, on the home screen:

- **Sets.** Morning (Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib, Anand Sahib), Evening (Rehras Sahib), Night (Kirtan Sohila), For hard times (Dukh Bhanjani Sahib), For peace (Sukhmani Sahib). Checked against BaniDB's text on Dec 6 ([library check](testing/library-check-2026-12-06.md)).
- **Banis.** Every bani BaniDB lists (104 today), grouped the way gutkas group them. BaniDB has no grouping field, so the groups come from a hand-made library file (4.2).
- **Sri Guru Granth Sahib Ji.** Browse by raag, then by ang. Jump to an ang by number.
- **Dasam Granth.** Browse by composition, then by page. BaniDB labels every Dasam Granth line with the raag "Dasam Granth" and has no composition field, so composition start pages come from the library file. Page 1428 holds about 400 lines appended at the end. It shows as its own section, "Further compositions", listing its three compositions, which BaniDB also has as banis: Ugardanti and the two Sri Bhagauti Astotars (changed Nov 28 after the reader review: most of the page's 15 shabads are three-line ਦੋਹਰਾ, so a list by shabad didn't help).

Also on the home screen:

- **Today's Hukamnama** from Sri Harmandir Sahib. The app fetches only today's shabad IDs from BaniDB and shows the text from the bundle. It keeps the last one with its date and shows that one when a fetch fails or the phone is offline. The date follows Amritsar, so in North America it changes during the evening. The screen says which day it is for.
- **A Continue banner** for whatever was playing last.
- **Search.** Three ways, all offline from an index the pipeline builds: the first letter of each word (the usual way in Gurbani apps), Roman letters, and English words. Since Dec 5 the three choices sit in one rounded box next to the search field, with a sound-wave button for Find by listening.
- **Find by listening** (5), a row of its own under the Hukamnama since Dec 5 (#711).
- **My recordings** ([#804](record-shabad-spec.md), from 1.2), under Find by listening once there is one.
- **Favorites,** with My recordings beside them.

### 3.2 The reading screen

- **Gurmukhi first,** large, in Sant Lipi, a Unicode font made for Gurbani (Shabad OS, SIL Open Font License). It ships inside the app as a resource. The text uses rarer marks such as udaat (U+0A51) and yakash (U+0A75), so the validator lists every character in the data. Step 2 checks they all render.
- **Under each line, optional:** Roman letters, Hindi letters, and one translation (English, Hindi or Punjabi, with a translator picker where BaniDB has more than one).
- **Pause marks (visraam),** shown lightly from one scheme: BaniDB's `sttm`. A setting hides them.
- **The word being recited** lights up inside the lit line while a recording plays (#673, added Dec 1 from a tester's request). It is drawn in the page's color on the margin bar's color, in the Gurmukhi and in the Roman and Hindi letters when they're shown. On the lit line, the Roman and Hindi letters and the word meanings use the primary text color, since the secondary color falls below 4.5:1 on the highlight in three themes. A line without word times (4.4) lights as a whole, as before. "Highlight each word" in Settings turns it off; it's on by default.
- **Font size,** the four GitaVani themes (Sattva, Parchment, Dusk, Lotus) and Dynamic Type. Each theme gains a highlight color, checked for contrast in all four.
- **Pauri and shabad breaks** get extra space, as in the Nov 28 trial page. In a bani, a break goes before a heading, a new shabad or a new BaniDB paragraph (pauri, verse or stanza); on a page, before a new shabad.
- **Accessibility.**
  - The highlighted line also gets a bar in the margin, so it doesn't rely on color alone.
  - Follow scrolling respects Reduce Motion: it jumps instead of gliding.
  - VoiceOver reads each line's Roman letters as its label, since its handling of Gurmukhi is unproven.

### 3.3 Play at every level

Whatever you tap Play on is what plays:

- one line or one shabad,
- one bani, start to end,
- a set, every bani back to back,
- a whole book, start to end. Play all on Sri Guru Granth Sahib Ji is a Sehaj Paath you can stretch over weeks.

The banis and sets play Khalis's recordings (4.3). The whole books play Master Darshan Singh Ji's recordings, and Prof Sethi's are an alternate voice for Sri Guru Granth Sahib Ji (4.3).

While it plays:

- The line being recited lights up and the page scrolls with it. Turning Follow off stops both: the page stays still and nothing lights up, so you can read on your own. Turning it back on goes straight to the line being recited (Nikhil, Dec 5, after a tester expected the highlight to stop too, #712).
- Tap any line to play from there.
- Inside the app, Previous and Next move by line. In a set, they also step to the previous or next bani.
- It keeps playing with the phone locked. The lock screen, Control Center and headphones show the bani's or ang's name. They can play, pause, and skip back or forward 15 seconds.
- A phone call or Siri pauses it. It resumes only when iOS says it should.
- When a set or a book has played to its end, Play starts it again from its beginning. A line, the slider, Previous or Next chosen after the end plays there (Nikhil, Dec 28).

**When timings are missing or weak:**

- *A recording with no timings,* such as Dukh Bhanjani Sahib for now: the text shows, nothing lights up, tap-to-play and Follow are hidden, and Continue resumes by time.
- *A line whose timing failed the check (4.4):* it doesn't light up. The screen keeps the playing shabad in view with a "now playing" marker, then resumes lighting lines at the next line that passed.

### 3.4 Continue where you stopped

Every set, bani and book remembers its place on its own. The home banner and each item's screen offer "Continue from ..." with the bani or ang and the line.

- A place is the track, the seconds into it and the line ID.
- It is saved every few seconds while playing, and also on pause, on an interruption and when the app goes to the background. A crash or a dead battery loses almost nothing.
- After a change of voice or length, the place is restored by line, not by seconds. If that line doesn't exist at the new length, it moves to the next line that does.

### 3.5 Speed

0.25x, 0.5x, 0.75x, 1x, 1.25x, 1.5x and 2x (Nikhil's list from Nov 11, plus 0.75x added Nov 28). The friend and a family member both asked for this.

- The voice keeps its natural pitch at every speed. Every player item gets the `.timeDomain` pitch setting. The `.lowQualityZeroLatency` setting snaps to fixed rates and can't do 0.25x or 0.75x.
- The speed holds after a pause, including Play from the lock screen. That needs AVPlayer's `defaultRate`, since `play()` alone resets the speed to 1x.
- The lock screen's elapsed time stays right because the Now Playing rate is updated on every speed change.
- The choice is remembered. The highlight stays in step because it follows the audio clock.
- 0.25x and 0.75x get checked by ear on the phone. The browser trial says nothing about AVPlayer.

### 3.6 Choices: voices, explanations and tradition length

Nikhil (Nov 28): like GitaVani's several translators and commentaries, AmritBani offers several voices and several explanations. Extra ones are a download setting.

- **Voices.** Where more than one reciter is available, you pick the voice. The choice is remembered per bani and per book. Defaults: Bhai Rajinderpal Singh for the daily banis, Master Darshan Singh Ji for the whole books (open questions 5 and 7). At SGPC length, Japji, Jaap, Tav-Prasad Savaiye, Anand, Chaupai and Kirtan Sohila have more than one voice. Rehras and Sukhmani have only Bhai Rajinderpal Singh (4.3).
- **Family voices** (#667, its own spec: [family-voice-spec.md](family-voice-spec.md)). Every bani's voice choice ends with Add a family voice: a family member's recitation, recorded in the app or chosen from Files, timed on the phone with Find by listening's model, and offered with the other voices at every length.
- **Recording a shabad** (#804, its own spec: [record-shabad-spec.md](record-shabad-spec.md), from 1.2). Record on a Find by listening result, or Record this shabad on a line held on any page. Live kirtan or recitation, timed on the phone with its repeats, played on a screen with only that shabad, the line and word lit. My recordings, beside Favorites, lists these and the family voices.
- **Explanations.** Under each line, a translation and optional explanations, each with a picker: English (3 translators on Sri Guru Granth Sahib Ji), Hindi (2), Punjabi (4), and Punjabi word meanings, the way GitaVani shows word-by-word meanings. The preferred one in each language is remembered. Where two translator keys carry identical text, the build keeps one, so a picker never shows the same words under two names.
- **Downloads setting.** Every voice can play on demand. Settings lists each daily-bani voice (all its banis together) and each book's voices, with their size, so you can keep any of them on the phone for offline listening. Each downloads in one go from there, after a free-space check, over Wi-Fi only. (Nikhil, Nov 29: per voice rather than per bani for now, and Wi-Fi only, since a book is 0.8 to 3.2 GB. iOS counts 5G as Wi-Fi when the phone allows more data on 5G, so downloads run over 5G there; Nikhil kept that as an edge case after phone round 8.)
- **Tradition length.** Four banis (Rehras, Chaupai, Kirtan Sohila, Aarti) come in different lengths by tradition. One setting picks the length, labeled by tradition. It changes both the text shown and the recording played. The default is the SGPC (Akal Takht) length (Nikhil, Nov 28), as in Sundar Gutka.
- **When a voice lacks the chosen length** (table in 4.3):
  - If the chosen voice has no recording at that length, the app plays the first voice that has one. The bani screen says so, for example "Bhai Jarnail Singh at Taksal length".
  - If no voice has that length, the text shows with "No recording at this length". A button for the nearest length was planned and dropped (Dec 30): the length picker is on the same screen.
- **Finding the choices.** Nikhil (Nov 28): tell people the options exist, without nagging.
  - The choices sit where they matter, not only in Settings. A bani's screen shows its voice and, for the four banis above, a small label such as "SGPC length · Change".
  - The first time someone opens one of those four banis, a one-time note says which length is shown and that their tradition may recite more, with a button to change it. GitaVani shows its Learn note once the same way.
  - One onboarding page introduces voices, translations and lengths. The Help screen explains each.

### 3.7 Learn (chant coach)

Nikhil's call (Nov 28): Learn is in the first version. The friend liked GitaVani's Learn and may use it to teach his children and others.

- The same idea as GitaVani's Learn (gitavani `docs/chant-coach-spec.md`): hear a line, recite it back, and the phone marks each word with one tip. Then once from memory. Its own spec section: [learn-spec.md](learn-spec.md), built Dec 1.
- Listening stays on the device. Since Dec 1 it uses the kirtan model Find by listening downloads (Core ML), not Apple's recognizer, so Learn runs on iOS 17 too, and a lesson can play the line in a family voice.
- Lines and their audio come from the same text and timings as playback (4.1, 4.4). Learn is offered only on lines whose timing passed the check.

GitaVani's Learn doesn't carry over as it is. Its own spec section, written before its build step, settles these:

- *The practice unit.* One line. A GitaVani verse is 2 to 4 lines, but a Japji pauri can be 10 or more.
- *The audio.* GitaVani reads a bundled file. AmritBani's recordings are remote, one track per bani, so Learn downloads the track first and keeps it with the other downloads.
- *The scoring.* GitaVani scores Roman letters built from Devanagari, with Sanskrit rules. BaniDB gives every line in Hindi letters, so the same path can take Gurbani. The rules need a review for Gurbani pronunciation. Settled in learn-spec L4: Learn scores BaniDB's Roman letters with the timing's sound keys, since the Hindi letters keep vowel marks that aren't spoken.
- *Word meanings.* BaniDB's Punjabi word meanings are free text ("ਸੋਚੈ = ..."). They need parsing into word parts.
- *The audio session.* Opening Learn stops any playback, since Learn switches the session to recording.
- *An iPhone trial first.* The Nov 28 trials ran on the Mac only.

### 3.8 Carried over from GitaVani

Favorites, sharing a line as a themed image card (with the Roman and Hindi letters that are turned on), first-launch onboarding, a Help screen, and an About screen with credits for BaniDB, Khalis Foundation and every reciter. Support address: support@amritbani.app.

**App icon** (Nikhil, Nov 28): a golden drop of amrit over the early-morning sky, with ripples spreading like a voice. Source `design/icon/amritbani-icon.svg`, rendered to `design/icon/AppIcon-1024.png`. GitaVani's share card has "Bhagavad Gita" and "Chapter x, Verse y" written into it, so the card is rebuilt for a Gurbani line and its source.

## 4. Data

### 4.1 Text: BaniDB

BaniDB (Khalis Foundation) is the only text source. Checked Nov 28 through its public API. It needs no key or sign-in. It holds:

- both books: source G (Sri Guru Granth Sahib Ji, angs 1 to 1430) and source D (Dasam Granth),
- for each line: Gurmukhi, Roman and Hindi transliteration, visraam marks (three schemes; we use `sttm`), writer, raag, ang, shabad, and an `updated` date,
- translations: on Sri Guru Granth Sahib Ji lines, 3 English, 2 Hindi and 4 Punjabi, plus Punjabi word meanings on most lines. On Dasam Granth lines, 1 English on about two thirds of lines, Punjabi on all, no Hindi,
- 104 banis, each as its list of lines, with flags on every line for the four tradition lengths (SGPC, Medium, Taksal, Buddha Dal),
- the daily Hukamnama, as shabad IDs that point at book lines.

The text is used exactly as BaniDB has it. Nothing is ever hand-edited. Nikhil submitted the BaniDB partner form on Nov 28 and decided not to wait for the reply. BaniDB replied on Dec 1: it reviewed the request and approved the use of its public API for this project.

Size:

| Book | Lines | With every field |
|---|---|---|
| Sri Guru Granth Sahib Ji | about 60,400 (verse IDs 1 to 60,403) | about 135 MB |
| Dasam Granth | about 67,700 | about 48 MB |

Both books ship inside the app (Nikhil, Nov 28). Apple's limit is 4 GB uncompressed. The text compressed about 5x in a sample, so the App Store download grows by roughly 40 MB. Installed, the text takes about 185 MB, a little less once duplicate translations are dropped. GitaVani's bundled resources are 163 MB today. Every page works offline from the first launch.

BaniDB is still correcting text. Every line has an `updated` date, and ang 1's is 2026-01-21. So the bundle carries a data version and its fetch date, and the validator compares each new fetch with the last one (4.2).

### 4.2 The pipeline

Python scripts in `scripts/`, the way GitaVani builds its data. Pure Python, no packages beyond the standard library, plus ffmpeg, the Swift transcriber copied from GitaVani, and whisper.cpp as a second recognizer (Homebrew, added Nov 28 with Nikhil's OK, because Apple's recognizer can't follow some of Bhai Rajinderpal Singh's recordings). None of these ship in the app.

**Text:**

- `fetch_banidb.py` pulls both books page by page and every bani, under BaniDB's rate limit (about 2,960 requests in all), into `data/raw/` (not committed).
- `build_app_data.py` writes the app's bundled files:
  - one file per ang and per Dasam Granth page,
  - a line index (line ID to ang or page),
  - each bani as a list of line IDs, with each line's length flags,
  - the search index (first letters, Roman letters, English words),
  - the library (raag and composition sections, bani groups, sets),
  - the data version and fetch date.
  It maps each bani line to its book line by page, text and order, trying Sri Guru Granth Sahib Ji first and then the Dasam Granth. The reviewer tried this on Rehras's 29 lines and Anand's 39 lines on ang 917, and all matched exactly. Lines with no match must be listed in the library file as bani-only lines, or the build stops. It drops duplicate translations.
- `validate_app_data.py` checks that:
  - every page is present and line counts match BaniDB,
  - every bani line resolves to a book line or a declared bani-only line,
  - every set's banis exist,
  - every timing file is valid (4.4),
  - it can list every character in the data, for the font check (3.2).
  On a new fetch, it reports lines added, removed and changed since the last data version. It stops the build when a line that has timings changed.
- `scripts/data/library.json` is hand-made metadata, not text: Dasam Granth composition start pages, bani groups, the sets, and the declared bani-only lines. The no-hand-edits rule covers Gurbani text, and this file holds none.

**Audio:**

- `fetch_khalis.py` reads Khalis's manifests and downloads their tracks and timing files into `data/raw/audio/` (not committed).
- `fetch_book_audio.py` downloads the whole-book parts (Master Darshan Singh Ji from archive.org, checked against its MD5s; Prof Sethi from SikhNet, checked against the sizes the server gives). `prepare_book_audio.py` converts every whole-book file to AAC `.m4a` with Apple's encoder at a constant bitrate, with its index at the front, so seeking lands exactly: 128 kbps stereo for Master Darshan Singh Ji (64 kbps mono at first, changed after phone round 3), and 24 kbps mono at 11 kHz for Prof Sethi, the same as his sources (a 32 kbps copy was 30% bigger for nothing you can hear). It then transcribes them with both recognizers. `align_book_audio.py` finds where each part starts in the book and where each ang starts, and makes line timings (4.4).
- `import_timings.py` turns Khalis's timing files and our own into the app's timing format, keyed by line ID (4.4). Its results are committed in `data/timings/` (each track's timings, `tracks.json` with pass rates and measured lengths, `agreement.json`).
- `calibrate_timing.py` measures our own tool against Khalis's timings and records the pass rule (`data/timings/calibration.json`).
- `upload_audio.py` copies the daily banis' tracks to the R2 bucket, `upload_book_audio.py` the whole books' and `upload_kirtan_model.py` Find by listening's model. `fetch_untimed_audio.py` fetches, converts and uploads the recordings with no timings (Dukh Bhanjani Sahib). Creating the bucket and each upload batch get Nikhil's go.

### 4.3 Audio

**Daily banis: Khalis Foundation.** Khalis's public audio lists, read Nov 28 and re-checked by the reviewer: 27 unique tracks, about 400 MB.

Khalis names its lengths short, medium, long and xlong. Short matches BaniDB's SGPC lines, medium matches Medium, long matches Taksal and xlong matches Buddha Dal. The four banis whose length varies:

Measured from the lines each recording times (step 4, Nov 28), which corrected two of Khalis's labels:

| Bani | SGPC (short) | Medium | Taksal (long) | Buddha Dal (xlong) |
|---|---|---|---|---|
| Rehras | Bhai Rajinderpal Singh | Bibi Indermohan Kaur (Khalis lists it as long, but it recites the Medium lines) | Bhai Jarnail Singh | none |
| Chaupai | Bibi Indermohan Kaur, Bhai Rajinderpal Singh | the same two | Bhai Jarnail Singh, Giani Gurdev Singh | none |
| Kirtan Sohila | Bibi Indermohan Kaur, Bhai Rajinderpal Singh | none (her recording skips the 7 Medium-only lines) | Bhai Jarnail Singh (92% of the Taksal lines; 6 aren't recited) | none |
| Aarti | not in our sets; not checked | | | |

The other set banis have the same text at every length. Japji, Jaap, Tav-Prasad Savaiye and Anand have four voices each. Sukhmani has one (Bhai Rajinderpal Singh, 87 minutes). Dukh Bhanjani has none.

**Dukh Bhanjani Sahib:** Bhai Manjit Singh Bedi (SikhNet), with no timings for now (open question 8).

**Whole books:** Master Darshan Singh Ji on archive.org, recorded 2007. The Sri Guru Granth Sahib Ji parts are about 256 kbps MP3 and the Dasam Granth parts 128 kbps (measured Nov 28 from archive.org's sizes and lengths). Both are stereo that is nearly mono: the difference between the channels is 17 dB below the sound.

- Sri Guru Granth Sahib Ji: an introduction (part 00) plus parts 01 to 56, about 55.6 hours.
- Dasam Granth: an introduction (part 00) plus 57 parts.
- The parts are not labeled by ang. The pipeline finds each part's place in the book (4.4).

Prof Sethi (SikhNet) is the alternate voice for Sri Guru Granth Sahib Ji: 1,430 tracks, one per ang, 71 hours, 24 kbps, about 780 MB.

**Hosting.** We serve our own copies from Cloudflare R2 under amritbani.app (Nikhil, Nov 28), so the app doesn't depend on anyone else's server. The total is about 420 MB for the daily banis plus roughly 7 GB for the whole books, inside R2's free 10 GB of storage. Reads stay inside the free 10 million a month, and data going out is free.

**On the phone:**

- The first Play streams from R2 and downloads the track while it plays. Starting a set downloads the whole set: about 67 MB for the Morning set in the default voice.
- Downloads are kept in Application Support, marked to skip iCloud backup, so iOS doesn't purge them the way it can purge Caches.
- Whole-book downloads use a background download session, so they carry on with the phone locked.
- Offline with the track not downloaded, the app says so plainly and the text stays readable.
- A Downloads screen lists what is stored, with sizes, and lets you remove it.

### 4.4 Line timings

**The app's format.** One list per track. Each entry has a line ID, a start and an end, and on most lit lines the start of each word (word times, below). An entry can repeat when the reciter repeats a line, and the highlight and tap-to-play use the first occurrence. Each entry is marked as passed, or failed and not shown (3.3). Guessed lines are marked as guessed.

**Khalis's timing files.** Each entry's `text` is a position in Khalis's own copy of the full bani. It is not a BaniDB ID.

- The positions line up with today's BaniDB for some files, such as Bhai Rajinderpal Singh's Japji, Chaupai and Kirtan Sohila.
- They don't line up for his Rehras, the default Evening voice. The positions run to 540, while BaniDB's Rehras has 530 lines. From the Savaiya onward, every entry is 33 positions late.
- The files repeat some lines and skip some headings.
- So the import treats positions as positions. It proves each track's mapping by content: our tool aligns every Khalis track (all 27) to the text, and the import uses the alignment wherever the positions disagree. For Rehras, the map comes from our alignment.
- A track fails the import when its pass rate falls below the calibrated bar. Lines that end up with no timing must be headings.

**Step 4 results (Nov 28, revised after the pipeline review).**

- All 27 tracks pass. Of 9,544 entries, 92.7% are proved by their own audio, 6.1% pass with their stretch, 1.1% are borrowed from another voice's proof of the same Khalis copy, and 10 (0.1%) don't light. "Proved" means the words either recognizer heard in the entry's time window match its line at cost 0.45 or less and beat both neighbors. That bar still lets a wrong line through 5 to 12% of the time, which is why stretches and order carry the rest.
- The offset between Khalis's position and BaniDB's line is chosen for the whole track at once, so Jaap Sahib's short, alike lines don't drift. A short detour the path can't afford is repaired afterward: Bhai Jarnail Singh's Rehras, where Khalis skips a position near the Savaiya, had three entries on Anand Sahib lines.
- A stretch entry fails when nothing was heard in it or a neighbor's text matches its audio better.
- Each timing row carries the line's place in the bani, since a bani can hold the same line twice (Anand Sahib, Rehras Sahib, Kirtan Sohila, Sukhmani Sahib).
- Each track's lengths are measured from what it times (the table in 4.3); `tracks.json` lists the lines each offered length misses and any it times outside that length. Bibi Indermohan Kaur's Medium Rehras also recites 4 Taksal-only lines, which don't show at Medium, so the highlight goes dark for about 16 seconds.
- Positions proved in two recordings of the same copy agree everywhere. That's a consistency check, not a proof: Khalis numbers each copy the same way in every voice.

**Our tool, for every other recording.** Apple's on-device recognizer gives word times. A word-level alignment matches them to the text, and a per-line check confirms each line.

- *Calibrate first.* Khalis's timings are ground truth we already have. Run our tool on the 4 Khalis Japji and 4 Khalis Jaap recordings and compare its line starts with Khalis's. The spread of that error sets the pass bar.
  - Done Nov 28 (`data/timings/calibration.json`). Apple's recognizer: median start error 0.22 s on the lines it places, but it hears almost nothing in Bhai Rajinderpal Singh's Jaap. whisper.cpp: median 0.31 s with a long tail (5% of placed lines 9.5 s or more off), but it hears that recording.
  - The rule: a line passes when at least half its words match and its words match the line better than either neighbor at cost 0.45 or less; use Apple's start when it passes, else whisper's. A recognizer that heard under a quarter of a track's words isn't used on it. On the 8 tracks, counting lines the tool couldn't place as failures, 88.1% of lines pass and 95.3% of those start within a second of Khalis's.
- *Fail weak lines.* Any line with fewer than half its words matched fails, whatever the per-line check says.
- *Short lines.* The plan was to check lines of four words or fewer together with the next line when they fail alone. Measured Nov 28 on Khalis's eight Japji and Jaap recordings, the pair check lit 4.8% more lines, but only 77.7% of those started within a second of Khalis's, against 93.7% for the main rule. Not adopted: a dark line is better than a late highlight.
- *Dark lines.* A line that doesn't pass stays dark, with a dark timing entry between its lit neighbors (their gap shared by word count), as in the daily banis. The highlight goes off there, and a tap plays from the next lit line.
- *Which aligner.* A recording of 25 minutes or less whose lines are known exactly (each of Prof Sethi's angs, or a short part once a first pass has found where it ends) uses the whole-recording aligner the rule was calibrated with. Longer parts use 10-minute windows. On five short Khalis recordings treated as stretches of the book, the second pass raised the share within a second on every one (Anand by Bhai Rajinderpal Singh from 90.6% to 95.0%).
- *Order.* Lit lines must start in the order of the text. The longest rising run is kept and the rest stay dark.
- *Hour-long parts.* For each of Master Darshan Singh Ji's parts, the first minute's transcript is searched against the book to find where the part starts. Then the part is aligned in 10-minute windows that overlap by a minute. The alignment keeps one row of numbers at a time, not the whole grid, so an hour of audio fits in memory.
- *Ang starts.* With a part aligned, each ang's first line gives the time at which that ang starts in that part.

**Trial results so far** (scripts and number-only results in `scripts/trials/2026-11-28-line-timing/`):

| Recording | Words matched | Lines passed the per-line check |
|---|---|---|
| Bhai Ranjeet Singh Chandan, Japji Sahib (SikhNet, 320 kbps) | 98% | 383 of 385 |
| Prof Sethi, angs 1 to 13 (24 kbps) | 77% to 95% per ang | 513 of 587 (87%) |
| Master Darshan Singh Ji, Jaap Sahib (128 kbps) | 86% | 510 of 808 (63%); 276 of the 298 misses are lines of four words or fewer |
| Bhai Manjit Singh Bedi, Dukh Bhanjani Sahib (sung) | 19% | 10 of 301 |

The reviewer's cautions on the trial check are taken as design inputs. A start one or two words late can still pass. The check uses the same recognizer as the alignment. Repeated refrains weaken the neighbor test. That is why the bar is calibrated against Khalis's timings and weak lines fail.

**Word times (#673, Dec 1).** `scripts/word_timings.py` adds when each word starts to every lit line it can, in every recording, the books included. It runs after the step that wrote the line timings (`import_timings.py` or `align_book_audio.py`), which write rows without them; the validator fails a recording with lit lines and no word times.

- A row becomes [line ID, start, end, flag, row, then the start of each word after the first]. The first word starts with the line. A build made before this reads the first five values and ignores the rest.
- The words are BaniDB's Roman letters, the ones the line timings were aligned on. A line gets word times only when its Roman words and its spoken Gurmukhi words (those with a letter, split the way the app splits them) are the same in number, so the n-th time belongs to the n-th word on screen. Headings like "ਆਸਾ ਮਹਲਾ ੧" spell the number out in Roman letters and light whole.
- Each recognizer's saved transcript gives the words heard during the line, aligned to its words. A matched word starts where it was heard. A word that wasn't heard, or would start out of order, goes between its neighbors by its length in letters. Words heard at one instant count once.
- Apple's times are used when at least half of words 2 to n were placed from what it heard (word 1 always starts with the line). Else whisper's, by the same bar. Else the line lights whole. This is the line rule's order: Apple's line starts were the closer ones in calibration.
- Every word stays lit at least 0.15 s, since the app's clock ticks every 0.1 s. Crowded words move later, and the last ones move earlier if they'd run past the line's end. A line too short for that lights whole.
- The app lights a word only when the lit entry has as many word times as the line has spoken Gurmukhi words. Timings that don't fit the text light nothing.
- Results (Dec 1, after the review, `data/timings/words.json`): 90.3% of lit lines have word times. That's 83.6% in the daily banis and 90.4% to 91.2% in each book voice. Apple's times are used on 92% of them.
- How accurate the words are isn't known yet. There's no hand-made answer for words. Where both recognizers heard a word, their starts are within 0.25 s only about half the time (50.6%), and the median word lasts 0.42 s. So a lit word can run around half a word early or late. The line rule's own 0.22 s error doesn't carry over: words are much shorter than lines. The check that counts is by ear on the phone, before build 4 goes out. It passed Nikhil's by-ear check in phone round 10 (Dec 1). Answers to the review: [reviews/2026-12-01-word-highlight-review.md](reviews/2026-12-01-word-highlight-review.md).

**Step 7 results (Nov 29).** Done: every ang and every Dasam Granth page has an audio start in every voice, and each recording's pass rate is recorded in `data/timings/books/`. `validate_app_data.py` passes.

| Book and voice | Recordings | Pages with a start | Lines lit | Not in any recording |
|---|---|---|---|---|
| Sri Guru Granth Sahib Ji, Prof Sethi | 1,430 (one per ang) | 1,430 of 1,430 (63 a line early) | 98.4% | none; every line is in exactly one recording |
| Sri Guru Granth Sahib Ji, Master Darshan Singh Ji | 56 | 1,430 of 1,430 (25 a line early) | 59,408 of 60,402 (98.4%) | 1 line |
| Dasam Granth, Master Darshan Singh Ji | 274 | 1,428 of 1,428 (64 a line early) | 65,535 of 67,998 (96.4%) | 98 lines |

- "A line early": the page's first line is dark, so its start is the lit line before it, a little early rather than a guess that might cut the first words.
- Dasam Granth:
  - Asfotak Chhand is left out: its opening matches nowhere in the book (cost 0.56).
  - Ugardanti is placed by its words at the end of the book, out of the order of its file names. It stops 94 lines short of the book's last line (page 1428). Those 94 lines, plus 4 single lines elsewhere, are the 98 in no recording.
  - 6 of the 274 parts light under 80% of their lines (the lowest 70.1%).
- Rules added while aligning the whole books:
  - starts must rise strictly;
  - a part whose start matches nowhere near the last part is searched for across the whole book;
  - a part that runs long is trimmed;
  - a part is left out when its start's match cost is over 0.5 or it lights under 20% of its lines.
- Sound: Master Darshan Singh Ji is AAC at 128 kbps stereo (Nikhil's choice after phone round 3; the 64 kbps mono copies sounded thin and are deleted). The new copies line up with the old to 0 ms, so the timings stand. Prof Sethi stays at 24 kbps mono, as his originals are.
- On Nikhil's iPhone: Ang 100 plays and turns to Ang 101 with the recitation, Prof Sethi plays, and Continue works (round 3). The 128 kbps sound passed (round 5). A Dasam Granth page plays, lights and turns, and its Play all and Continue work (round 7).

## 5. How it's built

- **Platform:** iPhone first, iOS 17 or later, SwiftUI with `@Observable` and UserDefaults, as GitaVani. iPad works as a larger iPhone. Android is native too, in Kotlin and Compose, since Dec 28 ([its spec](android-spec.md)). Native rather than React Native was researched and decided on Nov 28 ([decision record](decisions/2026-11-28-native-vs-react-native.md)).
- **No external packages.** Apple's frameworks only: SwiftUI, Foundation, AVFoundation, MediaPlayer and UIKit, as GitaVani, plus Core ML for Find by listening's model, AudioToolbox for saving recordings, and CoreText, CryptoKit, Network and UniformTypeIdentifiers. The Sant Lipi font ships as a resource, not a package.
- **Starting point:** a new Xcode project that copies GitaVani's theme system, settings, onboarding, help and about screens, then adapts them. The player, the following reader, the share card and the timing pipeline are new (section 1). The code is copied rather than shared. Each app stays simple on its own.
- **Player:**
  - One `PlaybackService` holds the playlist: the tracks for a request (a line range, a bani, a set or a book) and the current index. It is plain Swift, so tests can run it without AVFoundation.
  - The audio engine is an `AVQueuePlayer` holding only the current track and the next one. It is not one long queue: AVQueuePlayer drops items once played and can't step back, and a book can have 1,430 tracks.
  - The background audio mode is switched on (GitaVani doesn't have it). Now Playing shows the bani or ang, and the rate is updated on every speed change. Remote commands: play, pause, back 15 seconds, forward 15 seconds.
  - Pitch and speed as in 3.5. Interruptions pause, and playback resumes only on `.shouldResume`.
- **Highlight:** a periodic time observer looks up the current line in the track's timing list (binary search on start times), the same way the trial pages do. Lines that failed the check are skipped (3.3).
- **Places:** as in 3.4, keyed by line ID.
- **Storage:** the bundled per-ang and per-page files, the line index and the search index. Downloaded audio in Application Support, excluded from backup (4.3). Find by listening's model in Application Support/Models, excluded from backup. Family voices and recordings of shabads in Application Support/Voices, included in iCloud backup, since they can't be downloaded again.
- **Find by listening** (#689): its own spec, [listen-spec.md](listen-spec.md). The microphone hears kirtan nearby, a kirtan-trained model on Core ML and a search over both books offer the likely shabads, and the listener taps one. Nothing leaves the phone.
- **Network:** for the Hukamnama, audio, and Find by listening's one-time model download (128 MB, Wi-Fi). Downloads at run time are fine (Nikhil, Nov 28: the testers are iPhone users with unlimited data). Everything already downloaded works offline.
- **Privacy:** no accounts, no analytics and no tracking in the app. The privacy label says no data collected.

## 6. Build order

Each step becomes a CenterEye task with what done means.

1. **Text pipeline.** Fetch, line-ID mapping, build and validate (4.2). Done when the validator passes on both books and every bani, and a test decodes every bundled file.
2. **App shell.** Xcode project from GitaVani's pieces: themes with the highlight color, settings, about, onboarding, the Sant Lipi font. Done when it runs on Nikhil's iPhone with the library's four sections showing, and a test page shows every character in the data drawn correctly.
3. **Reader.** Bani screen, set screen, book browsing by raag, composition and ang, scripts, translations and pickers. Done when the decode test passes and Nikhil has read a short named list of banis and angs on his phone.
4. **Audio for the daily banis.** `fetch_khalis.py`, calibrating our timing tool against Khalis's timings, the Khalis import with its position mapping, and the R2 bucket and upload (on Nikhil's go). Done when every Khalis track has a mapping with its pass rate recorded, and the tracks play from R2.
5. **One bani end to end.** Japji Sahib in Bhai Rajinderpal Singh's voice on Nikhil's iPhone: the highlight, lock-screen controls, Continue and speed. This is the first milestone.
6. **Play at every level for banis and sets.** Sets back to back, tap a line, Previous and Next, voices and lengths with the fallback rule, downloads.
7. **Audio for the whole books.** Downloading Master Darshan Singh Ji's parts and Prof Sethi's angs (on Nikhil's go), converting, finding part and ang starts, line timings and upload. Done when every ang has an audio start and a recorded pass rate.
8. **Book playback.** Play all on each book, Continue by ang, switching voice.
9. **The rest of the library.** Search, Favorites, share card, Hukamnama, Downloads screen, Dukh Bhanjani Sahib without timings.
10. **Learn.** Its spec section and a trial first, then the lesson screens (3.7). Built Dec 1 after a Mac trial; the iPhone trial ran in phone round 11 (Dec 5).
11. **Website.** amritbani.app with a landing page, privacy and support, the way gitavani.app works.
12. **Breaker pass, phone walk, TestFlight.** A separate agent attacks the finished app. Nikhil walks it on his phone. Then it goes to the friend and the testers through TestFlight (on Nikhil's go). The App Store comes on Nikhil's go.

## 7. Testing

- **The data validator** (4.2) runs on every data build, along with a test that decodes every bundled file and resolves every bani.
- **App logic in plain Swift,** in a test package the way GitaVani tests its scorer, with no AVFoundation:
  - building a playlist and stepping back and forward through it,
  - finding the current line, including repeated entries and failed lines,
  - saving and restoring a place, and restoring by line after a voice or length change,
  - the length filter and the voice fallback rule.
- **Pipeline tests:**
  - the Khalis position-to-line mapping on all 27 tracks,
  - the calibration report (our starts against Khalis's),
  - the bani-to-book line mapping,
  - the duplicate-translation drop.
- **Tests on real phones** for anything that listens, records or plays in the background, and a list of what still needs a person: [the test plan](testing/test-plan.md).

## 8. Open questions

All nine were answered by Nikhil on Nov 28, one at a time. The answers are kept here with their reasons.

1. **A Learn-style chant coach in the first version?** Decided (Nikhil, Nov 28): yes, in the first version (3.7).
2. **Full books: ship inside or download once?** Decided (Nikhil, Nov 28): ship inside the app. It is well within Apple's limits (4.1).
3. **Where audio downloads come from.** Decided (Nikhil, Nov 28): our own copies on Cloudflare R2 under amritbani.app, kept on the phone after the first play (4.3).
4. **Default tradition length.** Decided (Nikhil, Nov 28): SGPC, with the choices easy to find (3.6).
5. **Default voice for the daily banis.** Decided (Nikhil, Nov 28): Bhai Rajinderpal Singh. At SGPC length he is the only Khalis reciter who covers every set bani (Japji, Jaap, Tav-Prasad Savaiye, Chaupai, Anand, Rehras, Kirtan Sohila, Sukhmani), so a set plays in one voice from start to end. The others are a tap away where they exist (3.6).
6. **Add 0.75x speed?** Decided (Nikhil, Nov 28): yes (3.5).
7. **Audio for whole books.** Nikhil wants everything to have audio. Complete recordings found Nov 28 (checked at the source):
   - Sri Guru Granth Sahib Ji: Prof Satnam Singh Sethi on SikhNet, 1,430 tracks (one per ang), 71 hours, 24 kbps, about 780 MB. Also Giani Mehnga Singh (143 tracks, 78 hours), Bhai Sarvan Singh (68 tracks, 77 hours) and Giani Jagtar Singh Jachak (one 91-hour santhia track) on SikhNet, and Master Darshan Singh Ji on archive.org.
   - Dasam Granth: Master Darshan Singh Ji on archive.org. SikhNet has selections only.
   - Decided (Nikhil, Nov 28): Master Darshan Singh Ji is the main whole-book voice for both books. He is the only reciter found with both, at 128 to 256 kbps (4.3). Listeners can switch to another voice. Prof Sethi is the first alternate for Sri Guru Granth Sahib Ji. The other complete recordings can join as voices later.
8. **The Dukh Bhanjani Sahib recording.** Tried Nov 28: Bhai Manjit Singh Bedi on SikhNet (44:19, 40 kbps), the only complete recording found (none on archive.org, none from Khalis). It opens with a spoken Punjabi introduction and is most likely sung. The recognizer heard 1,166 words against 2,136 in the text, 19% of words matched, and 10 of 301 lines passed the check, so it can't drive the highlight. Decided (Nikhil, Nov 28): the first version ships Bedi's recording with the text shown and no highlight (3.3). Nikhil asks the friend which recording he plays once a beta build is in his hands. A recited recording replaces Bedi's as the default when one is found, and Bedi's stays as a voice.
9. **Android.** Decided (Nikhil, Nov 28): after the iPhone beta. Out since Dec 30 ([its spec](android-spec.md)). The data, audio hosting and timing files carried over unchanged.

## 9. Left out on purpose

- Kirtan as a voice in the app, and katha. Kirtan can be found by listening, and recorded (#804).
- Accounts, sync between devices, or anything that needs a server of our own beyond hosting files.
