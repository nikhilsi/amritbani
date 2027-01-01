# AmritBani test plan

**Started:** December 5, 2026 (#714). This is the list of everything the app does, from the spec ([docs/spec.md](../spec.md)) and the feature specs, with how each part is tested. It's also the current feature list: when a feature changes, this file changes in the same commit.

## How we test

Each layer catches a different kind of problem.

| Code | Layer | What it catches | Runs |
|---|---|---|---|
| L | Logic tests (`cd ios/AmritBaniTests && swift test`, 108 today) | Wrong rules: timing, search, scoring, playlists, places | Every change |
| D | Data checks (`scripts/validate_app_data.py`, pipeline tests, contrast check) | Missing or broken text, timings, word times, colors | Every data build |
| U | UI tests (`AmritBaniUITests/WalkThroughTests`, 28 walk-throughs) | A feature that doesn't work when a person uses it | Every change to a screen; all of them, on an iPhone and an iPad Simulator, before a build goes out. On Nikhil's iPhone when he asks for it |
| S | Sweeps (`AmritBaniUITests/SweepTests`) | Cut-off text, missing labels, small tap areas and poor contrast, in any theme, language or text size, on iPhone and iPad | Before a build goes out |
| E | Claude exploring with AXe, and looking at the sweeps' screenshots | Things that don't fit together: an icon here but not there, wording, layout | Before each phone round |
| P | Phone round with Nikhil | What needs a person: the real microphone in a room, sound, feel | Before a build goes out, smaller than before |
| R | Independent code review (an Opus agent) | Bugs in the code itself | Every change |
| C | Promise check | A build that doesn't match the spec, the store listing or what Nikhil told testers | Before every build goes out |

"Today" below says what covers a feature now. "Plan" is what the setup adds. Where no automatic test can reach (sound through the air, how something feels), the plan says P.

## Home and finding things

| Feature | Today | Plan |
|---|---|---|
| Home: the header, Continue, Hukamnama, the Find by listening row, My recordings once there is one, the sets, All banis, the two books | P (rounds 4 to 7) | U: each row opens its screen. S |
| Sets: Morning, Evening, Night, For hard times, For peace; Play all moves bani to bani | L (playlists), P (round 2) | U: a set's screen opens and plays |
| All banis, in the library file's groups | P (round 4) | U: opens, a bani opens from it |
| Sri Guru Granth Sahib Ji by raag then ang; Go to an ang | P (rounds 3, 4) | U: raag to ang to the page |
| Dasam Granth by composition then page; Further compositions | P (round 7) | U |
| Today's Hukamnama: fetched, kept, shown offline with its date | P (round 9) | U: opens; offline shows the last one |
| Search by first letters, Roman letters or English; results open at the line; Back keeps the search, the house clears it | L (SearchLogic), P (rounds 4 to 6) | U: "ssnh" finds Ang 1 and opens it (Simulator; no typing on the iPhone yet) |
| The search choices box above the bottom search field | R, screenshots | U: the box shows when search opens. S: themes, large text, sideways, iPad |
| Favorites: touch and hold a line to save; the heart opens Favorites, with My recordings beside them (#804) | P (round 4) | U |
| Share a line as a picture card | P (round 4) | U: the share sheet opens |

## Reading

| Feature | Today | Plan |
|---|---|---|
| Gurmukhi in Sant Lipi, every character drawn | D (character list), a character-check screen | S: the character-check screen in each theme |
| Roman or Hindi letters, a translation and translator picker, Punjabi word meanings, English when a translation is missing | L (ReaderLogic) | U: switching each in Options changes the page |
| Pause marks (visraam), shown lightly, with a switch | L, D (contrast) | U |
| Text size; it follows the iPhone's text size | Simulator check (Dec 5) | S: largest sizes; U: the size buttons |
| Four themes with a highlight color each | D (contrast) | S: every main screen in each theme |
| Pauri and shabad breaks | P (round 3) | S (screenshots) |
| Accessibility: the margin bar on the lit line, Reduce Motion, VoiceOver labels | R | S: Apple's accessibility audit on every main screen |

## Listening

| Feature | Today | Plan |
|---|---|---|
| Play a line, shabad, bani, set or whole book | L (playlists), P | U: Play on a bani and a book page |
| The lit line and the lit word; Settings' Highlight each word | L (word times), P (round 10) | U: a line is lit while playing; off in Settings leaves the line lit |
| Follow on scrolls and lights; off does neither; on jumps back | R, Simulator screenshots | U: off, nothing lit; on, the line is lit and in view |
| Tap a line to play from it; Previous and Next by line | L, P (round 2) | U |
| Lock screen, Control Center, headphones; calls and Siri pause | P (round 1) | P (no automatic way to lock a device in a test) |
| Speed from 0.25x to 2x, natural pitch, kept after a pause | P (rounds 1, 3) | U: the speed changes and stays. P for the sound |
| Continue where you stopped, by line, after a voice or length change | L (places), P (rounds 3, 9) | U: play, close, reopen, Continue |
| Several reciters per bani and per book; the fallback when a voice lacks a length | L (voice rule), P (rounds 1, 2, 9) | U: choosing another voice keeps playing |
| Tradition length: SGPC, Medium, Taksal, Buddha Dal; the one-time note | L (length filter), P (round 9) | U |
| Downloads: per voice and whole books, Wi-Fi only, free-space check, remove | P (round 8) | U: the Downloads screen lists and removes. P for real downloads |
| Recordings with no timing (Dukh Bhanjani Sahib): text shown, nothing lit | P (round 4) | U |
| The Sehaj Paath place, apart from browsing | L, P (round 3) | U |

## Find by listening, family voices, Learn

| Feature | Today | Plan |
|---|---|---|
| Find by listening: the one-time model download, listening, the top three, Likely, tap opens at the line | L (search and model match Python), Mac trials, P (round 11) | U: fed a known kirtan file (`-ABListenFile`), Ang 201 shows as Likely. P for the real microphone |
| The paath pauses while listening; the person taps Play after | R, P (round 11) | U |
| Family voices: add by recording or choosing a file, the timing, playing as a voice | L (PaathTiming matches Python), Simulator timing, P (round 11) | U: add from a file (`-ABTimeVoice`), it plays with lines lit, Remove asks first. P for recording |
| Record a shabad (#804): from Find by listening with what was already heard, from a page with Start or a file, the name filled in and selected, the lines and words of kirtan with its repeats | L (KirtanTiming matches Python), the trial, U: a known kirtan is found, recorded, paused, named, played with a line lit, and its card is on the ang; from a page it waits for Start; one cut off by the app closing is there at the next launch; a save that fails keeps it | PhoneTests: kirtan through the microphone, an interruption, the microphone changing. P for headphones, the phone locked, and a live kirtan |
| My recordings, beside Favorites and from Home: play, Rename, Share, Send to Nikhil (test builds), Remove | U: opened from Home, renamed, played, removed; empty after | S |
| Learn: the button's states, a lesson, marks, tips, from memory, progress, a family voice | L (LearnScorer), Mac trial, P (round 11) | U: a lesson opens on line 1 and Next line moves on. P for a learner's voice |

## Settings and the rest

| Feature | Today | Plan |
|---|---|---|
| The whole app in English, Punjabi or Hindi; the Language row and its hint | R (language review), P | S: every main screen in Punjabi and Hindi, flagging cut-off text |
| Onboarding, Help, About | P | U: each opens. C: Help matches what the app does |
| Settings rows | P | U |
| The launch clean-up of old downloads | L (its list), P (round 6) | L |

## The UI tests

Run them all: `cd ios/AmritBani && xcodebuild test -project AmritBani.xcodeproj -scheme AmritBani -destination 'id=<Simulator or iPhone>'`. On a phone add `-only-testing:AmritBaniUITests/WalkThroughTests`: the sweeps are for Simulators, and PhoneTests has its own script. Read results with `xcrun xcresulttool get test-results summary --path <bundle>`, and the screenshots with `export attachments`.

**Walk-throughs (WalkThroughTests):**

1. Follow: Japji Sahib playing; Follow off leaves no line lit; Follow on lights the line and brings it into view. On the Simulator it plays the repo's own copy of the recording (identical to the one online, by checksum), so the network can't fail it.
2. Find by listening: open it from the Home row, feed the Thir Ghar Baiso recording, and check Ang 201 shows as Likely. Simulator only.
3. Search: "ssnh" with First letters finds Ang 1, and the result opens the page. Simulator only (Apple's typing bug on devices, FB24932647).
4. Languages: Home, a bani and Settings in Punjabi and Hindi, with screenshots kept.
5. Accessibility: Apple's audit on Home, Japji Sahib, Settings and Find by listening, in all four themes.
6. Leaving Home with search open: open search, tap the Hukamnama row, then the house; search stays closed with no keyboard. iOS used to turn it back on (found in ShirdiVani's copy of Home, Dec 5).

7. The 1.1 fixes (Dec 28): Play starts from the ang on screen; playing ends the hold on a line opened from Favorites; coming back to a page doesn't jump to the opened line; the Hukamnama's lines have the touch and hold menu, and Home's row has no Roman letters in Punjabi; the Downloads line moves and Stop ends it (this one uses the internet); Pause then Play with Follow off keeps the place; back on a page after playing another ang, Play starts from the page. the Downloads row says how many recordings didn't download, after three tries of each, and still says so after a relaunch; Play after a set or a book ends starts it over; Next on headphones leaves an open family recording alone; a tapped line leaves the Sehaj Paath's place. Each was run on code without its fix too, and fails there, except the two on Downloads.
8. Also for 1.1: a bani chosen after its set ended plays itself; closing Add a family voice stays on its bani; Go to an ang takes only real angs; Play goes to the saved line at once; a search with very many results says it stops at 200 lines (the last two Dec 30).
9. Recording a shabad (#804, Dec 31): a kirtan that was found is recorded, paused, named and played with a line lit, and its card is on the ang; from a page it waits for Start; one cut off by the app closing is there at the next launch; a save that fails keeps the recording; My recordings opens from Home, renames, plays and removes.

**Sweeps (SweepTests):** twenty screens and sheets (Onboarding, Home, Japji Sahib, Ang 618, a long-named bani, Options, Learn, Add a family voice, Find by listening, Settings, Downloads, My recordings (with and without any), a recording, an ang with one, Record this shabad, Favorites, Hukamnama, Help, About). `testSweep` runs each in English, Punjabi and Hindi at three text sizes (default, XXXL, AX-XL), with a screenshot and Apple's audit for cut-off text, labels and tap areas. At AX-XL it looks again after one swipe up, since the first screenful hides the rows lower down. `testThemes` runs each in all four themes for contrast. To share the work, give each Simulator its own languages with TEST_RUNNER_SWEEP_LANGUAGES (for example `pa,hi`). Run both on an iPhone and an iPad Simulator, then look at the screenshots at the two largest sizes: on Dec 5 the eye found broken Downloads rows the audit didn't flag.

**Titles on a small iPhone:** the drawn screen title is hidden from VoiceOver, so the audits can't measure it. Before a build, open the longest-named banis (67, 101 and 26) on "AB iPhone SE" (375 points wide) at the default size, XXXL and AX-XL, and look at the top bar. On Dec 6 long names were still cut off there after they fit on a 402-point iPhone.

**State that changes the screens:**
- A fresh Simulator differs from a used one. Japji Sahib opens at its title with no saved place, Learn shows its download note until Find by listening's model is downloaded, and `-ABFavorites` (the Favorites screen) saves two favorites for later launches.
- The sweep pins the Hukamnama to Dec 6's (`-ABHukamnama`), so it doesn't change with the day.
- New flags from a different state fail until someone looks at their pictures.

**Expected issues** are written in the tests with their reasons (WalkThroughTests' `expected`, and AuditRules.swift, which both share). Two need a word:
- Apple's contrast audit misreads text on iOS 26's see-through glass. When it flags contrast, the test measures the text's own pixels in the screenshot (the two largest color groups in each text's frame, and the faintest text in a row), and the pixels decide. What they overrule is listed in the "Contrast the screenshot overruled" attachment.
- Text flagged as cut off fails, unless a person has already looked at that exact flag and found the text whole: those are in AmritBaniUITests/SweepReviewed.swift and listed again in "Sweep, looked at before". Most are Punjabi and Hindi words whose vowel marks reach past the line the audit measures. Looking at each one on Dec 5 found the Family voices title really cut off in Punjabi and Hindi; screen titles now shrink to fit. A new flag needs a look at its screenshot before it goes on the list.

**Recording on a phone (PhoneTests):** `scripts/phone-recording-tests.sh <phone> <folder>` plays a kirtan from the Mac's speakers, runs these on the iPhone lying beside it, and copies the recordings back to compare. Five tests: kirtan in the room, with another app in front for a while; another app taking the sound, as a call does, for both ways of recording; the microphone changing, as with EarPods; and the app closed in the middle. Ask Nikhil first. On December 31 they found two things no Simulator shows: recordings from Find by listening far too soft, and a recording started over after a call. Run them when anything that records changes.

**Device run:** the same tests on Nikhil's iPhone (an iPhone 18 Pro Max since December 31; the results below are from an iPhone 15 Pro). Dec 6: 4 passed, 2 skipped as planned (Find by listening reads a file on the Mac; typing is blocked by Apple's device bug). The phone must be unlocked with its screen on, or the run times out "enabling automation mode". On the phone the full audit lost the element on contrast flags, so the audit now runs contrast in its own pass, with the same pixel check as the sweeps. The search test on Home skips when today's Hukamnama hasn't loaded, since it comes from the internet.

## What still needs a person

- A double press on headphones while a family recording is open: it must not close the sheet. It may skip the paused paath by 15 seconds.
- A live kirtan in a hall, and headphones in and out while recording. PhoneTests covers a kirtan from speakers.
- A recording going on with the phone locked.
- How the recitations sound, at every speed.
- The lock screen, Control Center, headphones and the car.
- Whether it feels right.

## Android (#675)

The Android app follows the same list. What's different is how it's run:

| Code | On Android | Run it |
|---|---|---|
| L, D | Unit tests: the Swift tests' cases and fixtures, checks over all the built data, every text in three languages | `cd android/AmritBani && ./gradlew testDebugUnitTest` |
| U | Walk-throughs on the emulator, with real recordings: PlayingTest, ReadingTest, DownloadsTest, AudioTest, SpeechTest, RecordingTest | `scripts/android-emulator.sh start ab-api37-pixel8a`, then `scripts/android-test.sh` (or name the classes) |
| S | Google's accessibility checks on 13 screens in Sattva and Dusk (AccessibilityTest), and pictures of every main screen to look at | `scripts/android-sweep.sh <en, pa or hi> <theme> <text size> <folder>` |
| Colors | The same contrast check, which also fails when Android's colors differ from the iPhone's | `python3 scripts/check_theme_contrast.py` |

- Before a release: all of it on Android 17, the walk-throughs again on Android 8 (ab-api26-pixel2), a look at the tablet and at the 16 KB image, and the shrunk release build opened and played, since shrinking can break what debug builds hide.
- When anything that records or listens changes: `scripts/android-phone-recording-tests.sh <serial> <folder>`, three tests on a real phone with kirtan from the Mac's speakers. Ask Nikhil first. On December 31 it found the microphone left on after leaving the app, which the emulator's walk-through had missed.
- The emulator needs the internet and stays silent. It uses port 5576 only.
- Android 8's emulator has 2 GB of memory, so the speech features don't show there, as planned for small phones.
- Debug builds take launch options for tests (TestLaunch.kt), as the iPhone's `-AB` ones.

**Still needs a person on Android:** kirtan and paath heard by a real microphone across a room, headphones and the car, how it sounds, how fast the speech model is on a cheap phone, and TalkBack.
