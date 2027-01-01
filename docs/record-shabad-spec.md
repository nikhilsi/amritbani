# Record a shabad: AmritBani's spec section

**Status:** Drafted December 31, 2026 (#804). Nikhil approved the flow and the screens that day, one at a time. He approved the last words the same day. The iPhone version was built December 31 ([screens](design/2026-12-31-record-a-shabad/built-iphone.png)); Android is next.

**Why:** a friend was listening to kirtan, used Find by listening to find the ang, and wanted to record the raagi and keep the recording there. Family voices (#667) record a bani only.

**Goes out:** iPhone and Android together, in one release.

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
| Microphone permission | AmritBani uses the microphone to find a shabad from kirtan, record kirtan and paath, and hear you recite in Learn. |

## How it works

| # | Decision | Why |
|---|---|---|
| R1 | **The timing is the trial's "pieces" path** (scripts/trials/2026-12-31-kirtan-lines), run on the phone with the model the app has, over the whole recording after Finish. Ported to Swift against a Python fixture. Kotlin is next, against the same one. | 99.4% on the marked kirtans, and it gives the words too. |
| R2 | **The rows are the ones the app plays today:** line, start, end, flag, row, word starts. A line sung again is another row, and so is a line the singer goes back to the start of, since a row holds each word once. | The player, the lit line and the lit word work by time and need no new rules. |
| R3 | **A recording belongs to a bani or to a shabad** (book and shabad number) in the one store of family recordings. Its list on the phone reads the old entries as they are. | The recordings people already made must survive the update. |
| R4 | **Banis keep their own timing** (PaathTiming) and their Add a family voice. | It works, and recited paath runs in order. |
| R5 | **One recorder that can start with sound already heard.** The microphone keeps the last 30 seconds at full quality next to the 16 kHz copy the model hears. Record writes them first and goes on from the same microphone, with no gap. Since the phone tests of December 31, every recording is made with it, from a page and in Add a family voice too. | Starting a second recorder would lose the join. And iOS's own recorder starts its file over when it's resumed after a call: what came before is gone. |
| R6 | **A recording is named in lists by the line it was recorded from,** the one heard or held, not the shabad's first line, which is often a heading. | It's the line the person knows. |
| R7 | **Same file as today:** AAC, mono, 64 kbps, in iCloud backup, saved before its timing. While it's being made it's written so that it can be read if iOS closes the app, and saved at the next launch. A timing that was cut off is tried again at the next launch. | F4 in the family voice spec. |
| R8 | **A recording from Find by listening is made as loud as one started from a page.** One boost, from what was heard before the tap, kept for the whole recording. It's turned down only when something much louder comes, and comes back at 4 dB a second. | Find by listening's microphone is in measurement mode, which adds no volume. On an iPhone 18 Pro Max the recording was 24 dB softer. The model keeps hearing the sound as it is. |
| R9 | **A call pauses the recording, and Resume keeps asking for the microphone for up to 10 seconds,** with a spinner by the clock. Nothing resumes by itself. | iOS refused the microphone for about 5 seconds after another app had the sound. |

## To work on while building

- Done December 31: short lines sung fast stayed dark too often. A short line now needs 40% of its pieces heard, not 60%: Koi Bole Ram Ram is lit 68% of the time, up from 50%. Lines of other shabads light 2 to 3% of the time.
- Not in this release: showing a shabad's recording inside a bani that holds the same shabad.

## Checks

- Both ports (Swift done, Kotlin to come) against the Python fixture, row for row, and the five test kirtans end to end on the iPhone's and Android's own model.
- An update over 1.1 with family voices on the phone: every recording is there, plays and lights.
- The join: a recording that starts in Find by listening has no gap, no repeat and no jump in loudness.
- A long recording (an hour), a call in the middle, the phone locked, and the app closed right after Finish.
- On Nikhil's iPhone 18 Pro Max, December 31 (`scripts/phone-recording-tests.sh`, a kirtan from the Mac's speakers): found and recorded through the microphone, lit on the same line as the studio recording 93 to 97% of the time while it was sung, at a page recording's loudness (-28 dB); it goes on with another app in front and under Siri's answer; another app taking the sound, as a call does, pauses it, and Resume goes on in the same file, both ways of recording; closed in the middle, it's there at the next launch. Still to check by hand: headphones in and out, and the phone locked.
- The walk-throughs, sweeps, promise check and review of every release ([test plan](testing/test-plan.md)).
