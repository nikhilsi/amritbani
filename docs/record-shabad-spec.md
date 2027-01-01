# Record a shabad: AmritBani's spec section

**Status:** Built on both platforms on December 31, 2026 (#804), the day it was asked for. Nikhil approved the flow, the screens and the words that day. It's in iPhone 1.2 and Android 1.2.0, both sent for review that night ([NOW.md](../NOW.md) says where they stand). [The iPhone's screens](design/2026-12-31-record-a-shabad/built-iphone.png).

**Why:** a friend was listening to kirtan, used Find by listening to find the ang, and wanted to record the raagi and keep the recording there. Family voices (#667) record a bani only.

Drawings: [the flow](design/2026-12-31-record-a-shabad/flow.png), [saving](design/2026-12-31-record-a-shabad/screen-3.png), [the home row](design/2026-12-31-record-a-shabad/screen-5.png), [Favorites and My recordings](design/2026-12-31-record-a-shabad/screen-5b.png).

## What the listener sees

1. **Find by listening** has a red **Record** button on each result. Tapping the result itself still opens the page.
2. **Recording.** The shabad's words, a clock, Pause and Finish.
   - From Find by listening it starts at once, and it begins with what the app already heard while finding the shabad, up to 30 seconds.
   - From a page (touch and hold a line, **Record this shabad**) it waits for **Start**. **Choose a recording** is there too, for a file made earlier.
   - The screen stays on. A call pauses it, and Resume goes on. Closing asks first.
3. **Save the recording.** The name comes filled in and selected: "Kirtan, Dec 31, 2:14 PM" from Find by listening, "Shabad, Dec 31, 2:14 PM" from a page. Save works at once, and typing replaces it. Names used before are buttons. The recording is safe before anything is typed.
4. **On its shabad.** A card at the top of the shabad: play, the name, the length. Each recording of the shabad has its own card. "..." has Rename, Share and Remove. It can be played at once; the lines light when their timing is done.
5. **My recordings,** beside Favorites. The heart's screen gets a switch: Favorites, My recordings. A My recordings row on Home, under Find by listening, opens it there. The row shows once there's a recording. Family voices leaves Settings, and the banis recorded so far are in this list.

No role word for the person anywhere. Where one is needed it's "voice", as in the rest of the app.

## Where a recording plays

1,120 of the 5,542 shabads in Sri Guru Granth Sahib Ji run over two angs or more. Kirtan goes back to the rahao after each verse, so on the page the reader would turn back and forth all through the recording.

**Agreed by Nikhil, December 31:** play opens the shabad on a screen of its own, all its lines together, with the player at the bottom. Nothing turns. The page keeps the card and stays as it is for reading. It also keeps a recording out of the book's own player, its saved place and its Sehaj Paath.

## The last words (approved December 31)

| Where | Words |
|---|---|
| Card, while the lines are timed | Getting the lines ready |
| Card, when under half could be followed | Some lines won't light up. The whole recording plays. |
| My recordings, empty | No recordings yet. In Find by listening, tap Record next to the shabad. |
| Remove | Remove this recording? It's deleted from this iPhone. |
| Help, "My recordings" | When Find by listening finds the shabad, tap Record. Or touch and hold a line on any page and tap Record this shabad. Your recordings are behind the heart at the top. |
| About, Privacy | "your family voices" becomes "your recordings" |
| Microphone permission (iPhone) | AmritBani uses the microphone to find a shabad from kirtan, record kirtan and paath, and hear you recite in Learn. |
| A save that failed | This couldn't be saved. Try again. (Went out on his full go for the release, December 31.) |

## How it works

| # | Decision | Why |
|---|---|---|
| R1 | **The timing is the trial's "pieces" path** (scripts/trials/2026-12-31-kirtan-lines), run on the phone with the model the app has, over the whole recording after Finish. Ported to Swift and Kotlin against one Python fixture. | 99.4% on the marked kirtans, and it gives the words too. |
| R2 | **The rows are the ones the app plays today:** line, start, end, flag, row, word starts. A line sung again is another row, and so is a line the singer goes back to the start of, since a row holds each word once. | The player, the lit line and the lit word work by time and need no new rules. |
| R3 | **A recording belongs to a bani or to a shabad** (book and shabad number) in the one store of family recordings. Its list on the phone reads the old entries as they are. | The recordings people already made must survive the update. |
| R4 | **Banis keep their own timing** (PaathTiming) and their Add a family voice. | It works, and recited paath runs in order. |
| R5 | **One recorder that can start with sound already heard.** The microphone keeps the last 30 seconds at full quality next to the 16 kHz copy the model hears. Record writes them first and goes on from the same microphone, with no gap. On the iPhone every recording is made with it, from a page and in Add a family voice too. | Starting a second recorder would lose the join. And iOS's own recorder starts its file over when it's resumed after a call: what came before is gone. |
| R6 | **A recording is named in lists by the line it was recorded from,** the one heard or held, not the shabad's first line, which is often a heading. | It's the line the person knows. |
| R7 | **Same file as today:** AAC, mono, 64 kbps, in iCloud backup, saved before its timing. While it's being made it's written so that it can be read if iOS closes the app, and saved at the next launch. A timing that was cut off is tried again at the next launch. | F4 in the family voice spec. |
| R8 | **A recording from Find by listening is made as loud as one started from a page.** One boost, from what was heard before the tap, kept for the whole recording. It's turned down only when something much louder comes, and comes back at 4 dB a second. | Find by listening's microphone is in measurement mode, which adds no volume. On an iPhone 18 Pro Max the recording was 24 dB softer. The model keeps hearing the sound as it is. |
| R9 | **A call pauses the recording, and Resume keeps asking for the microphone for up to 10 seconds,** with a spinner by the clock. Nothing resumes by itself. | iOS refused the microphone for about 5 seconds after another app had the sound. |

## How it's built on each platform

| | iPhone | Android |
|---|---|---|
| The microphone, kept for 30 seconds and recorded from | LiveMicrophone (AVAudioEngine) | Microphone (AudioRecord), written by RecordingWriter (MediaCodec) |
| A recording started from a page, or a family voice | the same LiveMicrophone | PhoneRecorder (Android's own MediaRecorder), which goes on in the same file after a call |
| Loudness of one from Find by listening | RecordingLevel | RecordingLevel |
| Lines and words | KirtanTiming, FamilyVoiceTimer.timeShabad | the same names |
| The list, the files and the timings | FamilyVoiceStore, in Application Support/Voices, in iCloud's backup | FamilyVoices, in filesDir/Voices, not in Google's backup |
| While it's being made | Voices/Unfinished/<id>.aac and .json | Voices/unfinished.aac and .json |
| The app is left, or the phone locked | it goes on | it pauses at once (android-spec.md, P6) |
| The name's time | when it ended | when it started |

On both: plain AAC while it's made, so what's there can be read if the system closes the app, and an .m4a once it's saved.

## Limits it ships with

- Short lines sung fast can stay dark. A line needs 7 of its pieces clearly heard, or 40% of a short one's. Koi Bole Ram Ram, the hardest of the trial, is lit 68% of the time. Lines of other shabads light 2 to 3% of the time.
- A shabad's recording doesn't show inside a bani that holds the same shabad.
- The timing's memory holds hours of an ordinary shabad, and about 20 minutes of the longest ones. Past that the recording plays without its lines.

## How it was checked

What to run again after a change is in the [test plan](testing/test-plan.md). Found and answered: [iPhone](reviews/2026-12-31-record-shabad-review.md), [Android](reviews/2026-12-31-android-record-shabad-review.md).

On real phones, December 31, with a kirtan from the Mac's speakers:

| | iPhone 18 Pro Max | Pixel 8a |
|---|---|---|
| On the studio recording's line while it's sung | 93 to 97% of the time | 97% |
| Loudness of a recording from Find by listening | -28 dB, as from a page | -27 to -30 dB, the iPhone's level |
| Another app takes the sound, as a call does | paused, and Resume goes on in the same file | the same |
| Another app in front, or Siri answering | it goes on | not applicable: it pauses when the app is left |
| The app closed in the middle | saved at the next launch | not tried on a phone |
| How long the timing takes | not measured | 66 seconds of kirtan in 23 seconds |

Nobody has tried headphones in and out, a live kirtan in a hall, or an iPhone locked while it records.
