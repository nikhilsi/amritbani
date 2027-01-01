# Review: recording a shabad on iPhone (December 31, 2026, #804)

An independent reviewer (an Opus agent) read the change cold, 6fe7cf6 to e1360cc, and ran the app's own store, timer and microphone files on the Mac with the real model. The microphone itself, phone calls and the screens weren't run. The fixes are in cda41a5.

| # | Finding | Answer |
|---|---|---|
| 1 | **Must fix.** When a save failed (a full phone), Try again deleted the recording: its sound had already moved, and was cleared as a stray. | Fixed. A failed save puts the sound back. The same path in Add a family voice deleted the recording outright, in 1.1 too; it keeps it now and offers Try again. New words for both: "This couldn't be saved. Try again." They went out on Nikhil's full go for the release. A walk-through covers it. |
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

**Left for a phone:** a real kirtan through the microphone, a call in the middle, headphones in and out. Done the same day, below, but for the headphones.

## On a real iPhone, the same day

`scripts/phone-recording-tests.sh` on an iPhone 18 Pro Max (iOS 27.3), with a kirtan from the Mac's speakers. What it found:

| # | Finding | Answer |
|---|---|---|
| P1 | **Serious, and in the released 1.1 too.** After another app takes the sound, as a call does, Resume starts the recording over, and what came before is lost. iOS's own recorder (AVAudioRecorder) does it. With 1.1's code on the phone: 16 seconds recorded, the clock back at 0:00, 5 seconds saved. | Fixed. Every recording is made with LiveMicrophone, whose file stays open. Both ways of recording keep both parts. |
| P2 | Resume did nothing right after the interruption: iOS refused the microphone for about 5 seconds. | Fixed. It's asked for again for up to 10 seconds, with a spinner by the clock. |
| P3 | A recording that carries on from Find by listening was 24 dB too soft. | Fixed (RecordingLevel): -28 dB now, as from a page. |

## Second review: the loudness

An Opus agent read RecordingLevel and the phone script, and ran them on the phone's recordings and five kirtans. Nothing that must be fixed.

| # | Finding | Answer |
|---|---|---|
| L1 | Someone talking beside the phone before the tap made the whole recording soft again. | Fixed. The level comes from the 75th percentile of what was heard, not the 90th. |
| L2 | A sudden loud drum hit was cut off for up to 38 ms. | Fixed. It's turned down within 2 ms. |
| L3 | Five of nine deliberate breaks passed the tests. | Fixed: eight tests, with a knock, talk, a very quiet room and the way back. |
| L4 | The phone script could stop a player it hadn't started. | Fixed. It stops only its own, also when it's stopped itself. |
| L5 | After a knock the kirtan came back slowly. | Changed: 4 dB a second, not 2. |

## Third review: the recorder

An Opus agent read the recorder change and ran it on the Mac with a stand-in microphone. The fix for P1 holds: Finish, X, a second tap, a second call while waiting, and a microphone that never comes back all end in the right state.

| # | Finding | Answer |
|---|---|---|
| R1 | **Must fix.** EarPods plugged in or out could hang the app: the engine was replaced while iOS was still telling about the change. | Fixed. It's replaced after the message is answered. To try with EarPods. |
| R2 | One failed write (a full phone) ended the recording silently, with the red dot still on. | Fixed. The recording finishes there, and what was recorded is saved or said to be unsaved. |
| R3 | If the microphone didn't come back at once after EarPods changed, the recording stayed paused. | Fixed. It's asked for again, as Resume does. |
| R4 | Two deliberate breaks of the loudness still passed the tests. | Fixed. |
| R5 | A late message about an engine already replaced made a small gap. | Fixed. Nothing happens if the microphone is running. |
| R6 | Resume counted tries, not seconds, and could start recording minutes later. | Fixed. It goes by the clock. |
| R7 | A stereo microphone recorded only its left side. | Fixed. |
| R8 | Start within about 5 seconds of a call says "This couldn't start. Try again." | Left. The words say what to do. |
| R9 | Older: Learn used one audio engine for every take, which LiveMicrophone avoids because EarPods can make it close the app. | Fixed. A new one for each take. |
| R10 | Older: a second iPad window opened during a recording could save the part so far and delete the file still being written. | Fixed. Cut-off recordings are looked for once, at launch. |

## Fourth review: the release, 1.2

An Opus agent read the code since 1.1, the fixes made after the third review, and every sentence of the store texts, Help, About and the privacy page ([promise check](../testing/promise-check-2026-12-31.md)). Nothing that must be fixed in the code.

| # | Finding | Answer |
|---|---|---|
| S1 | The privacy page must be out before the app, and left out the iCloud backup. | Fixed and published December 31. |
| S2 | What's New: a recording starts with what was heard only while the app is listening. | Fixed, in all the texts. |
| S3 | "The line being sung lights up": a few lines can stay dark. | Fixed: most lines. |
| S4 | About: "your recordings stay on your phone", then "uses the internet for recordings". | Fixed in three languages: the reciters' recordings. |
| S5 | What's New didn't say where family voices went. | Fixed. |
| S6 | The review notes claimed recording with the phone locked, which nobody has tried. | Fixed: with another app open, which the phone test covers. |
| S7 | The reviewer could meet the 128 MB download after Save. | Added to the notes. |
| S8 | iPad with two windows: after Learn or Find by listening in the other one, Resume couldn't work. | Fixed. The session is set for recording again. |
| S9 | iPad: closing the window in the middle of a recording could delete it without asking. | Fixed. It's finished there and saved at the next launch. |
| S10 | "Send to Nikhil" shows to Apple's reviewer too. | Left. 1.1 was approved with it. |
| S11 | Help says "any page", and a bani's screen doesn't have Record this shabad. | Left, as Nikhil approved it. |
| S12 | The speech model is four files and 129 MB, not one of 128. | Left, the same since 1.0. |
| S13 | `-ABChar` worked outside debug builds, on a screen nothing opens. | Fixed. |

An update was tried too: a family voice made in 1.1 on a Simulator, then 1.2 installed over it. The recording is in My recordings, and its sound and timing files are the same.
