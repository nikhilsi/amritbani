#!/usr/bin/env python3
"""
Line timings and ang starts for the whole-book recordings (spec 4.4, step 7).

For each recording (prepare_book_audio.py converted and transcribed it):

- Its place in the book. A Prof Sethi track is one ang. A Master Darshan Singh Ji part starts where the
  part before it ended; the first heard words confirm it (find_footing). Dasam Granth file names carry
  the page they start on ("DGS-0774 Naam Mala"), used as a hint and checked the same way.
- Every line's start from the windowed aligner (audio_tools.long_line_starts), once per recognizer. A
  line passes when at least half its words matched and the words heard in it match it at BAR or better
  and beat both neighbors (the calibrated rule, data/timings/calibration.json). Apple's start is used
  when it passes, else whisper's; a line neither passes stays dark.
- Each ang's start: the first lit line of the ang.

Writes, committed:
- data/timings/books/<book>.json: the recordings with their line ranges and pass rates, and each page's
  start as (recording, seconds);
- data/timings/books/<book>/<track>.json: one recording's timings in the daily banis' form,
  {"lines": [[line ID, start, end, flag, line's index in the book]]}, so the app reads both the same way.
  Run word_timings.py after this one: its rows have no word times until then (#673).

Usage:
    python3 scripts/align_book_audio.py sggs-sethi [first last]   # e.g. angs 1 to 13
    python3 scripts/align_book_audio.py sggs-dgs | dasam-dgs
    python3 scripts/align_book_audio.py --refresh-files sggs-dgs    # after a re-encode: keys and sizes only
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import calibrate_timing as cal  # noqa: E402
import prepare_book_audio as prep  # noqa: E402

ROOT = at.ROOT
APP = os.path.join(ROOT, "data", "app")
OUT = os.path.join(ROOT, "data", "timings", "books")
SOURCE = {"sggs-dgs": "G", "sggs-sethi": "G", "dasam-dgs": "D"}
TRACK_BASE = {"sggs-dgs": 50000, "dasam-dgs": 60000, "sggs-sethi": 70000}
def recording_files(book, first=None, last=None):
    """The book's recordings in order, as (track number, files.json entry). Prof Sethi's track is
    70000 + its ang; a part's is its base + its place in the order, the introductions left out. On R2
    each is books/<book>/<track>.m4a (upload_book_audio.py)."""
    files = [f for f in at.load_json(os.path.join(prep.BOOKS, "files.json")) if f["book"] == book]
    if book == "sggs-sethi":
        files = [f for f in files if (first is None or f["ang"] >= first) and (last is None or f["ang"] <= last)]
        files.sort(key=lambda f: f["ang"])
        return [(TRACK_BASE[book] + f["ang"], f) for f in files]
    files = [f for f in files if f["part"] > 0]           # part 0 is each book's spoken introduction
    files.sort(key=lambda f: (f["part"], f["name"]))
    return [(TRACK_BASE[book] + n + 1, f) for n, f in enumerate(files)]


def r2_key(book, track):
    """Master Darshan Singh Ji's 128 kbps copies (Nov 29) live under new keys, so no phone or cache keeps
    a 64 kbps copy."""
    folder = book + "-128k" if book in ("sggs-dgs", "dasam-dgs") else book
    return "books/%s/%d.m4a" % (folder, track)


def refresh_files(book):
    """Point a book's index at its current copies, the R2 key and size, without aligning again: a
    re-encode of the same audio keeps every timing (prepare_book_audio.py, Nov 29)."""
    path = os.path.join(OUT, "%s.json" % book)
    index = at.load_json(path)
    files = {track: f for track, f in recording_files(book)}
    for r in index["recordings"]:
        f = files[r["track"]]
        r["file"] = r2_key(book, r["track"])
        r["bytes"] = os.path.getsize(prep.m4a_path(f))
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(index, fh, separators=(",", ":"))
    print("%s: %d recordings now point at %s" % (book, len(index["recordings"]), index["recordings"][0]["file"]))


def book_lines(source):
    """Every line of a book in order, with its page, sound key and Roman letters."""
    out = []
    pages = 1430 if source == "G" else 1428
    for n in range(1, pages + 1):
        for l in at.load_json(os.path.join(APP, "pages", source, "%04d.json" % n))["lines"]:
            if l["g"]:
                out.append({"i": len(out), "id": l["id"], "page": n, "roman": l["r"],
                            "keys": "".join(at.line_keys(l["r"]))})
    return out


def transcripts(f):
    name = os.path.splitext(os.path.basename(prep.m4a_path(f)))[0] + ".txt"
    apple = os.path.join(prep.APPLE, f["book"], name)
    whisper = os.path.join(prep.WHISPER, f["book"], name)
    return [at.read_transcript(p) if os.path.exists(p) else [] for p in (apple, whisper)]


def passes(lines, k, o, got):
    """The calibrated rule (calibrate_timing.py, data/timings/calibration.json) for line k as one
    recognizer placed it: at least half its words matched, and the words heard between its start and
    end match it at BAR or better and no worse than either neighbor."""
    if o["start"] is None or o["matched"] * 2 < o["words"]:
        return False
    heard = at.heard_between(got, o["start"], o["end"])
    c = at.cost(heard, lines[k]["keys"])
    rival = min((at.cost(heard, lines[j]["keys"]) for j in (k - 1, k + 1)
                 if 0 <= j < len(lines) and lines[j]["keys"] != lines[k]["keys"]), default=1.0)
    return c <= imp.BAR and c <= rival


# Recordings up to this long, whose lines are known exactly, use the whole-recording aligner
# (audio_tools.line_starts), the one the rule was calibrated with. On Khalis's Japji and Jaap it lit
# 88.1% of lines, 95.3% of those within a second, against 83.1% and 93.7% for the windowed aligner.
EXACT_MAX = 1500


def lit_starts(lines, gots, duration, exact=False):
    """Each line's start when it lights, else None, in the text's order. A line lights when it passes
    the calibrated rule: Apple's start when it passes for Apple, else whisper's. A recognizer that heard
    under MIN_HEARD of the expected words (counted up to the last line either one lights, since `lines`
    may run past what a part recites) isn't used. `exact`: `lines` are exactly what the recording
    recites, so a recording up to EXACT_MAX seconds uses the whole-recording aligner."""
    aligner = at.line_starts if exact and duration <= EXACT_MAX else at.long_line_starts
    results = [aligner([l["roman"] for l in lines], got) if got else None for got in gots]
    ok = [[res is not None and passes(lines, k, res[k], got) for k in range(len(lines))]
          for res, got in zip(results, gots)]
    last = max((k for row in ok for k, v in enumerate(row) if v), default=-1)
    expected = sum(len(at.line_keys(l["roman"])) for l in lines[:last + 1])
    heard = [bool(got) and len(got) >= cal.MIN_HEARD * expected for got in gots]
    starts = []
    for k in range(len(lines)):
        pick = None
        for res, row, used in zip(results, ok, heard):
            if used and row[k]:
                pick = res[k]["start"]
                break
        starts.append(pick)
    return in_order(starts)


def entries(lines, starts, duration, head=False, tail_to=None):
    """Timing entries (index in `lines`, start, end, flag), back to back, in the daily banis' form:
    flag 0 lights; flag 1 is a dark line, timed by sharing the time around it by word count, so the
    highlight goes off there instead of the line before staying lit, and a tap there has somewhere to
    play. Dark lines between lit ones always get entries. `head`: so do the lines before the first lit
    one, from 0:00, so Play on a page never skips its first lines. `tail_to`: so do the lines after the
    last lit one up to that index, to the recording's end."""
    words = lambda j: max(1, len(at.line_keys(lines[j]["roman"])))        # noqa: E731
    lit = [k for k, s in enumerate(starts) if s is not None]
    timed = []

    def spread(first, last, t0, t1, flag_first):
        """Lines first..last share t0..t1 by words; the first keeps flag_first, the rest are dark."""
        weights = [words(j) for j in range(first, last + 1)]
        t, total = t0, sum(weights)
        for j, w in zip(range(first, last + 1), weights):
            timed.append((j, round(t, 2), flag_first if j == first else 1))
            t += (t1 - t0) * w / total

    if not lit:
        if tail_to is not None and head:
            spread(0, tail_to, 0.0, duration, 1)
    else:
        if head and lit[0] > 0:
            spread(0, lit[0] - 1, 0.0, starts[lit[0]], 1)
        for a, b in zip(lit, lit[1:]):
            spread(a, b - 1, starts[a], starts[b], 0)
        z = lit[-1]
        if tail_to is not None and tail_to > z:
            spread(z, tail_to, starts[z], duration, 0)
        else:
            timed.append((z, starts[z], 0))
    # Starts must rise. Dark lines given no time of their own (a part whose first lit line is at 0:00, or
    # a gap too short to share once rounded) give way to the lit lines; they're left out rather than
    # stacked on one moment (the validator caught three, Nov 29).
    rising = []
    for k, start, flag in timed:
        if rising and start <= rising[-1][1]:
            if flag == 1:
                continue
            while rising and rising[-1][2] == 1 and start <= rising[-1][1]:
                rising.pop()
            if rising and start <= rising[-1][1]:
                continue
        rising.append((k, start, flag))
    out = []
    for n, (k, start, flag) in enumerate(rising):
        nxt = rising[n + 1][1] if n + 1 < len(rising) else duration
        out.append((k, start, min(nxt, start + 120), flag))
    return out


