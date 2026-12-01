#!/usr/bin/env python3
"""
Kirtan trial, part 4 (#689, Dec 1, 2026): a search that finds the shabad from what a recognizer heard.

The method is Kirtan Saathi's (github.com/sethigoldy/Kirtan-saathi, MIT; src/engine/retrieval.ts and
align.ts), written again here over the timing pipeline's sound keys:

1. Candidate lines: letter triples, each weighted by how rare it is, against every line of both books.
   Triples in more than 4% of lines are ignored. The 300 best lines go on.
2. Candidate shabads: the shabads those lines belong to, the 80 best.
3. Each candidate is checked by a local alignment (Smith-Waterman) of what was heard against the shabad's
   own text. The alignment may jump back to the start of any line or word, at a cost, so a repeated
   phrase or a return to the rahao is explained instead of counted against it. Consonants carry most of the
   score; vowels are cheap to drop or confuse, since singers stretch and clip them. A shabad of more than 48
   lines is checked on the 8 lines around each candidate line.
4. A shabad's score is the share of what was heard that its text explains: the alignment's score over the
   score the heard letters would get matched to themselves (at least QUERY_FLOOR, so a few letters can't
   score high by chance).

Scored on the clips trial.py cut, for each recognizer's transcripts: how often the right shabad comes first,
and how often it's in the top three (the listener would tap it). The margin is the top score minus the
second's. The highest margin on a wrong answer shows where "sure" could start.

Writes, committed: scripts/trials/2026-12-01-kirtan/search.json (numbers only).

Usage: python3 -I scripts/trials/2026-12-01-kirtan/search.py [recognizer suffix ...]
       (default: kirtan-model and whisper)
"""
import collections
import glob
import json
import os
import sys

import importlib.util

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import audio_tools as at  # noqa: E402
import trial as tr  # noqa: E402

if importlib.util.find_spec("numpy") is None:
    sys.exit("needs numpy: run it with data/raw/tools/venv/bin/python -I")
import numpy as np  # noqa: E402

OUT = os.path.join(HERE, "search.json")
ANSWERS = {"jamendo-371102": 23439, "jamendo-391305": 54709, "jamendo-386534": 15729,
           "jamendo-390059": 58618, "jamendo-360751": 51575, "jamendo-350249": 21038}
CANDIDATE_LINES, CANDIDATE_SHABADS, MAX_DF = 300, 80, 0.04
MAX_REF_LINES, NEIGHBORHOOD = 48, 8
RESTART_LINE, RESTART_WORD = 0.8, 2.0
QUERY_FLOOR = 10.0

# Scores from Kirtan Saathi's align.ts.
VOWELS = set("aeiou")
CONSONANT_MATCH, VOWEL_MATCH = 1.0, 0.5
SIMILAR_CONSONANT, SIMILAR_VOWEL = 0.4, 0.15
CONSONANT_MISMATCH, VOWEL_MISMATCH, CROSS_MISMATCH = -0.55, -0.25, -0.55
VOWEL_GAP, CONSONANT_GAP = -0.25, -0.6
# The sound keys already fold aspiration and most spelling (audio_tools.sound_key); these are the sung
# confusions left: voicing, ਬ/ਵ, ੜ/ਰ/ਡ, ਯ/ਜ, ਨ/ਮ.
SIMILAR = [("b", "p"), ("k", "g"), ("c", "j"), ("t", "d"), ("b", "v"), ("r", "d"), ("y", "j"), ("n", "m"),
           ("e", "i"), ("o", "u")]
ALPHABET = "abcdefghijklmnopqrstuvwxyz"
A = len(ALPHABET)


def table():
    sub = np.zeros((A, A), dtype=np.float64)     # 64-bit, as the app's Swift port
    gap = np.zeros(A, dtype=np.float64)
    self_ = np.zeros(A, dtype=np.float64)
    for a, ca in enumerate(ALPHABET):
        va = ca in VOWELS
        gap[a] = VOWEL_GAP if va else CONSONANT_GAP
        self_[a] = VOWEL_MATCH if va else CONSONANT_MATCH
        for b, cb in enumerate(ALPHABET):
            vb = cb in VOWELS
            if a == b:
                s = VOWEL_MATCH if va else CONSONANT_MATCH
            elif va != vb:
                s = CROSS_MISMATCH
            else:
                s = VOWEL_MISMATCH if va else CONSONANT_MISMATCH
            sub[a, b] = s
    for x, y in SIMILAR:
        a, b = ALPHABET.index(x), ALPHABET.index(y)
        s = SIMILAR_VOWEL if x in VOWELS else SIMILAR_CONSONANT
        sub[a, b] = sub[b, a] = s
    return sub, gap, self_


SUB, GAP, SELF = table()


def codes(key):
    return np.array([ALPHABET.index(c) for c in key if c in ALPHABET], dtype=np.int64)


