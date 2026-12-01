#!/usr/bin/env python3
"""
Test answers for the app's Swift port of Listen's search (#689): for saved kirtan-model transcripts from the
trial, the heard words, the Python's sound keys for them (trial.heard_words) and the Python search's top three
shabads with their scores (search.py). The Swift test (KirtanSearchTests) must give the same keys and the same
top three.

Writes, committed: ios/AmritBaniTests/Fixtures/kirtan-search.json (Gurmukhi words, keys, shabad IDs, scores).

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/fixtures.py
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import audio_tools as at  # noqa: E402
import trial as tr  # noqa: E402
import search as sr  # noqa: E402

OUT = os.path.join(tr.ROOT, "ios", "AmritBaniTests", "Fixtures", "kirtan-search.json")


def main():
    lines = tr.book_lines()
    search = sr.Search(lines)
    files = sorted(glob.glob(os.path.join(tr.CLIPS, "*-30.kirtan-model.txt")))
    files += sorted(glob.glob(os.path.join(tr.CLIPS, "*-10.kirtan-model.txt")))[:10]
    cases = []
    for f in files[:40]:
        words = [w for _k, _s, _e, w in at.read_transcript(f)]
        raw = re.findall(r"(\S+)@\d", open(f, encoding="utf-8").read())
        keys = tr.heard_words(f)
        ranked = search.find(keys)
        cases.append({"clip": os.path.basename(f).split(".")[0], "words": raw, "keys": keys,
                      "top": [[s[1], round(score, 9)] for score, s in ranked]})
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"note": "From scripts/trials/2026-12-01-kirtan/fixtures.py. words: what the kirtan model heard; "
                           "keys: the Python's sound keys; top: the Python search's top three [shabad, score].",
                   "cases": cases}, fh, ensure_ascii=False, indent=0)
        fh.write("\n")
    print("%d cases written to %s" % (len(cases), OUT))


if __name__ == "__main__":
    main()
