# Book playback review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus) given commits 5c59986 and 5c0fedd (step 8's first cut), the spec and read-only access to the repo. It built the app, ran the tests, ran PlaybackLogic against the real 200-ang Sethi index, and drove the committed PlaybackService on macOS through a muted test program. It edited nothing.

**Result:** 15 findings: 2 high, 4 medium, 9 low. 14 are fixed or answered the same day, and 1 is a question for Nikhil (finding 5). It confirmed:

- the lazy timings on every path that changes the recording;
- set-to-book switching, both ways;
- books never writing bani places;
- tap-to-play on a page split between recordings;
- Follow with no feedback loop;
- ScreenAwake;
- no large decoding inside a screen's body;
- downloads ahead limited to the current and next recordings.

## Findings and answers

1. **A book's place lost its line at every recording boundary (high).** In 198 of 200 Sethi recordings, second 0 comes before the first line. A place saved there had no line, so Continue vanished, "Play all" took its place, and the home row fell back to an old bani. *Fixed in two places:*
   - The aligner gives a recording entries from 0:00 only when its first lines are dark (7 of 200 Sethi recordings; finding 2). *Corrected after the second review:* this first said every recording, which isn't so. The place fix below is what covers the rest.
   - A book place saved before the first entry keeps the recording's first line.
   - The book screens and the home row work from the place even without a line, with the page taken from the recording. The "Playing" row is shown whenever the book is playing.
2. **Play on an ang skipped its untimed first lines, on 26 of 200 angs (high).** Lines before a recording's first lit line had no entries, and the page start was its first lit line. The reviewer also noticed that some files run long. *Checked:* ang 14's SikhNet file ends with ang 15's first lines; the heard words match them at cost 0.22, against 0.55 for ang 14's own last line. *Fixed in the aligner:*
   - A Sethi file's search runs 15 lines into the next ang, so lines recited early are placed where they are heard. They're kept only as a run carrying on from the ang's last line, so a chance match further in can't cut the next file.
   - Lines before the first lit line get dark entries from 0:00.
   - A page whose first line is dark starts at the last lit line before it, or at 0:00.
   - On angs 1 to 200 every line is now in exactly one recording, with no gaps, and 98.8% are lit (98.2% before). Ang 15 starts 152.76 s into ang 14's file. *Checked on the simulator:* Play on Ang 15 lit its second line seven seconds in.
3. **Tapping an ang's untimed last lines restarted the ang (medium).** *Fixed:*
   - A Sethi file's own unlit last lines get dark entries to the file's end.
   - A tap on a dark line with no lit line after it plays from its own estimate. This applies in both readers.
   - A tap that can't play in the loaded recording loads the book at the line.
4. **Previous near a recording's start, and the headphone track buttons, jumped a whole recording (medium).** *Fixed:*
   - In a book, Previous at a recording's first line goes to the previous recording's last lit line.
   - The track commands are off for books, so a headphone double press can't skip an hour-long part.
5. **The book's one place is replaced by any Play or line tap (medium, design).** *A question for Nikhil.* A Sehaj Paath at Ang 500 moves to Ang 5 if you play a shabad there. The options:
   - keep it as it is;
   - confirm before moving a place more than a page away;
   - keep a separate Sehaj Paath place that only Play all and Continue advance.

   The app text no longer claims one tap can't lose the place.
6. **A voice change couldn't place rows in the new voice's gaps (medium).** *Fixed:*
   - A row no recording holds resumes at the first recording after it, at its first lit line (spec 3.4: on to the next line that exists).
   - If nothing can be placed, playback stops rather than leaving the old voice under a bar naming the new one.
   - With the aligner's continuous coverage, gaps no longer occur in Sethi's data.
7. **Play did nothing on a page with no start (low).** *Fixed in the data:* a page no recording covers takes the next page's start, marked [track, seconds, 2], and the validator requires a start for every page.
8. **The home Continue row didn't refresh while a book played (low).** *Fixed:* while the book plays, the row shows the line playing, which the screen observes. *Not changed:* after a set or bani finishes, the home row shows that item's state, not the book's. That's low, and noted for the home screen work in step 9.
9. **The page reader showed "Start over" (low).** *Fixed:* a page says "Top of the ang" (or "Top of the page"), since it plays the page from its top, not the book from the start. Listed for Nikhil's OK.
10. **With Follow off, Next or Previous across recordings left the page behind (low).** *Fixed:* the page follows moves to another recording, as a set's screen does.
11. **The lock screen showed the book's name twice before the first line (low).** *Fixed:* before the first line, the title is the recording's first line's ang.
12. **The muted marker wasn't announced to VoiceOver (low).** *Fixed:* a marked line gets the same Selected trait as a lit one.
13. **An unreadable book index would be re-read on every screen update (low, latent).** *Fixed:* a failed read is remembered, and the voice falls back to one whose index reads. The page cache is now ignored by observation, like the book cache.
14. **Test gaps (low).** *Fixed in part:* there are new tests for a dark last line's start, a row no recording holds, and a page borrowing the next page's start (42 tests). PlaybackService's book paths still have no automated tests. The reviewer's macOS test program shows how they could be driven; that's noted for later.
15. **replacePlaylist would mis-resume a lazily filled playlist (latent).** *Fixed:* it resumes from the filled timings.

Also: the test run's one failure came from a data build made without the validator, which writes `charset.json`. I now run the validator after every data build; nothing enforces it yet.
