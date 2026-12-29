# A family recording kept open, and the Sehaj Paath's place: review, December 28, 2026

Two older bugs, found while reviewing the start-over change and fixed on Nikhil's OK the same day:
1. In a set, Next or Previous on headphones moved the set on and closed an open family recording or lesson. The recording was lost.
2. A line tapped in the recording now playing moved the Sehaj Paath's place, though looking something up is meant to leave it alone.

**Answers.** 1, 2 and 3 are fixed the way the review suggests: the set's screen catches up only when a move was held back and it's still playing. 4: both tests are added (testClosingAFamilyVoiceStaysOnItsBani fails on the version reviewed; testHeadphonesNextLeavesAFamilyRecordingAlone now presses Next again after closing). 5 is on the list for the next phone round.

---

## Review: the hold on a set, and the Sehaj Paath's place

By reading only. Nothing was built or run.

### Must

**1. Closing a lesson or Add a family voice can throw the reader to a different bani.**
BrowseViews.swift:152. When the hold ends with Follow on, `showPlaying()` runs whether or not the set moved.

Scenario: the Morning set is loaded at Japji Sahib, playing or paused. Follow is on (the default). Open Anand Sahib from the set's list; the screen shows Anand Sahib (`shown = startBani`, line 129). Tap Learn or Add a family voice, then close it. The screen jumps to Japji Sahib. After Done on a new recording, the person never sees it on Anand Sahib. This is new: before the change, closing left the screen alone.

Fix: catch up only when a move was held back.

    @State private var missed = false

    .onChange(of: playback.isHeld) { _, held in
        guard !held, missed else { return }
        missed = false
        if playback.isPlaying { showPlaying() }     // isPlaying: see finding 2
    }

    private func showPlaying() {
        guard playback.setKey == set.key, let bani = ..., set.banis.contains(bani) else { return }
        guard !playback.isHeld else { missed = true; return }
        shown = bani
    }

`showPlaying()` is already called only with Follow on, or on a jump, so `missed` needs no Follow check. This also fixes 2 and 3.

### Should

**2. After a recording, Done can leave the person on the next bani, not the one they recorded.**
The paath keeps playing while the name is typed. If Japji Sahib ends then, the set moves to the next bani behind the sheet. Record, Finish, Done: the screen goes to the next bani, paused, and Play there doesn't play the new voice. If the set reached its end before Start was tapped, the screen goes to the last bani, and Play recites that one over, since `keepPlace()` has cleared `startsOver`.
Fix: the `isPlaying` check above. Recording pauses the paath, so the screen stays on the bani recorded, and Play starts the set there in the new voice.

**3. With Follow off, a jump during the hold is dropped.**
Next and Previous are blocked, but `play()` also adds to `jumps` when it starts a finished set over (PlaybackService.swift:381). Scenario: Follow off, the sheet open at the name step, the set ends, Play on the lock screen. The set starts at its first bani; after closing, the screen stays on the old bani with its controls off. Rare.
Fix: `missed`, above.

### Nit

**4. Tests.** Neither new test would catch 1, or a hold that is never released. Add: the set loaded at Japji Sahib, open Anand Sahib, open and close Add a family voice, still on Anand Sahib. And press Next after closing: the set moves to 2 of 5.

**5. Check on a phone: a double press on headphones while held.** With Next turned off, iOS may send the 15-second skip instead, as it may for a single bani today. It would move the paused paath's place by 15 seconds. It can't close the sheet or touch the recording.

### Attacked, and fine

- Hold never released: `hold` is safe to call twice with the same ID, and every way out in the code (X, Done, Close, Delete, swipe down at the name step, the reader going away) removes the view, which fires `onDisappear`. Going to the background doesn't fire it. I found no leak, but it does rest on `onDisappear`, as closing a lesson already did.
- Released too early: I don't expect the file picker or an alert to fire `onDisappear`, but I didn't run it. If the picker did, nothing is being recorded at that step, and `onAppear` holds again.
- Other ways to lose the sheet: `shown` is set only in `showPlaying()`. The house button is under the sheet, there are no deep links, and `replacePlaylist`, `stop()` and `onReady` don't change the reader's ID.
- Lock screen Play and skips while recording: the recorder pauses the paath again. If that short play runs past a bani's end, the set moves on, and the hold keeps the sheet.
- The Sehaj Paath's place: right in every case. Loaded: saved before the seek. Not loaded, or another voice: `load()` saves the old place first. Finished: nothing is saved, and the place was already cleared. `playRow` can't fail after `leaveSehaj()`, because `startTime` falls back to the tapped line's own entry, so "a line with no recording changes nothing" still holds.
