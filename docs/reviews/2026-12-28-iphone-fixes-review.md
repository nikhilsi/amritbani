# iPhone fixes review: December 28, 2026

Independent, read only. Nothing was edited, built or run in a Simulator. Findings come from reading the code and the data. The test results quoted are from logs already in this scratchpad. Paths are under ios/AmritBani/AmritBani unless said otherwise.

Result: 1 must fix, 4 should fix, 10 nits.

## Must fix

**1. With Follow off, Pause in a whole book loses the listener's place.**
Views/Reader/PageReaderView.swift:80-85, 221-227 (`resumesHere`).

`resumesHere` turns false as soon as the player is paused and the line playing is on another page. It can't tell "the reader turned the page after pausing" (bug 2) from "the recitation moved on while the page stayed still". The second is what Follow off is for (spec 3.3: "the page stays still ... so you can read on your own"). In Master Darshan Singh Ji's first recording an ang lasts about 2.5 minutes, so nearly every pause with Follow off hits this.

- a. Follow off, reading Ang 10, the paath is on Ang 12. Tap Pause, then Play. The slider goes away, Previous and Next turn off, and Play starts at the top of Ang 10 (`start(.page)`). The new place overwrites the book's place within 5 seconds.
- b. The same during a Sehaj Paath: `start(.page)` loads with `sehaj: false`. The Sehaj Paath's own place stays where it was paused, and what's heard from then on no longer moves it, with nothing said.
- c. Follow off, the stream fails on Ang 12 while Ang 10 is open. `isPlaying` is false, so the bar gets `isLoaded: false` and hides `playback.problem`. The paath stops with no reason shown, and "tap Play to try again" is gone.
- d. Follow off, paused: drag the slider, or tap Next, to a line on another page. The bar drops to its state before the first Play. If the old saved line is on this page it says "Continue from: (old line)", but `start(.resume)` calls `saveNow()` first, so Play goes to the slider's place. If the old line isn't on this page, the slider's place is thrown away.
- e. The same with Follow on while a line opened from search holds the page.

Fix: decide by what the reader did, not by where the line is. Keep a state such as `leftPlace`: true when the page is turned by hand while paused, or when the page opens with the book paused on another page; false when playback starts, pauses or fails with this page open, or on a seek. Then `resumesHere = isLoaded && (playback.isPlaying || !leftPlace)`. Show `playback.problem` whenever `isLoaded`. Add a UI test: Follow off, play past a page turn, pause, play, and the position carries on.

## Should fix

**2. Stop, then Download at once, leaves the stopped downloads running.**
Services/DownloadStore.swift:285 (`stopAll`).

The listing's block skips every task whose track is in `starting`. After Stop then Download, `starting` holds the new call's tracks, so the old tasks are not cancelled. They are already in `bulkDone`, so each downloads in full over Wi-Fi and is thrown away when it lands, beside the new copies: up to 3.2 GB twice. The window is the time `getAllTasks` takes, so it needs a fast second tap. That is easy to do by accident: with nothing stored yet, Download appears where Stop was. The code before this change cancelled them always. The comment says this exact case is handled.

Fix: `where self.bulkDone.contains(id) || (self.bulkTasks[id] == nil && self.starting[f.track] == nil)`. New tasks are never in `bulkDone`.

**3. A Hukamnama line can be shared with the wrong ang.**
Views/Hukamnama/HukamnamaView.swift:22-25, 54 (`sharePlace`).

Every line's card and text carry the ang of the Hukamnama's first line. In data/app, 1,120 of 5,542 shabads run onto a second ang, so on about one day in five some lines go out citing the wrong one. The pinned test Hukamnama is all on Ang 722, so no test shows it.

Fix: work out the place per line, `dataService.index?.locate(item.line.id)`, with the first line's as the fallback.

**4. The new UI tests erase things on Nikhil's iPhone, and one can fail by itself.**
AmritBaniUITests/WalkThroughTests.swift:184, 230, 246-278. The test plan runs these on his iPhone before a build goes out.

