# Trial: finding a shabad from kirtan playing nearby (Dec 1, 2026, #674)

The question: can the phone hear a few seconds of kirtan and open the shabad being sung, like Shazam?

## What was used

- Seven kirtan tracks from archive.org, each titled with its shabad, by seven raagi jathas: Bhai Harjinder Singh Srinagar Wale, Padamshri Bhai Nirmal Singh Ji Khalsa, Bhai Satvinder Singh Ji and Bhai Harvinder Singh Ji, Dr. Gurnam Singh Ji, Bhai Jaspreet Singh Ji, Bibi Simarjeet Kaur Ji and Bhai Anantvir Singh Ji. Audio isn't in the repo (data/raw/kirtan-trial/manifest.tsv lists them with their MD5s).
- Answers: the shabad each title names, found by search and checked by hand. Two needed care. The "Birha Birha" search picked a Dasam Granth line, and the answer is Sheikh Farid's salok on ang 1379. "Sajanra Mera Sajanra" wasn't found under any spelling tried, so it isn't scored.
- Clips of 10, 20 and 30 seconds at 10 places through each track. Each clip was cut out and recognized on its own, the way a phone would hear it.
- Recognizers:
  - Apple's on-device recognizer (hi-IN, the one the phone has; pa-IN gives the same)
  - whisper.cpp large-v3-turbo (1.6 GB, Mac only)
  - large-v3-turbo compressed to 5 bits (574 MB), 1.5 s per 30-second clip on the Mac
  - two phone-sized whisper models, small (190 MB) and base (60 MB), both 5-bit
- Apple's sound isolation audio unit (`isolate.swift`, AUSoundIsolation, public on iOS 16 and later) was tried in front of Apple's recognizer, to turn the harmonium and tabla down.

## Results

**Apple's recognizer can't hear sung kirtan.** On most clips it heard nothing. On some it heard English that wasn't sung ("Ain't my booty heart..."). With the instruments turned down about 8 dB by sound isolation, it still heard nothing. The search found the shabad on 1 to 3% of clips (`trial.py`, `results.json`).

**What each recognizer hears of the shabad** (`heard.py`, `heard.json`). Over 50 thirty-second clips of the five tracks whose clips all come from their title's shabad, this counts the heard words of four letters or more and how many closely match a word of that shabad. The same count against a different shabad shows what chance gives.

| Recognizer | Size | Words heard | In the shabad | Chance | Clips with 3 or more shabad words |
|---|---|---|---|---|---|
| Apple | on the phone | 28 | 2 (7%) | 0% | 0 of 50 |
| whisper large-v3-turbo | 1.6 GB | 386 | 179 (46%) | 16% | 24 of 50 |
| whisper large-v3-turbo, 5-bit | 574 MB | 363 | 151 (42%) | 10% | 19 of 50 |
| whisper small | 190 MB | 389 | 86 (22%) | 6% | 11 of 50 |
| whisper base | 60 MB | 222 | 31 (14%) | 3% | 2 of 50 |

**The search needs work even with whisper.** On whisper large's 30-second clips, the search found the shabad on 6 of 60 clips (10%). The search matched rare letter triples, then re-ranked lines by how many of their words were heard in order. The right shabad was often in the top five but not first. What got in the way:
- Whisper writes words over music that no one sang: "कर दो" closes most segments, and "subscribe" appears too. They're now dropped.
- Long Dasam Granth passages whose lines repeat similar words outscore the shabad being sung.
- Raagis sing lines from other banis between a shabad's own lines. In "Kis Naal Kichai Dosti" that happens often, so a clip can rightly match another shabad.

## What it means

- With the recognizer the app may use today, the feature can't work.
- Whisper can hear kirtan. Shipping it would bring an outside package (whisper.cpp) into an app that has none, and a model download. Even then, a phone-sized model heard enough of the shabad on about 1 clip in 5. The large model managed about 1 in 2, and the search would need its own work.

Others are working on this too, with speech models trained on kirtan: [docs/research/2026-12-01-kirtan-recognition.md](../../../docs/research/2026-12-01-kirtan-recognition.md).

## Part 2: a model trained on kirtan, and a better search (Dec 1, later)

Nikhil approved two Mac steps: test a compressed large model, and make the search find the shabad most of the time. The research turned up speech models trained on kirtan itself, so those were tested too.

