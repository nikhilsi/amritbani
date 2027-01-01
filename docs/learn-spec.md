# Learn (chant coach): AmritBani's spec section

**Status:** Drafted Nov 29, 2026; all four open questions answered by Nikhil on Dec 1, the lesson's words approved the same day, and Learn moved into build 4, after family voices (#667). Built Dec 1. Since the draft: Learn listens with Find by listening's kirtan model on the phone, so it runs on iOS 17 too, instead of Apple's recognizer (stated to Nikhil, Dec 1, without objection); it scores with the same sound keys the timing uses (L4), with a strict alignment the Mac trial chose (scripts/trials/2026-12-01-learn); and a lesson can play the line in a family voice. Reviewed ([answers](reviews/2026-12-01-learn-review.md)). The iPhone trial (L7) ran in phone round 11 on Dec 5. Learn shipped to testers in build 4 that day. It's in 1.0 (build 6), on the App Store since Dec 6, and in the Android app since Dec 30.

**Based on** GitaVani's `docs/chant-coach-spec.md`. These parts carry over unchanged:

- Listening on the phone, with nothing leaving it. GitaVani uses Apple's recognizer (iOS 27); AmritBani uses the kirtan model on Core ML (iOS 17), the one Find by listening downloads.
- Marks of Right, Slipped and Not checked, each with a symbol as well as a color.
- One tip per try.
- "Not checked" decided on the phone by running the reciter's own audio through the recognizer.
- Audio never leaves the phone.

## Decisions

| # | Decision | Why |
|---|---|---|
| L1 | **The practice unit is one line.** A lesson starts at the line you choose (touch and hold, then Learn) and moves on one line at a time: hear the reciter, recite it back, see the marks, Try again or Next line. Each line ends with one take from memory, with only the first letters showing. There's no "join" step in version 1. | A Japji pauri can be 10 lines or more; GitaVani's whole-verse steps don't fit. |
| L2 | **Daily banis first.** Learn is offered on the daily banis' recordings and family voices, on lines whose timing passed the check. The whole books come later. | The Khalis recordings are short and their timings are proved line by line (92.7% by their own audio). A book recording is an hour-long, 28 MB part per line learned. |
| L3 | **Learn downloads the recording first**, keeps it with the other downloads, and plays the line from the file. | Spec 3.7. Seeking to a line in a stream is unreliable on a slow connection. |
| L4 | **Score against BaniDB's Roman letters, not its Hindi letters** (a change from spec 3.7). The line's Roman words and the kirtan model's Gurmukhi words both go to the sound keys the timing uses (SoundKey, ported from `audio_tools`). | Gurbani often leaves a word's final ਿ or ੁ unspoken ("ਨਾਮੁ" is said "naam"). BaniDB's Roman letters follow how it's recited; its Hindi letters keep the marks. The pipeline already aligns the recognizer against the Roman letters, and that's what was calibrated on Khalis's recordings. |
| L5 | **Marks go on the line's own words**, as Roman words under the Gurmukhi. The Punjabi word meanings show under the line as they do in the reader, not split word by word in version 1. | Parsing BaniDB's free-text meanings ("ਸੋਚੈ = ...") into word parts is its own job, with its own checks. |
| L6 | **Opening Learn pauses playback**, saves the place, and switches the audio session to recording. Closing switches it back. | Spec 3.7. The two can't share the session. |
| L7 | **A trial on a learner's voice.** First on the Mac, done Dec 1, with Khalis's other reciters standing in (scripts/trials/2026-12-01-learn), which chose the scoring. Then on the iPhone in the phone round: Nikhil recites Japji lines, some with planted slips, and the bar is tuned on his takes. Round 11 (Dec 5) logged one take, too few to tune on, so the bar stays at 0.45. | The Mac trials ran on reciters, not a learner's voice. |
| L8 | **Progress is remembered** (Nikhil, Dec 1, changed from "no progress"): Learn picks up at the next line, and a line recited right from memory counts as learned. The Learn button shows how far you've got, as GitaVani's shows Learning or Learned. | A child learns Japji Sahib over weeks, not in one sitting. |

