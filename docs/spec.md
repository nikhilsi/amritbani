# AmritBani: Spec

**Status:** All nine open questions answered by Nikhil on Nov 28. Waiting for his approval, then an independent review  
**Date:** November 28, 2026  
**Repo:** nikhilsi/amritbani · **Site:** amritbani.app · **Tracking:** CenterEye idea #513

---

## 1. What it is

AmritBani is a free Gurbani app for iPhone. You read along while the paath plays. The line being recited lights up.

It is made first for Nikhil's friend, a Sikh who listens to Nitnem every morning while getting ready. A small circle of 10 to 20 testers comes next, all on iPhone. It is a gift: no ads, no accounts, no tracking, no in-app purchases.

It is derived from GitaVani (nikhilsi/gitavani, live on the App Store). GitaVani's reader, themes, settings, audio player and line-timing tools are the starting point. The new parts are the Gurbani data, continuous playback with text that follows the voice, and a library organized the way Sikh scripture is organized.

## 2. How the scripture is organized

The app follows three sources.

- **Sri Guru Granth Sahib Ji.** 1,430 pages (angs), the same layout in every printed copy. An opening section (angs 1 to 13: Japji Sahib, the evening hymns, Kirtan Sohila), 31 raag sections (angs 14 to 1352) and a closing section (angs 1353 to 1430). Hymns are called shabads.
- **The Dasam Granth.** Guru Gobind Singh Ji's writings. Jaap Sahib, Tav-Prasad Savaiye and Chaupai Sahib come from here.
- **The gutka (prayer book).** The daily banis, each one a list of lines drawn from the two books. Some are one continuous piece (Japji Sahib). Others are gathered from across a book (Dukh Bhanjani Sahib: 34 shabads from angs 191 to 825). Rehras Sahib mixes both books.

Because every bani is lines from the books, the app stores the books once. A bani is a list pointing into them. A set is a list of banis.

## 3. What's in the first version

Nikhil's call (Nov 28): the first cut is the full app. There is no cut-down version first.

### 3.1 The library

Four ways in, on the home screen:

- **Sets.** Morning (Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib, Anand Sahib), Evening (Rehras Sahib), Night (Kirtan Sohila), For hard times (Dukh Bhanjani Sahib), For peace (Sukhmani Sahib). The friend checks the list and names before launch.
- **Banis.** Every bani BaniDB lists (104 today), grouped the way gutkas group them.
- **Sri Guru Granth Sahib Ji.** Browse by raag, then by ang. Jump to an ang by number.
- **Dasam Granth.** Browse by composition, then by page.

Also on the home screen: today's Hukamnama from Sri Harmandir Sahib, a Continue banner for whatever was playing last, Search and Favorites.

### 3.2 The reading screen

- Gurmukhi first, large, in a font that renders ੴ and Gurbani spellings correctly.
- Under each line, optional: Roman letters, Hindi letters, and one translation (English, Hindi or Punjabi, with a translator picker where BaniDB has more than one).
- Pause marks (visraam) shown lightly. A setting hides them.
- Font size, the four GitaVani themes (Sattva, Parchment, Dusk, Lotus) and Dynamic Type.
- Pauri and shabad breaks get extra space, as in the Nov 28 trial page.

### 3.3 Play at every level

Whatever you tap Play on is what plays:

- one line or one shabad,
- one bani, start to end,
- a set, every bani back to back,
- a whole book, start to end. Play all on Sri Guru Granth Sahib Ji is a Sehaj Paath you can stretch over weeks.

Play needs a recording. The banis and sets have recordings (4.3). Whole-book audio isn't found yet (open question 7). Until it is, the books are for reading, and Play shows on any shabad or bani inside them that has a recording.

While it plays:

- The line being recited lights up and the page scrolls with it. A Follow switch turns the scrolling off so you can read ahead.
- Tap any line to play from there.
- It keeps playing with the phone locked. The lock screen, Control Center and headphones show the bani's name and can pause, skip back and skip forward.
- A phone call pauses it and it picks up after.

### 3.4 Continue where you stopped

Every set, bani and book remembers its place on its own. The home banner and each item's screen offer "Continue from ..." with the bani and line. The place is saved every few seconds while playing. A crash or a dead battery loses almost nothing.

### 3.5 Speed

