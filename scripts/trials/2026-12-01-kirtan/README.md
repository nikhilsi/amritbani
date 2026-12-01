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

## Files

- `trial.py`: cuts, recognizes and searches the clips. Writes `results.json`. Its notes record the first run (letter triples alone) and the second (filler dropped, in-order re-ranking).
- `heard.py`: the per-recognizer counts in the table. Writes `heard.json`.
- `isolate.swift`: runs a recording through Apple's sound isolation unit, offline (`swiftc -O -parse-as-library isolate.swift -o data/raw/tools/isolate`).
