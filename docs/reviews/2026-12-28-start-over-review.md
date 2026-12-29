# Play starts a finished set or book over: reviews, December 28, 2026

The change (Nikhil, Dec 28: "yes, start from the beginning"): once a set or a whole book has played to its end, Play starts it again from its first bani or recording. An independent agent read it twice.

**Answers.** First pass: 1 to 6 and 8 are fixed as suggested. 7 stays: a new voice chosen after the end counts as choosing something, so Play plays the page being read, the same as in 4. Second pass: 1 and 4 are fixed. 2, 3 and 5 stay; they need an unlikely order of taps and lose nothing.

**Not changed, for Nikhil first,** since both are older than this change:
- A line tapped in the recording now playing moves the Sehaj Paath's place, though a tapped line is meant to leave it alone.
- Previous or Next on headphones, while a family recording or a lesson is open inside a set's player, moves the set and closes the sheet, and the recording with it.

---

## Review: Play starts a finished set or book again (`startsOver`)

Read from the code only. Nothing was built or run, so the scenarios below are traced, not seen on a screen.
Paths are under ios/AmritBani/AmritBani. Line numbers are from the working copy.

### Must

### 1. Anand Sahib opened after the Morning set ends plays Japji Sahib

- Scenario A: Morning plays to its end. Go Home, open Anand Sahib from Banis or search, tap Play. `isLoaded` (BaniReaderView 132) only compares the bani and the recording, so the bar treats the finished set as this page. Play calls `toggle()`, and `play()` restarts the set. Japji Sahib plays while the page still shows Anand Sahib, since only SetPlayerView follows `jumps`.
- Scenario B: after the end, tap Anand Sahib's row in the Morning list, then Play. The page changes to Japji Sahib.
- Both break "choosing something else after the end still plays there". Before this change both played Anand Sahib.
- Fix: add `func keepPlace() { startsOver = false }` to PlaybackService.
  - A: BaniReaderView passes PlayerBar `onResume: { if set == nil { playback.keepPlace() } }`. The bar already calls `onResume` before `toggle()`.
  - B: SetPlayerView calls it on its first appearance when it was opened at a named bani (`startBani != nil`). First appearance only, so coming back from Favorites doesn't cancel the restart.

### 2. Play on AirPods during a family recording can lose the recording

- Scenario: Morning ends. On Anand Sahib, in the set's player, choose Add a family voice and tap Start. Someone presses Play on the AirPods, the lock screen or Control Center.
- `play()` restarts the set and bumps `jumps`. SetPlayerView sets `shown` to Japji Sahib, and `.id(shown)` replaces the reader that presents the recording sheet. The sheet goes, and the take with it.
- Its `onDisappear` doesn't call `recorder.cancel()`, so the audio session also stays set to record only. The player never sets it back, so later playback is likely silent.
- Before this change Play loaded Anand Sahib again and the recorder paused it: the page stayed and the recording went on.
- A Learn lesson opened from the same place closes the same way.
- Fix: call `keepPlace()` right after `playback.pause()` in FamilyRecorder.start (45) and LearnLesson.open (94).
- Already there before this change: Previous on the headphones moves the set too, with the same loss. Hosting both sheets in SetPlayerView, as Share and Options are, would close that as well.

### Should

### 3. After a book ends, its page looks for the paath on the wrong ang

- `playingPage` (PageReaderView 81) falls back to the last recording's first line. In the default voice that is Ang 1410, not 1430, where it ended.
- Restarts when it shouldn't: after the end, open or turn to Ang 1410 and tap Play. `leftPlace` is false, so it goes to Ang 1.
- Doesn't restart when it should: start with Play all, let the book end on Ang 1430, open Favorites, come back, tap Play. Play all never sets `startedBy`, so `updateLeftPlace` runs, sees 1410 is not 1430, and Play plays Ang 1430 from its top.
- Fix: make `startsOver` readable (`private(set)`). While it's true, `playingPage` uses `playback.entries.last?.lineId` first. A page first opened after the end sets `leftPlace` to true, so it plays from there.

### 4. A new voice chosen for the last bani plays the first bani

- Scenario: Morning ends. On Anand Sahib choose another voice, or bring in a family recording of it, then tap Play to hear it. `replacePlaylist` leaves `startsOver` true, so Japji Sahib plays.
- Fix: `startsOver = false` in the branch of `replacePlaylist` where the recording changed (292). A change that leaves this bani's recording alone should still restart the set, and it does.

### 5. Follow can stay stuck after a book restarts

- Scenario: Follow off. Open Ang 1400, tap Play, let the book end, tap Play. The page goes to Ang 1. Turn Follow on at Ang 5: nothing moves, and it stays that way until Ang 1400 or until you play from somewhere else.
- Cause: `earliestPage` is still 1400. It is only cleared while Follow is on, and both the Follow handler (186) and the playing line handler (197) hold for any page before it.
- Fix: set `earliestPage` and `earlyStartRow` to nil at the top of the `jumps` handler (263).

### Nit

