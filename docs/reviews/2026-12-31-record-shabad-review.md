# Review: recording a shabad on iPhone (December 31, 2026, #804)

An independent reviewer (an Opus agent) read the change cold, 6fe7cf6 to e1360cc, and ran the app's own store, timer and microphone files on the Mac with the real model. The microphone itself, phone calls and the screens weren't run. The fixes are in cda41a5.

| # | Finding | Answer |
|---|---|---|
| 1 | **Must fix.** When a save failed (a full phone), Try again deleted the recording: its sound had already moved, and was cleared as a stray. | Fixed. A failed save puts the sound back. The same path in Add a family voice deleted the recording outright, in 1.1 too; it keeps it now and offers Try again. New words for both, waiting for Nikhil's OK: "This couldn't be saved. Try again." A walk-through covers it. |
| 2 | A list of recordings that couldn't be read at launch came up empty, and the next recording took an old one's number and file. | Fixed. Nothing is written until the list has been read. A damaged list is kept under another name, and numbers go on after the files that are there. Tried on a Simulator. |
| 3 | iOS closing the app during a recording lost all of it. | Fixed, for family voices too. A recording is written in a form that can be read up to where it stopped, and it's saved at the next launch under the name it would have had. Making it an .m4a at the end copies the sound as it is, in well under a second. A walk-through kills the app in the middle of one. |
| 4 | With Add a family voice open as the model finished downloading, the recording was timed twice, and the sheet could say "This couldn't start" while the timing went fine. | Fixed. One timing for each recording, whoever asks. It goes on when the sheet closes. |
| 5 | Tapping a bani's recording in My recordings always started it over, and the bani's saved place went with it. | Fixed. It goes on from the saved place, and one already playing isn't loaded again. |
| 6 | Remove left the copy made for Share on the phone until iOS cleared it. | Fixed. |
| 7 | Headphones plugged in while recording from Find by listening could close the app, if the microphone's old format was used again. | Changed: a new audio engine each time, as 1.1 did for each listen. To check on a phone. |
| 8 | A call during the same recording could finish it instead of pausing it. | Changed: it waits, paused, for Resume or Finish. To check on a phone. |
| 9 | VoiceOver read a recording's name and length, not that a tap plays it. | Fixed. |
| 10 | A name typed and then closed with X was dropped. | Fixed. The name in the box is kept. |

**Found right:** a list from 1.1 loads as it is; rename keeps voices apart or joins them; the join has no gap, repeat or jump in loudness; an hour of kirtan and a 399-line shabad are timed within the phone's memory; clips under a second and silence finish cleanly; every shabad's lines are next to each other in both books; Continue, saved places, the Sehaj Paath, sets and the lock screen are right with a recording loaded; the approved words match.

**Left for a phone:** a real kirtan through the microphone, a call in the middle, headphones in and out.
