# Review: recording a shabad on Android (December 31, 2026, #804)

Two readings of the change (13022fb, 6143c81): three tests on a real phone, and an independent Opus agent who read it cold.

## On a real phone

`scripts/android-phone-recording-tests.sh` on a Pixel 8a (Android 17), with a kirtan from the Mac's speakers.

| # | Finding | Answer |
|---|---|---|
| P1 | **Must fix, and in the released 1.1.0 too.** Leaving the app didn't pause a recording until the app came back: four seconds of the room were recorded in between. The watcher ran in a coroutine of the screen's, and a screen in the background doesn't run them. Find by listening stops the same way, so its microphone stayed on as well. The emulator walk-through was away for too short a time to show it. | Fixed. Android's own message is acted on at once. The phone test and the walk-through stay away for six seconds and check the clock. |

What worked the first time: a kirtan in the room is found and recorded, lit on the same line as the studio recording 97% of the time, at -27 to -30 dB, the iPhone's level. Another app taking the sound pauses it, and Resume goes on in the same file. 66 seconds are timed in 23.

## The independent review

The reviewer read the code, ran the 153 logic tests and made 40 deliberate breaks, of which the tests caught 31.

| # | Finding | Answer |
|---|---|---|
| 1 | P1 above. | Fixed. |
| 2 | Finish tapped twice could say "This couldn't start" after a good save. | Fixed. |
| 3 | On a full phone, Start could close the app when a recording was left over: Android's writer fails with another kind of error. | Fixed. |
| 4 | Nothing tested that a recording that can't be converted is kept. | Fixed, with a test. |
| 5 | Two taps on Record within a moment left the microphone on. | Fixed. |
| 6 | Before Android 11 a cut-off file could pass as whole. | Fixed. Its size is checked. |
| 7 | A very long recording could run out of memory while it's timed, and again at every launch. | Fixed. It plays without its lines. |
| 8 | Nothing tested the last seconds of a nearly full window. | Fixed, with a test. |
| 9 | No test has the app itself save a cut-off recording at launch. | Left. It was tried by hand: killed after 50 seconds, all 50 were there. |
| 10 | The version was still 1.1.0. | 1.2.0 (2). |

**Found right:** calls, X or Finish while Resume waits, two recordings in a row, replacing or removing one while it plays or is timed; an update from 1.1.0; the join under one lock; timing once per recording; no saved place and no Continue for a shabad's recording; the release build's rules; the store texts, Help and About.