**The kirtan model** (`kirtan_model.py`): karansea/indicconformer-stt-pa-ctc-shabad-preview (MIT), the 184 MB int8 ONNX file Kirtan Saathi ships, pinned to its Hugging Face revision and checked by SHA-256. It writes Gurmukhi directly. On the clip above it heard "ਮੇਰੋ ਸੁੰਦਰ ... ਕਾਹੁ ਮਿਲੈ". On the same 50 clips it put 3 or more of the shabad's words in 24, as many as the 1.6 GB whisper. Its chance level was lower (8% against 16%), and it ran 30 seconds of audio in 0.2 s on the Mac.

| Recognizer | Size | Words heard | In the shabad | Chance | Clips with 3 or more shabad words |
|---|---|---|---|---|---|
| kirtan model (IndicConformer, kirtan-trained) | 184 MB | 370 | 163 (44%) | 8% | 24 of 50 |

**The search** (`search.py`): Kirtan Saathi's method (MIT), written again over our sound keys. Rare letter triples pick candidate lines and shabads. Each candidate is then checked by aligning what was heard against the shabad's whole text, with jumps back to any line or word allowed, so repeats and returns to the rahao fit. A shabad scores the share of what was heard that its text explains.

**On the public benchmark** (`bench.py`, `bench.json`): the four hand-marked recordings of "Live Gurbani Captioning benchmark v1", each also started a third and two thirds of the way in. It listened the way the app would: every 5 seconds, the last 30 seconds of audio through the kirtan model and the search.
- The right shabad came first in 542 of 662 checks (82%), and in the top three in 548 (83%).
- Three of the four recordings were right within 10 to 30 seconds of listening, from every start.
- One recording, zOtIpxMT9hU, was right on only 24 of 111 checks. To look into.
- Whenever the top shabad led the second by more than 0.10, it was right; 469 right answers cleared that bar. This was found on the same data, so it's a starting point to check on new recordings, not a proven rule.

