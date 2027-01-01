# AmritBani for Android: Spec

**Status:** version 2, December 28, 2026, after one independent review (docs/reviews/2026-12-28-android-spec-review.md). Written while Nikhil slept, on his "continue as far along as possible". He approved the picks in section 2 and the words in section 8 on December 30.  
**Task:** CenterEye #675  
**Read with it:**
- docs/android/2026-12-28-iphone-inventory-a.md ("IA") and -b.md ("IB"): what the iPhone app does, with every number. A snapshot from before the evening's fixes; where they differ, the Swift code on main wins.
- docs/android/2026-12-28-gitavani-reuse-map.md ("RM"): what GitaVani's Android code gives.
- docs/spec.md, listen-spec.md, learn-spec.md, family-voice-spec.md, release-1.1.md.

## 1. Goal

One release on Google Play that does everything iPhone 1.1 does. Recording a shabad (#804, [its spec](record-shabad-spec.md)) is in 1.2.0. Free, no ads, no accounts, no tracking. A few users, made with love: keep the code simple and the process light.

Done when com.omspark.amritbani is live on Google Play from the OmSpark account.

## 2. Decisions

From Nikhil:
1. Native Kotlin and Compose. Google Play only. Package com.omspark.amritbani (working direction).
2. The text, the audio on R2 and the timing files carry over unchanged.
3. Every feature in the first release. Nothing split into a later one.
4. LiteRT (Google, Apache 2.0) runs the speech model. It's the only library beyond Jetpack, AndroidX and Kotlin's own.
5. Bugs found on the way get fixed in both apps.

Picks, all nine approved by Nikhil on December 30, 2026:

| # | Pick | Why |
|---|---|---|
| P1 | Android 8 and later (API 26), targeting Android 17 (API 37). Versions as GitaVani's. | The same as GitaVani, already proven on Play. |
| P2 | Version 1.1.0, versionCode 1. | It matches the iPhone's 1.1. |
| P3 | The speech features (Find by listening, Learn, Add a family voice) show only on phones that report 2.5 GB of memory or more, which is a phone sold as 3 GB. On a smaller phone their Help entries, the model's row in Downloads, the search box's sound wave button and Learn from here go too. | The model needs about 400 MB while it runs. |
| P4 | Downloads go through Android's own download service, on Wi-Fi only, a few files at a time, with Android's one quiet notification while they run. | It keeps going with the app closed, needs no extra Google form, and is little code. Hidden downloads stop while an unplugged phone sleeps. |
| P5 | Family voices aren't in Android's cloud backup. They do move to a new phone with Android's phone-to-phone copy, from Android 12 on. Downloads and the speech model stay out of both. | Google allows 25 MB per app. Past that it stops backing up favorites and places too. The words say so (section 8). |
| P6 | Recording needs the screen: it stays on, and leaving the app or locking the phone pauses the recording. The screen says so. Turning the phone doesn't end a recording, a lesson or a timing. | Recording in the background needs a second Google form with its own video. |
| P7 | The app language is a choice of three in the app's own Settings, on every Android version. Until someone chooses, it's the phone's language, as on the iPhone. | Android's own screen for it exists only from Android 13. |
| P8 | No Send to Nikhil. Share does the same. | It was for TestFlight. |
| P9 | No GitHub build check. The Gurbani data isn't in git, so GitHub can't build the app. The tests run on this Mac. | Simple. |

## 3. How it's built

1. **Where.** android/AmritBani, one app module. Kotlin package com.omspark.amritbani with: `data` (models, DataService, Strings), `logic` (plain Kotlin rules, no Android types), `player`, `downloads`, `speech`, `state`, `theme`, `ui/*`. Never a folder named `audio`: .gitignore hides it (RM 0).
2. **Data.** A Gradle task copies data/app into the app's assets under `Data/` and checks the count: 1,430 angs, 1,428 pages, 104 banis, 1,787 timings. Two files are rewritten for small phones (3.4). A build without data/app stops with a plain message.
3. **Models and loading.** The Swift models, with kotlinx.serialization. Everything is read off the main thread. Pages, lines and timings are cached the way DataService.swift does it now. The line index becomes plain number arrays.
4. **Search on small phones.** The iPhone holds five prepared lists in memory, about 35 MB. Here the build prepares the keys with the app's own Kotlin code (shared through buildSrc) and writes one plain byte file per way of searching, stored uncompressed. The app maps the one it needs from the APK and scans it, so it takes almost no app memory. Results must equal the Swift rules' on the same queries.
5. **Words on screen.** The iPhone's String Catalog stays the one source. The Gradle task turns it into one JSON per language, and the app looks a text up by its English words: `tr("Continue from: %@", line)`. Names from the data (reciters, raags) use the same lookup. Texts only Android has live in android/AmritBani/strings-android.json in the same shape, each approved by Nikhil. A unit test reads every `tr("...")` in the code and fails when a text is missing in any of the three languages.
6. **Settings and places** in SharedPreferences under the iPhone's key names (IA 19, IB I). One instance of each per process, held by the Application class. Values are Compose state, the way the iPhone's are `@Observable`, changed on the main thread and written on change.
7. **One activity**, Navigation Compose, screens for each Route in ContentView.swift. Guard every navigation so a double tap opens once (RM 5). The keyboard goes away on every screen change.

## 4. The player

1. One `Playback` object, held by the Application, owns the playlist, the index, the clock, the rules and ExoPlayer. The playlist and index are plain Kotlin; ExoPlayer holds only the current recording and the next one, as the iPhone does (RM 2). The Media3 `MediaSessionService` owns only the session, so Android can end it after a long pause and the next Play starts it again.
2. The rules are PlaybackLogic.swift and PlaybackService.swift as they are on main, 1.1 fixes included: rows not line IDs, the 0.1 s clock, places saved every 5 seconds and on pause, the Sehaj Paath's own place, a finished set starting over, `keepPlace`, `hold`, `startedBy`, `downloadsDue`.
3. The screens and the service run in one process, so the screens read `Playback` and send commands straight to it. A `MediaController` connects only to start the service and keep it alive the way Media3 wants.
4. Where a recording plays from: a family file, else a whole download, else the stream.
5. Speech-style content would make every notification pause the paath, so use music, as GitaVani does. ExoPlayer handles calls itself: it pauses, and carries on after if it was playing. The iPhone's code for that isn't ported. "Playing" on screen means playing and not held by a call. Headphones out pause it.
6. Lock screen and notification: title (the ang or bani), the reciter, the set, the app's icon as a PNG, back and forward 15 seconds, a scrubber. A wrapper around the player sends every button through `Playback`'s rules: Next and Previous track step between a set's banis, never in a book, never while a lesson or a recording is open. The network wake lock keeps the stream alive with the screen off.
7. Swiping the app away saves the place and stops.

## 5. The readers

1. A `LazyColumn`, keyed by row, never by line ID: 68 banis hold the same line twice.
2. Follow brings the playing row to the middle of the space above the player. It glides, or jumps when lines come faster than the glide or when Android's animations are off.
3. Only the lit row reads the lit word. Only the slider reads the time.
4. Sant Lipi, always at weight 400 or 500. `displayGurmukhi` and the danda joiners were made for Apple's text drawing: a debug screen draws every character and the longest lines on Android 8 and 17, and the rules are kept, changed or dropped by what it shows.
5. The text size is the setting in sp, which already follows the phone's text size.
6. Swiping sideways turns the ang. Android keeps swipes from the very edge for Back.
7. Reading is at most 720 dp wide. Tablets start at size 24.

## 6. Speech

1. The model is the LiteRT copy from scripts/trials/2026-12-28-android-model, 139.7 MB, at models/kirtan-android-v1/ on R2, checked by SHA-256. It downloads only when someone taps Download, on Wi-Fi, after the free space check. Its size goes into the texts that say 128 MB.
2. One `KirtanModel`: 480,000 samples in, the best piece per frame out, one run at a time, loaded for each use and let go after. Weights kept in a cache file, which counts in the space check and goes with Remove.
3. The microphone at 16 kHz mono into a 30-second ring: the unprocessed source where the phone has one, else voice recognition. Files are decoded with MediaCodec and resampled to 16 kHz mono (GitaVani's code, RM 4).
4. SoundKey, KirtanDecoder, KirtanSearch, PaathTiming and LearnScorer are ported line by line and must pass the same fixtures as the Swift (IB section 2). The search keeps its keys and lists in plain number arrays: about 20 MB instead of 100.
5. This copy was checked on recited paath: the Dec 1 trial's timing check (part 5) gives the same results as the iPhone's copy, 87.2% of placed lines within a second (scripts/trials/2026-12-28-android-model).
6. Family recordings: AAC in m4a, 44.1 kHz, mono, 64 kbps, in filesDir/Voices with the iPhone's index file. While one is being made it's plain AAC in the same folder, which survives anything but Delete, and what's left over is saved at the next launch. Any audio file Android can decode can be chosen, WhatsApp voice notes included.

## 7. Downloads

1. Files under getExternalFilesDir("Audio"), by their path on the server. A file counts only at its full size.
2. **Playing ahead:** one at a time in the player's process, on any network, as DownloadStore.swift.
3. **Whole voices and books, and the model:** Android's DownloadManager, on unmetered networks only, visible while running. At most 6 files are handed over at once; a receiver hands over the next as each finishes, app open or not. What's wanted is kept in a small file that isn't backed up. Each file downloads to a waiting folder. When it finishes, the app checks its size, moves it to its place, and removes Android's record of it: Android deletes finished downloads it still has a record of after 7 days. Before a download starts, the phone must have room for it with 300 MB to spare.
4. The row counts bytes still arriving, retries, failures and Stop as on the iPhone (DownloadProgress.swift).

## 8. New words, approved by Nikhil (December 30, 2026)

Everything else on screen is iPhone 1.1's approved text. These differ because the iPhone's name Apple things. "phone" or "tablet" fills the device's place. Every row has its Punjabi and Hindi in strings-android.json.

| Where | iPhone | Android |
|---|---|---|
| Add a family voice, intro | ...stays on this iPhone and in its iCloud backup. | ...The recording stays on this phone. |
| My recordings, footer (1.2.0) | Your recordings stay on this iPhone and in its iCloud backup. | Your recordings stay on this phone. Share one to keep a copy. |
| While recording kirtan (1.2.0) | Hold your iPhone near the kirtan. | Hold your phone near the kirtan. |
| Can't open a file | ...Try one from Voice Memos. | AmritBani can't open this recording. Try another one. |
| Microphone refused | ...Turn it on in Settings, AmritBani, Microphone. | AmritBani needs the microphone to listen. Tap Open Settings, then Permissions, and allow the microphone. |
| Find by listening | Hold your iPhone near the kirtan. / Try holding your iPhone closer... | The same with "phone". |
| Language row | Opens iOS Settings... and the note under it | The three languages to choose from, no note. |
| Model size | 128 MB | 140 MB, the Android file's size. |
| Downloads, footer | Downloads wait for Wi-Fi. They keep going when the iPhone is locked. | Downloads wait for Wi-Fi. They keep going when the phone is locked, faster while it's charging. |
| Recording, under Start | (nothing) | Keep AmritBani open while you record. Leaving it or locking the phone pauses the recording. |
| Timing a family voice | Getting the lines ready. This takes about a minute, longer for a long bani. | Getting the lines ready. This takes a few minutes, longer for a long bani. |

### Recording a shabad on Android (1.2.0)

The iPhone's screens and words. What differs:
- Leaving the app or locking the phone pauses a recording (P6), and the line under Start says so.
- The sound comes from Android's least processed microphone source, made as loud as a recording started from a page.
- A recording is named with the time it started. The iPhone's has the time it ended.
- Phones with less than 2.5 GB of memory don't offer it. They show My recordings when there are some.
- No Send to Nikhil (P8).

## 9. Google Play

Every step on Nikhil's go, in the android-build card's order. What differs from GitaVani:
1. Data safety: nothing collected. The microphone's sound never leaves the phone. Downloads only ask for files.
2. Permissions: internet, network state, microphone, media playback service, wake lock.
3. One foreground service type, media playback, with its video.
4. The privacy page names the Android app and OmSpark LLC, the microphone and downloads. iCloud is only about the iPhone, and today's Hukamnama comes from BaniDB. Published December 30, 2026, with his OK. About has a Privacy policy link, which Google requires in the app.

## 10. Build order

Steps 1 to 7 were done on December 28, 2026, on the emulators. The reviews are in docs/reviews/2026-12-28-android-*.md. Step 8, the release, was done on December 30, 2026. Kirtan across a room, headphones, the car and TalkBack still need a person (testing/test-plan.md).

Each step ends with its tests passing, a commit and push, and a note on #675. One independent review per step or pair of steps.

1. **Shell and data.** Gradle project, data and strings tasks, models, DataService, settings, themes, Strings, emulator scripts. Done when the app opens on Android 17 and 8 and lists the sets.
2. **The rules.** PlaybackLogic, ReaderLogic, SearchLogic, HukamnamaLogic, DownloadProgress; SoundKey, KirtanDecoder, KirtanSearch, PaathTiming, LearnScorer. Beside them, on the Mac: the model checked on recited paath and made smaller. Done when the Swift tests' cases and fixtures pass in Kotlin.
3. **Reading.** First the character check on Android 8 and 17. Then Home, browsing, both readers, options, search, favorites, share, Hukamnama, settings, help, about, onboarding.
4. **Player.** The service, lock screen, sets, books, Sehaj Paath, the player bar, Follow, places, speed, voices, lengths.
5. **Downloads.** Playing ahead, Settings' Downloads, the launch clean-up.
6. **Speech.** The model on R2, Find by listening, Learn, family voices.
7. **Checks.** UI tests for each core promise, a screenshot sweep (three languages, four themes, text at 1.0 and 2.0, Android 17 and 8, a tablet), Google's accessibility checks, memory on Android 8, the 16 KB image, a final review.
8. **Release.** Words approved, signing key, store page, video, privacy page, Play Console. All with Nikhil.
