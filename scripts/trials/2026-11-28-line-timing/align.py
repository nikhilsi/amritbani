#!/usr/bin/env python3
"""Trial: line timings for a Gurbani recording from the recognizer's word timings.

Usage: python3 -I align.py <banidb.json> <transcript.txt> <out.json>

The transcript is the output of transcribe.swift with TIMINGS=1 (word@start-end tokens).
Each expected word is matched to the recognizer's words with a banded word-level
alignment (one-to-one, one-to-two, two-to-one). A line starts at its first well-matched word.
"""
import json
import os
import re
import sys
from functools import lru_cache

sys.path.insert(0, os.environ.get("GITAVANI_SCRIPTS", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..", "gitavani", "scripts")))
import build_chant_data as chant  # noqa: E402  (deva_to_iast, sound_key, _sub, _indel)

GOOD = 0.45  # a matched word counts when its normalized cost is at most this


def gurmukhi_to_deva(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == "ੰ":        # tippi
            out.append("ं")
        elif ch == "ੱ":      # addak (doubles the next consonant): drop
            continue
        elif ch == "ੲ" or ch == "ੳ":  # iri, ura bearers
            out.append("अ" if ch == "ੲ" else "उ")
        elif ch == "ੴ":      # ik onkar
            out.append("ओं")
        elif 0x0A00 <= o <= 0x0A6F:
            out.append(chr(o - 0x100))
        else:
            out.append(ch)
    return "".join(out)


def key_of(word):
    if re.search(r"[਀-੿]", word):
        word = chant.deva_to_iast(gurmukhi_to_deva(word))
    elif re.search(r"[ऀ-ॿ]", word):
        word = chant.deva_to_iast(word)
    return chant.sound_key(word)


def roman_words(line):
    line = line.replace("(n)", "n").replace("(N)", "n")
    return [w for w in (re.sub(r"[^A-Za-z']", "", t) for t in line.split()) if w]


@lru_cache(maxsize=None)
def cost(a, b):
    """Normalized weighted edit distance between two sound keys (0 same, 1 unrelated)."""
    if not a or not b:
        return 1.0
    n, m = len(a), len(b)
    prev = [0.0] * (m + 1)
    for j in range(1, m + 1):
        prev[j] = prev[j - 1] + chant._indel(b[j - 1])
    for i in range(1, n + 1):
        cur = [prev[0] + chant._indel(a[i - 1])] + [0.0] * m
        for j in range(1, m + 1):
            cur[j] = min(prev[j - 1] + chant._sub(a[i - 1], b[j - 1]),
                         prev[j] + chant._indel(a[i - 1]),
                         cur[j - 1] + chant._indel(b[j - 1]))
        prev = cur
    return min(1.0, prev[m] / max(n, m))


def main():
    bani, transcript, out_path = sys.argv[1:4]
    verses = json.load(open(bani, encoding="utf-8"))["verses"]
    lines = []
    exp = []   # (line index, sound key)
    for li, v in enumerate(verses):
        words = roman_words(v["verse"]["transliteration"]["english"])
        lines.append({"id": v["verse"]["verseId"], "roman": v["verse"]["transliteration"]["english"],
                      "words": len(words)})
        for w in words:
            k = chant.sound_key(w)
            if k:
                exp.append((li, k))

    text = open(transcript, encoding="utf-8").read()
    got = []   # (key, start, end, raw)
    for w, s, e in re.findall(r"(\S+)@(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)", text):
        k = key_of(w)
        if k:
            got.append((k, float(s), float(e), w))
    got.sort(key=lambda g: g[1])
    n, m = len(exp), len(got)
    print("expected words: %d, heard words: %d" % (n, m))

    band = max(250, int(0.15 * max(n, m)))
    INF = float("inf")
    D = {(0, 0): (0.0, None)}

    def get(i, j):
        return D.get((i, j), (INF, None))[0]

    for i in range(0, n + 1):
        center = int(i * m / max(n, 1))
        for j in range(max(0, center - band), min(m, center + band) + 1):
            if i == 0 and j == 0:
                continue
            best, how = INF, None
            if i > 0 and j > 0:
                c = get(i - 1, j - 1) + cost(exp[i - 1][1], got[j - 1][0])
                if c < best: best, how = c, (1, 1)
            if i > 0 and j > 1:
                c = get(i - 1, j - 2) + cost(exp[i - 1][1], got[j - 2][0] + got[j - 1][0]) + 0.1
                if c < best: best, how = c, (1, 2)
            if i > 1 and j > 0:
                c = get(i - 2, j - 1) + cost(exp[i - 2][1] + exp[i - 1][1], got[j - 1][0]) + 0.1
                if c < best: best, how = c, (2, 1)
            if i > 0:
                c = get(i - 1, j) + 0.9
                if c < best: best, how = c, (1, 0)
            if j > 0:
                c = get(i, j - 1) + 0.7
                if c < best: best, how = c, (0, 1)
            if how:
                D[(i, j)] = (best, how)

    # Backtrace from the best end cell in the last row.
    i, j = n, min(range(max(0, m - band), m + 1), key=lambda jj: get(n, jj))
    match = {}   # expected index -> (got start index, got end index, cost)
    while i > 0 or j > 0:
        how = D[(i, j)][1]
        di, dj = how
        if di and dj:
            c = cost("".join(exp[k][1] for k in range(i - di, i)), "".join(got[k][0] for k in range(j - dj, j)))
            for k in range(i - di, i):
                match[k] = (j - dj, j - 1, c)
        i, j = i - di, j - dj

    good = {k: v for k, v in match.items() if v[2] <= GOOD}
    print("expected words matched well: %d of %d (%.0f%%)" % (len(good), n, 100 * len(good) / n))

    starts, ends, line_good = [None] * len(lines), [None] * len(lines), [0] * len(lines)
    for k, (gs, ge, c) in sorted(good.items()):
        li = exp[k][0]
        line_good[li] += 1
        if starts[li] is None:
            starts[li] = got[gs][1]
        ends[li] = got[ge][2]
    found = sum(1 for s in starts if s is not None)
    print("lines with a matched word: %d of %d" % (found, len(lines)))

    # Fill lines with no match by spacing them evenly between their neighbours.
    i = 0
    while i < len(lines):
        if starts[i] is None:
            j = i
            while j < len(lines) and starts[j] is None:
                j += 1
            lo = ends[i - 1] if i > 0 and ends[i - 1] else 0.0
            hi = starts[j] if j < len(lines) else (ends[i - 1] or lo) + 3.0 * (j - i)
            for k in range(i, j):
                starts[k] = round(lo + (hi - lo) * (k - i) / (j - i), 2)
                ends[k] = round(lo + (hi - lo) * (k - i + 1) / (j - i), 2)
            i = j
        else:
            i += 1

    # Back to back, like Khalis's files: each line ends where the next begins.
    out = []
    for i, ln in enumerate(lines):
        end = starts[i + 1] if i + 1 < len(lines) else ends[i]
        out.append({"id": ln["id"], "start": round(starts[i], 2), "end": round(max(end, starts[i] + 0.3), 2),
                    "matched_words": line_good[i], "words": ln["words"], "roman": ln["roman"]})
    backwards = sum(1 for a, b in zip(out, out[1:]) if b["start"] < a["start"])
    print("lines out of order: %d" % backwards)
    durs = sorted(o["end"] - o["start"] for o in out)
    print("line length: shortest %.1f s, median %.1f s, longest %.1f s" % (durs[0], durs[len(durs) // 2], durs[-1]))
    json.dump(out, open(out_path, "w", encoding="utf-8"), ensure_ascii=False, indent=0)


if __name__ == "__main__":
    main()