0.25x, 0.5x, 0.75x, 1x, 1.25x, 1.5x and 2x (Nikhil's list from Nov 11, plus 0.75x added Nov 28). The voice keeps its natural pitch at every speed. The choice is remembered. The highlight stays in step because it follows the audio clock. The friend and Urmila both asked for this.

### 3.6 Choices: voices, explanations and tradition length

Nikhil (Nov 28): like GitaVani's several translators and commentaries, AmritBani offers several voices and several explanations. Extra ones are a download setting.

- **Voices.** Where more than one reciter is available, you pick the voice: four for most morning banis (4.3), and more than one for Sri Guru Granth Sahib Ji (open question 7). The choice is remembered per bani and per book. Defaults: Bhai Rajinderpal Singh for the daily banis, Master Darshan Singh Ji for the whole books (open questions 5 and 7).
- **Explanations.** Under each line, a translation and optional explanations, each with a picker: English (3 translators on Sri Guru Granth Sahib Ji), Hindi (2), Punjabi (4), and Punjabi word meanings, the way GitaVani shows word-by-word meanings. The preferred one in each language is remembered.
- **Downloads setting.** Every voice can play on demand. Settings lists the voices for each bani and book, with their size, so you can keep any of them on the phone for offline listening. A whole book's audio downloads in one go from there.
- **Tradition length.** Four banis (Rehras, Chaupai, Kirtan Sohila, Aarti) come in different lengths by tradition. One setting picks the length, labelled by tradition. It changes both the text shown and the recording played. The default is the SGPC (Akal Takht) length (Nikhil, Nov 28), as in Sundar Gutka.
- **Finding the choices.** Nikhil (Nov 28): tell people the options exist, without nagging.
  - The choices sit where they matter, not only in Settings. A bani's screen shows its voice and, for the four banis above, a small label such as "SGPC length · Change".
  - The first time someone opens one of those four banis, a one-time note says which length is shown and that their tradition may recite more, with a button to change it. GitaVani shows its Learn note once the same way.
  - One onboarding page introduces voices, translations and lengths. The Help screen explains each.

### 3.7 Learn (chant coach)

Nikhil's call (Nov 28): Learn is in the first version. The friend liked GitaVani's Learn and may use it to teach his children and others.

- The same idea as GitaVani's Learn (gitavani `docs/chant-coach-spec.md`): hear a line, recite it back, and the phone marks each word with one tip. Then all lines together, then from memory.
- Listening stays on the device with Apple's recognizer, as in GitaVani. The Learn button shows on devices that support it (iOS 27 or later in GitaVani).
- Lines and their audio come from the same text and timings as playback (4.1, 4.4).
- It gets its own short spec section before its build step. That includes an iPhone trial: the Nov 28 trial ran on the Mac only.

### 3.8 Carried over from GitaVani

Favorites, sharing a line as a themed image card, first-launch onboarding, a Help screen, and an About screen with credits for BaniDB, Khalis Foundation and every reciter.

## 4. Data

### 4.1 Text: BaniDB

BaniDB (Khalis Foundation) is the only text source. Checked Nov 28 through its public API. It needs no key or sign-in. It holds:

- both books: source G (Sri Guru Granth Sahib Ji, angs 1 to 1430) and source D (Dasam Granth),
- for each line: Gurmukhi, Roman and Hindi transliteration, visraam marks, writer, raag, ang and shabad,
- translations: on Sri Guru Granth Sahib Ji lines, 3 English, 2 Hindi and 4 Punjabi, plus Punjabi word meanings on most lines. On Dasam Granth lines, 1 English on about two thirds of lines, Punjabi on all, no Hindi,
- 104 banis, each as its list of lines. Each line carries flags for the four tradition lengths,
- the daily Hukamnama.

The text is used exactly as BaniDB has it. Nothing is ever hand-edited. Nikhil submitted the BaniDB partner form on Nov 28 and decided not to wait for the reply.

Size, estimated from 16 sample pages:

| Book | Lines | With every field |
|---|---|---|
| Sri Guru Granth Sahib Ji | about 54,000 | about 122 MB |
| Dasam Granth | about 64,000 | about 45 MB |

Both books ship inside the app (Nikhil, Nov 28). Apple's limit is 4 GB uncompressed. The text compressed about 5x in a sample (Sri Guru Granth Sahib Ji 4.7x, Dasam Granth 5.4x), so the App Store download grows by roughly 35 MB. Installed, the text takes about 167 MB. GitaVani's bundled resources are 163 MB today. Every page works offline from the first launch.

### 4.2 The pipeline

Python scripts in `scripts/`, the way GitaVani builds its data:

- `fetch_banidb.py` pulls both books page by page and every bani, under BaniDB's rate limit (about 2,900 page requests in all), into `data/raw/` (not committed).
- `build_app_data.py` writes the app's bundled files: the banis and sets, and each book split by section so the app loads only what is on screen.
- `validate_app_data.py` checks every page is present, line counts match BaniDB, every bani's lines resolve, every set's banis exist, and every timing file matches its bani's lines.

### 4.3 Audio

Khalis Foundation first, Nikhil's lean (Nov 28). Khalis's public audio lists, read Nov 28:

| Bani | Khalis reciters | Line timings |
|---|---|---|
| Japji, Jaap, Tav-Prasad Savaiye, Anand | 4 each | Yes |
| Chaupai | 4 (2 for the short and medium lengths, 2 for the long) | Yes |
| Rehras, Kirtan Sohila | 3 each, split across lengths | Yes |
| Sukhmani | 1 (Bhai Rajinderpal Singh, 87 min) | Yes |
| Dukh Bhanjani | none | |

The reciters are Bhai Jarnail Singh, Bibi Indermohan Kaur, Giani Gurdev Singh and Bhai Rajinderpal Singh. Their timing files key to BaniDB's line numbers.

Gaps:

- Dukh Bhanjani Sahib needs one recording from elsewhere, timed with our own tool (4.4).
- Audio for the whole of each book is not found yet (open question 7). Until it is, the books are for reading. Play shows only where a recording exists (3.3).

We serve our own copies of the recordings from Cloudflare R2 under amritbani.app (Nikhil, Nov 28). The app doesn't depend on anyone else's server. Setting it up is a one-time copy: Khalis's 27 tracks for the nine set banis come to about 400 MB, and the Dukh Bhanjani Sahib recording adds about 20 MB. R2's free tier (10 GB of storage, 10 million reads a month, no charge for data going out) covers this at $0. The download and creating the bucket each get Nikhil's go at that build step.

Recordings are downloaded the first time they play and kept on the phone. A Downloads screen lists what is stored and lets you remove it.

### 4.4 Line timings

- Khalis recordings come with timing files. We use them as they are and check them with the validator.
- Any other recording gets timings from our own tool, proven on Nov 28. Apple's on-device recognizer transcribed Bhai Ranjeet Singh Chandan's 20-minute Japji Sahib (SikhNet) in 49 seconds. 98% of the words matched the text. 383 of 385 lines passed a per-line check: each line is cut out and recognized alone, and it must match its own text better than its neighbours'. The trial scripts are in `scripts/trials/2026-11-28-line-timing/`.
- Second trial, Nov 28, on the whole-book candidates. Prof Sethi, angs 1 to 13 (24 kbps): 513 of 587 lines passed (87%). Master Darshan Singh Ji, Jaap Sahib (128 kbps): 510 of 808 lines passed (63%). 276 of its 298 misses are lines of four words or fewer, about a second long, which the recognizer can't hear well on their own. The pipeline's check groups very short lines with their neighbour before judging them. Hour-long parts such as Master Darshan Singh Ji's are matched in windows, not in one pass.

## 5. How it's built

- **Platform:** iPhone first, iOS 17 or later, SwiftUI with `@Observable` and UserDefaults, as GitaVani. iPad works as a larger iPhone. Android later.
- **No external packages.** SwiftUI, Foundation, AVFoundation, MediaPlayer and UIKit only, as GitaVani.
- **Starting point:** a new Xcode project that copies GitaVani's theme system, settings, share card, onboarding, help and about screens, then adapts them. The code is copied rather than shared. Each app stays simple on its own.
- **Player:** one `PlaybackService` around `AVQueuePlayer`. A play request becomes a queue of tracks (a line range inside one bani, one bani, a set or a book). Background audio mode, Now Playing info and remote commands for the lock screen. `audioTimePitchAlgorithm` keeps the pitch at every speed. Interruptions (calls, Siri) pause and resume.
- **Highlight:** a periodic time observer looks up the current line in the track's timing list (binary search on start times), the same way the trial page does.
- **Places:** one saved place per set, bani and book (track, seconds, line), written every few seconds while playing.
- **Storage:** bundled JSON for the banis, the sets and both books (the books split by section, loaded on demand). Downloaded audio in Caches. The Downloads screen manages it.
- **Network:** only for the Hukamnama and audio. Downloads at run time are fine (Nikhil, Nov 28: the testers are iPhone users with unlimited data). Everything already downloaded works offline.
- **Privacy:** no accounts, no analytics and no tracking in the app. The privacy label says no data collected.

## 6. Build order

Each step becomes a CenterEye task with what done means.

1. **Data pipeline.** Fetch, build and validate (4.2). Done when the validator passes on both books and every bani.
2. **App shell.** Xcode project from GitaVani's pieces: themes, settings, about, onboarding. Done when it runs on the iPhone with the library's four sections showing.
3. **Reader.** Bani screen, set screen, book browsing by raag/composition and ang, scripts and translations. Done when every bani and any ang opens and reads correctly.
4. **One bani end to end.** Japji Sahib plays with the highlight, lock screen controls, Continue and speed, on Nikhil's iPhone. This is the first milestone.
5. **Play at every level.** Sets back to back, Play all on a book, tap a line to play from there.
6. **Voices and tradition lengths.**
7. **The rest of the library.** Search, Favorites, share card, Hukamnama, Downloads screen.
8. **Gaps.** Dukh Bhanjani Sahib recording and its timings.
9. **Learn.** Its spec section and iPhone trial first, then the lesson screens (3.7).
10. **Website.** amritbani.app with a landing page, privacy and support, the way gitavani.app works.
11. **Breaker pass, phone walk, TestFlight.** A separate agent attacks the finished app. Nikhil walks it on his phone. Then it goes to the friend and the testers through TestFlight. The App Store comes on Nikhil's go.

## 7. Testing

- The data validator (4.2) runs on every data build.
- Unit tests for the parts that can go wrong quietly: building a play queue, finding the current line, saving and restoring a place, switching length or voice mid-bani.
- Timing checks on every recording we time ourselves. They use the trial's per-line method.
- A phone walk script in `docs/` for each release: the morning set with the screen locked, a call in the middle, speed changes, Continue after closing the app.

## 8. Open questions

All nine were answered by Nikhil on Nov 28, one at a time. The answers are kept here with their reasons.

1. **A Learn-style chant coach in the first version?** Decided (Nikhil, Nov 28): yes, in the first version (3.7).
2. **Full books: ship inside or download once?** Decided (Nikhil, Nov 28): ship inside the app. It is well within Apple's limits (4.1).
3. **Where audio downloads come from.** Decided (Nikhil, Nov 28): our own copies on Cloudflare R2 under amritbani.app, kept on the phone after the first play (4.3).
4. **Default tradition length.** Decided (Nikhil, Nov 28): SGPC, with the choices easy to find (3.6).
5. **Default voice for the daily banis.** Decided (Nikhil, Nov 28): Bhai Rajinderpal Singh. At SGPC length he is the only Khalis reciter who covers every set bani (Japji, Jaap, Tav-Prasad Savaiye, Chaupai, Anand, Rehras, Kirtan Sohila, Sukhmani), so a set plays in one voice from start to end. The other three are a tap away.
6. **Add 0.75x speed?** Decided (Nikhil, Nov 28): yes (3.5).
7. **Audio for whole books.** Nikhil wants everything to have audio. Complete recordings found Nov 28 (checked at the source):
   - Sri Guru Granth Sahib Ji: Prof Satnam Singh Sethi on SikhNet, 1,430 tracks (one per ang), 71 hours, 24 kbps, about 780 MB. Also Giani Mehnga Singh (143 tracks, 78 hours), Bhai Sarvan Singh (68 tracks, 77 hours) and Giani Jagtar Singh Jachak (one 91-hour santhia track) on SikhNet, and Master Darshan Singh Ji on archive.org (57 parts of about an hour, recorded 2007).
   - Dasam Granth: Master Darshan Singh Ji on archive.org, 58 parts. SikhNet has selections only.
   - Decided (Nikhil, Nov 28): Master Darshan Singh Ji is the main whole-book voice for both books. He is the only reciter found with both, at 128 kbps. His Sri Guru Granth Sahib Ji series is an introduction (part 00) plus parts 01 to 56, numbered with no gaps, about 55.6 hours in all. The parts are not labelled by ang, so the pipeline finds each ang's start with the timing tool (4.4).
   - Listeners can switch to another voice (3.6). Prof Sethi (one track per ang) is the first alternate for Sri Guru Granth Sahib Ji. The other complete recordings can join as voices later.
   - Hosting: both books in Master Darshan Singh Ji's voice come to roughly 6 GB at their current quality, plus about 0.8 GB for Prof Sethi. That still fits R2's free 10 GB.
8. **The Dukh Bhanjani Sahib recording.** Tried Nov 28: Bhai Manjit Singh Bedi on SikhNet (44:19, 40 kbps), the only complete recording found (none on archive.org, none from Khalis). It opens with a spoken Punjabi introduction and is most likely sung. The recognizer heard 1,166 words against 2,136 in the text, 19% of words matched, and 10 of 301 lines passed the check, so it can't drive the highlight. Decided (Nikhil, Nov 28): the first version ships Bedi's recording with the text shown and no highlight. Nikhil asks the friend which recording he plays once a beta build is in his hands. A recited recording replaces Bedi's as the default when one is found, and Bedi's stays as a voice.
9. **Android.** Decided (Nikhil, Nov 28): after the iPhone beta. The data, audio hosting and timing files carry over unchanged.

## 9. Not in the first version

- Android.
- Kirtan with instruments. Katha.
- Accounts, sync between devices, or anything that needs a server of our own beyond hosting files.
