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

The path's costs were set before the first run and not tuned afterward. Two rules keep a line dark: 20 seconds of nothing from the shabad, or a poor match. Every number below uses them, and so does the listening page.

## Results

Score is the benchmark's. "Right when lit" counts only the seconds a line is lit.

| Recording | The app's model: score | Right when lit | The newer model: score | Right when lit |
|---|---|---|---|---|
| As recorded | 97.8% | 98.2% | 99.7% | 99.9% |
| With echo | 96.2% | 97.6% | 97.0% | 96.7% |
| With people chatting | 96.0% | 97.6% | 97.0% | 97.9% |
| With hiss | 98.3% | 98.4% | 99.6% | 99.8% |
| All three together | 84 to 89% (three tries) | 89 to 93% | 88.8% | 92.5% |
| All three, louder | 66 to 69% (three tries) | 80 to 84% | 68.0% | 83.2% |
| Others reciting Gurbani close by | 90.2% | 93.2% | 98.1% | 98.9% |

- **pieces beats sound:** 97.8% against 93.6% with the app's model, 99.7% against 96.3% with the newer one.
- **The iPhone's own copy of the model** (Core ML, 8-bit) scores the same 97.8%.
- **The unmarked five** follow a sensible order: rahao, verse, back to the rahao. The two models, on their own, pick the same line 98 to 99% of the time on three of them, 90% on Koi Bole Ram Ram and 77% on Mitar Pyare Nu, the one with an orchestra. Agreeing isn't proof. The page is there to judge them by ear.
- **Speed:** finding the path takes well under a second for a 10-minute kirtan on the Mac, after the model has run.

## What to keep in mind

- **Four recordings is a small test,** and results differ by recording. All three noises together gave 92 to 98% on two of them and 53 to 81% on the other two.
- **The model may have heard these four in training.** Its author also made the benchmark, and neither page says they were held out.
- **The noise is made by computer:** an artificial echo, and the Mac's voices chatting in English. A recording from a phone in a gurdwara would settle more than any of these.
- **A recording that runs on into another shabad** lights wrong lines in 66% of that part. A stricter rule (gate -1.0) brings it to 30% and costs 7 points on the right part. To settle in the spec.
- A line sung twice in a row stays lit throughout. The marks don't separate the two, so neither does the score.

## The review

An independent reviewer read the code cold (Dec 31). What it found, and what was done:

- Each 30-second window kept one frame too many, so times ran up to a second late by the end of a long recording. Fixed, and every score was run again from the start.
- The first scores didn't use the stay-dark rules and the page did. One setup everywhere now.
- One try at the noisy hall was called the result. There are three now, given as a range.
- The two models' loud-hall scores were quoted as one range. Split in the table.
- Nothing wrong found in the path search (60 random cases against a separate version), the scorer call, or the noise levels. The line times never reach the tracker.

## Files

- `lines_trial.py`: the two methods, scored. Writes `results.json`.
- `checks.py`: the hall, the other shabad, the unmarked five and the Core ML copy. Writes `checks-*.json`.
- `build_page.py`, `page.html`: the listening page, written to ~/Downloads (the sound is inside it, so it isn't committed).
- Not committed: the newer models and the saved scores, in data/raw/tools/kirtan-model-2026-12-31.