def time_lines(lines, gots, duration, exact=False):
    """lit_starts and entries from the first lit line to the last (the checks on Khalis recordings)."""
    return entries(lines, lit_starts(lines, gots, duration, exact), duration)


def in_order(starts):
    """Keep the longest run of lit lines whose starts rise with the text, and dark the rest. A line
    placed before the line ahead of it in the text is wrong, one way or the other, and two recognizers'
    starts can disagree that way (Prof Sethi's angs 3 and 10, Nov 28)."""
    lit = [(k, s) for k, s in enumerate(starts) if s is not None]
    tails, tail_at, back = [], [], [None] * len(lit)       # patience sort for a strictly rising sequence
    for n, (_, s) in enumerate(lit):
        lo, hi = 0, len(tails)
        while lo < hi:
            mid = (lo + hi) // 2
            if tails[mid] < s:
                lo = mid + 1
            else:
                hi = mid
        back[n] = tail_at[lo - 1] if lo else None
        if lo == len(tails):
            tails.append(s); tail_at.append(n)
        else:
            tails[lo] = s; tail_at[lo] = n
    keep, n = set(), tail_at[-1] if tail_at else None
    while n is not None:
        keep.add(lit[n][0]); n = back[n]
    return [s if k in keep else None for k, s in enumerate(starts)]