- `-ABFavorites ""` (line 230) and `-ABFavorites 20` (line 184) are saved for good (AppSettings.swift:58-59), so they replace the favorites on the phone. Only the Simulator sweeps used that flag before.
- `testTheDownloadLineMoves` ends with `-ABRemove dasam-dgs`, which deletes every Dasam Granth recording on the phone, including those kept from listening before the test.
- `megabytes()` reads "Downloading: Zero KB of 3.2 GB" as 3,200, because "Zero" isn't a number. ByteCountFormatter does write "Zero KB" for 0 (checked). If the first reading is at zero, the test fails. `continueAfterFailure` is false, so Stop never runs, and the 3.2 GB download carries on in the background session after the app ends.
- A line that never appears is skipped, not failed, so the test can't catch the row failing to show at all. It skipped in t-new.txt and t-new2.txt.

Fix: run these three on the Simulator only (`XCTSkip` on a device), stop and remove in `addTeardownBlock`, and read "Zero" as 0.

**5. A download that gives up still says nothing (inventory b, bug 4: half fixed).**
Services/DownloadStore.swift:43, 370, 397.

The three tries work. After the third, or when the phone has no room to place the file, the track goes into `failed`, and nothing in the app reads `failed`. The row goes back to "x of y" and Download, as before.

Fix: either show it on the row, with words Nikhil approves, or remove `failed` and record bug 4 as "retried, still silent".

## Nits

6. **Learn's Right and Slipped colors are now close in two themes.** Theme/AppTheme.swift:48, 74. Color difference (CIEDE2000) between the two: Lotus 9.3, was 26.5; Parchment 13.5, was 26.7. The symbols still differ, so the rule about color holds, but a slipped word no longer stands out at a glance. A redder slipped color in those themes would help. The contrast script checks only against the page and card.
7. **A small window remains in `refreshQueued`** (DownloadStore.swift:86, 95). `asked = calls` includes a call whose tasks are still being made. If the listing is taken before the last tasks are made, and its block runs after they're recorded, those last tasks leave `queued`. They still land. Fix: when `starting` isn't empty, use the lowest call in it, minus 1.
8. **"Waiting for Wi-Fi" on cellular for a recording that is arriving.** `queued` includes `handed`. On cellular, play a bani, tap Download for its voice, open Learn: it says "Waiting for Wi-Fi" (LessonView.swift:103) while the play-ahead download brings the file. Fix: also require that `downloading` doesn't contain the track.
9. **The old item's other failure path isn't checked** (PlaybackService.swift:514-520). The end and failed-to-end notices don't compare their item with `currentItem`. Comparing `note.object` closes it. Also, `ObjectIdentifier` of a freed item can be reused; a weak reference to the item is safer.
10. **"129 MB" is still said once** (KirtanModelStore.swift:108): the Not enough space message uses the raw size.
11. **Opening at a shorter length doesn't scroll to the line the bar names** (BaniReaderView.swift:197-198). `rows[row]` is nil there. Use `continueRow` in both places.
12. **"Downloading" can stand still for a handed recording.** Play-ahead bytes don't bump `progressTick`, so when that's the only one left the line waits for it to land.
13. **Next or Previous bani in a paused set still starts downloads** (PlaybackService.swift:354, `jump`). Unchanged, but the new rule is "nothing downloads until it plays".
14. **The download rules that matter have no tests:** the listing merge, the stop filter, the count of tries. `maxTries` is never asserted. ShirdiVani's review had its merge moved into DownloadProgress with three tests; this copy left that out. `takeTimings` and `resumesHere` have none either.
15. **"Hold your phone near kirtan"** and a few Help lines still say phone on the iPad. Only the three "iPhone" strings got variations.

## Listed bugs not fully fixed

- a2: fixed for a page turned by hand while paused; brings finding 1.
- a6: fixed; brings finding 3.
- b2: not changed, with the reason in the code comment. Stop still keeps little.
- b4: retried, still silent (finding 5).
- b7: fixed but for nit 7.
- b14: not changed for sets. A finished set still restarts its last bani.
- b16: fixed for the status path only (nit 9).
- b18: one text left (nit 10).
- a10, a12, a19, a20: not touched. The inventory marks a10 and a19 as maybe intended.

