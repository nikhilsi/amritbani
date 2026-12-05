# Learn trial on the Mac (Dec 1, 2026, #645)

The question: can the kirtan model, run on the phone, mark each word of a line a learner recites well enough for Learn (docs/learn-spec.md), before Nikhil's own voice tests it on the iPhone (L7)?

**How** (`learn_trial.py`): Khalis's four reciters of Japji Sahib stand in. Bhai Jarnail Singh (1002) is the voice being learned from; each of the other three (2002, 3002, 4002) is a learner reciting the line correctly. 336 lines that all four recite with a passing timing, 1,008 learner takes. The reference take marks words the model can't hear reliably as Not checked, as GitaVani's Learn does. Each learner take is scored as it is, then with two planted mistakes: a word swapped for a word from another line (a wrong word), and a word from another line added to the text (a skipped word). Scoring uses the timing's own sound keys and word cost; a word is Right at the bar or better.

**Results.** With the timing's alignment (`learn_trial.json`), planted mistakes slip through: at a bar of 0.45, 65% of wrong words and 42% of skipped words are caught. That alignment lets two words run into one heard word, which suits timing but lets a skipped word hide in its neighbor. With a strict alignment that doesn't (`learn_trial.json` with `--strict`, `learn_trial-strict.json`):

| Bar | Correct words marked Right | Wrong word caught | Skipped word caught | Not checked |
|---|---|---|---|---|
| 0.35 | 86.9% | 96.9% | 98.3% | 12.1% |
| 0.40 | 89.0% | 92.9% | 97.5% | 9.3% |
| 0.45 | 90.3% | 88.3% | 96.8% | 8.2% |
| 0.55 | 92.5% | 71.8% | 94.8% | 5.4% |

**So:** Learn scores with the strict alignment at a bar of 0.45 to start. About one correct word in ten is marked as a slip here, but these "learners" are other trained reciters with their own way of saying the words; a learner copying the voice they learn from should be closer. The bar gets tuned on Nikhil's takes in the iPhone trial, as the spec's L7 says. Phone round 11 (Dec 5) logged one take on the iPhone: 11 of 13 words Right, the last two Not checked, none wrongly marked Slipped. One take is too few to move the bar, so it stays at 0.45.
