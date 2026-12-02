#!/usr/bin/env python3
"""
Test answers for the app's Swift port of the pipeline's timing (family voices, #667): the phone times a
family member's recording the way the pipeline timed the catalog's recordings. For the first 120 lines of
Japji Sahib in Khalis's recording 1002, and the kirtan model's words for that stretch (paath_timing.py's
transcript), this writes what the Python gives at each step:

- each line's sound keys (audio_tools.line_keys);
- the whole-recording aligner's places (audio_tools.line_starts);
- the windowed aligner's places (audio_tools.long_line_starts, with 120-second windows overlapping by 20 so
  the short stretch still spans several windows);
- whether each place passes the calibrated rule (align_book_audio.passes);
- word starts for each passing line of two or more words (word_timings: heard_in, match_words, place_words,
  spread), with one recognizer.

The Swift test (PaathTimingTests) must give the same.

Writes, committed: ios/AmritBaniTests/Fixtures/paath-timing.json.
Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/paath_fixture.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import align_book_audio as ab  # noqa: E402
import word_timings as wt  # noqa: E402
import calibrate_timing as cal  # noqa: E402

TRACK, BANI, LINES = 1002, 2, 120
WINDOW, OVERLAP = 120.0, 20.0
OUT = os.path.join(at.ROOT, "ios", "AmritBaniTests", "Fixtures", "paath-timing.json")


def family_rows(romans, got, duration):
    """FamilyVoiceTimer's recipe, built from the pipeline's own steps (align_book_audio): lit_starts (the
    calibrated pass rule, the recognizer-heard-enough rule, the longest rising run) on three tries, keeping the
    one that lights the most lines (the first on a tie): the windowed aligner on every line; the whole-recording
    aligner on the lines up to the last one the windowed pass lit; the whole-recording aligner on every line.
    The pipeline ran the second try only up to 25 minutes, and not the third: on the eight Khalis recordings with
    the kirtan model, all three light as many lines or more (26 minutes of Jaap Sahib: 493 against 314, 467
    and 282 of them within a second of Khalis). Then entries with head=True. Rows are (index, start, end, flag),
    rounded as the timing files are."""
    lines = [{"roman": r, "keys": "".join(at.line_keys(r))} for r in romans]
    best = ab.lit_starts(lines, [got], duration)
    lit = [k for k, s in enumerate(best) if s is not None]
    tries = []
    if lit and lit[-1] + 1 < len(lines):
        again = ab.lit_starts(lines[:lit[-1] + 1], [got], 0, exact=True)       # duration 0: the whole-recording aligner
        tries.append(again + [None] * (len(lines) - len(again)))
    tries.append(ab.lit_starts(lines, [got], 0, exact=True))
    for t in tries:
        if sum(x is not None for x in t) > sum(x is not None for x in best):
            best = t
    return [(k, round(s, 2), round(e, 2), f) for k, s, e, f in ab.entries(lines, best, duration, head=True)]


def main():
    track = next(t for t in at.load_json(os.path.join(imp.OUT, "tracks.json")) if t["track"] == TRACK)
    lines = imp.bani_lines(BANI)
    allowed = [l for l in lines if any(l["len"][imp.FLAG[x]] for x in track["lengths"])]
    timing = at.load_json(os.path.join(imp.OUT, "%d.json" % TRACK))
    khalis = {}
    for _id, start, _end, flag, row in (r[:5] for r in timing["lines"]):
        khalis.setdefault(row, start)
    cut = khalis[allowed[LINES]["i"]]                     # Khalis's start of the first line left out
    lines = allowed[:LINES]
    romans = [l["roman"] for l in lines]
    path = os.path.join(at.ROOT, "data", "raw", "audio", "transcripts_kirtan", "%d.txt" % TRACK)
    got = [g for g in at.read_transcript(path) if g[1] < cut]

    places = at.line_starts(romans, got)
    windowed = at.long_line_starts(romans, got, window=WINDOW, overlap=OVERLAP)
    book = [{"keys": "".join(at.line_keys(r))} for r in romans]
    passes = [ab.passes(book, k, o, got) for k, o in enumerate(places)]
    words = []
    for k, (o, ok) in enumerate(zip(places, passes)):
        spoken = wt.spoken_roman(romans[k])
        if not ok or len(spoken) < 2:
            words.append(None)
            continue
        heard = wt.heard_in(got, o["start"], o["end"])
        placed, n = wt.place_words(spoken, wt.match_words(spoken, heard), o["start"], o["end"])
        words.append(wt.spread(placed, o["end"]) if n >= wt.MIN_SHARE * (len(spoken) - 1) else None)

    # The whole family-voice recipe (FamilyVoiceTimer): the pipeline's two passes (align_book_audio.align:
    # windowed, then exact up to the last lit line when it lights as many) and its entries, on the 120 lines
    # with 20 lines from another bani in the middle that the reciter never says (a length the family
    # doesn't recite). Then word starts on each lit row, from the rounded row times, as word_timings does.
    other = [l["roman"] for l in imp.bani_lines(21)[:20]]                 # Rehras Sahib's first lines
    family_romans = romans[:60] + other + romans[60:]
    rows = family_rows(family_romans, got, cut)
    family_words = []
    for k, start, end, flag in rows:
        spoken = wt.spoken_roman(family_romans[k])
        if flag != 0 or len(spoken) < 2:
            family_words.append(None)
            continue
        heard = wt.heard_in(got, start, end)
        placed, n = wt.place_words(spoken, wt.match_words(spoken, heard), start, end)
        family_words.append(wt.spread(placed, end) if n >= wt.MIN_SHARE * (len(spoken) - 1) else None)

    out = {
        "note": "Generated by scripts/trials/2026-12-01-kirtan/paath_fixture.py from Khalis recording %d." % TRACK,
        "window": WINDOW, "overlap": OVERLAP,
        "romans": romans,
        "keys": [at.line_keys(r) for r in romans],
        "heard": [[w, s, e, k] for k, s, e, w in got],
        "places": [[o["start"], o["end"], o["matched"], o["words"], o["guessed"]] for o in places],
        "windowed": [[o["start"], o["end"], o["matched"], o["words"]] for o in windowed],
        "passes": passes,
        "wordStarts": words,
        "duration": cut,
        "familyRomans": family_romans,
        "familyRows": [[k, s, e, f] for k, s, e, f in rows],
        "familyWords": family_words,
    }
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, separators=(",", ":"))
        fh.write("\n")
    print("%d lines, %d heard words, %d pass, %d with word starts, windowed placed %d; %.0f KB" % (
        len(lines), len(got), sum(passes), sum(1 for w in words if w), sum(1 for o in windowed if o["start"] is not None),
        os.path.getsize(OUT) / 1024))


if __name__ == "__main__":
    main()
