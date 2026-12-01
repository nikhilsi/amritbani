#!/usr/bin/env python3
"""
Word timings (#673): when each word of a lit line starts, so the reader can light the word being recited
inside the lit line.

Every timing file gets them: the daily banis (data/timings/<track>.json) and the whole books
(data/timings/books/<book>/<track>.json). Each lit entry (flag 0) gets the start of every word after its
first, added to the end of its row:

    [line ID, start, end, flag, row, start of word 2, start of word 3, ...]

Word 1 starts with the line. A row with only the five values lights as a whole line, as it always has. The
app reads the five values the same way as before, so a build made before this ignores the rest.

How a line's words are timed:

- The words are BaniDB's Roman letters (audio_tools.roman_words), the ones the line timings were aligned
  on. They're used only when their count equals the line's spoken Gurmukhi words (spoken_count: the
  words with a letter in them, so dandas and verse numbers don't count). Then the app can light the same
  word in the Gurmukhi. Headings like "ਆਸਾ ਮਹਲਾ ੧", whose Roman letters spell the number out, don't
  qualify and light as whole lines.
- Each recognizer's saved transcript (Apple's, then whisper's) gives the words heard in the entry's time,
  a quarter second either side. They're aligned to the line's words (audio_tools.align_words), and a word
  matches at audio_tools.GOOD_WORD or better.
- A matched word starts where it was heard, if that's inside the entry and after the word before it.
  Two words matched to one heard word, or to two heard words with the same start, share it: the second
  is placed as unheard. A word that wasn't heard, or would start out of order, is placed between its
  neighbors by its length in letters.
- Apple's times are used when at least half of words 2 to n were placed from what it heard (word 1
  always starts with the line, so it doesn't count). Else whisper's, by the same bar. Else the line
  lights as a whole. This is the line rule's order: Apple's line starts were the closer ones in
  calibration (data/timings/calibration.json).
- Every word stays lit at least MIN_WORD seconds, so the app's clock (it ticks every 0.1 s) shows it:
  where words crowd, the later ones move later, and where the last ones would run past the line's end,
  they move earlier. A line too short to give each word that long lights as a whole.

Writes, committed:
- the timing files above, in place, each through a temporary file so a stopped run never leaves half a
  file. Every transcript is checked for before anything is written. Running it again gives the same
  result.
- data/timings/words.json: how many lit lines got word times, per recording and in total, and how
  closely the two recognizers agree on a word's start where both matched it (a check on the word times,
  since there's no hand-made answer for words).

Usage: after import_timings.py or align_book_audio.py, which write rows without word times. It reads the
line text from data/app, so after a new BaniDB fetch the order is build_app_data.py, then this, then
build_app_data.py again, which copies the files into the app.
    python3 -I scripts/word_timings.py            # every recording
    python3 -I scripts/word_timings.py --check    # report only, write nothing
"""
import bisect
import json
import os
import re
import statistics
import sys
import unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import align_book_audio as ab  # noqa: E402

ROOT = at.ROOT
APP = os.path.join(ROOT, "data", "app")
TIMINGS = os.path.join(ROOT, "data", "timings")
REPORT = os.path.join(TIMINGS, "words.json")
BOOKS = ("sggs-dgs", "sggs-sethi", "dasam-dgs")

PAD = 0.25          # seconds either side of an entry whose heard words are aligned to it
MIN_SHARE = 0.5     # a line gets word times when at least this share of words 2 to n were placed from hearing
MIN_GAP = 0.05      # a heard start counts only this long or more after the word before it
MIN_WORD = 0.15     # each word stays lit at least this long; the app's clock ticks every 0.1 s

# A spoken Gurmukhi word has a letter: the vowels, the consonants, the nukta consonants, and ੲ ੳ ੴ.
GURMUKHI_LETTER = re.compile("[ਅ-ਔਕ-ਹਖ਼-ਫ਼ੲ-ੴ]")
ROMAN_LETTER = re.compile("[A-Za-z]")


def app_words(s):
    """A line's words as the app splits them (Swift's split on " "): at each space, except a space followed
    by a vowel sign or other combining mark. Swift keeps that space and mark together as one character, so
    a BaniDB typo like "ਸ ੁਬ੍ਰਿਤ" stays one word on screen. The zero-width joiner and non-joiner join the
    same way."""
    out, cur = [], ""
    for i, ch in enumerate(s):
        nxt = s[i + 1] if i + 1 < len(s) else ""
        if ch == " " and not (nxt and (unicodedata.category(nxt) in ("Mn", "Mc", "Me") or nxt in "\u200c\u200d")):
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return [w for w in out if w]


def spoken_count(gurmukhi):
    """How many words of a line are spoken: the app's words with a Gurmukhi letter. The app counts them
    the same way (ReaderLogic.spokenWordIndices)."""
    return sum(1 for w in app_words(gurmukhi) if GURMUKHI_LETTER.search(w))


