# Player review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus) given the step 5 commits, the spec and read-only access to the repo and the built data. It built the app, ran the tests and checked the audio files' layout for streaming. It edited nothing.

**Result:** 11 findings, all fixed the same day. It confirmed the build, the background audio mode, the 30 tests, that Japji's file streams without downloading first, and that the main-thread hand-offs are safe.

## Findings and answers

1. **A failed stream could never be retried.** *Fixed:* Play builds a fresh player item at the current time when the last one failed; a stream that drops mid-play says so and stops the lock-screen clock.
2. **The screen auto-locked while reading along.** *Fixed:* the screen stays awake while the bani on screen is the one playing, and only then.
3. **A call or Siri could restart a recitation that was paused.** *Fixed:* it resumes only what was playing when the interruption began, and only when iOS says it should.
4. **Changing the length mid-play left the audio running with no control.** *Fixed:* the bani carries on at the new length from the same line, or pauses when no recording has that length. Any screen whose own recording isn't the one playing shows "Playing: ..." with a Pause button. A resume saves the place first, so it isn't up to 5 seconds old.
5. **Resuming after a length change started from the top when the saved line wasn't at the new length.** *Fixed:* places are saved with the line's row in the bani, and resuming walks forward to the next row the new recording times.
6. **A finished bani came back as Continue.** *Fixed:* nothing is saved after the end until it plays again.
7. **The lock-screen clock ran ahead while buffering.** *Fixed:* the Now Playing rate is 0 while buffering and is updated whenever buffering starts or stops.
8. **VoiceOver adjustments on the position slider didn't seek.** *Fixed:* swipe up and down move 15 seconds.
9. **Lines repeated in the text lit up together.** *Fixed:* timings now carry the bani row (pipeline review, finding 3), and the screen lights and follows by row.
10. **Large text truncated the bar.** *Fixed:* no fixed widths; Follow shows its icon alone at the accessibility sizes.
11. **Minor.** Tapping an untimed line now plays from the next timed line, loaded or not. "Play from this line" is offered only where there's a recording. Home Continue shows the saved line under the bani's name.
