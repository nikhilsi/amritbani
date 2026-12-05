# Trial: line timings from Apple's on-device recognizer (Nov 28, 2026)

The question: can we find when each line starts in a Gurbani recording that has no timing file?

## What was used

- Recording: Bhai Ranjeet Singh Chandan, Japji Sahib, 20:09 (SikhNet, play.sikhnet.com track 91699). Not in the repo.
- Text: BaniDB bani 2 (Japji Sahib), 385 lines, from api.banidb.com/v2/banis/2. Not in the repo.
- Recognizer: Apple SpeechAnalyzer through GitaVani's `scripts/chant_tools/transcribe.swift` with `TIMINGS=1`, on macOS 27.2.1. hi-IN and pa-IN gave identical transcripts. The output is Roman letters close to the text ("ik omkaar, satnaam, karta purkh, nirbhau, nirvair").

## Steps

1. `transcribe hi-IN japji.wav` with `TIMINGS=1` (16 kHz mono WAV). 49 seconds for the whole recording.
2. `align.py`: a word-level match of the heard words to the text's Roman transliteration (one-to-one, one-to-two, two-to-one, inside a band). A line starts at its first well-matched word. Lines run back to back.
3. `verify.py`: each line is cut out and recognized alone. It passes when it matches its own text at 0.6 or better and no worse than either neighbor. This is GitaVani's `build_line_timings.py --verify` method.
4. `build_player.py`, `serve.sh`, `serve_range.py`: a local listen-along page for checking by ear. `serve_range.py` supports HTTP Range so the browser can seek.

## Results

- 2,104 of 2,150 words matched (98%). All 385 lines placed, none out of order. Median line 2.8 s.
- 383 of 385 lines passed the check. Median score 0.91.
- The misses: line 2, the one-word title "Jap" (too short to recognize alone; its timing looks right), and line 364 in pauri 37 (cut about one word early).

`timings_japji_chandan.json` and `check_japji_chandan.json` hold the line numbers, BaniDB verse IDs, times and scores only.

## Running it again

The scripts import GitaVani's `scripts/build_chant_data.py` for its sound key and alignment. They look for a GitaVani checkout next to this repo (`../gitavani`), or wherever the `GITAVANI_SCRIPTS` environment variable points. The pipeline now carries its own copy (scripts/audio_tools.py).
