# Family voices review (Dec 1, #667)

An independent review of family voices (commits 6e3edf5, 40195ae, a1fa10d). The reviewer read the code cold, built the app and ran the Swift tests (68 pass). They built a Swift harness around the port and compared it with the Python on 15 inputs the fixture doesn't cover: empty lines, no heard words, lines with no keys, a one-line bani, one heard word, both aligners on the real recording, an 80-minute made-up Sukhmani Sahib, and a silent gap. Places, pass marks and word starts were the same in every case. The rest came from reading the code. Each finding and what was done about it:

## Must fix

1. **The whole-recording aligner fell apart on lines that weren't recited.** It ran on any recording up to 25 minutes, against every line of the bani at every length. Lines a family doesn't recite wrecked it: Kirtan Sohila lit 3 of 55 lines, Rehras Sahib 88 of 309. The pipeline only used it on a stretch the windowed pass had found, and kept it only when it lit as many lines. **Fixed:** the pipeline's own steps are ported (the pass rule, the longest rising run, the entries that time dark lines between lit ones). The lines are placed three ways, and the one that lights the most is kept: the windowed aligner on every line; the whole-recording aligner up to the last line the windowed pass lit; the whole-recording aligner on every line. The third goes past the pipeline, because the trial showed the windowed pass losing lines on long recordings: on the eight Khalis recordings, the three tries light as many lines or more (26 minutes of Jaap Sahib: 493 lines against 314; with 40 unsaid lines in the middle, 416 against 218). A whole-recording try is skipped beyond about 40 minutes, for memory. The fixture now carries the whole recipe, with 20 unsaid lines in the middle, and the Swift matches the Python row for row.
2. **Recordings could be lost.** A timing or save failure left only Close, which deleted the recording. The X deleted it without asking. Until saved it lived only in a temporary file, so a 40-minute recording waiting for the model's download was lost if iOS closed the app. **Fixed:** a recording is saved the moment it's finished or chosen, before its timing. Until it's timed it plays without the lit line, and its timing is tried again at the next launch. A failed timing offers Try again. Closing keeps a saved recording. Only a recording still in progress can be thrown away, and the sheet asks first ("Delete this recording?", new words flagged for Nikhil).

## Should fix

3. **Closing the sheet stopped the paath and the screen's keep-awake.** The recorder turned the audio session off even when it had never turned it on. **Fixed:** it undoes only what it did, like Find by listening, and keeps the screen on through the app's ScreenAwake, so the reader's own hold stays.
4. **A removed or replaced recording stayed in the loaded playlist,** and the player then asked the server for it. **Fixed:** Remove and Replace stop the player when the recording is playing or queued, and a family recording only ever plays from the phone.
5. **Track numbers could be reused or collide.** **Fixed:** the index keeps the next track and voice numbers, so none is reused and a saved place or voice choice can't point at someone else. A stray file from an interrupted save is cleared before the move, and the index is written before the list in memory changes.
6. **Closing didn't stop the timing,** and progress stood still while importing and aligning. **Fixed:** cancelling reaches the background work, which checks between windows. Progress covers listening up to 90% and alignment the rest.
7. **The timing stalled when the screen locked.** **Fixed:** the screen stays on while the lines are being got ready. If the app is left anyway, the recording is saved and is timed at the next launch.
8. **Interruptions.** A call paused the recording and nothing showed it. **Changed:** it still doesn't resume by itself, so nothing is recorded that wasn't meant to be, but now the clock goes quiet and Resume becomes the main button. A failed start offers Start again, and a resume that fails keeps what was recorded.

## Nits

9. **A recording with no lit line counted as timed.** **Fixed:** it plays as an untimed voice. Dark lines now end at the recording's end too.
10. **Words kept twice at the end.** The last window was decided by `start + window`; it's now `start + hop`, so no words are kept twice. The trial script had the same slip; its numbers barely move.
11. **Names.** "mataji" now joins Mataji, under the name first given. The voice choices tick by voice number, not name, so a family voice named like a catalog voice can't show two ticks.
12. **Importing and sharing.** Stereo is mixed to mono with both channels. A failed import cleans up its file. Shared files are named "Mataji, Japji Sahib" with their number, not "900002.m4a".
13. **Accessibility.** The Family voices menu reads the name and the bani. The name chips say which is chosen. The add buttons and the recording controls stack at large text sizes.
14. **Rows with the same start.** The pipeline's entries keep starts rising and drop a dark line with no time of its own; that's now ported.
15. **Docs.** NOW.md says family voices are built. docs/spec.md names them in the voices and storage sections. The spec's timing decision (F1) now says what's done. All 23 approved strings matched, with Punjabi and Hindi.

Not checked by the reviewer, and left for the phone round: Add a family voice opening after the Options panel closes when a set's player holds the panel.