## Checked and found sound

- **Cellular:** every retry and every handed-over recording goes through the background session, which refuses expensive networks. No new path to cellular.
- **Retries:** three in all, then they stop. A handed recording goes over once. The play-ahead completion can't both restart and hand over the same recording, since `startNext` drops anything the background session has.
- **Stuck rows:** `starting`, `handed` and `bulkTasks` are each cleared on every ending found: landed, failed, cancelled, stopped, or finished before the tasks were recorded.
- **Stop while tasks are being made:** each is cancelled when recorded. A later Download call keeps its own.
- **Remove:** stops the play-ahead fetch, clears it from waiting, and deletes a file that lands meanwhile.
- **Counting:** each recording counts once, never past its size, never back. The figures written while a row is drawn aren't observed, so there is no redraw loop.
- **Observation:** the recorder's watcher pauses first and watches again after, so it can't loop. The Hukamnama monitor asks only on offline to online and ends on success. The Wi-Fi monitor publishes only changes.
- **Caches:** family timings aren't cached, so a new or removed recording can't go stale. Page order and page cache stay in step. A line asked for before the index loads isn't cached as missing.
- **Family voices:** `takeTimings` runs after the timing file is written. The import checks for closing before it saves.
- **Sets:** `replacePlaylist` paused, then Play, now orders the downloads it used to miss.
- **Search:** exactly two lines have no Gurmukhi (75028 and 105805), so nothing else is hidden.
- **String Catalog:** valid JSON, "ipad" and "other" present in English, Hindi and Punjabi for all three strings, the "other" text unchanged. The Hukamnama place strings already existed.
- **Contrast script:** passes, slipped 5.0:1 or better in all themes.
- **Tests:** the logs show 88 logic tests passing. On the old code three of the new UI tests failed on the first run and a fourth on the second, as they should.

Not checked: anything needing the app running, how long `getAllTasks` takes with 1,430 tasks, and iOS 17 and 18.

---

# Answers

All 15 findings are accepted. 13 are fixed, 1 waits on words from Nikhil (5) and 1 stays as it is (15).

1. **Pause with Follow off loses the place: fixed.** Play now goes by what the reader did, not by which page the line is on (`leftPlace` in PageReaderView). It turns true when the reader turns the page by hand while the book is paused, or opens a page with the book paused elsewhere. Playing, pausing or a failure with the page open turns it false. The message for a failed stream shows, since a failure counts as a pause. New walk-through: testPauseWithFollowOffKeepsThePlace. It fails on the version reviewed and passes on the fix.
2. **Stop, then Download at once: fixed.** A task already marked as stopped is always cancelled (`DownloadProgress.stops`), with a test.
3. **The wrong ang on a shared Hukamnama line: fixed.** The place is worked out per line.
4. **The tests' side effects: fixed.** The three tests run on the Simulator only. The download test removes what it fetched in a teardown, however it ends, reads "Zero KB" as 0, and fails when the row never says it's downloading.
5. **A download that gives up says nothing: words drafted for Nikhil.** The store knows which recordings failed (`failed`); the row shows it once the words are approved.
6. **Right and Slipped too close in two themes: fixed.** Slipped is now a deep red in Parchment and Lotus and a salmon in Dusk. All pass 4.5:1 on the page and on cards.
7. **The small window in the listing: fixed.** A call still making its tasks counts as made since the listing.
8. **"Waiting for Wi-Fi" while a recording arrives on cellular: fixed.**
9. **The end and failure notices: fixed.** Each compares its item with the one playing, through a weak reference.
10. **"129 MB" in the Not enough space message: fixed.**
11. **Opening at a shorter length: fixed.** The page scrolls to the line "Continue from" names.
12. **The line standing still for a recording left to play-ahead: fixed.** It's looked at twice a second.
13. **Next in a paused set starts downloads: fixed.** They wait for Play.
14. **Tests for the download rules: added.** The listing, the stop rule and the tries are plain rules in DownloadProgress with tests. `takeTimings` was checked in the Simulator with a one-off test: a four-minute recording chosen before its timing was done played dark, then lit by itself 28 seconds later.
15. **"Hold your phone" on the iPad: stays.** The word fits either device well enough, and it's approved.