def spoken_roman(roman):
    """BaniDB's Roman letters for a line as its spoken words (audio_tools.roman_words, keeping only words
    with a letter, as the app does)."""
    return [w for w in at.roman_words(roman) if ROMAN_LETTER.search(w)]


def heard_in(got, start, end, pad=PAD, starts=None):
    """The heard words whose middle falls inside the entry, a pad either side. starts: the heard words'
    start times, for a sorted lookup in an hour-long transcript (a heard word is under 10 seconds)."""
    if starts is None:
        return [g for g in got if start - pad <= (g[1] + g[2]) / 2 <= end + pad]
    lo = bisect.bisect_left(starts, start - pad - 10.0)
    hi = bisect.bisect_right(starts, end + pad)
    return [g for g in got[lo:hi] if start - pad <= (g[1] + g[2]) / 2 <= end + pad]


def match_words(words, heard):
    """Each word's heard start, or None. words: the line's Roman words; heard: [(key, start, end, raw)].
    A word counts as matched at GOOD_WORD or better. Two words matched to one heard word share it, so the
    second gets None."""
    exp = [(0, at.sound_key(w)) for w in words]
    starts = [None] * len(words)
    if not heard or not any(k for _, k in exp):
        return starts
    match = at.align_words(exp, heard)
    last_heard = None
    for k in range(len(words)):
        if k not in match or not exp[k][1]:
            continue
        gs, _ge, c = match[k]
        if c > at.GOOD_WORD:
            continue
        if gs == last_heard:
            continue
        starts[k] = heard[gs][1]
        last_heard = gs
    return starts


def place_words(words, heard_starts, start, end):
    """Every word's start, and how many of words 2 to n were placed from hearing: word 1 at the line's
    start, a matched word where it was heard when that's in order and inside the entry, the rest between
    their neighbors by length in letters."""
    n = len(words)
    known = [None] * n
    known[0] = start
    prev = start
    heard = 0
    for k in range(1, n):
        s = heard_starts[k]
        if s is not None and prev + MIN_GAP <= s <= end - MIN_GAP:
            known[k] = s
            prev = s
            heard += 1
    weight = [max(1, len(re.sub("[^A-Za-z]", "", w))) for w in words]
    out = list(known)
    k = 0
    while k < n:
        if out[k] is not None:
            k += 1
            continue
        a = k - 1                                    # the known word before this run
        b = k
        while b < n and out[b] is None:
            b += 1
        lo = out[a]
        hi = out[b] if b < n else end                # the next known start, or the entry's end
        total = sum(weight[a:b])
        for j in range(k, b):
            out[j] = lo + (hi - lo) * sum(weight[a:j]) / total
        k = b
    return out, heard


def spread(starts, end, gap=MIN_WORD):
    """Keeps every word lit at least `gap` seconds, word 1 staying at the line's start: later words move
    later where words crowd, then earlier where the last ones would run past the end. None when the line
    is too short to give each word that long."""
    n = len(starts)
    if end - starts[0] < n * gap:
        return None
    out = list(starts)
    for k in range(1, n):
        out[k] = max(out[k], out[k - 1] + gap)
    limit = end - gap
    for k in range(n - 1, 0, -1):
        out[k] = min(out[k], limit)
        limit = out[k] - gap
    return out


def time_entry(words, start, end, gots, index=None):
    """The word starts for one lit entry, or None when it should light as a whole line. Also returns the
    recognizer used (0 Apple, 1 whisper) and each recognizer's heard starts, for the agreement check.
    index: each transcript's start times (heard_in). Apple's first, then whisper's (see the top)."""
    index = index or [None] * len(gots)
    per = [match_words(words, heard_in(got, start, end, starts=ix)) if got else [None] * len(words)
           for got, ix in zip(gots, index)]
    for used, heard_starts in enumerate(per):
        placed, heard = place_words(words, heard_starts, start, end)
        if heard >= MIN_SHARE * (len(words) - 1):
            starts = spread(placed, end)
            return (starts, used, per) if starts else (None, "short", per)
    return None, None, per


def time_file(path, lines_by_id, gots, stats):
    """Adds word starts to one timing file's lit rows. Returns the new rows."""
    data = at.load_json(path)
    index = [[g[1] for g in got] for got in gots]
    rows = []
    for row in data["lines"]:
        row = row[:5]
        line_id, start, end, flag, _ = row
        stats["lit"] += flag == 0
        line = lines_by_id.get(int(line_id))
        if flag != 0 or line is None:
            rows.append(row)
            continue
        words = spoken_roman(line["r"])
        if len(words) < 2 or len(words) != spoken_count(line["g"]):
            stats["not_words" if len(words) != spoken_count(line["g"]) else "one_word"] += 1
            rows.append(row)
            continue
        starts, used, per = time_entry(words, start, end, gots, index)
        if starts is None:
            stats["too_short" if used == "short" else "too_few"] += 1
            rows.append(row)
            continue
        stats["timed"] += 1
        stats["by"][used] += 1
        if len(per) == 2:
            for a, w in zip(per[0], per[1]):
                if a is not None and w is not None:
                    stats["agree"].append(abs(a - w))
        rows.append(row + [round(s, 2) for s in starts[1:]])     # MIN_WORD leaves room for rounding
    data["lines"] = rows
    return data


