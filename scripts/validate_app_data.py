#!/usr/bin/env python3
"""
Check AmritBani's built data in data/app/ (spec 4.2). Exits 1 if any check fails.

  1. Every page is present: Sri Guru Granth Sahib Ji angs 1 to 1430, Dasam Granth pages 1 to 1428.
  2. Every bundled file decodes, line IDs are unique, and the index matches the pages.
  3. Every bani line resolves to a book line or a declared bani-only line.
  4. Every set's banis exist.
  5. The search index has one entry per book line.
  6. Timing files, when present, point only at known line IDs (from step 4 on).
  7. Every character in the Gurmukhi text is listed in data/app/charset.json, for the font check.
  8. Compared with the committed data version (data/manifest/lines.tsv at git HEAD): lines added,
     removed and changed. A changed line that has timings fails the check.

Usage:
    python3 scripts/validate_app_data.py
"""

import glob
import hashlib
import json
import os
import re
import subprocess
import sys
import unicodedata

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
APP = os.path.join(ROOT, "data", "app")
LIB_SRC = os.path.join(ROOT, "scripts", "data", "library.json")
PAGES = {"G": 1430, "D": 1428}

failures, notes = [], []

# A spoken Gurmukhi word has a letter in it, as scripts/word_timings.py and the app's
# ReaderLogic.spokenWordIndices count them (#673).
GURMUKHI_LETTER = re.compile("[\u0a05-\u0a14\u0a15-\u0a39\u0a59-\u0a5e\u0a72-\u0a74]")


def app_words(s):
    """A line's words as the app splits them (Swift's split on " "): at each space, except a space followed
    by a vowel sign or other combining mark. Swift keeps that space and mark together as one character, so
    a BaniDB typo like "ਸ ੁਬ੍ਰਿਤ" stays one word on screen."""
    out, cur = [], ""
    for i, ch in enumerate(s):
        nxt = s[i + 1] if i + 1 < len(s) else ""
        if ch == " " and not (nxt and (unicodedata.category(nxt) in ("Mn", "Mc", "Me") or nxt == "\u200d")):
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


def check_words(name, line, r, words):
    """A row's word starts (#673): only on a lit line, one per spoken word after the first, in order, inside
    the entry. Returns 1 when the row has them."""
    if not words:
        return 0
    start, end, flag = r[1], r[2], r[3]
    if flag != 0:
        fail("%s: line %d isn't lit but has word times" % (name, r[0]))
    elif line is None or len(words) != spoken_count(line["g"]) - 1:
        fail("%s: line %d has %d word times for %s spoken words" % (name, r[0], len(words) + 1, spoken_count(line["g"]) if line else "?"))
    elif any(b < a for a, b in zip([start] + words, words)) or words[-1] > end + 0.01:
        fail("%s: line %d's word times run out of order or past its end: %s to %s, %s" % (name, r[0], start, end, words))
    return 1


def fail(msg):
    failures.append(msg)
    print("FAIL: " + msg)