Listed bugs left for Nikhil, since they may be on purpose or need words: list a's 10, 12, 19 and 20, and list b's 4 (the words) and 14. List b's 2, all files starting at once, stays: iOS wakes a closed app only when every file is done, so a few at a time would stop with the phone locked.

A second review of these fixes is below.

---

## Second review of the iPhone fixes, December 28, 2026

Read only, at commit d7bdb1f. No builds, no Simulators. Findings come from reading the code and data; test results are from logs already in this scratchpad. Paths are under ios/AmritBani/AmritBani unless said otherwise.

Result: 0 must fix, 1 should fix, 9 nits.

### Should fix

**1. Coming back to an ang can start the paath from another ang again (bug a2, by another road).**
Views/Reader/PageReaderView.swift:153-159 (`onAppear`), 258 (`onChange(of: playback.isPlaying)`).

`leftPlace` is worked out once, when a page view first opens. A page view stays alive under other screens, and nothing works it out again when the reader comes back.

- Follow off. Play on Ang 12, then Pause, so `leftPlace` is false.
- Tap the heart, open a favorite on Ang 500, play it, pause it. Go Back twice to Ang 12.
- `leftPlace` is still false. The bar shows Ang 500's position, and Play carries on at Ang 500 while the page shows Ang 12. Help says Play starts from the ang on screen.

With Follow on it also happens when the first page was itself opened at a line and never played there, since the hold stops it following. There Play then turns the page to Ang 500.

The code before this fix got this right, since it compared the pages. Line 258 has the same gap: its comment says "with this page open", but it isn't limited to the page on screen. If iOS runs it for a covered page (not checked), a true `leftPlace` is cleared too.

Fix: don't just compare pages in every `onAppear`. That would bring back the first review's finding 1 for a reader with Follow off who opens Settings and comes back. Let PlaybackService keep the ID of the page view that last started it (set in `start`, `playFrom` and `onResume`; `awakeHolder` would do as the ID). On coming back, if a different page view started it meanwhile, work out `leftPlace` as on first opening. Add a walk-through for the steps above.

### Nits

2. **`leftPlace` stays true when the page goes back to the paath by itself** (lines 178, 199). Paused, page turned by hand, then Follow off and on, or a skip from the lock screen. The right page shows, but the bar keeps "Continue from" with no slider. Clear it in `onChange(of: number)` when `playingPage == number`.
3. **"Continue from" can still name one line and play another.** Paused on Ang 12, Follow off, slider moved to Ang 14, page turned to 13 and back to 12. The bar names the old line on 12, but `start(.resume)` saves first and plays Ang 14. Saving the place on a seek while paused fixes it.
4. **`watchHanded` can run twice.** Download, Stop, Download within half a second while the same recording is still coming: the first loop is asleep, wakes to find the recording handed again, and carries on beside the second. Both end together. The only effect is extra redraws. Keep the task and cancel it first.
5. **The download test's clean-up may not run after a failure (suspected).** WalkThroughTests' `testTheDownloadLineMoves` is now async with `continueAfterFailure = false`. XCTest stops a failed test by throwing an Objective-C exception, which I recall can crash the runner in async tests; then no teardown runs and 3.2 GB keeps downloading. A plain test with an expectation for the internet check avoids the question. Not verified.
6. **The `asked` figure in `refreshQueued` has no test** (DownloadStore.swift:87). The test passes 4 by hand, so undoing the fix for the first review's finding 7 would still pass. Move the line into DownloadProgress.
7. **A family voice can still resume partway with no "Continue from".** Family voices use one recording at every length. A place past the last line shown at a shorter length gives no line to name, but Play resumes by time.
8. **Two texts still call Slipped orange:** docs/release-1.1.md:17 and the comment on `slippedColor`. It is now red in two themes and salmon in one.
9. **The test plan is behind:** it says 88 logic tests (I count 91), and item 7 leaves out testPauseWithFollowOffKeepsThePlace.
10. **`jump` returns before setting `downloadsDue` when the next recording can't be opened** (PlaybackService.swift, `jump`). A later Play that works then downloads nothing ahead. Very rare.