## The lesson (drafted Dec 1, after the four answers)

1. **Learn** sits under Play, beside the voice name, on a bani that has a timed voice (a catalog voice or a family voice). Its label shows progress: Learn, Learning, Learned. A line's menu has **Learn from here**.
2. The first time, Learn needs the kirtan model (Find by listening's one-time 128 MB download), and a catalog voice's recording is downloaded if it isn't on the phone (L3). Opening Learn pauses the paath (L6).
3. **Each line:** the voice recites it, in the bani's chosen voice, a family voice included. The line shows in Gurmukhi with its Roman words under it. The learner taps the microphone, recites, and taps again (it also stops on its own after twice the line's length plus a few seconds). Each Roman word gets a mark, Right, Slipped or Not checked, with a symbol as well as a color, and one tip shows. Buttons: Hear again, Try again, From memory, Next line.
4. **From memory:** only the first letters of the Gurmukhi words show. When every checked word is Right, the line is learned.
5. **Progress:** Learn opens at the line after the last one reached; learned lines are remembered on the phone.
6. **Scoring** (the Mac trial, scripts/trials/2026-12-01-learn): the line's Roman words to sound keys against what the kirtan model heard, with a strict alignment (no two words run into one), Right at a cost of 0.45 or less. Words the model can't hear in the voice's own line are Not checked and never count against the learner. Nikhil's takes were to tune the bar (L7).

## The screen's words (approved Dec 1)

- Button: **Learn**, **Learning**, **Learned**. Line menu: **Learn from here**
- First time: "Learn needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi."
- On each line: "Listen, then tap the microphone and recite the line." While recording: "Listening. Tap again when you finish."
- Buttons: **Hear again**, **Try again**, **From memory**, **Next line**
- From memory: "Now from memory. Only the first letters show."
- Marks, for VoiceOver: **Right**, **Slipped**, **Not checked**. Under the words: "{n} of {m} words checked"
- The first Not checked: "Not checked: AmritBani can't hear this word reliably yet."
- Tips, one per try: "You skipped {word}." / "Listen again to {word}." / "That take didn't finish. Try the whole line." / "All words right. Next line when you're ready." / After a right take from memory: "Learned. Next line when you're ready."
- At the end: "That's the end of {bani}."
- Help entry, **Learn**: "Tap Learn near Play. Listen to a line, recite it, and see which words were right. Then say it once more from memory. Learn remembers where you stopped. To start anywhere, hold a line and choose Learn from here."

## The questions, answered

1. L4: score against the Roman letters? **Settled Dec 1:** yes, with the timing's sound keys (stated to Nikhil without objection).
2. L2: daily banis only at first, or the books too? **Decided by Nikhil, Dec 1:** every bani that has a timed voice, family voices included, so a child can learn in a family member's voice from the start. The whole books later, if people ask.
3. L1: one take from memory per line, or skip memory takes in version 1? **Decided by Nikhil, Dec 1:** one take from memory per line, with only the first letters showing. (GitaVani does two per verse; AmritBani's lines are short.)
4. Where Learn starts: from the line menu (touch and hold), or also a Learn button on each bani? **Decided by Nikhil, Dec 1:** both. A Learn button beside Play on each bani is the main way in, starting at the line you're on or at the top, like GitaVani's Learn button beside Play on each verse (with its graduation cap). "Learn from here" in a line's menu jumps into a given pauri.

## Since settled

- Not checked: the words the kirtan model doesn't hear within the bar in the voice's own line.
- The tips: approved by Nikhil, Dec 1 (above), with one added after the review for a take with nothing in it.
- The bar: 0.45 with the strict alignment, from the Mac trial. Phone round 11 logged one take, too few to move it.