def all_lines():
    """Every line's Gurmukhi and Roman letters by line ID: both books, plus the bani-only lines."""
    out = {}
    for source in ("G", "D"):
        folder = os.path.join(APP, "pages", source)
        for name in sorted(os.listdir(folder)):
            for l in at.load_json(os.path.join(folder, name))["lines"]:
                out[l["id"]] = {"g": l["g"], "r": l["r"]}
    for key, l in at.load_json(os.path.join(APP, "bani_only.json")).items():
        out[int(key)] = {"g": l["g"], "r": l["r"]}
    return out


def recordings():
    """(name, timing file, transcripts) for every timed recording: the daily banis, then the books."""
    for t in at.load_json(os.path.join(TIMINGS, "tracks.json")):
        n = t["track"]
        paths = [os.path.join(imp.TRANSCRIPTS, "%d.txt" % n), os.path.join(imp.WHISPER_TRANSCRIPTS, "%d.txt" % n)]
        yield "daily", os.path.join(TIMINGS, "%d.json" % n), lambda p=paths: [at.read_transcript(x) if os.path.exists(x) else [] for x in p]
    for book in BOOKS:
        # Only the recordings the book lists: a part left out of the book (Asfotak Chhand in the Dasam
        # Granth) keeps a timing file from its run but never reaches the app.
        listed = {r["track"] for r in at.load_json(os.path.join(ab.OUT, book + ".json"))["recordings"]}
        for track, f in ab.recording_files(book):
            path = os.path.join(ab.OUT, book, "%d.json" % track)
            if track in listed and os.path.exists(path):
                yield book, path, lambda f=f: ab.transcripts(f)


def new_stats():
    return {"lit": 0, "timed": 0, "too_few": 0, "too_short": 0, "not_words": 0, "one_word": 0, "by": [0, 0], "agree": []}


def summary(s):
    agree = s["agree"]
    return {"lit_lines": s["lit"], "with_word_times": s["timed"],
            "share": round(s["timed"] / max(1, s["lit"]), 4),
            "too_few_words_heard": s["too_few"], "too_short_for_its_words": s["too_short"],
            "words_dont_line_up": s["not_words"], "one_word": s["one_word"],
            "apple_used": s["by"][0], "whisper_used": s["by"][1],
            "recognizers_agree": {"words": len(agree),
                                  "median_seconds": round(statistics.median(agree), 3) if agree else None,
                                  "within_0_25s": round(sum(1 for d in agree if d <= 0.25) / len(agree), 4) if agree else None}}


def main():
    check = "--check" in sys.argv[1:]
    lines_by_id = all_lines()
    todo = list(recordings())
    missing = [path for _, path, load_gots in todo if not any(load_gots())]
    if missing:
        sys.exit("no transcript for %d recordings, first %s; run the step that made their timings first" % (len(missing), missing[0]))
    groups = {}
    for group, path, load_gots in todo:
        s = groups.setdefault(group, new_stats())
        data = time_file(path, lines_by_id, load_gots(), s)
        if not check:
            with open(path + ".part", "w", encoding="utf-8") as fh:
                json.dump(data, fh, separators=(",", ":"), ensure_ascii=False)
            os.replace(path + ".part", path)
    total = new_stats()
    for s in groups.values():
        for k in ("lit", "timed", "too_few", "too_short", "not_words", "one_word"):
            total[k] += s[k]
        total["by"] = [a + b for a, b in zip(total["by"], s["by"])]
        total["agree"] += s["agree"]
    report = {"note": "Word timings (#673, scripts/word_timings.py). share: lit lines with word times. "
                      "recognizers_agree: where both recognizers matched a word, how far apart their starts are.",
              "total": summary(total), "by_group": {g: summary(s) for g, s in groups.items()}}
    for g, s in report["by_group"].items():
        a = s["recognizers_agree"]
        print("%-10s %6d of %6d lit lines have word times (%.1f%%); recognizers agree on %s words, median %ss" % (
            g, s["with_word_times"], s["lit_lines"], 100 * s["share"], a["words"], a["median_seconds"]))
    t = report["total"]
    print("total      %6d of %6d (%.1f%%)" % (t["with_word_times"], t["lit_lines"], 100 * t["share"]))
    if not check:
        with open(REPORT, "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=1)
            fh.write("\n")


if __name__ == "__main__":
    main()
