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

## Second review, of the fixes (f23c400)

A second independent agent (Claude Opus) read f23c400 cold and checked AVQueuePlayer with a muted macOS test program. It confirmed the failure fix, the rebuild at a bani change, the clock guard, ScreenAwake, the jumps counter, and the fallback and Continue rules. It found 5 issues, all fixed:

1. **After a set finished, a voice or length change started the audio while the screen showed Play (high, a regression from finding 4's fix).** When the queue runs out, AVQueuePlayer keeps its rate, so the next item inserted starts by itself. *Fixed:* the end pauses the player, and building new items pauses it unless we're playing. This also fixes Previous on a finished set, and the spinner left on Play after any end. *Checked on the simulator:* at the end of the Night set the player settles on paused, with Play showing, no spinner and 0:00.
2. **Downloads: the one playing wasn't first when another download was running, and tracks the listener left stayed queued (medium).** *Fixed:* each call replaces the waiting list with the playlist's order. A running download that isn't first stops, and goes back in line if it's still wanted. A voice change while paused no longer starts downloads.
3. **Home Continue could open a set on a bani with no recording at this length (low).** *Fixed:* the set's player opens on the bani Continue plays, by the same rule as the set screen.
4. **A voice change re-queued the next bani even when its recording hadn't changed (low).** *Fixed:* the queue is touched only when the next recording changed and our item is still in the player.
5. **When the bani playing had no recording at the new length, the lock screen's Play resumed the old recording (low).** *Fixed:* PlaybackService unloads instead of pausing, and keeps the saved place. It does the same for a single bani, so Continue picks up from the place.