### Are the answers true?

- 1: true for a page that stays open. Not for one come back to (finding 1 above).
- 2, 3, 6, 7, 8, 9, 10, 11, 12, 13: true in the code.
- 4: true, with the doubt in nit 5.
- 5: true. `failed` is still not shown anywhere, and it waits for words.
- 14: true for the listing, Stop and tries, but for nit 6. I couldn't repeat the one-off `takeTimings` test; its log shows a pass.
- 15: true, left as it is.

### Checked and found sound

- **`leftPlace`:**
  - Follow on turning the page while playing: it's false and stays false.
  - Follow off with Pause, a failed stream, a slider drag or Next: the place, the position and the message all stay.
  - Opened from search with the book paused elsewhere: Play starts there. With the book playing: Pause then Play carries on, and the hold ends.
  - Page turned back to where the paath is: the slider returns.
  - Voice changed while paused: the player unloads, as before. While playing: it carries on.
  - Lock screen Play while the reader is on another page: it carries on from the paath's place, and Pause in the app keeps it.
  - Sehaj Paath: Pause then Play keeps it going. Only starting from another page leaves it, as before.
  - Home's Continue and the book's Continue open with it false.
- **`running`:** keeps what was recorded since, drops ended and stopped tasks, and can't leave a row stuck, since `ended` clears each task.
- **`stops`:** cancels every task already stopped, and never one from the new call.
- **`watchHanded`:** ends when the recording lands, fails, is handed over, stopped or removed, and when the store goes.
- **`jump`:** paused, it waits for Play; playing, it orders downloads at once. The end of a recording clears the flag.
- **`observeItem`:** in all three places `currentItem` is set before the item is observed. A queued item that failed earlier gets a fresh item, and one that fails during the change-over is reported by the first look. After a failure or `stop()`, `currentItem` is nil, so late notices do nothing.
- **Hukamnama place:** by line, with the first line's as the fallback.
- **Opening scroll past the last shown line:** it stays at the top. For the catalog's recordings Play starts at the top too, so they agree.
- **Colors:** Right and Slipped are now well apart (difference 23.7 or more in every theme), and the contrast script passes.
- **The new tests can fail:** testPauseWithFollowOffKeepsThePlace failed on the reviewed version (t-prev.txt) and passed on the fix. The DownloadProgress tests check exact results.

Not checked: whether iOS runs `onChange` for a covered page, and nit 5.

---

## Answers to the second review

1. **Back on an ang, Play started from another ang: fixed.** The player remembers which page's screen last started it. A page the reader comes back to checks again where the paath is, unless it was the one that started it. New walk-through: testBackOnAPagePlayStartsFromIt. It fails on d7bdb1f and passes on the fix.

The nits:
- `leftPlace` ends when the page and the paath meet again, however that happens: fixed.
- "Continue from" and a slider moved while paused: fixed. The place is saved when the reader leaves its page.
- `watchHanded` running twice: fixed.
- The download test's async setup: fixed. It's a plain test now, and its teardown runs after a failure.
- `asked` has a test: `DownloadProgress.asked`.
- A family voice saved past the last line shown: "Continue from" gives the time.
- The docs say what the colors and counts are now.
- `jump` sets `downloadsDue` first: fixed.

---

## The approved words and the "didn't download" row (563d552)

A third, short review by another agent. Nothing must be fixed. One should-fix, now fixed: the row forgot which recordings didn't download when iOS closed the app, so the list is kept across launches. Nits, all fixed: ਦੁਬਾਰਾ and दोबारा for "try again", as the player's message has; downloads cut off by swiping the app away count as not downloaded; a sentence in the test plan. The Punjabi and Hindi are otherwise sound, ਪਦ for "word" included.
