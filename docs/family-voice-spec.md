# Family voices: AmritBani's spec section

**Status:** The plan was agreed by Nikhil on Dec 1, 2026 ("more evolved than i had imagined. but good yes"), and the screen's words below the same day ("yes good for now"). Built Dec 1. Task #667. It shipped to testers in build 4 (#660) on Dec 5, with word-by-word, Find by listening and Learn, in one drop, and is in 1.0 (build 6), on the App Store since Dec 6, and in the Android app since Dec 30.

**Why:** a friend asked to record his mother's paath and have her be the voice in the app: "It would be a great way to pass generations down with prayers." With Learn (#645), a child can then learn a line in a grandparent's voice and practice it.

## What the listener sees

1. **In a bani's voice choice** (the voice name in the player, and in the reading options), a new last entry: **Add a family voice**. It's there for every bani, not for the whole books.
2. **Who's reciting:** pick a family voice already added, or type a new name ("Mataji"). One person is one voice across all their banis.
3. **Record or choose a recording:**
   - **Record now** shows the bani's text, with Start, Pause and Finish, so the reciter can read from the screen.
   - **Choose a recording** opens Files, for a recording made earlier: a voice memo saved to Files, or an audio file.
4. **Getting the lines ready:** the phone works out when each line starts, in about a minute, the words too where it can. The first time, this needs the same one-time 128 MB download as Find by listening.
5. **Ready:** the new voice is chosen and plays like any other: the line lights up, the words too, with the lock screen, Continue, speed and sets. It says how many lines will light. Lines it couldn't follow stay dark, and the whole recording still plays.
*(From #804 on, the iPhone's list is My recordings, beside Favorites, with Rename too, and Settings has no row for it: [record-shabad-spec.md](record-shabad-spec.md). iPhone 1.1 and Android have the list below.)*
6. **Settings, Family voices** lists every recording with its voice and bani. Each has:
   - **Share:** sends the recording through WhatsApp, text or email, for family.
   - **Send to Nikhil:** in TestFlight builds only. It sends the recording with a short note (the bani, how many lines lit, the app version) through the same share sheet, so Nikhil can see how the timing went. Nothing is sent without the listener sending it.
   - **Remove**, after asking.

## Proposed decisions

| # | Decision | Why |
|---|---|---|
| F1 | **Timing on the phone with the kirtan model** (Find by listening's), and the pipeline's own steps, ported to Swift (`PaathTiming`, checked against the Python): the calibrated pass rule, the longest run of rising starts, and the entries that time dark lines between lit ones. The lines are placed three ways, and the one that lights the most lines is kept: the windowed aligner on every line; the whole-recording aligner on the lines up to the last one the windowed pass lit; the whole-recording aligner on every line (each skipped beyond about 40 minutes, for memory). | Trial part 5: the kirtan model times recited paath about as well as Apple's recognizer, and runs on iOS 17. Apple's recognizer needs iOS 27. The three tries come from the review: lines the reciter never said wreck the whole-recording aligner, and the windowed one loses lines on long recordings. On the eight Khalis recordings, the three tries light as many lines as the pipeline's rule or more (26 minutes of Jaap Sahib: 493 against 314; with 40 unsaid lines in the middle, 416 against 218). |
| F2 | **Aligned against every line of the bani**, all lengths. A family voice is offered at every length. Lines the reciter didn't say never light. | We can't know which tradition's length a family recites. The aligner skips lines that weren't said. |
| F3 | **Several family voices, any number.** Each person is one voice. A second recording of the same bani by the same person replaces the first, after asking. | One voice name per person keeps the voice choice clear. Two recordings of one bani by one person would show twice under one name. Since #804 that can still happen after a rename. One cut off by iOS closing the app is saved at the next launch with the date added to its name. |
| F4 | **Recordings stay on the phone, in iCloud backup**, unlike downloads. Saved as AAC, mono, 64 kbps: about 30 MB an hour. Kept in Application Support/Voices, apart from the downloaded recordings, so the launch clean-up never touches them. A recording is saved the moment it's finished or chosen, before its timing; until it's timed it plays without the lit line, and its timing is tried again at the next launch. Numbers are never reused. Since December 31 (#804) it's recorded with the same recorder as kirtan, which goes on in the same file after a call. In 1.1, Resume after a call starts the recording over, and what came before it is lost. | They can't be downloaded again, so nothing may lose one. |
| F5 | **What can be imported:** whatever iOS's own audio engine opens: m4a (Voice Memos), mp3, wav, aac, caf. WhatsApp's voice notes are Ogg Opus files, which iOS can't open without an outside library, so they aren't offered. A recording played into Voice Memos, or sent as an audio file, works. | The app stays free of outside packages. |
| F6 | **Send to Nikhil shows only in TestFlight builds.** | It's for the beta. The App Store version has Share. |
| F7 | **Playback is the catalog's:** a family recording is one more track in the one list the voice choice, sets and Continue read; timing and file come from Voices instead of the bundle and R2; downloads skip it. Its numbers start at 900001, after every catalog number, so it never becomes another bani's default voice. | One player, one set of rules. The code map found five seams, and these use them. |
| F8 | **Learn uses family voices:** a lesson can play the line in a family voice. | Nikhil, Dec 1: "listen and learn in grandma's voice and then practice. love that." |

## Checked so far

- The Swift port gives what the Python gives (PaathTimingTests): sound keys, line places from both aligners, pass marks, word starts, and the whole recipe of F1, row for row, on Japji Sahib with 20 unsaid lines in the middle.
- End to end in AmritBani's own Simulator, an optimized build, after the review's fixes (Dec 1): Khalis recordings brought in as family voices and timed on the phone, against Khalis's hand-made starts:

| Recording | Lines lit | Word by word | Median start error | Within 1 s | Time taken |
|---|---|---|---|---|---|
| Japji Sahib, Bhai Jarnail Singh, 16 min | 336 of 385 | 312 | 0.20 s | 93% | 76 s |
| Rehras Sahib, 22 min, a bani whose length varies | 334 of 530 rows (442 at the length recited) | 310 | 0.29 s | 91% | 104 s |
| Kirtan Sohila, 5 min, a bani whose length varies | 63 of 146 rows (87 at the length recited) | 54 | 0.52 s | 86% | 27 s |

The first version played back as the voice "Test" with the line and word lit.

On Nikhil's iPhone in phone round 11 (Dec 5): 36 seconds of Japji Sahib recorded from a laptop's speaker, timed in 1.7 s with 9 lines lit, played back with the lines lit, and sent with Share and Send to Nikhil.

## The screen's words (approved Dec 1)

The Settings row, the screen's title and footer, and Remove are iPhone 1.1's and Android's. On the iPhone, #804 replaces them with My recordings and [its own words](record-shabad-spec.md).

Added after the review and approved by Nikhil the same day ("yes ok"): the Settings row's second line, "Recordings your family made", and, when closing mid-recording, "Delete this recording?" with Delete and Keep recording. The microphone-denied message and "This couldn't start. Try again." are Find by listening's approved lines, reused.


- Voice choice entry: **Add a family voice**
- Sheet title: **Add a family voice**
- Intro: "Record someone in your family reciting {bani}, or choose a recording you already have. AmritBani lights up each line as they recite it. The recording stays on this iPhone and in its iCloud backup."
- "Who is reciting?" Name field: "Name, like Mataji"
- Buttons: **Record now**, **Choose a recording**
- Recording: "Tap Start, then recite from the text below. Tap Finish at the end." Buttons: **Start**, **Pause**, **Resume**, **Finish**
- Replacing: "{name} already has a recording of {bani}. Replace it?" Buttons: **Replace**, **Cancel**
- Model needed: "Getting the lines ready needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi." Button: **Download**
- Working: "Getting the lines ready. This takes about a minute, longer for a long bani."
- Ready: "Ready. {n} of {total} lines will light up as {name} recites."
- Few lines: "AmritBani could follow {n} of {total} lines. The others won't light up, but the whole recording plays."
- Can't open: "AmritBani can't open this recording. Try one from Voice Memos."
- Settings row and screen title: **Family voices**
- Row actions: **Share**, **Send to Nikhil** (TestFlight builds), **Remove**
- Remove: "Remove {name}'s recording of {bani}? It's deleted from this iPhone."
- Screen footer: "Family voices stay on this iPhone and in its iCloud backup."
- Help entry, **Family voices**: "In a bani, tap the voice name and choose Add a family voice. Record someone in your family, or choose a recording you have. AmritBani lights up each line as they recite."
- The Send to Nikhil note, which starts "AmritBani recording:" since #804 and adds the share of it that's lit: "AmritBani family voice: {bani}, {name}, {minutes} min. {n} of {total} lines lit. App {version}, iOS {version}."

The microphone permission line says the app records paath (approved for Find by listening, then shortened to cover Learn on Dec 1; #804 adds kirtan to it on the iPhone; 1.1 and Android have: "AmritBani uses the microphone to find a shabad from kirtan, record paath, and hear you recite in Learn.").

## Since settled

- The website's privacy page: updated for the microphone and family recordings in words Nikhil approved, live on Dec 5. It says family voices stay on the phone and in its iCloud backup.
- Learn's own questions (docs/learn-spec.md) were answered Dec 1, and Learn was built.