# Recitation in these recordings runs at 2 to 2.3 words a second (Jaap Sahib, Sukhmani Sahib); the
# search range for a part allows 4, so a fast part never runs past the end of its range.
WORDS_PER_SECOND_MAX = 4.0


def span_end(lines, lo, duration):
    """Where a part's search range ends: enough lines from `lo` for WORDS_PER_SECOND_MAX over its
    length, plus 200 words."""
    budget, hi = duration * WORDS_PER_SECOND_MAX + 200, lo
    while hi < len(lines) and budget > 0:
        budget -= max(1, len(at.line_keys(lines[hi]["roman"])))
        hi += 1
    return hi


def footing(lines, gots, guess, before=300, after=900):
    """Where a part starts in the book: its first heard words searched against the lines from `before`
    lines ahead of the guess to `after` lines past it. Returns a line index."""
    return footing_and_cost(lines, gots, guess, before, after)[0]


def footing_and_cost(lines, gots, guess, before=300, after=900, head=100):
    """Where a part starts in the book, and how well its first `head` heard words match the text there
    (0 is exact). Searches from `before` lines ahead of the guess to `after` past it. The Dasam Granth's
    Charitropakhyan repeats its closing lines at every charitar, so 100 words are matched, reaching into
    the next story, and of starts that match about as well, the one nearest the guess wins. 300 lines
    back finds a part whose start the part before ran past (the Dasam trial, Nov 29)."""
    lo = max(0, guess - before)
    stretch = [(l["i"], k) for l in lines[lo:guess + after] for k in at.line_keys(l["roman"])]
    heard = max(gots, key=len)
    if not stretch or not heard:
        return guess, 1.0
    said = "".join(w[0] for w in heard[:head])
    pairs = {said[i:i + 2] for i in range(len(said) - 1)}
    rough = []
    for p in range(0, max(1, len(stretch) - head + 1), 3):
        text = "".join(k for _, k in stretch[p:p + head])
        g = {text[i:i + 2] for i in range(len(text) - 1)}
        rough.append((len(pairs & g) / max(1, len(pairs | g)), p))
    scored = []
    for _, p in sorted(rough, reverse=True)[:12]:
        text = "".join(k for _, k in stretch[p:p + head])
        scored.append((at.cost(said, text), abs(stretch[p][0] - guess), p))
    best = min(c for c, _, _ in scored)
    cost, _, p = min((x for x in scored if x[0] <= best + 0.02), key=lambda x: x[1])
    return stretch[p][0], cost


