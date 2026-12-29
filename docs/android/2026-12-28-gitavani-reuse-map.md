# What GitaVani for Android gives AmritBani for Android

Written Dec 28, 2026. Read only: nothing in either repo was changed, built or run, and no emulator or phone was touched.

**What was read in full:** every Kotlin file under `app/src` (58 files, 9,402 lines; 44 files and 7,757 lines are the app itself), the manifests, Gradle files, text resources, GitaVani's scripts and CI, `android-1.2-spec.md`, `android-architecture.md`, `android-playbook.md`, the test plan, all seven `2026-12-08-android-*` reviews, the promise check and `android-1.2-spec-review.md`. On AmritBani's side: `spec.md`, the Learn, Listen and family voice specs, and the iPhone files that the player, reader, downloads, data and Learn rest on. **Not read:** `2026-12-08-ios-parity-target.md` (GitaVani's iPhone behavior), and the contents of any keystore file.

**Marks used below**
- **[lib]** checked in the bytecode of the exact library version GitaVani ships (Media3 1.11.1, Compose 1.13.1), from the Gradle cache.
- **[data]** measured from AmritBani's `data` folder today.
- **[know]** from general knowledge of Android, not checked here. Confirm before relying on it.

**Paths.** `G/` is `~/src/gh/gitavani/android/GitaVani/app/src/main/java/com/omspark/gitavani/`. `A/` is `~/src/gh/amritbani/ios/AmritBani/AmritBani/`. Bare line numbers belong to the file named just before them.

## 0. The short answer

| | Lines of app Kotlin (7,757) | What it means |
|:-|:-|:-|
| Copy as is (rename only) | about 170 | Theme.kt, Choosers.kt and the app class. The Gradle wrapper and version files too |
| Copy and adapt | about 4,850 | The service shell, the controller holder, settings, lesson frame, audio decoding, all the plain screens |
| Write new, GitaVani's doesn't fit | about 1,750 | The reading screen, Home, the models, most of the reading rules, the scoring half of ChantScorer, saved places |
| Not needed at all | about 1,000 | The verse screen and its sections, commentary |

New with no GitaVani counterpart: streaming, downloads, sets, books, line timing, voices, tradition lengths, three app languages, Hukamnama, the speech model and its two other features. For these the iPhone Swift is the source, not GitaVani.

**Six things to settle before the first commit**
1. `.gitignore` line 23 (`audio/`) in AmritBani hides any folder named `audio`, so a Kotlin package copied to `.../amritbani/audio/` would never be committed. Line 25 (`*.m4a`) hides test recordings. Checked with `git check-ignore`. Name the package `player`, or anchor the rule to `/audio/`.
2. The same file has no Android lines: add the keystore, `keystore.properties`, `local.properties` and build folders before a key exists.
3. `data/app/` is ignored by git, so a GitHub build has no Gurbani text. GitaVani's CI doesn't have this problem. See section 6.
4. GitaVani keeps all text in Kotlin strings; its `strings.xml` holds one line. AmritBani has 385 strings, 384 of them in Punjabi and Hindi [data]. Every copied screen needs its text moved to resources as it is copied.
5. GitaVani stops the audio when you leave a chapter or open search. AmritBani keeps playing. The leaving rule must not be copied.
6. The two apps' colors, default theme and font range differ. Port them from AmritBani's iPhone code.

## 1. File by file

### Player

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `G/audio/PlaybackService.kt` | 186 | Adapt | Keep the service shell, session, notification icon, swipe-away stop and the split between own and outside controllers. Replace the playlist, commands, Previous rule, end rule, titles and place saving (section 2) |
| `G/audio/ChapterPlayerConnection.kt` | 149 | Adapt | Keep connect, disconnect, the late-unload flag and publishing one state. Send one request ("play this bani, set or book from here"), not a list of ids; add buffering, problem, set and track |
| `G/audio/VersePlayer.kt` | 146 | Adapt | Only `playLine` (86-117) is needed, as the voice in Learn, on a file instead of an asset. The verse Play button half goes |

### Data and models

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `G/data/GitaDataService.kt` | 183 | Adapt | Keep the habits: stream decoding (74), set state only when all loaded (78), a cache sized in bytes (55-60), one load at a time (63, 157), memory errors caught (91). Every query is new |
| `G/model/ChantData.kt` | 44 | New | Word parts with sound-key stretches; AmritBani's lesson works from the line's Roman words |
| `G/model/Chapter.kt`, `GitaData.kt`, `Language.kt`, `LocalizedText.kt`, `Translation.kt`, `Verse.kt` | 94 | New | Chapter and verse shapes. AmritBani's are Page, Line, Bani, BookAudio, TimingEntry and more (`A/Models/AppData.swift`, 308 lines) |
| `buildSrc/.../SplitGitaData.kt` | 110 | Adapt | No split needed: `data/app` is already one file per page. Keep the task shape, the wiring and "check what was written" for a copy-and-check task |

### Rules

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `G/logic/ReadingLogic.kt` | 317 | Mostly new | Keep the speeds and labels (252-263, 316). Translator rules, number stripping, `litWord` and `wordTokens` are Gita rules; port `A/Services/ReaderLogic.swift`, `PlaybackLogic.swift` and `SearchLogic.swift` instead |
| `G/learn/ChantScorer.kt` | 284 | Split | Copy `devaToIast` and `soundKey` (34-120). The letter-by-letter scoring (122-284) is a different method from AmritBani's; port `LearnScorer.swift` |
| `G/learn/ChantListener.kt` | 598 | Split | Copy the microphone, focus, decoding, resampling and "hear my try" parts; drop the recognizer half (section 4) |

### State, theme, shell

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `G/state/AppSettings.kt` | 189 | Adapt | Same pattern, AmritBani's keys. Font 16 to 34 with 20 or 24 as the start, not 14 to 28. Some defaults follow the app language, which can change while the process lives |
| `G/state/ReadingProgress.kt` | 43 | New | One chapter and verse. AmritBani saves track, seconds, line and row, per bani, set, book and Sehaj Paath. Keep the one-instance-per-process pattern (13-18) |
| `G/state/LearnProgress.kt` | 42 | Adapt | Per bani: last row and the set of learned rows, not a word per verse |
| `G/theme/AppTheme.kt` | 91 | Adapt | Same shape; AmritBani's colors differ in every theme. Text on the accent is black or white by contrast there, the page color here |
| `G/theme/Theme.kt` | 56 | As is | Rename. It needs an error color; AmritBani's theme has no `slippedColor` yet |
| `G/viewmodel/GitaViewModel.kt` | 72 | Adapt | Keep the memory callbacks with their levels (40-53); swap the services |
| `G/MainActivity.kt` | 213 | Adapt | Keep window theme before drawing, bar icons, splash theme, connect and disconnect, run-once debug hooks. "sattva" is the default in six Kotlin places (here at 87 and 176, `AppSettings.kt:55`, `AppTheme.kt:89`, `Theme.kt:16`, `GitaViewModel.kt:37`) and in the base window theme; AmritBani's is Parchment |
| `G/GitaVaniApp.kt` | 5 | As is | Rename |
| `G/ui/navigation/NavGraph.kt` | 205 | Adapt | Keep the tap guard (74-81) and hiding the keyboard on every screen change (63-64). Remove both "stop the audio" rules (65-68). About 18 routes instead of 8 |

### Screens

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `G/ui/chapters/ChapterDetailScreen.kt` | 632 | New | Built around "the verse at the top is your place", which AmritBani doesn't have. Pieces worth carrying are in section 3 |
| `G/ui/chapters/ReadingVerseRow.kt` | 177 | Adapt | Highlight fill, margin bar, long-press menu and single TalkBack item carry over. A tap plays instead of opening; add headings, a muted "now playing" bar, pause marks, Hindi letters, word meanings and Sant Lipi |
| `G/ui/chapters/PlayerBar.kt` | 202 | Adapt | Keep the layout, one-row short window, speed menu, Follow switch and labels. Add the position slider, voice menu, Learn button, set name, Continue line, buffering and problem text |
| `G/ui/chapters/ChapterListScreen.kt` | 421 | New | Home is different. Carry the search field's focus, Back, debounce and "not worked out yet" handling (87-140) |
| `G/ui/chapters/ChapterRowItem.kt` | 73 | Adapt | A plain row for sets, raags and banis |
| `G/ui/common/ResumeReadingBanner.kt` | 72 | Adapt | Home's Continue row; add "playing now" and the line |
| `G/ui/common/HelpScreen.kt` | 196 | Adapt | Same frame, AmritBani's items from resources |
| `G/ui/favorites/FavoritesScreen.kt` | 219 | Adapt | Rows by line ID; no sort switch on the iPhone |
| `G/ui/learn/LessonScreen.kt` | 433 | Adapt | Setup notices, mic button, marks and tip carry over; the steps are fewer |
| `G/ui/learn/LessonState.kt` | 420 | Adapt | Keep the frame: one setup job, recording flag, every exception caught, a ViewModel that survives rotation. Rewrite setup and steps |
| `G/ui/onboarding/OnboardingScreen.kt` | 185 | Adapt | Same pager, new pages |
| `G/ui/settings/SettingsScreen.kt` | 333 | Adapt | Theme tiles, slider and switch rows carry over; add voices, downloads, family voices, length, language |
| `G/ui/settings/AboutScreen.kt` | 195 | Adapt | Same frame; the "no network calls" sentence is false for AmritBani |
| `G/ui/verses/Choosers.kt` | 108 | As is | `LanguageSwitch` suits the three search choices. `AuthorChips` probably isn't needed |
| `G/ui/verses/ShareCardRenderer.kt` | 167 | Adapt | Keep drawing, height cap, memory catch and file naming. Rebuild for a line and its place, load Sant Lipi with its weight, and send the text along with the image as the iPhone does |
| `G/ui/verses/ActionBar.kt` | 153 | Not needed | No verse screen. Its "words only when they all fit" measuring (111-120) is useful in the player bar |
| `G/ui/verses/VerseDetailScreen.kt` | 415 | Not needed | No one-line screen in AmritBani. Lines 207-241 show how to send the share |
| `G/ui/verses/CommentarySection.kt`, `ShlokSection.kt`, `TranslationSection.kt`, `WordByWordSection.kt` | 439 | Not needed | Commentary and per-verse sections |

### Manifest, resources, Gradle

| File | Lines | Verdict | One line |
|:-|:-|:-|:-|
| `app/src/main/AndroidManifest.xml` | 60 | Adapt | Add INTERNET and drop line 13, which removes ACCESS_NETWORK_STATE. No Media3 library adds INTERNET for you [lib]. Drop the speech service query (16-20). Set backup rules (section 2, row 11) |
| `app/src/debug/AndroidManifest.xml` | 9 | Adapt | Only if a speech self test is built |
| `res/values/themes.xml`, `res/values-v31/themes.xml` | 61 | Adapt | AmritBani's backgrounds; Parchment as the base theme |
| `res/values/strings.xml` | 4 | New | Three languages, made by a script from `Localizable.xcstrings` |
| `res/xml/file_paths.xml` | 4 | As is | Shared images; add a path for sharing a family recording |
| `res/mipmap-*`, `res/drawable-*` | n/a | New | Same structure, AmritBani's art. Keep `mipmap-anydpi-v26` as named; the comment there says why |
| `app/build.gradle.kts` | 133 | Adapt | Keep optional signing, the debug suffix, no toolchain block, minify, and the generated assets wiring (91-104) |
| `app/proguard-rules.pro` | 16 | Adapt | Lines 10-16 name `com.omspark.gitavani.model`. Left alone, they protect nothing and only a release build would show it |
| `gradle/libs.versions.toml`, wrapper, `gradle.properties`, `settings.gradle.kts`, root and `buildSrc` build files | about 105 | As is | Versions were the latest stable on Dec 8. Rename the project |

Media3's exoplayer and session libraries, already in GitaVani, bring the HTTP source, the cache, `DownloadManager` and `DownloadService` with them [lib]. **Streaming and downloads need no new library.**

## 2. The player

### How GitaVani's is built

- `PlaybackService` is a Media3 `MediaSessionService` that owns one ExoPlayer and one session. It keeps playing with the phone locked (`PlaybackService.kt:51-94`).
- The app never touches the player. `MainActivity` connects a `MediaController` in `onStart` and lets go in `onStop` (`MainActivity.kt:53-76`), and the screens read one `State` (`ChapterPlayerConnection.kt:27-37`).
- The app sends verse ids; the service adds the file address and the titles (`PlaybackService.kt:126-156`).
- A wrapper around the player changes what Previous does for the app, lock screen and headset alike (165-186).
- Outside controllers get a short list of commands with no seeking (110-124).
- `VersePlayer` is a second, private player for the verse screen and Learn.

### What breaks, and what to do

| # | GitaVani assumes | Where | AmritBani | Do this |
|:-|:-|:-|:-|:-|
| 1 | One item per verse, so "which item" is "which verse" | `ChapterPlayerConnection.kt:124`, `ChapterDetailScreen.kt:184` | One recording holds up to 2,020 timed lines [data] | A line clock in the service: port `entryIndex`, `litRow` and `wordIndex` (binary search) from `PlaybackLogic.swift:49-92` |
| 2 | Only the screen needs to know the word or line | `ChapterDetailScreen.kt:328-349` | With the phone locked, the title must change to the new ang mid-recording, and the place needs the line | The service owns the timings and the clock; the screen only reads |
| 3 | Files are in the app | `PlaybackService.kt:138-144` | Family file, else download, else stream | Port `playerItem(for:)` from `PlaybackService.swift` |
| 4 | Nothing can fail | No error handler in `PlaybackService.kt` | Network drops, a missing file | Add `onPlayerError`, a plain message, "Waiting for the internet." after 15 seconds, and Play to retry from the same second |
| 5 | A chapter's worth of items (78 at most) | `ChapterPlayerConnection.kt:124` | 1,430 recordings | Hold the list in plain Kotlin and give ExoPlayer only the current and next (below) |
| 6 | Any end is the end of the chapter | `PlaybackService.kt:74-80` | End of a bani in a set, of a set, of a book, of the Sehaj Paath | Port `itemEnded` and `reachedEnd` |
| 7 | Place saved when the item changes | `PlaybackService.kt:68-72` | Every 5 seconds while playing, on pause, interruption, background and jumps | A timer in the service while playing, plus a save before every load, jump and stop. Nothing saves after the end until it plays again |
| 8 | No seeking from outside | `PlaybackService.kt:113-122` | Back and forward 15 seconds, and a scrubber you can drag | See "Lock screen" below |
| 9 | Previous counts listening time | `PlaybackService.kt:177-185` | Moves by line; the 2 seconds are recording time (`PlaybackLogic.swift:121-125`) | Don't carry the wrapper's rule over. Line steps are in-app seeks |
| 10 | Leaving the screen unloads | `NavGraph.kt:65-68`, `ChapterDetailScreen.kt:211-217` | Plays on, with a "Playing: ..." strip and Pause on other screens | Remove. Only swiping the app away stops it |
| 11 | Everything may be backed up | manifest line 24 | Downloads up to several GB, family recordings | Android's cloud backup allows 25 MB per app and stops when over [know]. Keep recordings and the model outside backup, or favorites and places stop being backed up too |
| 12 | A CPU wake lock is enough | `PlaybackService.kt:65` | Streaming with the screen off | `WAKE_MODE_NETWORK` [lib] |
| 13 | Titles are fixed English | `PlaybackService.kt:145-153` | Three languages; a book's title follows the ang | Titles from resources at load time; change the current item's title when the ang changes |
| 14 | One recording per verse | | Changing voice or length mid-play carries on from the same line | Port `replacePlaylist` and `refreshSingleBani` |

### The 1,430-track playlist

Recommended: keep the list and index in plain Kotlin inside the service, and hold only the current and next items in ExoPlayer, as the iPhone does (`docs/spec.md` 5).
- Each time the player's list changes, Media3 rebuilds the whole queue for Android's own media session, one entry per item [lib]. With 1,430 items that would repeat each time a recording loads and its length becomes known [know].
- You can't switch that off by hiding the list from outside controllers. The notification shows only when the notification's controller sees a non-empty list [lib], so taking that command away removes the notification too.
- The rules then run as plain unit tests, with the same cases as `BookLogicTests` and `PlaybackLogicTests`.
- The app should send one custom command (bani, set or book, start point, voice), not items.

ExoPlayer itself can hold a long list. This is about the queue copies and matching the iPhone, not a hard limit.

### Lock screen and headset

- Media3 has ready-made 15-second icons and button positions beside Play (`ICON_SKIP_BACK_15`, `ICON_SKIP_FORWARD_15`, `SLOT_BACK`, `SLOT_FORWARD`) [lib].
- Set both skips to 15 seconds: the default back skip is 5 [lib].
- Give outside controllers seek back, seek forward and seek within the item, since the iPhone's scrubber can be dragged.
- **Trap:** headset buttons run with the notification controller's permissions [lib]. To let a double press step to the next bani in a set, that controller needs the Next command, and Android may then show Next in place of a skip. Settle it on emulators for Android 8 and Android 17, and turn Next and Previous off in a book, where one press would skip up to an hour.

### Downloads

New work. Two choices to bring to Nikhil:
- **Media3's own downloads and cache.** One copy serves streaming and offline. But files are kept in pieces, so Learn and family timing can't open them as ordinary files.
- **Plain files, as on the iPhone** (`DownloadStore.swift`), checked by size. Simple to share with Learn. The background part must be written.

Either way:
- Media3's `DownloadService` runs as a "dataSync" foreground service [lib]. That adds a permission and a second entry in Google's foreground service form, beside media playback.
- Android 15 and later limit that type to about 6 hours a day in the background [know]. A book is 0.8 to 3.2 GB [data].
- "Wi-Fi only" is "unmetered" on Android: `NETWORK_UNMETERED` [lib].
- A progress notification needs the notification permission on Android 13 and later [know]. GitaVani never asks for it, since media controls are exempt.

### Seeking

Every timed AmritBani recording is an m4a file with its index at the front, daily banis and books alike (all 1,790 local copies checked) [data], so a seek to a line should land exactly, streamed or not. GitaVani proved this only for its short MP3s. Check it by ear on an hour-long part.

### Speed

Carries over: the seven speeds, saved value checked against the list, natural pitch (`ChapterPlayerConnection.kt:101-102`), and setting the saved speed on every load (123). The iPhone's pause problem doesn't exist here, since ExoPlayer keeps the speed.

### What to keep as it is

The service shell and its session activity; `singleTop`; content type music, so a notification sound dips the voice instead of pausing it; focus and headphone handling; resuming after a call only if it was playing; the artwork as an address, not bytes; `pauseAllPlayersAndStopSelf` on swipe away (save the place first); showing Play while a call holds the audio; the connection's guards against late or doubled connects.

## 3. The reading view and the highlight

### How GitaVani does it

- A `LazyColumn`, one row per verse, keyed by verse id (`ChapterDetailScreen.kt:471-535`).
- The current verse gets a rounded fill and a 4 dp bar drawn behind it (`ReadingVerseRow.kt:89-99`).
- The lit word is a text span: page color on the bar color (158-177). The words are found by splitting the text and counting words with letters (`ReadingLogic.kt:200-232`).
- A loop reads the player's position every 0.1 second while the screen is in front, and changes state only when the word changes (`ChapterDetailScreen.kt:342-347`). Only the lit row reads the word, so only that row redraws (517).
- When the verse changes, Follow slides it to the top (323-327).

### What changes

| Point | GitaVani | AmritBani | Do this |
|:-|:-|:-|:-|
| Row key | Verse id | 68 of 104 banis hold the same line ID twice [data] | Key by row. A repeated key crashes a Compose lazy list [lib]. The iPhone keys by row too (`ReaderLogic.swift:143-145`) |
| Page length | 78 rows at most | 808 in Jaap Sahib, 2,019 in the longest bani [data] | The lazy list copes. Build the rows off the main thread; one bani can need 35 page files [data] |
| Pace | A verse every 10 seconds or so | Jaap Sahib: a line a second at 1x, one in ten under 0.6 s [data], half that at 2x | A slide per line won't finish. Jump when lines come faster than the slide |
| Where it lands | Top of the screen | Middle | The list has no "center" scroll. Use the row's measured height when it's laid out, else bring it in and then correct |
| Follow off | Stops scrolling; highlight stays | Stops scrolling and highlight | New rule (#712) |
| Follow on again | Leaves the page alone, on purpose | Goes straight to the line, turning the ang or bani if needed | Opposite rule. Don't copy `followedIndex` (316-327) |
| Tap | Opens the verse | Plays from the line | Swap; the long press gets play, Learn, favorite and share |
| Line failed its check | Not a case | No highlight, a thin muted bar, page still follows | Add a second row state |
| Your place | The verse at the top, saved as you scroll | Only what was playing | Drop all scroll saving (151-171, 256-303), and with it most of the coming-and-going logic (187-288) |
| Word rule | Line's end plus 0.75 s, words with any letter | Entries back to back; words counted by script range, and nothing lights if the counts differ | Port `spokenWordIndices` and `litWordPosition`. Lit beats pause-mark color |
| Lit entry lookup | Walks a 2 to 4 line list (`ReadingLogic.kt:181`) | 2,020 entries at most | Binary search |

### Keeping it cheap

- Give the lit row, playing row, lit word and time each their own state. In GitaVani one `State` is read at the top of the screen (175), so any change redraws all of it. That's fine once per verse, not ten times a second.
- Only the slider may read the time, and only the lit row the word. On the iPhone, a bar rebuilt ten times a second lost slider drags and voice menu taps (`PlayerBar.swift:37-41, 248-250`).
- Work out each line's word positions once per line, not on each word as `litRange` does now.
- Keep the screen on with Compose's own `Modifier.keepScreenOn` [lib]. GitaVani's version (`PlayerBar.kt:78-82`) turns it off when a bar leaves, which would switch it off under a second reader that has just opened. The iPhone hit this in sets.

### Worth carrying from ChapterDetailScreen

Starting the list at the saved row instead of jumping later (123-126); putting the top row back after a text size or width change (305-314); the 720 dp cap (470); keyboard padding (442-445); reading callbacks through `rememberUpdatedState` (263); clearing and rereading the word on every change of line or play state (334-341).

### Text drawing, new ground

- Sant Lipi is a variable font whose default weight is 100, too thin to read. Every use must ask for 400, the share card included.
- `displayGurmukhi` reorders marks for Apple's text engine and was tested only there (`ReaderLogic.swift:199-208`). Android draws text differently. Build the character check screen early and look at it on Android 8 and 17.
- The same goes for the joiners that keep dandas attached (252-277).

## 4. Learn and the microphone

AmritBani listens with its own model, so the Android recognizer goes. That removes the Android 13 minimum: `@RequiresApi(33)` is there only for the recognizer. The model decides what phones can run it.

### ChantListener.kt (598 lines)

| Lines | What | Tied to Android's recognizer? | For AmritBani |
|:-|:-|:-|:-|
| 66-71, 105, 116-174 | Recognizer, Hindi model check and download | Yes | Drop. The model comes from our server, checked by SHA-256 (`KirtanModelStore.swift`) |
| 180-269 | A session over a pipe, with a watchdog | Yes | Drop |
| 81-95, 357-368 | Stop shortly after the last word is heard | Yes, needs live text | Replace: tap to stop, or twice the line's length plus 3 seconds, at most 29 |
| 317-331 | Audio focus and headphone changes end the take | No | Copy. Find by listening and recording need it too |
| 336 | A pause so TalkBack isn't recorded | No | Copy |
| 401-438 | Microphone on its own thread at 16 kHz | Only the pipe writing | Copy; write to a 30-second ring. For kirtan, use the least processed microphone source |
| 444-477 | Hear my try, and the growing buffer | No | Copy if wanted. The iPhone lesson has no such button |
| 495-565 | Decode part of a recording to 16 kHz mono | No | Copy; open a file instead of an asset. This is the bridge to the model for Learn and family voices |
| 567-598 | Resampling | No | Copy; return floats for the model |

### ChantScorer.kt (284 lines)

- `devaToIast` and `soundKey` (34-120) follow the same tables as `SoundKey.swift`, compared by eye. Add `gurmukhiToDeva`, then prove them against AmritBani's fixtures.
- The rest scores letters inside one long key. AmritBani scores word against word with a different cost and bar (0.45). Port `LearnScorer.swift` and `PaathTiming.cost`.
- The method carries over: one JSON of shared cases that every language's tests read. AmritBani already has four in `ios/AmritBaniTests/Fixtures`: Learn scoring, kirtan search, model words and paath timing.

### LessonState.kt and LessonScreen.kt

- **Keep:** the setup states and the single setup job (86-88, 101-105), `isRecording` from the tap to the score (71-74), cancelled work passed on and every other failure turned into a message (357-373), the ViewModel that survives rotation (404-420), and ending a take in the background but not on rotation (`LessonScreen.kt:111-122`).
- **Rewrite:** Listen, Line, Join and two memory steps become hear, recite, marks, then one take from memory, line after line. "Not checked" is worked out per line on arrival, not for all lines first.
- **Order matters:** opening Learn pauses the paath. Paath started from the lock screen mid-lesson must be paused again and the take thrown away (`LearnLesson.swift:131-147`).

### Memory

Find by listening's search peaks at about 140 MB on the iPhone and is rebuilt for each listen (`DataService.swift:182-185`). Kotlin objects are no smaller. It needs plain number arrays or a file read in place before it can run on a small phone.

## 5. Lessons to build in from day one

Files are in `~/src/gh/gitavani/docs/reviews/`.

### Audio (`android-1.2-spec-review.md`, "SR")

- Decide what "leaving a screen" means first: screen disposal and stop events also fire on rotation and lock. SR 1.
- Content type "speech" makes every notification sound pause the recitation. Use music. SR 3.
- Next and Previous are seek commands in Media3, so "no seeking" removes them. Name each allowed command. SR 5.
- Give the notification a tap target and make the activity `singleTop`, or a second copy opens. SR 6.
- Write down who owns the controller, the ended state, the place and the speed. SR 8.
- "Unload" is stop, then clear the items. Stop alone leaves the notification up. SR 9.
- Lock screen art can't come from the adaptive icon. Ship a PNG. SR 27.

### Player (`2026-12-08-android-steps-5-6-breaker.md`)

- Forget "it ended" on every load and unload. #1.
- The service outlives a test's screen, so tests must stop and empty it themselves. #2.
- Reconnecting after rotation or unlock must not scroll the page. #3.
- Don't clear a button's semantics from outside; its click and disabled state go too. #4.
- Close queue, repeat, shuffle and speed to outside controllers, and refuse ids you don't know. #7.
- The app's controller guesses the result of a seek before the service answers; publish the same numbers. #8.
- Remember an unload asked for before the controller connects. #9.
- Show Play while a call holds the audio. #10.
- Pause from the activity's stop, not the process's, which comes 700 ms late. #12.

### Reading view (`2026-12-08-android-steps-7-9-breaker.md`)

- Save which search was last scrolled to the top, or every return jumps there. #1.
- Clear and reread the lit word on every change, paused or not. #2.
- Mark only the current row as selected, or TalkBack reads "Not selected" on every other. #5.
- Start the list at the saved row rather than jumping to it. #6.
- Read resume handlers through `rememberUpdatedState`. #9.
- Check that each test can fail. Some here couldn't. #10.
- iPhone line spacing is added to the font's own height, not to its size. #11.

### Shell and screens (`2026-12-08-android-step-4-breaker.md`)

- `adjustResize`, or results sit under the keyboard on Android 8 to 10. #2.
- Update the window background when the theme changes. #3.
- Measure text in the style it is drawn in, letter spacing included. #5.
- Debug hooks act once per launch, not after rotation. #6.
- Follow the page a pager settles on, not the one under the finger. AmritBani needs this if angs become swiped pages. #7.
- Keep recent share images; another app may still be reading one. #8.
- Have the color check read window and splash colors too. #13.

### Data and build (`2026-12-08-android-steps-1-2-breaker.md`)

- Count what was written, not what came in. #1.
- One load per file at a time; waiting pages reuse it. #2.
- Size caches in bytes against the app's own heap limit. #3.
- An optional file running out of memory must not fail the whole load. #4.
- Build in CI with the configuration cache on, and without the keystore. #6.
- Address one emulator by its port, and give up when it dies. #12.

### Whole app (`2026-12-08-android-final-breaker.md`)

- Start search results as "not worked out yet", not empty, or the list loses its place. #1.
- Merged rows inside merged rows make TalkBack stop twice. #2.
- One guard for every open and Back, so a double tap opens once. #3.
- Read the built app's permission list; libraries add their own. #5.
- An icon's label replaces its row's text. #6.
- Don't empty caches on every trip to the background. #8.
- Measure the window, not the screen. #10.

### Code review (`2026-12-08-android-code-review.md`)

- System back skipped the arrow's cleanup. One observer covers every way out. Defect a.
- Custom bottom bars don't clear the navigation bar by themselves. Defects 5 and 6.
- One 37 MB string at launch ran small phones out of memory. Defect 11.
- Catch every exception around audio and the microphone. Defect 14.

### Platform research (`2026-12-08-android-platform-research.md`)

- From April 2027 Google Play needs foldable quality, with playback kept through fold and resize, and foldable screenshots. Sections 3 and 5.
- 16 KB pages are required from Feb 1, 2027. A speech library with native code must pass; GitaVani had almost none. Section 3.
- Google may count process memory from Feb 2027, and Android 18 adds limits for apps playing in the background. Section 3.

### Promise check (`2026-12-09-promise-check.md`)

- Check store text, Help and About against the build. "No network calls" and "no data collected" need fresh wording for an app that downloads.

## 6. Tests, scripts and CI

### Scripts

| File | Lines | Copies over | Must change |
|:-|:-|:-|:-|
| `scripts/emulator.sh` | 65 | PID file, log, bounded wait, one serial only, never `kill-server` | Port 5576 (15), state folder `amritbani-emulator` (18), AVD names in the help text |
| `scripts/android-ui-tests.sh` | 54 | Uninstall first, judge by result files, not Gradle's exit code | Serial (15), package names (24-25, 29), project folder (18, 31), log name (30) |
| `scripts/android-sweep.sh` | 42 | Pull images, make contact sheets | Serial (14), package (17), class (27), project folder (26), log name (25), languages, sheet width (40) |
| `scripts/check_theme_contrast.py` | 130 | The parts that read `AppTheme.kt` and the window colors (42-63, 85-104) | Merge into AmritBani's own script; its color pairs and targets differ |

If the serial or log names aren't changed, AmritBani's tests would uninstall and drive GitaVani's emulator, or overwrite its logs.

**Fix while copying `emulator.sh`:**
- The window option fails on this Mac. `/bin/bash` is 3.2, where an empty list under `set -u` is an error (line 35). `android-ui-tests.sh:31` has the safe form. Reproduced with a one-line test.
- `stop` trusts the saved process number (52). After a crash that number can belong to another program, GitaVani's emulator included. Check that the process has port 5576 in its command first.
- Start it with no sound on the Mac by default. Nikhil has heard stray playback before (the simulator-etiquette note). Confirm that `isMusicActive`, which the tests rely on, still works that way.

### Emulators to make

| New name | Copy the shape of | Why |
|:-|:-|:-|
| `ab-api37-pixel8a` | Android 17, Google Play | Main one; the accessibility checks need Android 14 or later |
| `ab-api26-pixel2` | Android 8 | Oldest phone, small heap |
| `ab-api37-tablet`, `ab-api37-fold` | Pixel Tablet, Pixel 10 Pro Fold | Large screens and folding |
| `ab-api37-16k` | Android 17.2, 16 KB pages | Any native speech code |

GitaVani's docs say its Android 8 emulator gives apps 48 MB. The AVD's settings file says `vm.heapSize=228M`, so the limit isn't visible there. Read the real figure (`dalvik.vm.heapgrowthlimit`) on the new one before trusting any memory result.

### Tests

- **Unit tests:** GitaVani reads the repo's real data and pins exact counts (`ReadingLogicTest.kt:266-310`). Copy that. AmritBani's Swift tests (74) and four fixtures are the cases to port.
- **UI tests:** `TestApp.kt` carries over almost whole: reset, launch with hooks, wait helpers. Add places, downloads and the app language to `reset()`, and keep stopping the service.
- **Debug hooks:** mirror the iPhone's launch arguments (`ContentView.swift`, `BaniReaderView.swift`), above all the server address, a pinned Hukamnama and a sound file in place of the microphone.
- **Audio in tests must not need the internet.** The recordings aren't in git and `*.m4a` is ignored, so commit one short recording past that rule or push one before the run.
- **Sweep:** GitaVani does 9 screens, 4 themes and 3 text sizes. AmritBani adds 3 languages and about 15 screens. Split it as the iPhone does: languages by size, themes separately.
- **On Android 8 to 12** there is no system screen for per-app language [know]. Offering it there means AppCompat, a new Jetpack library and a different activity class. This is a decision, not a detail.
- **Calls, headset keys and background audio:** the adb steps in `android-1.2-spec.md` 12.5 carry over. Add airplane mode mid-stream, Wi-Fi off mid-download, and 15 seconds of no data.

### CI

- `.github/workflows/android-check.yml` carries over with new paths. AmritBani has no workflows today.
- **It can't build the real app.** `data/app` isn't in git, so the text is missing. GitaVani's own rule, fail the build when data is missing, would fail every run. Choose one: a small sample in git for CI with a hard stop for release builds, or a private download of the data.
- Swift tests skip themselves when `data/app` is missing. On Android, make the skip visible, or a green run may have tested nothing.

### Data size and memory

- `data/app` is 4,760 files and 174 MB [data]. Pages and timings are already split, so the copy task needs no splitting, only counting and checking.
- `search.json` is 20 MB holding 17 million characters for 128,499 lines [data]. The iPhone reads it whole and builds four more lists from it. My estimate is well over 48 MB in Kotlin. Prepare the search keys at build time and read them from a file.
- `index.json` as lists of numbers and strings would cost many times its 1.8 MB. Read it into plain arrays.

## 7. For Nikhil: one thing seen in the iPhone app

In Learn, slipped and skipped words are drawn in the system orange (`A/Views/Learn/LessonView.swift:216, 249`). Orange text is about 2:1 against the three light themes, using Apple's long-standing orange; the app's own target is 4.5:1. `check_theme_contrast.py` doesn't check it. GitaVani fixed the same problem with a `slippedColor` in each theme. Nothing was changed.
