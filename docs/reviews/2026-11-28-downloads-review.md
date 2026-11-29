# Downloads and book-fix review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus) given commits 12f051f (Settings, Downloads) and f2a4204 (the book playback fixes), the spec and read-only access to the repo. It built the app and ran the tests. It drove URLSession background sessions with macOS test programs (reading a few MB from audio.amritbani.app), checked SwiftUI's confirmation dialog in a separate probe app, ran a copy of PlaybackService in a harness, and ran the aligner into the scratchpad. It edited nothing.

**Result:** 10 findings: 1 high, 3 medium, 6 low. 9 are fixed the same day, and 1 is a question for Nikhil (finding 10). It confirmed most of f2a4204's fixes, including Previous back across the ang 14/15 spill. On angs 1 to 200 it confirmed:

- every line is in exactly one recording;
- starts rise and run back to back;
- first and last lines match the rows;
- page starts fall inside their recordings.

## Findings and answers

1. **A whole-book row could say "Downloading" forever after a relaunch (high).** At launch the session lists tasks that already finished, before their reports arrive, and a late hop put them back on the queue after the reports had cleared them. *Fixed:* the queue is kept by task, not track. It is rebuilt from the session's tasks that are still running or waiting, less any task that ended this run. It is refreshed whenever Downloads opens.
2. **The page didn't follow Next across 191 of 200 recording edges with Follow off (medium).** These recordings have no entry at 0:00, so there's no line playing there yet. *Fixed:* the page falls back to the recording's first line. The review also caught a wrong claim in the book playback review record, that every recording has entries from 0:00; that's corrected there.
3. **Download on a whole book blocked the screen for about 2 seconds (medium).** Making 1,430 tasks took 1.85 s on the main thread. *Fixed:* the tasks are made off the main thread, and the row shows them as queued at once.
4. **The Downloads screen re-read every file on every update (medium).** That was about 30 ms per update, several times a second while files land. *Fixed:*
   - Whether each file is on the phone is checked once and then kept.
   - The rows are built once when the screen opens.
   - Free space is read when the screen opens and at most every 5 seconds after that.
5. **A late report from a stopped task could clear a newer one; a file could land after Remove (low).** *Fixed:*
   - With the queue kept by task, Stop then Download can't tangle.
   - A file arriving for a stopped or removed task is dropped.
   - The play-ahead downloader leaves alone the tracks the background session is fetching.
6. **iOS's completion for background events could be stored too late (low).** *Fixed:* if the session finishes reporting before iOS hands over the completion, the completion is called as soon as it arrives.
7. **Waiting for Wi-Fi looked like progress, and the footer overpromised (low).** *Fixed:*
   - A queued row says "Waiting for Wi-Fi" off Wi-Fi.
   - The footer says downloads "carry on with the phone locked", not "with the app closed", since swiping the app away stops them.
8. **The free-space check ignored downloads already queued, and its message could contradict itself (low).** *Fixed:* the check subtracts what's already queued, and the message names the 300 MB kept spare.
9. **Aligner data-safety gaps (low).** *Fixed:*
   - A partial run now starts where the previous ang's saved file ends.
   - When an earlier file already covered the whole ang, the spill check is skipped (it used to drop every start).
   - The exact pass can no longer drop lines the first pass found past the ang's end.
   - The validator checks coverage: for Prof Sethi, every line in exactly one recording; for Master Darshan Singh Ji, gaps are reported, and a line repeated across a part's edge is allowed. It also checks that each recording's first and last lines match its rows, and that page starts fall inside their recording.
10. **Spec 3.6 says Settings lists "the voices for each bani and book" (low).** *A question for Nikhil:* each daily-bani voice downloads as a whole (all its banis). Is that enough, or should each bani have its own row?