**On our seven tracks** (`search.json`), the right shabad came first on 16 of 60 thirty-second clips with the kirtan model (15 before the search's tie order and 64-bit tables matched the app's Swift port; the benchmark and the sure-rule numbers didn't change). Most misses come from the answer key, not from confident mistakes:
- Bibi Simarjeet Kaur's track runs 30 minutes, likely several shabads. The search's lead stayed under 0.10 almost everywhere, so it would have said "not sure". The one time it led by more, it named the title shabad.
- On Bhai Nirmal Singh's track it was sure, at 2.5 minutes, of the salok that follows the title salok. The raagi sings both, but the key counted it wrong.

## Part 3: the kirtan model on Apple's own engine (Core ML)

The question: can the app run the model with Core ML, Apple's built-in engine, so the app needs no outside code? (`coreml_convert.py`)

- The model's page has its full-precision ONNX file (480 MB) but not its training checkpoint, and Apple's converter no longer reads ONNX. So the route was ONNX to PyTorch (onnx2torch), then PyTorch to Core ML (coremltools 9), for a fixed 30-second window. Shorter audio is padded with silence, and its true length is passed in.
- Two small fixes were needed:
  - Two operations in the model's preprocessing leave an optional upper limit blank, which onnx2torch can't read. The blank was dropped, which means the same thing.
  - coremltools has no rule for one product operation, used once on a shape. Core ML has the operation, so the rule was added.
- The PyTorch copy matched onnxruntime to within 0.00013 on the letter scores.
- Core ML sizes: 254 MB with 16-bit weights, 128 MB with weights compressed to 8 bits. The 8-bit copy runs a 30-second window in 0.16 s on the Mac.
- On the benchmark, run the same way as above (`bench.py --coreml`, `bench-coreml.json`), the 8-bit Core ML copy put the right shabad first in 536 of 662 checks (81%), against 542 (82%) for the ONNX model. Top three: 547 against 548. The highest lead on a wrong answer was 0.115.

So the model can run in the app on Apple's own engine, at 128 MB. Still to measure: its speed on an iPhone. That needs the Swift side: the microphone, the model, the decoding, and the search ported to Swift.

**The version the app ships (kirtan-v2, Dec 1).** The copy above did its math in 16-bit numbers. In the iOS Simulator, where Core ML runs on the processor only, its output came back as all zeros. So the app's copy keeps the 8-bit weights and does its math in 32-bit numbers (`coreml_convert.py --fp32`). It's the same size, 129 MB. The app runs it on the processor only: on a Mac that takes 66 MB of memory and 0.4 to 0.5 s a window, where letting Core ML choose its chips took about 0.9 GB and 4 to 6 s for the first window (the app's review, finding 3). On the benchmark, rerun with this copy (`bench-coreml.json`), the right shabad came first in 537 of 662 checks (81%), top three 548 (83%). The highest lead on a wrong answer was 0.139. Two wrong answers led by more than 0.10, one by more than 0.12, none by more than 0.15.

## Part 4: the "sure" rule on 27 recordings it wasn't tuned on

(`sure.py`, `sure.json`.) Thirty more kirtan tracks of 2.5 to 12 minutes from the same archive.org collection, each titled with its shabad. Most are by two jathas, since that's what the collection holds. The answer key was found by search and checked by hand. Three tracks aren't scored because their title doesn't settle the shabad. The app's way of listening was used: from the start, a third and two thirds in, every 5 seconds over the last 30 seconds. With the shipping model (kirtan-v2, `sure.json`), that gave 5,742 checks. The first run, with the 16-bit-math copy, gave nearly the same numbers (5,747 checks, 93.3% at 0.10).

| Bar (lead over the second shabad) | Sure checks | Of those, the title's shabad |
|---|---|---|
| 0.08 | 2,870 (50%) | 92.4% |
| 0.10 | 2,629 (46%) | 93.2% |
| 0.12 | 2,395 (42%) | 93.9% |
| 0.15 | 2,094 (36%) | 94.7% |
| 0.20 | 1,523 (27%) | 95.5% |

The hand check below was done on the first run's 176 sure answers that named another shabad. The shipping model has 179.

At 0.10, 176 sure answers named another shabad. The six biggest groups were checked against what the model heard:
- Five were right. The raagi sang that line, between the title shabad's own lines:
  - the Farid salok before "Pir Dekhan Ki Aas" (20 checks)
  - "ਕਿਆ ਮੁਹੁ ਲੈ ਬੋਲਹ ਗੁਣ ਬਿਹੂਨ..." (22)
  - "ਨਾਨਕ ਜਿਸੁ ਪਿੰਜਰ ਮਹਿ ਬਿਰਹਾ ਨਹੀ..." (17)
  - "ਕਾਹੇ ਨ ਖੰਡਸਿ ਅਵਗਨੁ ਮੇਰਾ" (17)
  - "ਹਮ ਬੈਠੇ ਤੁਮ ਦੇਹੁ ਅਸੀਸਾ" (12)
- One was wrong (41 checks). The raagi sang lines that are in neither book ("ਧੰਨੁ ਗੁਰ ਗੋਬਿੰਦ ਸਾਹਿਬ..."), and the search was sure of a Dasam Granth kabit anyway.

So at the 0.10 bar, about 97% of sure answers name a shabad the raagi was singing: on the first run, 2,542 of 2,630 confirmed, with 47 small groups not checked. The danger is text from outside the two books, such as Bhai Gurdas Ji's vaaran or other poetry sung in kirtan. There the search can be sure and wrong. Two ways to meet it:
- Show the top few shabads for the listener to tap, as the paper's iPhone app does, instead of opening one alone.
- Add the other texts BaniDB carries, such as Bhai Gurdas Ji's vaaran and Bhai Nand Lal Ji's bani, so a line from them is found as itself.

## Part 5: the same model timing recited paath (#667)

(`paath_timing.py`, `paath_timing.json`.) If the kirtan model can time paath, the phone can time a family member's recording with the model Find by listening already downloads, on iOS 17. Apple's recognizer needs iOS 27. The check is the one calibrate_timing.py ran (spec 4.4). The model's word times on Khalis's four Japji Sahib and four Jaap Sahib recordings, in 30-second windows that overlap by 5 seconds, were aligned to BaniDB's text with the pipeline's aligner, and each line's start was compared with Khalis's hand-made start.

| Recognizer | Median error | Placed lines within 1 s | Lines passing the check | Of those, within 1 s |
|---|---|---|---|---|
| kirtan model | 0.24 s | 87.2% | 69.4% | 95.1% |
| Apple (calibration.json) | 0.22 s | 95.2% | 71.5% | 96.7% |
| whisper (calibration.json) | 0.31 s | 80.1% | 64.7% | 92.1% |

So the kirtan model times paath about as well as Apple's recognizer. One recording, Bhai Rajinderpal Singh's Japji Sahib, came out poorly (35% within 1 s). That's to look into.

## Part 6: five YouTube kirtans for phone round 11 (Dec 5, 2026)

(`youtube.py`, `youtube.json`.) Five kirtans on YouTube, each titled with its shabad, picked so Nikhil can check Find by listening on his iPhone (round 11, card T48) against a known answer. Each was saved with yt-dlp and run on the Mac the way the app listens: every 5 seconds over the last 30 seconds, from the start to the end, with the model copy the app downloads. "Likely" is the app's bar, a lead of more than 0.10.

| Kirtan | Should find | Right shabad first | Likely | Likely and wrong |
|---|---|---|---|---|
| Tati Vao Na Lagai, Bhai Harjinder Singh | Ang 819 | 82 of 107 (77%) | 74, from 75 s | 3, around 5:30 (Ang 1110) |
| Mera Baid Guru Govinda, Bhai Rai Singh Ji | Ang 618 | 76 of 82 (93%) | 75, from 25 s | none |
| Koi Bole Ram Ram, Bhai Jaswinder Singh Ji | Ang 885 | 20 of 55 (36%) | 6, from 25 s | none |
| Thir Ghar Baiso, Bhai Sarabjit Singh Ji | Ang 201 | 96 of 105 (91%) | 92, from 10 s | none |
| Mitar Pyare Nu, Bhai Harjinder Singh Ji (live, with an orchestra) | Dasam Granth page 711 | 7 of 83 (8%) | none | none |

- Tati Vao Na Lagai was picked as a hard case: about ten other shabads share its words. It found Ang 819 once the singing started. The three wrong Likely checks name Tukhari Mahalla 1 (Ang 1110); not checked by ear whether a line from it was quoted there.
- Mitar Pyare Nu is four lines long. The model heard pieces of it ("ਪਿਆਰੇ", "ਹਾਲ", "ਬਿਨ ਰੋਗੁ") among words that aren't in it, and too few rare words for the search to settle on it. It never marked anything Likely, so a listener sees no false answer, only no answer.
- The tracks' first 10 to 50 seconds are spoken or instrumental, where nothing should be found.

## What it means now

- With a model trained on kirtan (184 MB, MIT) and Kirtan Saathi's search, the phone can find the shabad from kirtan playing nearby. On the benchmark that took about 10 to 30 seconds of listening, on three recordings of four.
- What was left to settle before any app code, and how it went (the app's Find by listening, docs/listen-spec.md, shipped in build 4 on Dec 5):
  - Running it on Apple's own engine: done on the Mac (part 3), 128 MB, as accurate as the original. The app ships the 32-bit-math copy (kirtan-v2). On Nikhil's iPhone in phone round 11 it found a kirtan played from YouTube, and the phone didn't get warm or slow.
  - Where the 128 MB download comes from: our R2, at audio.amritbani.app (Nikhil, Dec 1), checked by SHA-256.
  - The "sure" rule: checked on 27 more recordings (part 4). About 97% of sure answers are right. Lines from outside the two books can still fool it, so the app always lets the listener tap the shabad.

## Files

- `trial.py`: cuts, recognizes and searches the clips. Writes `results.json`. Its notes record the first run (letter triples alone) and the second (filler dropped, in-order re-ranking).
- `heard.py`: the per-recognizer counts in the table. Writes `heard.json`.
- `isolate.swift`: runs a recording through Apple's sound isolation unit, offline (`swiftc -O -parse-as-library isolate.swift -o data/raw/tools/isolate`).
- `kirtan_model.py`: runs the kirtan-trained model on the clips. Needs onnxruntime and numpy in data/raw/tools/venv (Mac only).
- `search.py`: the alignment search, scored on the clips. Writes `search.json`.
- `coreml_convert.py`: converts the model to Core ML and checks it against the original. Writes the .mlpackage files into data/raw/tools/kirtan-model (not committed).
- `bench.py`: the model and the search on the public benchmark. Writes `bench.json`, or `bench-coreml.json` with `--coreml`.
- `sure.py`: the sure rule on 27 more titled tracks (data/raw/kirtan-trial2, not committed). Writes `sure.json`.
- `youtube.py`: the five YouTube kirtans of part 6. Writes `youtube.json`. The audio is in data/raw/kirtan-youtube (not committed).
- `paath_timing.py`: the kirtan model timing recited paath against Khalis's hand-made line starts. Writes `paath_timing.json`. The benchmark and its audio are fetched into data/raw/kirtan-bench (not committed).
