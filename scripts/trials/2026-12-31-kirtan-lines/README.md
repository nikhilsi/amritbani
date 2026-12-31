# Trial: which line of a kirtan is being sung (Dec 31, 2026, #804)

A friend asked to record a raagi at a kirtan and keep the recording on that shabad. Recording and playing it back is work the app already does. The open question was the lit line: kirtan repeats lines and goes back to the rahao, and the timing for recited paath doesn't expect that.

This is easier than live captioning. The shabad is known, and the timing runs on the whole recording after Finish.

## What was used

- **Marked recordings:** "Live Gurbani Captioning benchmark v1" (data/raw/kirtan-bench, pinned at 5cfa23d, still its newest version on Dec 31). Four kirtans, 28 minutes, every line's start and end marked by hand. Scored with its own eval.py: every second is right or wrong, with a second of slack where the line changes. Gaps between lines accept anything, so an empty answer scores 26%.
- **Unmarked recordings:** the five YouTube kirtans of Dec 5 (data/raw/kirtan-youtube).
- **Models:** the one the app has (karansea, May 2026, still its author's newest), and a newer one that takes the same input and gives the same output (Manveer04/indicconformer-pa-v3-kirtan-int8, Nov 2026, a phone-size copy of surindersinghssj/indicconformer-pa-v3-kirtan, Apache 2.0). Newer models from Gurbani-AI-sevadaar (Dec 2026) and gurbani-captioning (Nov 2026) need a Hugging Face sign-in, so they weren't tried.
- **Tools:** Python 3.14.5, numpy 2.6.0 and onnxruntime 1.32.0, the newest numpy and onnxruntime on Dec 31, in data/raw/tools/venv314. The Core ML check runs in the older venv, since coremltools 9.0 is there.

## The method

`lines_trial.py` compares two ways of getting from the model to lines.

- **sound:** read out the words the model heard, then align them to the shabad by sound, as Find by listening's search does.
- **pieces:** skip the words. Take the model's score for every letter piece at every moment, and find the best path through the shabad's own lines. The path may repeat a line, go on to the next, or jump to any line or word at a cost. A filler covers the instruments.

The path's costs were set before the first run and not tuned afterward. Two rules keep a line dark: 20 seconds of nothing from the shabad, or too little of the line clearly heard (7 of its letter pieces, or 60% of a short line's). The second rule was chosen on these same recordings, after Nikhil played the page and one kirtan opened with 50 seconds of talk.

The same path gives the word being sung, so the word can light up inside the line, as it does for paath.

## Results

Score is the benchmark's. "Right when lit" counts only the seconds a line is lit.

| Recording | The app's model: score | Right when lit | The newer model: score | Right when lit |
|---|---|---|---|---|
| As recorded | 99.4% | 99.5% | 99.7% | 99.9% |
| With echo | 95.6% | 98.2% | 95.9% | 99.0% |
| With people chatting | 97.0% | 98.8% | 95.6% | 100% |
| With hiss | 98.5% | 99.1% | 99.7% | 99.9% |
| All three together | 81 to 84% (three tries) | 92 to 98% | 85.5% | 93.8% |
| All three, louder | 63 to 65% (three tries) | 87 to 96% | 68.2% | 89.7% |
| Others reciting Gurbani close by | 88.1% | 94.9% | 98.1% | 99.6% |

- **pieces beats sound:** 99.4% against 93.6% with the app's model, 99.7% against 96.3% with the newer one.
- **The iPhone's own copy of the model** (Core ML, 8-bit) scores the same 99.4%.
- **Talk before the singing stays dark.** Tati Vao Na Lagai opens with 50 seconds of a story. The first line lights at 49 s, as the singing starts.
- **A recording that runs on into another shabad** lights a wrong line in 8% of that part. Without the clearly-heard rule it was 89%.
- **The unmarked five** follow a sensible order: rahao, verse, back to the rahao. The two models, on their own, pick the same line at least 98% of the time where both light one. Agreeing isn't proof.
- **Words:** nobody has marked them, so there's no score. The two models put the same word within 0.3 seconds of each other 97 to 100% of the time on three of the unmarked five, 84% on Koi Bole Ram Ram and 53% on Mitar Pyare Nu, the one with an orchestra.
- **Speed:** finding the path takes well under a second for a 10-minute kirtan on the Mac, after the model has run.

## What to keep in mind

- **Four recordings is a small test,** and results differ by recording. With all three noises, two of them score 93 to 100% and the other two 45 to 71%, mostly from lines left dark.
- **The model may have heard these four in training.** Its author also made the benchmark, and neither page says they were held out.
- **The noise is made by computer:** an artificial echo, and the Mac's voices chatting in English. A recording from a phone in a gurdwara would settle more than any of these.
- **Short lines sung fast stay dark too often** in these numbers. Koi Bole Ram Ram is lit half the time. The app's own version (scripts/kirtan_timing.py) asks for 40% of a short line, not 60%, which lights it 68% of the time and leaves the other scores as they are.
- A line sung twice in a row stays lit throughout. The marks don't separate the two, so neither does the score.

## The review

An independent reviewer read the code cold (Dec 31). What it found, and what was done:

- Each 30-second window kept one frame too many, so times ran up to a second late by the end of a long recording. Fixed, and every score was run again from the start.
- The first scores didn't use the stay-dark rules and the page did. One setup everywhere now.
- One try at the noisy hall was called the result. There are three now, given as a range.
- The two models' loud-hall scores were quoted as one range. Split in the table.
- The clearly-heard rule and the words came after the review. They get their own review when this is built into the app.
- Nothing wrong found in the path search (60 random cases against a separate version), the scorer call, or the noise levels. The line times never reach the tracker.

## Files

- `lines_trial.py`: the two methods, scored. Writes `results.json`.
- `checks.py`: the hall, the other shabad, the unmarked five and the Core ML copy. Writes `checks-*.json`.
- `build_page.py`, `page.html`: the listening page, three recordings with line and word lit, written to ~/Downloads (the sound is inside it, so it isn't committed).
- Not committed: the newer models and the saved scores, in data/raw/tools/kirtan-model-2026-12-31.
