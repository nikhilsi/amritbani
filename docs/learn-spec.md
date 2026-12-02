# Learn (chant coach): AmritBani's spec section, draft

**Status:** Drafted Nov 29, 2026; all four open questions answered by Nikhil on Dec 1, and Learn moved into build 4, after family voices (#667). Since the draft: Learn listens with Find by listening's kirtan model on the phone, so it runs on iOS 17 too, instead of Apple's recognizer (stated to Nikhil, Dec 1, without objection); it scores with the same sound keys the timing uses (L4); and a lesson can play the line in a family voice. Next: a Mac trial with Khalis's other reciters standing in for a learner, then the lesson's words for Nikhil's OK, then the build, then the iPhone trial (L7) in the phone round. Nothing is built yet. This settles the points spec 3.7 lists before Learn's build step (step 10, #645), then an iPhone trial, then the lesson screens.

**Based on** GitaVani's `docs/chant-coach-spec.md`. These parts carry over unchanged:

- Apple's on-device recognizer (SpeechAnalyzer, hi-IN). It needs iOS 27 or later, and nothing ships in the app.
- Marks of Right, Slipped and Not checked, each with a symbol as well as a color.
- One tip per try.
- "Not checked" decided on the phone by running the reciter's own audio through the recognizer.
- Audio never leaves the phone.

## Proposed decisions

| # | Decision | Why |
|---|---|---|
| L1 | **The practice unit is one line.** A lesson starts at the line you choose (touch and hold, then Learn) and moves on one line at a time: hear the reciter, recite it back, see the marks, Try again or Next line. Each line ends with one take from memory, with only the first letters showing. There's no "join" step in version 1. | A Japji pauri can be 10 lines or more; GitaVani's whole-verse steps don't fit. |
| L2 | **Daily banis first.** Learn is offered on the daily banis' recordings, on lines whose timing passed the check. The whole books come later. | The Khalis recordings are short and their timings are proved line by line (92.7% by their own audio). A book recording is an hour-long, 28 MB part per line learned. |
| L3 | **Learn downloads the recording first**, keeps it with the other downloads, and plays the line from the file. | Spec 3.7. Seeking to a line in a stream is unreliable on a slow connection. |
| L4 | **Score against BaniDB's Roman letters, not its Hindi letters** (a change from spec 3.7). The recognizer's Devanagari goes through the same converter and sound key the timing pipeline uses (`audio_tools.deva_to_iast`, `sound_key`), ported to Swift. | Gurbani often leaves a word's final ਿ or ੁ unspoken ("ਨਾਮੁ" is said "naam"). BaniDB's Roman letters follow how it's recited; its Hindi letters keep the marks. The pipeline already aligns the recognizer against the Roman letters, and that's what was calibrated on Khalis's recordings. |
| L5 | **Marks go on the line's own words**, as Roman words under the Gurmukhi. The Punjabi word meanings show under the line as they do in the reader, not split word by word in version 1. | Parsing BaniDB's free-text meanings ("ਸੋਚੈ = ...") into word parts is its own job, with its own checks. |
| L6 | **Opening Learn pauses playback**, saves the place, and switches the audio session to recording. Closing switches it back. | Spec 3.7. The two can't share the session. |
| L7 | **An iPhone trial before any lesson screen.** Nikhil recites ten Japji lines and two with planted slips. The trial measures how many words the recognizer gets right, and whether the slips are caught, against the same rule as the pipeline. | Spec 3.7: the Nov 28 trials ran on the Mac only, and on reciters, not a learner's voice. |
| L8 | **Progress is remembered** (Nikhil, Dec 1, changed from "no progress"): Learn picks up at the next line, and a line recited right from memory counts as learned. The Learn button shows how far you've got, as GitaVani's shows Learning or Learned. | A child learns Japji Sahib over weeks, not in one sitting. |

## Open questions for Nikhil

1. L4: score against the Roman letters? This changes spec 3.7's plan.
2. L2: daily banis only at first, or the books too? **Decided by Nikhil, Dec 1:** every bani that has a timed voice, family voices included, so a child can learn in a family member's voice from the start. The whole books later, if people ask.
3. L1: one take from memory per line, or skip memory takes in version 1? **Decided by Nikhil, Dec 1:** one take from memory per line, with only the first letters showing. (GitaVani does two per verse; AmritBani's lines are short.)
4. Where Learn starts: from the line menu (touch and hold), or also a Learn button on each bani? **Decided by Nikhil, Dec 1:** both. A Learn button beside Play on each bani is the main way in, starting at the line you're on or at the top, like GitaVani's Learn button beside Play on each verse (with its graduation cap). "Learn from here" in a line's menu jumps into a given pauri.

## Not settled here

- Which words to mark Not checked, which the trial decides.
- The tip wording, which is app text for Nikhil's OK.
- Thresholds: they start from GitaVani's and get tuned on the trial's takes.