def align(q, ref, restart):
    """The best local alignment score of query codes q against reference codes ref, where the alignment
    may restart at reference position j for restart[j] (inf where it can't)."""
    n = len(ref)
    if n == 0 or len(q) == 0:
        return 0.0
    gaps_ref = GAP[ref]
    cum = np.concatenate([[0.0], np.cumsum(gaps_ref)])            # cumulative gap cost along the reference
    h_prev = np.zeros(n + 1, dtype=np.float64)
    r_prev = 0.0
    best = 0.0
    for qc in q:
        sub = SUB[qc, ref]
        diag = h_prev[:-1] + sub
        up = h_prev[1:] + GAP[qc]
        cur = np.maximum(np.maximum(diag, up), 0.0)
        cur = np.maximum(cur, r_prev - restart + sub)                # jump back to a line or word start
        h = np.concatenate([[0.0], cur])
        # A skipped reference letter costs its gap: h[j] = max over k <= j of h[k] + gaps between k and j.
        h = np.maximum.accumulate(h - cum) + cum
        r_prev = float(h.max())
        best = max(best, r_prev)
        h_prev = h
    return best


class Search:
    def __init__(self, lines):
        self.lines = lines
        self.index = tr.Index(lines)
        limit = MAX_DF * len(lines)
        self.common = {t for t, p in self.index.post.items() if len(p) > limit}
        self.by_shabad = collections.defaultdict(list)
        for i, l in enumerate(lines):
            self.by_shabad[l["s"]].append(i)
        self.words = [at.line_keys(l["r"]) for l in lines]

    def reference(self, idx):
        ref, restart = [], []
        for i in idx:
            for w_n, w in enumerate(self.words[i]):
                c = codes(w)
                for k in range(len(c)):
                    ref.append(c[k])
                    restart.append(RESTART_LINE if (w_n == 0 and k == 0) else RESTART_WORD if k == 0 else np.inf)
        return np.array(ref, dtype=np.int64), np.array(restart, dtype=np.float64)

    def find(self, heard, top=3):
        key = "".join(heard)
        q = codes(key)
        if len(q) < 3:
            return []
        score = collections.defaultdict(float)
        for t in tr.triples(key):
            if t in self.common:
                continue
            w = self.index.idf.get(t)
            if w is None:
                continue
            for i in self.index.post[t]:
                score[i] += w
        # Rounded, then ties by book order, so the candidates don't depend on the order the sums were added
        # in (Python's set order varies between runs); the app's Swift port does the same.
        cand_lines = sorted(score, key=lambda i: (-round(score[i], 9), i))[:CANDIDATE_LINES]
        shabads = []
        for i in cand_lines:
            s = self.lines[i]["s"]
            if s not in shabads:
                shabads.append(s)
            if len(shabads) >= CANDIDATE_SHABADS:
                break
        q_self = max(QUERY_FLOOR, float(SELF[q].sum()))
        ranked = []
        for s in shabads:
            idx = self.by_shabad[s]
            if len(idx) > MAX_REF_LINES:
                hits = [i for i in cand_lines if self.lines[i]["s"] == s]
                keep = sorted({j for i in hits for j in range(i - NEIGHBORHOOD, i + NEIGHBORHOOD + 1)} & set(idx))
                idx = keep
            ref, restart = self.reference(idx)
            ranked.append((align(q, ref, restart) / q_self, s))
        ranked.sort(reverse=True)
        return ranked[:top]


def main():
    suffixes = sys.argv[1:] or ["kirtan-model", "whisper"]
    lines = tr.book_lines()
    search = Search(lines)
    shabad_of = {l["id"]: l["s"] for l in lines}
    report = {"note": "Kirtan Saathi's method over our sound keys. first: the right shabad first. top3: in the "
                      "top three. margin: top score minus the second's.", "results": {}, "clips": []}
    for suffix in suffixes:
        for length in (10, 20, 30):
            rows = []
            for track, line_id in ANSWERS.items():
                for f in sorted(glob.glob(os.path.join(tr.CLIPS, "%s-*-%d.%s.txt" % (track, length, suffix)))):
                    ranked = search.find(tr.heard_words(f))
                    names = [s for _, s in ranked]
                    right = shabad_of[line_id]
                    margin = ranked[0][0] - ranked[1][0] if len(ranked) > 1 else (ranked[0][0] if ranked else 0.0)
                    rows.append({"track": track, "clip": os.path.basename(f).split(".")[0], "recognizer": suffix,
                                 "length": length, "first": bool(names) and names[0] == right,
                                 "top3": right in names, "score": round(ranked[0][0], 3) if ranked else 0.0,
                                 "margin": round(margin, 3)})
            wrong = [r["margin"] for r in rows if not r["first"]]
            safe = max(wrong, default=0.0)
            res = {"clips": len(rows), "first": sum(r["first"] for r in rows), "top3": sum(r["top3"] for r in rows),
                   "highest_margin_on_a_wrong_answer": safe,
                   "right_and_above_it": sum(1 for r in rows if r["first"] and r["margin"] > safe)}
            res["by_track"] = {t: "%d/%d" % (sum(r["first"] for r in rows if r["track"] == t),
                                             sum(1 for r in rows if r["track"] == t)) for t in ANSWERS}
            report["results"]["%s %ds" % (suffix, length)] = res
            report["clips"] += rows
            print("%-13s %2ds: first %2d of %d, top three %2d, sure (above %.2f) %d   %s" % (
                suffix, length, res["first"], res["clips"], res["top3"], safe, res["right_and_above_it"],
                " ".join("%s %s" % (t[-6:], v) for t, v in res["by_track"].items())), flush=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
