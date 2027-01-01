# AmritBani test plan

What covers each feature today, what nobody has tested, and what to run. When a feature or a test changes, this file changes in the same commit. The commands themselves are in [CLAUDE.md](../../CLAUDE.md), under Commands and Test switches.

## When you change something

| What changed | Run |
|---|---|
| A rule in Swift or Kotlin | Both logic suites. The apps share their rules: a change to one goes into the other, with the same test |
| A rule that came from Python (line timing, the kirtan search, Learn's marks) | Both logic suites. They read the same answers, in ios/AmritBaniTests/Fixtures. New answers come from the scripts in scripts/trials |
| A screen | iPhone: the walk-throughs that use it (tables below), then `testSweep` and `testThemes` for that screen only. Android: its walk-throughs, `AccessibilityTest`, and `android-sweep.sh` at text size 2.0. Look at the pictures |
| A text | All three languages. Android: `StringsTest` fails when one is missing. iPhone: the export in [scripts/appstore/README.md](../../scripts/appstore/README.md) shows it. The sweep of its screen in Punjabi and Hindi. A promise check if it's in Help, About or a store page |
| Colors | `check_theme_contrast.py`, `testThemes`, `AccessibilityTest` |
| Data or timings | `validate_app_data.py`, the pipeline tests, both logic suites (they read every file of data/app). `check_library.py` for library.json |
| What records or listens | iPhone: `testFindByListeningFindsAKnownKirtan` and the five walk-throughs about recordings. Android: `SpeechTest`, `RecordingTest`, `AudioTest`. Then both phone scripts |
| Playing in the background | Android: `PlayingTest`. iPhone: no test reaches it. Both, by hand on a phone: locked, headphones, a call. The phone scripts cover a recording in the background, not the paath |
| Downloads | The `DownloadProgress` logic tests. iPhone: `testTheDownloadLineMoves`, `testTheRowSaysWhatDidNotDownload`. Android: `DownloadsTest` |
| What's kept on the phone (places, settings, recordings) | Both logic suites. The new version installed over the store's, with a family voice in it |
| A release | [The two lists below](#before-a-release) |

## What there is

Counted on December 31, 2026.

| | iPhone and iPad | Android | What it finds |
|---|---|---|---|
| Logic tests | 108, in ios/AmritBaniTests | 155, in app/src/test | Wrong rules |
| Data checks | One set for both: `validate_app_data.py`, `check_library.py`, `check_theme_contrast.py`, the pipeline tests in scripts/tests | | Missing text, broken timings, faint colors |
| Walk-throughs | 28, `WalkThroughTests` | 51: `PlayingTest`, `ReadingTest`, `DownloadsTest`, `AudioTest`, `SpeechTest`, `RecordingTest` | A feature that doesn't work when a person uses it |
| Sweeps | `SweepTests`: 20 screens in three languages, three text sizes and four themes, with Apple's audit | `SweepTest`: up to 35 pictures. It checks nothing by itself | Cut-off text, broken layout |
| Accessibility checks | In the sweeps, and `testAccessibilityAudit` on four screens | `AccessibilityTest`: 19 screens in Sattva and Dusk. Android 14 or later | Missing labels, small tap areas, poor contrast |
| On a real phone | `PhoneTests`, 5 | `PhoneRecordingTest`, 3 | What no Simulator or emulator shows |
| Claude's own look | The sweep's pictures, and the app explored with AXe | The sweep's pictures | What doesn't fit together: wording, layout, an icon here but not there |
| Independent review | docs/reviews | The same | Bugs in the code itself |
| Promise check (layer C in older docs) | docs/testing/promise-check-*.md | The same | A claim that isn't true: store page, Help, About, website, what Nikhil told testers |

## Before a release

**Both platforms:** both logic suites, every data check, a promise check, an independent review.

**iPhone and iPad**
1. Every walk-through, on an iPhone and an iPad Simulator.
2. `testSweep` and `testThemes` on both, on used Simulators and brand-new ones. Look at the pictures at the two largest text sizes: the eye has found broken rows that the audit passed.
3. [Titles on the small iPhone](#titles-on-the-small-iphone).
4. `PhoneTests`, if anything that records, listens or plays in the background changed.
5. The new version installed over the store's, with a family voice in it.
6. The Release build, opened on a Simulator. Every iPhone test uses the Debug build. ([How](../../scripts/appstore/README.md).)

**Android**
1. `android-test.sh` with nothing named, on ab-api37-pixel8a (Android 17) and then ab-api26-pixel2 (Android 8).
2. `android-sweep.sh` at text size 2.0, and in another language on ab-api37-tablet. Look at every picture.
3. The app opened on ab-api37-16k, the image with 16 KB memory pages.
4. The shrunk release build, opened and played by hand. Shrinking can break what debug builds hide.
5. `PhoneRecordingTest`, if anything that records, listens or plays in the background changed.

## What nobody has tested

The worst first. Smaller gaps are in the last column of the feature tables. Nikhil said on December 31 not to wait for the three marked (no wait).

1. **A recording coming back from a backup.** iCloud on the iPhone, the phone-to-phone copy on Android. It's the only copy of someone's voice.
2. **The microphone going off when the app is left** with Find by listening or Learn open. Both apps have had it stay on in Find by listening, Android's in the released 1.1.0. Only recording has a test for it.
3. **A real phone call** during a recording. Another sound taking over stood in for it, on both.
4. **The phone locked while it records** (no wait). The iPhone should go on. Android should pause.
5. **Real headphones in and out while recording** (no wait). The iPhone's code for it was changed on December 31 and never tried with EarPods.
6. **iOS 17 and 18.** The app says it runs there. This Mac has no Simulator for them. Everything ran on iOS 26 and 27.
7. **The paath on a real Android phone:** locked, a call, headphones pulled out, a car.
8. **A phone that's really full.** The tests only pretend that a save fails.
9. **Speed on Android,** and how any recitation sounds there.
10. **A live kirtan in a hall** (no wait). The phone tests use the Mac's speakers.
11. **VoiceOver and TalkBack in use.** Only the audits have run.
12. **A cheap Android phone:** the speech model's speed and memory there. Only a Pixel 8a was timed.
13. **A double press on headphones with Add a family voice open** (iPhone). It must not close the sheet. It may move the paused paath by 15 seconds.
14. **Android 9 to 16,** and recording or the speech features on anything but Android 17.

## What covers each feature

- A test is named only where it asserts the thing. iPhone names that start with `test` are in `WalkThroughTests` unless another class is given.
- "By hand" means a person or Claude checked it once, on that day in 2026. Nothing has watched it since. The iPhone's rounds are in [phone-tests/results.md](../phone-tests/results.md).
- An empty cell means nothing covers it there.
- The last column holds what has no test and no check by hand on record.

### Home and finding things

| Feature | iPhone | Android | Nobody has tested |
|---|---|---|---|
| Home's rows open their screens | Hukamnama: `testSearchClosesWhenLeavingHome`. Find by listening: `testFindByListeningFindsAKnownKirtan`. My recordings: `testMyRecordings`. All banis: `testABaniChosenAfterItsSetEndedPlaysItself`. The rest by hand, November 29 | `ReadingTest.everyScreenOpensFromHome` (All banis, both books, Help, Settings). Continue: `PlayingTest.playGoesOnFromTheSavedPlace`. Find by listening: `SpeechTest`. My recordings: `RecordingTest.myRecordings` | Android: a set's row, the Hukamnama's row |
| Sets, one bani after another | `StepAndSetTests`. At the end: `testPlayAfterASetEndsStartsItOver`, `testABaniChosenAfterItsSetEndedPlaysItself`. Moving on by itself, also locked: by hand, November 29 | `StepAndSetTest`. `PlayingTest`: `aSetGoesOnToItsNextBaniAndTheScreenFollows`, `aSetsScreenCatchesUpAfterAnotherScreen`, `afterASetEndsPlayStartsItAgain` | Both: Continue on a set's screen. Android: a bani chosen after its set ended |
| All banis, in their groups | `DataDecodeTests` (each one resolves at every length), `check_library.py`. `testABaniChosenAfterItsSetEndedPlaysItself` opens one | `DataDecodeTest`. `ReadingTest.everyScreenOpensFromHome` opens the list | |
| Sri Guru Granth Sahib Ji by raag, Go to an ang, a swipe to the next | `ReaderLogicTests`. `testGoToTakesOnlyRealAngs`. Swipes: `testPlayStartsFromTheAngOnScreen`. Raags by hand, November 29 | `ReaderLogicTest`. `ReadingTest.goToTakesOnlyRealAngs`, `aSwipeTurnsTheAng` | Android: from a raag to its ang |
| Dasam Granth by composition | `ReaderLogicTests`, `check_library.py`. By hand, November 29 | `ReaderLogicTest`. `ReadingTest.everyScreenOpensFromHome` opens the list | Android: from a composition to its page |
| Today's Hukamnama | `HukamnamaLogicTests` (when to ask, the note on an old one). Its lines: `testHukamnamaLines`. Offline by hand, November 29 | `HukamnamaLogicTest` (also BaniDB's answer and Home's line). Seen from BaniDB, December 30 | Android: offline, the menu on its lines |
| Search by first letters, Roman letters, English | `SearchLogicTests`. `testSearchByFirstLettersFindsAng1`, `testALongResultListSaysItStops`, `testSearchClosesWhenLeavingHome`. Roman, English, and Back keeping the search: by hand, November 29 | `SearchLogicTest` (all three ways against the Swift's rules, over all the data). `ReadingTest.searchFindsALineAndOpensItsAng`, `searchInEnglishAndNoResults`, `aLongResultListSaysItStops` | Android: Back keeping the search |
| The search choices box | `testSearchByFirstLettersFindsAng1` sees it open. Themes, large text and iPad by hand, December 5 | `ReadingTest` uses its choices | iPhone: sideways, since a fix on December 5 |
| Favorites | `testPlayingEndsTheHoldOnAnOpenedLine` opens one at its line. Adding by hand, November 29 | `ReadingTest.aLineIsKeptInFavoritesAndTakenOut` adds one | Both: Remove from Favorites. Android: opening one at its line |
| Share a line as a picture | `ReaderLogicTests` (the text with it). By hand, November 29. The picture again, December 28 | `ReaderLogicTest` (the text). The picture seen in three languages, December 30 | Android: sending it |

### Reading

| Feature | iPhone | Android | Nobody has tested |
|---|---|---|---|
| Gurmukhi drawn right | `GurmukhiDisplayTests`, `DandaSpacingTests`. `validate_app_data.py` lists every character. The character-check screen looked at on the phone, November 28 | `GurmukhiDisplayTest`, `DandaSpacingTest` | Android: its character-check screen |
| Roman or Hindi letters, translations and translators | `ReaderLogicTests`. By hand, November 29 | `ReaderLogicTest`. Seen in Options, December 30 | |
| Pause marks | `ReaderLogicTests`, `DataDecodeTests`, `check_theme_contrast.py` | `ReaderLogicTest`, `DataDecodeTest`. Seen, December 30 | Both: the switch that hides them |
| Text size | `testSweep`. Larger in Options by hand, November 29 | Seen at 2.0 in English and Hindi, December 30 | |
| Four themes | `check_theme_contrast.py`, `testThemes`, `testAccessibilityAudit` | `check_theme_contrast.py` (the same colors as the iPhone's), `AccessibilityTest` | Android: Google's checks in Parchment and Lotus |
| Pauri and shabad breaks | `ReaderLogicTests`, `DataDecodeTests` | `ReaderLogicTest`, `DataDecodeTest` | |
| A page stays where it was behind another screen | `testComingBackDoesNotJumpToTheOpenedLine` | `ReadingTest.aPageStaysWhereItWasBehindAnotherScreen` | Android: a page opened at a line |
| Accessibility | `testSweep`, `testThemes`, `testAccessibilityAudit` | `AccessibilityTest` | Both: Reduce Motion, reading sideways |

### Listening

| Feature | iPhone | Android | Nobody has tested |
|---|---|---|---|
| Play a line, a bani, a whole book | `BookLogicTests`. `testFollowOffStopsTheHighlight` (a bani), `testPauseWithFollowOffKeepsThePlace` (a line), `testATappedLineLeavesTheSehajPaathsPlace` (Play all). The page turning with the voice: by hand, November 29 | `BookLogicTest`. `PlayingTest.aTappedLinePlaysAndLightsAndFollowOffPutsTheLightOut`, `aBookPlaysFromItsPageAndThePageTurns` | |
| A book that has ended starts over | `testPlayAfterTheBookEndsStartsItOver` | | Android: all of it |
| Play starts from the ang on screen, unless paused there | `testPlayStartsFromTheAngOnScreen`, `testBackOnAPagePlayStartsFromIt`, `testPauseWithFollowOffKeepsThePlace` | | Android: all of it. The code has the rule |
| The lit line and the lit word | `PlaybackLogicTests`, `DataDecodeTests` (each recording's line and word times). `testFollowOffStopsTheHighlight` (the line). The word by ear, December 1 | `PlaybackLogicTest`, `DataDecodeTest`. `PlayingTest` (the line), `RecordingTest.aKirtanThatWasFoundIsRecorded` (the word) | Both: Highlight each word switched off |
| Follow off and on | `testFollowOffStopsTheHighlight`. After a line was opened: `testPlayingEndsTheHoldOnAnOpenedLine` | `PlayingTest.aTappedLinePlaysAndLightsAndFollowOffPutsTheLightOut` | Android: after a line was opened |
| Previous and Next by line | `StepAndSetTests` | `StepAndSetTest` | Both: the buttons |
| Lock screen, headphones, calls | By hand, November 29: locked, the lock screen, Siri or a call | `PlayingTest.theLockScreenPlaysPausesSkipsAndStepsThroughASetOnly`, `playWorksAfterAndroidEndedTheService`. By hand on emulators, December 28: Play after 11 minutes locked, and Play from headphones after Android 8 closed the app | Numbers 7 and 13 in the list above |
| Speed, with the voice's own pitch | By hand, November 29 and December 1: 0.25x, 0.75x, 1.5x | | Android: all of it |
| Continue from the saved line | `PlaybackLogicTests`. `testPlayGoesToTheSavedLineAtOnce`. After closing the app by hand, November 29 | `PlaybackLogicTest`. `PlayingTest.playGoesOnFromTheSavedPlace`, `thePageGoesToTheSavedLineAtOnce` | |
| Another reciter, from the same line | `PlaybackLogicTests`, `BookLogicTests`. By hand, November 29 | `PlaybackLogicTest`, `BookLogicTest`. `PlayingTest.anotherVoiceCarriesOnFromTheSameLine` (a bani) | Android: in a book |
| Tradition length | `ReaderLogicTests`, `DataDecodeTests`. By hand while playing, November 29 | `ReaderLogicTest`, `DataDecodeTest`. `ReadingTest.theLengthChangesTheText`, from the one-time note | Android: a change while playing |
| Downloads | `DownloadProgressTests`. `testTheDownloadLineMoves` (and Stop), `testTheRowSaysWhatDidNotDownload`. A voice, a whole book, Remove: by hand, November 29 | `DownloadProgressTest`. `DownloadsTest`: a voice and Remove, Stop, a book a few files at a time, Cancel in the notification, three tries, what plays is kept | Both: too little room for a download. Android: waiting for Wi-Fi, a whole book with the phone locked |
| No internet | By hand, November 29 | `PlayingTest.withoutTheInternetItSaysSoAndPlayTriesAgain` (the messages) | |
| A recording with no timing (Dukh Bhanjani Sahib) | By hand, November 29 | | Android: all of it |
| The Sehaj Paath keeps its own place | `BookLogicTests`. `testATappedLineLeavesTheSehajPaathsPlace` | `BookLogicTest`. `PlayingTest.aLineLookedUpLeavesTheSehajPaathsPlaceAlone` | |
| Old downloads cleaned up at launch | `ListedFilesTests`, `UnlistedFilesTests`. By hand, November 29 | `ListedFilesTest`, `UnlistedFilesTest`. `DownloadsTest.aFileThisVersionDoesntListIsCleanedUp` | |

### Listening to kirtan, recordings, family voices, Learn

| Feature | iPhone | Android | Nobody has tested |
|---|---|---|---|
| Find by listening | `KirtanSearchTests`, `KirtanModelTests`. `testFindByListeningFindsAKnownKirtan`. Through the microphone: `PhoneTests.testKirtanInTheRoom` | `KirtanSearchTest`, `ResamplerTest`. `SpeechTest.aKnownKirtanIsFound`. Through the microphone: `PhoneRecordingTest.kirtanInTheRoom` | Both: the stop after two minutes |
| The paath pauses while it listens | By hand, December 5 | | Android: all of it |
| Record a shabad | `KirtanTimingTests`, `RecordingLevelTests`. `testRecordingAKirtanThatWasFound`, `testRecordingFromAPageWaitsForStart`. All five `PhoneTests` | `KirtanTimingTest`, `RecordingLevelTest`. `RecordingTest.aKirtanThatWasFoundIsRecorded`, `aRecordingFromAPageWaitsForStart`, `leavingTheAppPausesARecording`. `AudioTest.aRecordingThatCarriesOnHasNoJoin`. All three in `PhoneRecordingTest` | Both: Choose a recording, through the file picker |
| Nothing loses a recording | `testARecordingSurvivesTheAppClosing`, `testASaveThatFailsKeepsTheRecording`. `PhoneTests`: another app takes the sound, the microphone changes, the app is closed. By hand, December 31: an update from 1.1, a damaged list | `FamilyVoicesTest` (1.1.0's list, a failed save, a damaged list, one cut off). `RecordingTest.aSaveThatFailsKeepsTheRecording`, `aRecordingSurvivesTheAppClosing`. `AudioTest.theRecorderPausesAndItsRecordingIsSaved`. `PhoneRecordingTest.anInterruption`. By hand, December 31: the app really killed, and 1.2.0 installed over 1.1.0 with a family voice (the same files, listed, played and lit) | Numbers 1, 3, 4, 5 and 8 in the list above |
| My recordings: play, rename, remove | `testMyRecordings` | `RecordingTest.myRecordings`, `aBanisRecordingGoesOnFromItsPlace` | Both: Share from the "..." menu |
| Family voices | `PaathTimingTests`. Closing the sheet: `testClosingAFamilyVoiceStaysOnItsBani`. Recorded, timed, played, shared: by hand, December 5 | `PaathTimingTest`, `FamilyVoiceTimerTest`. `SpeechTest.aFamilyVoiceIsTimedAndLights`, `aRecordingInProgressIsntLostToATap`. `AudioTest.aFamilyVoiceIsKeptUnderANewNumberAndReplacesItsOwnOnly` | Both: the file picker, the Replace question |
| Learn | `LearnScorerTests` (one runs the model on real takes). A lesson, its marks, its place, a family voice: by hand, December 5 | `LearnScorerTest`, `LearnProgressTest`, `LessonLinesTest`. `SpeechTest.aLineRecitedRightIsLearned` | Both: a wrong word said aloud, Learn from here. iPhone: from memory. Android: a voice through the microphone |

### Settings and the rest

| Feature | iPhone | Android | Nobody has tested |
|---|---|---|---|
| English, Punjabi, Hindi | `testSweep`. `testPunjabiAndHindi` (Home's Find by listening row, and pictures). Every text has all three: by hand, December 31 | `StringsTest`. `ReadingTest.anotherLanguageChangesTheWordsAndTheLetters` (Hindi) | |
| Welcome pages, Help, About | `testSweep` opens each | `ReadingTest.theWelcomeShowsOnce` (to the end), `everyScreenOpensFromHome` (Help). `AccessibilityTest` opens Help and About | |
| Tablets | Every walk-through and sweep also runs on an iPad | Pictures in Punjabi, December 31 | Android: the walk-throughs on a tablet |
| No speech features under 2.5 GB of memory | | Seen on ab-api26-pixel2, which has 2 GB | |

## Reading the iPhone's results

`xcrun xcresulttool get test-results summary --path <bundle>` gives the totals. Exported attachments come with a manifest.json that says which test and picture each file is.

**A skip isn't a pass.** Look at why:
- Walk-throughs that listen need data/raw/kirtan-youtube. CLAUDE.md says how to get it.
- Four need the internet: the Hukamnama row, both Downloads ones, the end of the book. So does the speech model's first download on a new Simulator. The rest play the repo's own copies of the recordings when data/raw has them.
- `KirtanModelTests` and `testTheWholeChainOnARealTake` need the model in data/raw/tools. `DataDecodeTests` and a few others need data/app built.
- On a real iPhone 13 of the 28 skip: those that type (an Apple bug drops letters, FB24932647), read a file on the Mac, or would change favorites and downloads.

**The sweep**
- Share the work between Simulators by language. `TEST_RUNNER_SWEEP_SCREENS` takes names from `allScreens` in SweepTests.swift. It works for `testThemes` too.
- At the largest text size (AX-XL) it looks twice, the second time after a swipe up.
- `testThemes` checks contrast in English at the default size only.
- It doesn't open a set, All banis, the raags, the Dasam Granth, search results or the share card.
- Read "Sweep issues" first, then "Sweep, looked at before". Each flagged text has its own picture, "Flagged: ...".

**Flags looked at before.** Cut-off text fails unless someone has looked at that exact flag and found the text whole. Those are in AmritBaniUITests/SweepReviewed.swift, by device, language, size, screen and text. Most are Punjabi and Hindi words whose vowel marks reach past the line the audit measures. Look at the picture before adding one: some have been really cut off.

**Issues expected on purpose** are in the code with their reasons: `expected` in WalkThroughTests, `audit` in SweepTests, AuditRules.swift. In short:
- Previews of a line on Home and in lists, and the player's "Continue from" line, are cut short by design.
- The theme samples and the letters beside the size slider are pictures, drawn at one size.
- Gurbani lines grow by the app's own scale, which the audit can't see. The player stops growing at the first accessibility size, to leave room to read.
- The system's own title is kept for VoiceOver but not drawn.
- Text passing under a bar is measured against the bar.
- A button that's switched off may look dim.
- Rows cut by the edge of the Options panel or a scrolled page are flagged with no element.

**Contrast on glass.** Apple's audit misreads text on iOS 26's see-through glass. A flag counts only when the text's own pixels in the screenshot are under 4.5:1 too. What the pixels overrule is listed in "Contrast the screenshot overruled". Contrast runs in its own pass: on a real iPhone the full audit didn't say which text it meant.

**Used and brand-new Simulators show different screens:**
- On a new one Japji Sahib opens at its title, with no saved place. Learn shows its download note until the model is there.
- `-ABFavorites` leaves its favorites for later launches. `-ABClearRecordings` removes every recording of the test copy.
- The sweep pins the Hukamnama to December 6's. Its flags don't change with the day.
- A flag from a new state fails until someone looks at its picture.

**On a real iPhone**
- It has to be unlocked with its screen on. If not, the run times out at "enabling automation mode".
- Run only WalkThroughTests there. The sweeps are for Simulators. PhoneTests has its own script. The walk-throughs last ran on a phone on December 6, when there were six.
- PhoneTests' recordings land in the output folder. A good one is about -28 dB and on the right line at least 93% of the time ([record-shabad-spec.md](../record-shabad-spec.md)).
- `testTheMicrophoneChanging` proves something only when the script prints "its engine stopped".

### Titles on the small iPhone

The title on screen is hidden from VoiceOver. No audit can measure it. Names that fit on a 402-point iPhone were cut off on a 375-point one. Open the longest-named banis (67, 101 and 26) on "AB iPhone SE" at the default text size, XXXL and AX-XL. Look at the top bar.

## Reading Android's results

- A failed build stops every script, with "The build failed. Nothing was run." The phone scripts print the errors and stop too. Until December 31 three of them went on with the old app.
- `android-test.sh` prints every test and a total. Skipped ones count in the total.
- Five always skip there: `SweepTest`, `StoreScreensTest` and the three in `PhoneRecordingTest`, which have their own scripts.
- On Android 8 another 17 skip: `SpeechTest`, `RecordingTest`, four in `AudioTest` and `AccessibilityTest`. Its emulator has 2 GB of memory, too little for the speech features.
- The emulator needs the internet: the walk-throughs stream real recordings. It makes no sound.
- `android-sweep.sh` prints OK or what failed, then the number of pictures: 35, or 29 without the model and the kirtan. Running `SpeechTest` through `android-test.sh` first puts both there.
- It doesn't open Learn, Add a family voice or search results. `AccessibilityTest` leaves out those, Options, Find by listening and the welcome pages.
- The phone script prints how long the timing took, on a line with "PHONE".

## Tests that check less than their names say

| Test | What it really checks |
|---|---|
| `testHeadphonesNextLeavesAFamilyRecordingAlone` | The app's own Next. No headphones, no lock screen button |
| `testGoToTakesOnlyRealAngs`, on an iPad | It may tap Open twice, since the test tool moves the keyboard. One tap is enough for a person: checked with AXe, December 30 |
| `testPunjabiAndHindi` | The words of one Home row. The other screens are pictures |
| `ReadingTest.theLengthChangesTheText` | The label, the setting and the line counts in the data. Not the lines on the page |
| `ReadingTest.aLineIsKeptInFavoritesAndTakenOut` | The line is taken out in code, not by a tap |
| `ReadingTest.everyScreenOpensFromHome` | Five screens |
| `ReadingTest.theWelcomeShowsOnce` | The welcome has a way through to Home. It doesn't open the app again |
| `PlayingTest.withoutTheInternetItSaysSoAndPlayTriesAgain` | The two messages. It never taps Play again |
| `PlayingTest.theLockScreenPlaysPausesSkipsAndStepsThroughASetOnly` | The same commands through Android's media controller. The phone isn't locked |
| `RecordingTest.aRecordingSurvivesTheAppClosing` | The unfinished files are put back and the save is called by the test. The app isn't closed |
| `AudioTest.anotherAppTakingTheSoundPausesIt`, `PhoneRecordingTest.anInterruption` | The test asks for the sound from inside AmritBani. No other app, no call |

The walk-throughs for iPhone 1.1's fixes were each seen to fail on the code without the fix, all but the two about Downloads.