def global_footing(lines, gots):
    """The best start for a part anywhere in the book: for a part out of the book's order, like Master
    Darshan Singh Ji's Ugardanti, which his edition puts at page 711 and BaniDB at the end (page 1428)."""
    return min((footing_and_cost(lines, gots, g, before=0, after=1100) for g in range(0, len(lines), 1000)),
               key=lambda x: x[1])


def trim(record, rows, lo, lines, timing_dir):
    """The part before ran past where this one starts: drop its rows from `lo` on (lines it lit that are
    recited in this part) and update its record and file."""
    kept = [r for r in rows if r[4] < lo]
    if not kept or len(kept) == len(rows):
        return rows
    kept[-1][2] = round(min(kept[-1][1] + 120, record["duration"]), 2)
    record["last_line"] = max(r[4] for r in kept)
    record["lines"] = len(kept)
    record["lit"] = sum(1 for r in kept if r[3] == 0)
    record["pass_rate"] = round(record["lit"] / max(1, record["lines"]), 3)
    record["pages"] = [record["pages"][0], lines[record["last_line"]]["page"]]
    with open(os.path.join(timing_dir, "%d.json" % record["track"]), "w", encoding="utf-8") as fh:
        json.dump({"track": record["track"], "lines": kept}, fh, separators=(",", ":"))
    return kept