def note(msg):
    notes.append(msg)
    print("  " + msg)


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main():
    print("1-2. pages, decoding, line IDs")
    book, page_of, order = {}, {}, {}
    decoded = 0
    for src, last in PAGES.items():
        missing = []
        for page in range(1, last + 1):
            path = os.path.join(APP, "pages", src, "%04d.json" % page)
            if not os.path.exists(path):
                missing.append(page)
                continue
            data = load(path)
            decoded += 1
            if not data.get("lines"):
                fail("%s page %d has no lines" % (src, page))
            for line in data.get("lines", []):
                if line["id"] in book:
                    fail("line ID %d appears twice (%s %d and %s %d)" % (line["id"], *page_of[line["id"]], src, page))
                book[line["id"]] = line
                page_of[line["id"]] = (src, page)
                if line["g"]:
                    order.setdefault(src, []).append(line["id"])     # the book aligner's line order
        if missing:
            fail("%s is missing %d pages, first %s" % (src, len(missing), missing[:5]))
    g_ids = sorted(i for i, (s, _) in page_of.items() if s == "G")
    gaps = [(a, b) for a, b in zip(g_ids, g_ids[1:]) if b != a + 1]
    note("Sri Guru Granth Sahib Ji: %d lines, IDs %d to %d, %d gaps in the ID run"
         % (len(g_ids), g_ids[0] if g_ids else 0, g_ids[-1] if g_ids else 0, len(gaps)))
    note("Dasam Granth: %d lines" % sum(1 for s, _ in page_of.values() if s == "D"))
    index = load(os.path.join(APP, "index.json"))
    if len(index["ids"]) != len(book) or set(index["ids"]) != set(book):
        fail("index.json doesn't match the pages (%d IDs in the index, %d on pages)" % (len(index["ids"]), len(book)))
    other = 0
    for path in glob.glob(os.path.join(APP, "*.json")) + glob.glob(os.path.join(APP, "banis", "*.json")):
        load(path)
        other += 1
    note("decoded %d page files and %d other files" % (decoded, other))

    print("3. banis")
    bani_only = load(os.path.join(APP, "bani_only.json"))
    bani_ids, bani_of = set(), {}
    for path in sorted(glob.glob(os.path.join(APP, "banis", "*.json"))):
        b = load(path)
        bani_ids.add(b["id"])
        for l in b["lines"]:
            if l["id"] is not None and str(l["id"]) in bani_only:
                bani_of.setdefault(l["id"], b["id"])
        bad = [i for i, l in enumerate(b["lines"]) if l["id"] is None or (l["id"] not in book and str(l["id"]) not in bani_only)]
        if bad:
            fail("bani %d has %d lines that resolve to nothing" % (b["id"], len(bad)))
    note("%d banis, %d declared bani-only lines" % (len(bani_ids), len(bani_only)))

    lib = load(os.path.join(APP, "library.json"))
    no_name = [b["id"] for b in lib["banis"] if not b.get("e") or not b.get("g")]
    if no_name:
        fail("banis without an English or Gurmukhi name: %s" % no_name)
    grouped = [i for g in lib.get("bani_groups", []) for i in g["banis"]]
    if sorted(grouped) != sorted(bani_ids):
        fail("bani groups must hold every bani exactly once: missing %s, extra or repeated %s"
             % (sorted(bani_ids - set(grouped)), sorted(i for i in set(grouped) if grouped.count(i) > 1 or i not in bani_ids)))
    pages = [c["page"] for c in lib.get("dasam_compositions", [])]
    if pages != sorted(pages) or not all(1 <= p <= 1428 for p in pages):
        fail("Dasam Granth composition pages must rise from 1 to 1428: %s" % pages)
    every_line = [l for f in glob.glob(os.path.join(APP, "pages", "*", "*.json")) for l in load(f)["lines"]] + list(bani_only.values())
    named = {lang: {k for k, _ in rows} for lang, rows in (lib.get("translators") or {}).items()}
    unnamed = sorted({(lang, k) for l in every_line for lang, d in (l.get("t") or {}).items() for k in d if k not in named.get(lang, set())})
    if unnamed:
        fail("translations with no name in library.json translators: %s" % unnamed)
    bad_pauses = [l["id"] for l in every_line for p in (l.get("v") or []) if not (isinstance(p[0], int) and p[1] in ("v", "y"))]
    if bad_pauses:
        fail("%d lines have pause marks without a numeric word position or a v/y type, first %s" % (len(bad_pauses), bad_pauses[:5]))
    known_empty = set(load(LIB_SRC).get("known_empty_lines") or [])
    empty = sorted(l["id"] for l in every_line if not l["g"].strip())
    if set(empty) - known_empty:
        fail("lines with no Gurmukhi that aren't in library.json known_empty_lines: %s" % sorted(set(empty) - known_empty))
    note("%d lines checked for translator names and pause marks; %d known empty lines" % (len(every_line), len(empty)))
    note("%d bani names, %d groups, %d Dasam Granth compositions" % (len(lib["banis"]), len(lib.get("bani_groups", [])), len(pages)))

    print("4. sets")
    lib = load(os.path.join(APP, "library.json"))
    for s in lib.get("sets", []):
        missing = [b for b in s["banis"] if b not in bani_ids]
        if missing:
            fail("set %s lists banis that don't exist: %s" % (s["key"], missing))
    note("%d sets" % len(lib.get("sets", [])))

    print("5. search index")
    search = load(os.path.join(APP, "search.json"))
    lens = {k: len(v) for k, v in search.items()}
    if len(set(lens.values())) != 1 or lens["ids"] != len(book):
        fail("search.json lengths %s, book lines %d" % (lens, len(book)))
    note("%d entries" % lens["ids"])

    print("6. timings")
    timed = set()
    audio_path = os.path.join(APP, "audio.json")
    tracks = load(audio_path)["tracks"] if os.path.exists(audio_path) else []
    # The app's launch clean-up deletes saved recordings whose path isn't listed, so every path must be
    # plain and unique, and the books must be listed (navigation re-review, finding 3).
    audio = load(audio_path) if os.path.exists(audio_path) else {}
    files = [t["file"] for t in tracks]
    for b in audio.get("books") or []:
        files += [r["file"] for r in load(os.path.join(APP, "books", b["key"] + ".json"))["recordings"]]
    if audio and not audio.get("books"):
        fail("audio.json lists no books: the app's clean-up would delete every downloaded book")
    odd = [f for f in files if f.startswith("/") or ".." in f.split("/") or "//" in f or "\\" in f or not f.endswith(".m4a")]
    if odd:
        fail("recording paths the app's clean-up can't match: %s" % odd[:5])
    if len(files) != len(set(files)):
        fail("recording paths repeat: %s" % sorted({f for f in files if files.count(f) > 1})[:5])
    note("%d recording paths, all plain and unique" % len(files))
    untimed = [t for t in tracks if t.get("timed") is False]
    tracks = [t for t in tracks if t.get("timed") is not False]
    bani_ids = {int(os.path.splitext(f)[0]) for f in os.listdir(os.path.join(APP, "banis"))}
    all_ids = [t["track"] for t in tracks + untimed]
    if len(all_ids) != len(set(all_ids)):
        fail("track IDs repeat: %s" % sorted(i for i in set(all_ids) if all_ids.count(i) > 1))
    for t in untimed:
        if os.path.exists(os.path.join(APP, "timings", "%d.json" % t["track"])):
            fail("track %d is marked untimed but has a timing file" % t["track"])
        if t["bani"] not in bani_ids:
            fail("untimed track %d points at bani %s, which isn't in the data" % (t["track"], t["bani"]))
        if not t["lengths"] or not set(t["lengths"]) <= {"sgpc", "medium", "taksal", "buddhaDal"}:
            fail("untimed track %d has bad lengths %s" % (t["track"], t["lengths"]))
        if not (t.get("duration") or 0) > 0 or not (t.get("bytes") or 0) > 0:
            fail("untimed track %d has no duration or size" % t["track"])
    words_lit = [0, 0]          # lit lines, and those with word times (#673)
    for t in tracks:
        path = os.path.join(APP, "timings", "%d.json" % t["track"])
        if not os.path.exists(path):
            fail("track %d has no timing file" % t["track"])
            continue
        bani_lines_here = [l["id"] for l in load(os.path.join(APP, "banis", "%03d.json" % t["bani"]))["lines"]]
        rows = load(path)["lines"]
        last_start, last_end = -1.0, -1.0
        lit = worded = 0
        for r in rows:
            line_id, start, end, flag, row = r[:5]
            lit += flag == 0
            worded += check_words("track %d" % t["track"], book.get(line_id) or bani_only.get(str(line_id)), r, r[5:])
            timed.add(line_id)
            if line_id not in book and str(line_id) not in bani_only:
                fail("track %d points at unknown line %d" % (t["track"], line_id))
            elif not 0 <= row < len(bani_lines_here) or bani_lines_here[row] != line_id:
                fail("track %d: row %d of bani %d isn't line %d" % (t["track"], row, t["bani"], line_id))
            if start < last_start or end < start or end > (t["duration"] or 0) + 2 or flag not in (0, 1):
                fail("track %d has a bad entry for line %d: %s to %s, flag %s" % (t["track"], line_id, start, end, flag))
            if start < last_end - 0.05:
                fail("track %d: line %d starts at %s, before the line before it ends at %s" % (t["track"], line_id, start, last_end))
            last_start, last_end = start, end
        if not rows:
            fail("track %d has an empty timing file" % t["track"])
        elif lit and not worded:
            fail("track %d has no word times; run scripts/word_timings.py after its timings" % t["track"])
        words_lit[0] += lit
        words_lit[1] += worded
    if tracks:
        note("%d tracks, %d timed lines, lowest pass rate %.1f%%; %d untimed: %s" % (len(tracks), len(timed), 100 * min(t["pass_rate"] for t in tracks),
                                                                         len(untimed), [t["voice"] for t in untimed]))
    else:
        note("no recordings yet")
    # The whole books: rows in book order, back to back, each row's line ID at that place in the book,
    # and a start for every page.
    for entry in (load(audio_path).get("books", []) if os.path.exists(audio_path) else []):
        b = load(os.path.join(APP, "books", "%s.json" % entry["key"]))
        ids = order.get(b["source"], [])
        for r in b["recordings"]:
            path = os.path.join(APP, "timings", "%d.json" % r["track"])
            if not os.path.exists(path):
                fail("%s recording %d has no timing file" % (entry["key"], r["track"]))
                continue
            rows = load(path)["lines"]
            last_start, last_end = -1.0, None
            lit = worded = 0
            for r_ in rows:
                line_id, start, end, flag, row = r_[:5]
                lit += flag == 0
                worded += check_words("%s recording %d" % (entry["key"], r["track"]), book.get(line_id), r_, r_[5:])
                timed.add(line_id)
                if not 0 <= row < len(ids) or ids[row] != line_id:
                    fail("%s recording %d: row %d isn't line %d" % (entry["key"], r["track"], row, line_id))
                if start <= last_start or end < start or end > r["duration"] + 2 or flag not in (0, 1):
                    fail("%s recording %d has a bad entry for line %d: %s to %s, flag %s" % (entry["key"], r["track"], line_id, start, end, flag))
                if last_end is not None and abs(start - last_end) > 0.05 and last_end - last_start < 119.9:
                    fail("%s recording %d: line %d starts at %s, not where the one before ends (%s)" % (entry["key"], r["track"], line_id, start, last_end))
                last_start, last_end = start, end
            if lit and not worded:
                fail("%s recording %d has no word times; run scripts/word_timings.py after its timings" % (entry["key"], r["track"]))
            words_lit[0] += lit
            words_lit[1] += worded
        # Coverage: every line in some recording, a recording's first and last lines matching its rows,
        # and page starts inside their recording. For Prof Sethi, every line in exactly one recording;
        # Master Darshan Singh Ji may repeat a line across a part's edge (downloads review, finding 9).
        seen = []
        durations = {r["track"]: r["duration"] for r in b["recordings"]}
        for r in b["recordings"]:
            path = os.path.join(APP, "timings", "%d.json" % r["track"])
            rows = [row[4] for row in load(path)["lines"]] if os.path.exists(path) else []
            if rows and (rows[0] != r["first_line"] or max(rows) != r["last_line"]):
                fail("%s recording %d: first and last lines %s to %s, rows %s to %s" % (entry["key"], r["track"], r["first_line"], r["last_line"], rows[0], max(rows)))
            seen += rows
        gaps = sorted(set(range(len(ids))) - set(seen))
        twice = len(seen) - len(set(seen))
        if gaps:
            (fail if entry["key"] == "sggs-sethi" else note)("%s: %d lines in no recording, first rows %s" % (entry["key"], len(gaps), gaps[:10]))
        if twice:
            (fail if entry["key"] == "sggs-sethi" else note)("%s: %d lines in two recordings" % (entry["key"], twice))
        for p, v in b["page_starts"].items():
            if int(v[0]) not in durations or not 0 <= v[1] <= durations[int(v[0])]:
                fail("%s: page %s starts outside its recording: %s" % (entry["key"], p, v))
        no_start = [p for p in range(1, PAGES[b["source"]] + 1) if str(p) not in b["page_starts"]]
        early = sum(1 for v in b["page_starts"].values() if v[2] == 1)
        if no_start:
            fail("%s: %d pages have no start, first %s" % (entry["key"], len(no_start), no_start[:10]))
        note("%s: %d recordings, %.1f%% of lines lit, %d page starts a line early" % (entry["key"], len(b["recordings"]), 100 * entry["pass_rate"], early))
    if words_lit[0]:
        note("word times on %d of %d lit lines (%.1f%%)" % (words_lit[1], words_lit[0], 100 * words_lit[1] / words_lit[0]))

    print("7. characters")
    chars, example = {}, {}
    for line in list(book.values()) + list(bani_only.values()):
        for ch in line["g"]:
            if ord(ch) > 127:
                chars[ch] = chars.get(ch, 0) + 1
                example.setdefault(ch, line)
    listing = []
    for ch, n in chars.items():
        line = example[ch]
        lid = line["id"]
        # A bani-only line has no page: its "page" is the bani it comes from.
        src, page = page_of[lid] if lid in page_of else ("bani", bani_of.get(lid, 0))
        listing.append({"cp": "U+%04X" % ord(ch), "char": ch, "name": unicodedata.name(ch, "?"), "count": n,
                        "example_id": lid, "example_source": src, "example_page": page,
                        "example_text": line["g"]})
    listing.sort(key=lambda x: x["cp"])
    with open(os.path.join(APP, "charset.json"), "w", encoding="utf-8") as f:
        json.dump(listing, f, ensure_ascii=False, indent=1)
    rare = [x for x in listing if x["count"] < 50]
    note("%d distinct characters; rare ones (fewer than 50 uses): %s"
         % (len(listing), ", ".join("%s %s (%d)" % (x["cp"], x["name"], x["count"]) for x in rare) or "none"))

    print("8. changes since the committed data version")
    try:
        old = subprocess.run(["git", "-C", ROOT, "show", "HEAD:data/manifest/lines.tsv"],
                             capture_output=True, text=True, check=True).stdout
    except subprocess.CalledProcessError:
        old = None
    if old is None:
        note("no committed data version yet; this build becomes the first")
    else:
        before = {int(r.split("\t")[0]): r.split("\t")[3] for r in old.splitlines() if r}
        now = {i: hashlib.sha1(l["g"].encode("utf-8")).hexdigest()[:12] for i, l in book.items()}
        added = sorted(set(now) - set(before))
        removed = sorted(set(before) - set(now))
        changed = sorted(i for i in set(now) & set(before) if now[i] != before[i])
        note("added %d, removed %d, changed %d" % (len(added), len(removed), len(changed)))
        for i in changed[:5]:
            note("  changed: line %d (%s %d)" % (i, *page_of[i]))
        hit = [i for i in changed + removed if i in timed]
        if hit:
            fail("%d lines with timings changed or disappeared, first %s" % (len(hit), hit[:5]))

    print()
    if failures:
        print("VALIDATION FAILED: %d problems" % len(failures))
        sys.exit(1)
    print("VALIDATION PASSED")


if __name__ == "__main__":
    main()
