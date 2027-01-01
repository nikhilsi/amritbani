# Listen (find the shabad from kirtan): AmritBani's spec section

**Status:** Approved by Nikhil on Dec 1, 2026 ("yes, always tap. go ahead"). S3 and S4 (the app's words) were approved the same day. Built and reviewed ([review answers](reviews/2026-12-01-find-by-listening-review.md)). Task #689. It shipped to testers in build 4 on Dec 5, with word-by-word (#673) and a family member's paath as the voice (#667), in one drop (Nikhil, Dec 1). Build 5 added its row on Home (#711). It's in 1.0 (build 6), on the App Store since Dec 6, and in the Android app since Dec 30.

**Based on** the Mac trials in scripts/trials/2026-12-01-kirtan/ (README parts 2 to 4):
- the kirtan-trained IndicConformer model (MIT), converted to Core ML, 8-bit, 128 MB
- Kirtan Saathi's search (MIT), ported in search.py
- On the public benchmark, the right shabad came first in 81% of checks. About 97% of "sure" answers on 27 more tracks were right.

## What the listener sees

1. **A row on Home,** under Continue and the Hukamnama: a sound-wave icon, "Find by listening" and "Hold your phone near kirtan" (Nikhil, Dec 5, #711, after a tester said it needed to be more prominent). **A sound-wave button beside the search choices** opens it too (a microphone until Dec 5, #713), in the same rounded box (since Dec 5); they appear once the search bar is tapped. (Agreed Dec 1: it's another way to find a shabad.)
2. **The first time:** the model downloads once, 128 MB, on Wi-Fi, like a whole book. It shows its progress and is listed in Downloads with its size, where it can be removed.
3. **Listening:** after about 10 seconds, the three most likely shabads appear. Each shows the line being sung, in Gurmukhi, and its ang or page. (Nikhil, Dec 1: the line being sung, not the shabad's first line, since those are the words the listener is hearing.) The list updates every 5 seconds as more is heard. When one leads clearly, it's marked as the likely one.
4. **Record** on a shabad (from #804, not released yet) records it from here: [record-shabad-spec.md](record-shabad-spec.md).
5. **Tap a shabad** to open it at the line being sung, marked, the way search results open. Nothing plays: the kirtan is coming from outside the phone.
6. **Stop** ends listening. It also stops on its own after 2 minutes. If nothing has become likely by then, it says so and suggests holding the phone closer to the sound.

## How it works

- The microphone feeds a rolling 30 seconds of audio, at 16 kHz. Since #804 the iPhone keeps the same 30 seconds at full quality too, for a recording that carries on from here ([R5](record-shabad-spec.md)).
- Every 5 seconds, the last 30 seconds go through the Core ML model on the phone. Its letter pieces are joined into Gurmukhi words.
- The words become sound keys, the pipeline's spelling-blind form. Its converters (Gurmukhi to Hindi letters to Roman to sound key) are ported to Swift. Learn's spec already plans the same port.
- The search is ported to Swift:
  - letter triples weighted by rarity pick candidate lines and shabads
  - each candidate is aligned against its whole text, with jumps back to any line or word
  - a shabad scores the share of what was heard that its text explains
  - the index builds once, off the main thread, on first use
- "Likely": the top shabad leads the second by more than 0.10, the bar tested in the trials.
- If AmritBani is playing, Listen pauses it, as Learn does.
- Nothing leaves the phone. Only the microphone permission is needed; Apple's speech recognition isn't used.
- Works on iOS 17 and later, the app's minimum.
- The model lives on our R2 at audio.amritbani.app (Nikhil, Dec 1) and is checked against its SHA-256 after download.

## Testing

- The Swift sound keys and search must match the Python ones on the trial's saved transcripts: the same keys, and the same top three on every clip.
- The Swift engine on the benchmark recordings, run on the Mac, must come close to the Mac trial's 81%.
- An independent review of the code, with answers in docs/reviews/.
- A phone round for Nikhil: speed on his iPhone 15 Pro, and kirtan played from his laptop or at the gurdwara. Passed in round 11 (Dec 5), with kirtan from YouTube on the laptop.

## Proposed decisions

| # | Decision | Why |
|---|---|---|
| S1 | **The listener taps the shabad.** The app never opens one on its own, even when it's likely. Decided by Nikhil, Dec 1: "yes, always tap." | The search can be sure and wrong when the kirtan includes lines from outside the two books. The paper's iPhone app shows candidates for the same reason. |
| S2 | **Both books are searched.** Bhai Gurdas Ji's vaaran and Bhai Nand Lal Ji's bani are left for later. | They would cut the sure-but-wrong case, but they're new data for the app. |
| S3 | **The microphone permission line covers Listen and recording paath (#667):** "AmritBani uses the microphone to find the shabad from kirtan near you, and to record paath when you choose. The sound stays on your iPhone." | One line for both uses. It replaces the kirtan-only line approved Dec 1. The speech recognition line isn't needed. Later on Dec 1 Nikhil approved a shorter line that covers Learn too, the one 1.1 and Android have (#804 adds recording kirtan): "AmritBani uses the microphone to find a shabad from kirtan, record paath, and hear you recite in Learn." |
| S4 | **The screen's words** (the download prompt, Listening, Likely, the not-found message) get drafted for Nikhil's OK before they're built. Approved by Nikhil, Dec 1, all of them: the title "Find by listening" (he asked for something more specific than "Listen"), "This couldn't start. Try again." for a failure, and the Help entry, which since Dec 5 starts "Tap Find by listening on the home screen while kirtan is playing near you." (approved by Nikhil). S3's microphone line is approved too. | writing-rules rule 28. |

## Since settled

- The tester note for build 4: Nikhil approved it, and it went out with build 4 on Dec 5.
