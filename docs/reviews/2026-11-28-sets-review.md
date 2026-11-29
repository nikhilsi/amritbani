# Sets review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus) given commit be00be7 (step 6), the spec and read-only access to the repo. It built the app, ran the 33 tests, and checked AVQueuePlayer and SwiftUI behavior with small macOS test programs. It edited nothing.

**Result:** 9 findings: 3 high, 2 medium, 4 low. All are fixed or answered the same day. It confirmed:

- the hand-over from one bani to the next: no stale clock ticks, and the lit line and Now Playing both update;
- playing past a set's last bani;
- saving set places, and the home Continue route;
- interruptions and step 5's length change;
- the download checks: partial files never count, size before moving, no double downloads, backup exclusion and the weak hold.

## Findings and answers

1. **A failed bani let the queue play the next one behind the error (high).** *Fixed:* a failed stream now pauses the player and empties its queue, and Play rebuilds it. The clock only counts ticks from the recording we put in, so another item's clock can't light this bani's lines. *Checked on the simulator:* Tav-Prasad Savaiye's stream was pointed at an address that can't answer, with Chaupai on the phone. The log shows AVQueuePlayer moving to Chaupai, then the fix pausing it and emptying the queue. The screen shows the message and Play at 0:05.
2. **A queued bani that had already failed gave a silent "playing" (high).** *Fixed:* at the change of bani, a queued item that has failed gets a fresh player item, and so does one whose file has landed on the phone since it was queued (so going offline mid-set still plays it). The status observation now reports an item's state as soon as it's watched, not only on changes.
3. **The screen locked after the set moved to the next bani (high).** *Fixed:* readers keep the screen awake through `ScreenAwake`, each with its own token. The new reader's hold survives the old one leaving, whichever order SwiftUI runs them in.
4. **A voice or length change reached a set only for the bani playing (medium).** *Fixed:* when the length or any voice choice changes while a set is loaded, ContentView rebuilds the set's playlist. The bani playing carries on in its new recording from the same line, and the queued next bani is replaced. A plain reader's voice change for the bani a set is playing now goes through the same path, so the set isn't dropped. When the bani playing has no recording at the new length, it pauses, as a single bani does.
5. **With Follow off, Next or Previous across a bani's edge left the controls off (medium-low).** *Fixed:* PlaybackService counts moves to another bani (Next, Previous, the lock screen), and the set's screen follows those even with Follow off. It still doesn't follow the audio moving on by itself when Follow is off, which is the point of Follow.
6. **No fallback note when no voice was ever chosen (low).** *Fixed:* the note compares against the voice wanted, the chosen one or else the default, and shows only when that voice recites the bani at another length. A fresh install at Taksal now says "Bhai Jarnail Singh at Taksal length" on Rehras. Tested.
7. **Continue in a set could start over and lose the place (low).** *Fixed:* when the saved bani has no recording at the length now chosen, Continue starts the next bani in the set that has one and keeps the saved place. The button names the bani it will actually play. Tested.
8. **The lock screen probably won't show the track buttons (low).** *Answered, to check on the phone:* iOS shows the 15-second skips when they're enabled, and the skips matter more for paath. The track commands stay for headphones and CarPlay, where a double press moving to the next bani of a set is what a listener would expect. They're now enabled only when there's a bani to move to. This corrects step 6's note in #641 that said "lock-screen track buttons".
9. **Starting a set opened five downloads beside the stream (low).** *Fixed:* DownloadStore downloads one recording at a time, in order: the one playing, the next, then the rest of the set. Players no longer start downloads themselves.

## Also in this round

- Test aids, debug builds only: `-ABBaseURL <url>` streams from another address, to try offline behavior; the console logs the player's state with an `[AB]` prefix.
- 36 Swift tests (3 new).
