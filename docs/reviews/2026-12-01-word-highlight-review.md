# Word highlight review (Dec 1, #673)

An independent review of the change that lights the word being recited inside the lit line (commit 1e33390). The reviewer read the code cold, ran the Python and Swift tests and the validator, and compiled the app's word split into a scratch tool to run it on all 128,606 lines against the Python split. Counts of words, spoken Gurmukhi words, Roman words and Hindi word positions matched on every line. A second run of the word step on four daily tracks gave the same files. Each finding and what was done about it:

## Should fix

1. **The Gurmukhi line never checked the word count it was given.** The line counted its own spoken words and lit word n, whatever the timing file said. With stale or mismatched timing data, the wrong words would light without any sign. The reviewer hit exactly that on line 75906 before the rerun that fixed it. **Fixed:** the player publishes the lit entry's word count with the word (`PlaybackLogic.LitWord`), and the line lights nothing unless that count equals its spoken Gurmukhi words. The Roman and Hindi lines check the same count.
2. **The half-heard bar counted words whose times weren't used.** It counted word 1, which always starts with the line. It also counted words the placing step then rejected, and words whisper stamped with one shared start. 4.6% of timed daily lines had no word after the first placed from hearing. On one Master Darshan Singh Ji line all 13 words were "heard" at the same instant. **Fixed:** the bar counts only words 2 to n that were placed from what was heard. Several words at one instant count once. Two tests cover these cases.
3. **Words lit too briefly to show, and ties.** The smallest gap was 0.05 s, below the app's 0.1 s clock tick. 6.6% of timed rows had a word lit under 0.1 s, and one row had two words at the same start. The validator and the Swift test both allowed ties. **Fixed:** every word now stays lit at least 0.15 s. Where words crowd, the later ones move later. Where the last ones would run past the line's end, they move earlier. A line too short to give each word that long lights as a whole. The validator and the Swift test now require each word, the last included, to stay lit at least 0.1 s.
4. **The spec overstated the accuracy.** Where both recognizers heard a word, their starts were within 0.25 s only about half the time (50.6%). The median word lasts 0.42 s. So the two recognizers often disagree by around half a word. Comparing that with the line rule's 0.22 s error was misleading, since words are much shorter than lines. **Fixed:** spec 4.4 now says this plainly, and says the by-ear check on the phone is the test that counts. Also changed: the word step now follows the line rule's order, Apple's times first and whisper's only when Apple's fall short. Before, whichever recognizer heard more was used, and that was whisper on 55,994 lines. Apple's line starts were the closer ones in calibration. After the rerun, whisper's times are used on 13,468 lines and Apple's on 161,715.
- **Result of the fixes together:** 175,183 of 193,936 lit lines (90.3%) have word times, down from 91.2%. The word step and the validator now give the same count.
5. **Roman and Hindi letters on the lit line were below 4.5:1.** On the lit line they're drawn on the highlight in the secondary color. That's 4.25:1 in Parchment, 4.22:1 in Dusk and 4.49:1 in Lotus. This was true before word highlighting, but the new contrast comment implied the whole lit line passed. **Fixed:** on the lit line the Roman and Hindi letters and the word meanings use the primary text color, which is at least 9.4:1 on the highlight. The contrast script's comment says so. Parchment's lit word passes at 4.54:1, so its margin is thin.

## Nits

6. **A stopped run could leave half a timing file.** **Fixed:** each file is written to a temporary file and moved into place. Every transcript is checked for before anything is written.
7. **Validator and test gaps.**
   - The validator didn't check that a row with word times has as many Roman words as spoken Gurmukhi words. **Fixed:** it checks now.
   - The Python test comparing the validator's word count with the word step's compared two copies of one function. **Fixed:** the validator now imports the word step's functions, so there's one copy. The duplicate test is gone.
   - Nothing tested the Python split against Swift's. **Fixed:** the Swift data test now checks every bundled row's word times against Swift's own count of spoken Gurmukhi and Roman words. The reviewer's one-off check on all 128,606 lines found no differences.
   - The zero-width non-joiner (U+200C) wasn't joined like the joiner. It isn't in the data today. **Fixed** anyway, with a test.
8. **Docs.**
   - NOW.md's test counts were stale. **Fixed:** 29 pipeline tests and 59 Swift tests.
   - The word step's docstring now gives the order after a new BaniDB fetch: build_app_data.py, then word_timings.py, then build_app_data.py again.
   - The word step's counts were 10 lit lines higher than the validator's. They came from one Dasam Granth part, track 60267, that has a timing file but isn't in the book (Asfotak Chhand, left out in step 7). **Fixed:** the word step skips recordings the book doesn't list, so its report matches what the app ships.
9. **The Language hint showed when it shouldn't.** The rule was "show it when the phone has one language". Tested in the Simulator: once a language is picked for AmritBani alone, iOS narrows the app's language list to that one language. The hint then came back after a successful switch. In one case it told someone whose phone already had Punjabi to add Punjabi. iOS lets the app read neither its own choice nor the phone's list (two ways tried, both empty), so the app can't tell when the hint is needed. **Fixed:** the approved hint always shows under the Language row. It's accurate for everyone, and people who already see the choice can skip it.

## Checked and fine

- Repeated lines, lines whose timing failed, seeking, speed changes, track changes inside a set or a whole book, pause marks on or off, headings, the setting off, and the VoiceOver label.
- Every path that moves the clock goes through one function, and stopping clears the lit word.
- Only the lit line reads the lit word, so a new word redraws that one line. This was checked by reading the code, not by profiling.
- Builds made before this one read timing rows the same way as before.
- Rounding never puts word 2 at or before the line's start, or a word past the line's end.