def align(book, first=None, last=None):
    numbered = recording_files(book, first, last)
    files = [f for _, f in numbered]
    lines = book_lines(SOURCE[book])
    first_of_page = {}
    for l in lines:
        first_of_page.setdefault(l["page"], l["i"])
    recordings, timings, cur = [], {}, 0
    last_in_order = None        # the part before, for trimming a seam (an out-of-order part isn't one)
    if book == "sggs-sethi" and first and first > 1:
        # A partial run picks up where the previous ang's saved file ends, so a spill into this ang
        # isn't timed twice (downloads review, finding 9).
        prev = os.path.join(OUT, book, "%d.json" % (TRACK_BASE[book] + first - 1))
        if os.path.exists(prev):
            cur = max(row[4] for row in at.load_json(prev)["lines"]) + 1
    for track, f in numbered:
        gots = transcripts(f)
        if not any(gots):
            print("no transcript yet for %s" % f["name"])
            continue
        duration = f["seconds"]
        if book == "sggs-sethi":
            # Prof Sethi's files mostly hold one ang each, but some run into the next ang's opening lines
            # (ang 14's file ends with ang 15's first six). Search from the first line no file has lit
            # yet, through 15 lines of the next ang.
            own_first = first_of_page[f["ang"]]
            own_last = first_of_page.get(f["ang"] + 1, len(lines)) - 1
            lo = max(cur, own_first)
            hi = min(len(lines), own_last + 16)
            out_of_order = False
        else:
            # Search where the last part ended, and at the page the file name gives (the Dasam Granth's
            # files), and keep the better match.
            hint = re.match(r"DGS-(\d{4})", f["name"])
            named = first_of_page.get(int(hint.group(1))) if hint else None
            lo, cost = footing_and_cost(lines, gots, cur)
            if named is not None and abs(named - lo) > 30:
                lo2, cost2 = footing_and_cost(lines, gots, named)
                if cost2 < cost:
                    lo, cost = lo2, cost2
            out_of_order = False
            if cost > 0.4:
                # Nothing near matches: look through the whole book (a part in another order than BaniDB's).
                glo, gcost = global_footing(lines, gots)
                if gcost < 0.3:
                    print("  note: %s is out of order: it matches line %d, page %d (cost %.2f), not near the last part" % (
                        f["name"], glo, lines[glo]["page"], gcost))
                    lo, cost, out_of_order = glo, gcost, True
                elif cost > 0.5:
                    # Its text isn't in the book (Master Darshan Singh Ji's Asfotak Chhand, cost 0.56, Nov 29).
                    # Aligning it anyway let a few chance matches place it over the Zafarnama and push every part
                    # after it off. Between 0.4 and 0.5 a real part can sit (his Avtar 24 at 0.42, 76% lit), so
                    # there it's aligned, and the 20% rule below catches a misplacement.
                    print("  note: %s: its start matches nowhere in the book (cost %.2f); left out of the book's recordings" % (f["name"], cost))
                    continue
            if named is not None and abs(lines[lo]["page"] - int(hint.group(1))) > 2:
                print("  note: %s starts on page %d by its words, page %s by its name (match cost %.2f)" % (
                    f["name"], lines[lo]["page"], hint.group(1), cost))
            if last_in_order is not None and lo < cur and not out_of_order:
                prev = last_in_order
                if lo <= (prev["first_line"] or 0) + 10:
                    lo = cur                        # never back past the part before's own start
                else:
                    before = len(timings[prev["track"]])
                    timings[prev["track"]] = trim(prev, timings[prev["track"]], lo, lines, os.path.join(OUT, book))
                    print("  note: %s starts %d lines before the part before ended; that part trimmed by %d rows" % (
                        f["name"], cur - lo, before - len(timings[prev["track"]])))
            if lo > cur + 5 and not out_of_order:
                print("  note: %d lines between the last part and %s aren't in any recording" % (lo - cur, f["name"]))
            elif lo > cur and not out_of_order:
                # A line or few the last part left unlit before this one's first match: recited at the seam,
                # so they become this part's dark head lines rather than lines in no recording.
                lo = cur
            hi = span_end(lines, lo, duration)
        span = lines[lo:hi]
        starts = lit_starts(span, gots, duration)
        if book == "sggs-sethi":
            # Keep lines lit past the ang's end only as a run that carries on from its last line (one
            # dark line between allowed); a lone match further in is chance, and would cut lines out of
            # the next file.
            # (When an earlier file already ran through this whole ang, edge is negative: no trimming.)
            edge = own_last - lo
            if edge >= 0:
                keep = edge
                for k in range(edge + 1, len(starts)):
                    if starts[k] is None:
                        continue
                    if k > keep + 2:
                        break
                    keep = k
                starts = [s if k <= keep else None for k, s in enumerate(starts)]
        lit_k = [k for k, s in enumerate(starts) if s is not None]
        if lit_k and duration <= EXACT_MAX:
            # A short recording: the windowed pass found where it ends; time it again on exactly those
            # lines with the calibrated aligner, and keep that only when it lights at least as many.
            again = lit_starts(span[:lit_k[-1] + 1], gots, duration, exact=True)
            if sum(1 for x in again if x is not None) >= len(lit_k):
                again = again + [None] * (len(span) - len(again))
                if book == "sggs-sethi" and edge >= 0:
                    # Keep the first pass's lines past the ang's end where the second didn't light them,
                    # so a spill found once isn't lost to the next file's head (downloads review, finding 9).
                    again = in_order([a if a is not None or k <= edge else starts[k] for k, a in enumerate(again)])
                starts = again
        if book != "sggs-sethi" and lit_k and lit_k[-1] > 0.95 * len(span):
            print("  note: %s lit lines up to the end of its search range; widen span_end" % f["name"])
        last_lit = max((k for k, s in enumerate(starts) if s is not None), default=-1)
        # Sethi: the file's own unlit last lines are recited at its end. A part's are left to the next part.
        tail_to = max(own_last - lo, last_lit) if book == "sggs-sethi" else None
        timed = entries(span, starts, duration, head=True, tail_to=tail_to)
        rows = [[span[k]["id"], round(s, 2), round(e, 2), flag, span[k]["i"]] for k, s, e, flag in timed]
        lit_now = sum(1 for r in rows if r[3] == 0)
        if not rows or (book != "sggs-sethi" and lit_now < 0.2 * len(rows)):
            # No text found for it, or so little that it's misplaced: left out of the book's playlist, so
            # playing the book never runs into audio the reader can't show, and the running place stays put.
            print("  note: %s: %d of %d lines lit where it was placed; left out of the book's recordings" % (f["name"], lit_now, len(rows)))
            continue
        lit = sum(1 for r in rows if r[3] == 0)
        placed_last = max((span[k]["i"] for k, _, _, _ in timed), default=lo - 1)
        expected = len(rows)
        recordings.append({
            "track": track, "voice": f["voice"], "file": r2_key(book, track), "source": f["source"],
            "duration": duration, "bytes": os.path.getsize(prep.m4a_path(f)),
            # From its rows, not its search range: a dropped head line mustn't count as its first.
            "first_line": rows[0][4], "last_line": placed_last,
            "pages": [lines[rows[0][4]]["page"], lines[placed_last]["page"]],
            "lines": expected, "lit": lit, "pass_rate": round(lit / max(1, expected), 3)})
        timing_dir = os.path.join(OUT, book)
        os.makedirs(timing_dir, exist_ok=True)
        with open(os.path.join(timing_dir, "%d.json" % track), "w", encoding="utf-8") as fh:
            json.dump({"track": track, "lines": rows}, fh, separators=(",", ":"))
        timings[track] = rows
        if not out_of_order:
            cur = placed_last + 1
            last_in_order = recordings[-1]
        print("%s %-42s lines %5d to %5d (pages %s), %4d of %4d lit = %5.1f%%" % (
            book, f["name"][:42], lo, placed_last, recordings[-1]["pages"], lit, expected, 100 * lit / max(1, expected)), flush=True)
    # The book's playlist follows the text: recordings in the order of where they start in the book, so a
    # part out of order (Ugardanti) plays where BaniDB has its text, not where the reciter's edition does.
    recordings.sort(key=lambda r: (r["first_line"] if r["first_line"] is not None else 10 ** 9, r["track"]))
    # Each page's start, from the first recording that has the page's first entry: that line's start
    # when it's lit, [track, seconds, 0]; when it's dark, the start of the last lit line before it, a
    # checked point a little early rather than a guess that might cut the first words, [track, seconds, 1].
    page_starts = {}
    for r in recordings:
        last_lit = 0.0
        for line_id, start, _e, flag, i in (row[:5] for row in timings[r["track"]]):
            p = lines[i]["page"]
            if p not in page_starts:
                page_starts[p] = (r["track"], start, 0) if flag == 0 else (r["track"], last_lit, 1)
            if flag == 0:
                last_lit = start
    # A page no recording covers starts where the next page that has a start does: [track, seconds, 2].
    pages = 1430 if SOURCE[book] == "G" else 1428
    after = None
    for p in range(pages, 0, -1):
        if p in page_starts:
            after = page_starts[p]
        elif after is not None and first is None:
            page_starts[p] = (after[0], after[1], 2)
    covered = {row[4] for r in recordings for row in timings[r["track"]]}
    if first is None:
        uncovered = [l for l in lines if l["i"] not in covered]
        print("%s: %d of %d lines are in no recording; pages with none of their own: %s" % (
            book, len(uncovered), len(lines), sorted({p for p, v in page_starts.items() if v[2] == 2})[:40]))
    os.makedirs(OUT, exist_ok=True)
    out = {"book": book, "source": SOURCE[book], "voice": files[0]["voice"] if files else None,
           "recordings": recordings, "page_starts": {str(p): list(v) for p, v in sorted(page_starts.items())}}
    suffix = "" if first is None else "-%d-%d" % (first, last)
    with open(os.path.join(OUT, "%s%s.json" % (book, suffix)), "w", encoding="utf-8") as fh:
        json.dump(out, fh, separators=(",", ":"))
    want = range(first or 1, (last or pages) + 1)
    have = [p for p in want if p in page_starts]
    est = [p for p in have if page_starts[p][2] == 1]
    borrowed = [p for p in have if page_starts[p][2] == 2]
    missing = [p for p in want if p not in page_starts]
    print("%s: %d recordings, %d of %d pages have a start (%d a line early, %d at the next page's start); no start: %s" % (
        book, len(recordings), len(have), len(want), len(est), len(borrowed), missing[:40]))
    lit_total = sum(r["lit"] for r in recordings)
    line_total = sum(r["lines"] for r in recordings)
    print("%s: %d of %d lines lit = %.1f%%" % (book, lit_total, line_total, 100 * lit_total / max(1, line_total)))


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--refresh-files":
        refresh_files(sys.argv[2])
        sys.exit(0)
    book = sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)
    first, last = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (None, None)
    align(book, first, last)