- 6. A call that starts at the moment the last recording ends: `wasPlayingBeforeInterruption` is true, so when the call ends `play()` restarts the whole set by itself. Clear it in `reachedEnd()`. Very rare.
- 7. A book whose voice is changed after the end is unloaded, so Play plays the ang on screen, not Ang 1. Fine if a new voice counts as choosing something, but it should be a decision, and the same one as finding 4.
- 8. Dasam Granth, Follow on: at the end the page turns back from 1428 to 1427, because the last recording's first line starts at 0:00 on page 1427. Older than this change. Play still goes to page 1.

### Older bug, seen on the way (not from this change)

- A line tapped in the recording now playing moves the Sehaj Paath's place. `playFrom` (PageReaderView 381) calls `playRow` first and `leaveSehaj` after, and `leaveSehaj` saves the new time as the Sehaj Paath's place. In the default voice a recording can cover 25 angs. After a finished paath, a tapped line also brings back "Continue Sehaj Paath".
- Fix: call `leaveSehaj()` before `playRow`. The entry was just found in the timings, so `playRow` can't fail there.

### Checked, and fine

- A set with one bani plays from its top as before, with no `jumps`.
- `load`, `stop`, Previous, Next, the slider, the 15 second skips and a tapped line all clear the flag, a line that starts at 0:00 included.
- A stream failure before the end leaves the flag off, and Play carries on from the same second. Late news from the ended recording is ignored.
- After a normal call, and after Find by listening, nothing starts by itself.
- With the set's or book's own page open and nothing chosen since, the screen goes to the first bani or page with Follow on or off.
- Saved places: cleared at the end, nothing saved while `finished`, then saved from the first bani or Ang 1. A finished Sehaj Paath starts a new one at Ang 1. A lookup that reaches the end leaves the Sehaj Paath's place alone.
- The Continue row goes at the end and comes back with the first bani or Ang 1.
- Downloads after a restart: the whole set from its first bani, or a book's first two recordings. What was removed in Settings stays removed.

---

## Second pass: Play starts a finished set or book again

Read from the code only (the uncommitted ios changes). Nothing was built or run. Paths are under ios/AmritBani/AmritBani.

All eight findings of the first pass are fixed. No must findings are left.

### Must

None.

### Should

### 1. Opening another bani in the list also cancels the restart

- Scenario: Morning ends. Tap Jaap Sahib in the Morning list to read it, and don't play it. Press Play on the AirPods or the lock screen. Anand Sahib plays over again, which is what the rule was made to stop.
- Cause: SetPlayerView's `onAppear` (BrowseViews 138) calls `keepPlace()` for any chosen bani, but what's loaded is still Anand Sahib.
- Fix: only when the chosen bani is the one loaded: `if chosen, playback.setKey == set.key, playback.now?.baniId == shown { playback.keepPlace() }`.
- With that fix Play starts Japji Sahib and the page follows. A recording or lesson begun on Jaap Sahib stays safe, because FamilyRecorder.start and LearnLesson.open clear the flag themselves.

### Nit

- 2. A lesson or family recording in a bani outside the finished set or book (Sukhmani Sahib, say) also clears it, so Play on the lock screen then repeats Anand Sahib, or the book from Ang 1410. Clear it only when the loaded playlist holds that bani.
- 3. After the end, open Ang 1425, turn to Ang 1430 and tap Play: it goes to Ang 1, while Ang 1430 opened directly plays from there. `turn` doesn't count as opening.
- 4. After the end on Ang 1430, turning Follow off and on goes to Ang 1410: that handler (PageReaderView 184) still uses the last recording's first line. Older; skip it while `startsOver` is true.
- 5. A family recording being brought in from a file, or timed, isn't covered: `keepPlace()` comes only with Start. Play on AirPods then closes the sheet. A file being brought in isn't saved, and a timing waits for the next launch. Nothing is lost for good.

### Checked, and right

- `chosen`: used once, on first appearance, then false. Coming back from Favorites, or the set moving on, does nothing. Opened while the set still plays, it is used up before the end, so Play after the end restarts the set. Nothing reads it while drawing, so setting it doesn't redraw.
- Clearing `earliestPage` on every jump: Play from a page doesn't bump `jumps`, so the hold for a dark first line (breaker finding 4) still works. In all three books, every page that starts early starts in a recording that also covers that page. So a jump forward lands on that page or later, and a jump back was already meant to end the hold.
- `startsOver` is read only in handlers, through `playingPage` and `updateLeftPlace`, never while drawing. `reachedEnd` sets it before the clock goes to 0:00, and `play` clears it before the new first line, so the handlers see the right value.
- The playing line handler: a line tapped or the slider after the end clears the flag before the clock moves, so Follow still turns the page.
- After Play all, the end, Favorites and back: Play goes to Ang 1. Ang 1410 and Ang 1430 opened after the end play from there.
- `replacePlaylist`: a new recording for the loaded bani plays that bani. A change that leaves its recording alone still restarts the set.
- `wasPlayingBeforeInterruption` cleared in `reachedEnd`: an ordinary call still resumes.
- The two older bugs left for the owner are unchanged, as you said.
