#!/usr/bin/env python3
"""
Kirtan trial, part 2 (#674, Dec 1, 2026): how much of the sung shabad each recognizer hears, apart from any
search. For every 30-second clip trial.py cut (data/raw/kirtan-trial/clips, not committed), count the heard
words, without whisper's filler, that match a word of the shabad being sung (audio_tools.cost at a
close-match bar, CLOSE). Only words of four letters or more count: shorter ones such as "har" match most
shabads at any bar. (A first cut at the pipeline's word bar, 0.45, gave chance shares of 69% to 84%: too
loose to tell anything.)

Recognizers: the kirtan-trained IndicConformer (kirtan_model.py, 184 MB int8), Apple's (hi-IN, the one the
phone has), whisper.cpp large-v3-turbo (1.6 GB, Mac only), the same
model compressed to 5 bits (574 MB), and two phone-sized whisper models, small (190 MB) and base (60 MB), both
5-bit.

"Kis Naal Kichai Dosti" is left out: its raagis sing lines from other banis between its own, so the
title's shabad isn't the answer for every clip. "Sajanra Mera Sajanra" is left out as in trial.py.

A control: the same clips against another track's shabad (the next one in the list). Words like "har" or
"mera" match most shabads, so the control's share is what chance alone gives.

Writes, committed: scripts/trials/2026-12-01-kirtan/heard.json (counts only).

Usage: python3 -I scripts/trials/2026-12-01-kirtan/heard.py
"""
import collections
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import audio_tools as at  # noqa: E402
import trial as tr  # noqa: E402

ANSWERS = {"jamendo-371102": 23439, "jamendo-391305": 54709, "jamendo-386534": 15729,
           "jamendo-390059": 58618, "jamendo-360751": 51575}
RECOGNIZERS = [("kirtan model", "kirtan-model"), ("apple", "apple"), ("whisper large", "whisper"), ("whisper turbo 5-bit", "whisper-turbo-q5_0"),
               ("whisper small", "whisper-small-q5_1"), ("whisper base", "whisper-base-q5_1")]
OUT = os.path.join(HERE, "heard.json")
CLOSE = 0.2         # a heard word counts when its cost to a shabad word is at most this
MIN_LETTERS = 4     # ... and its sound key has at least this many letters


def hit(w, vocab):
    return len(w) >= MIN_LETTERS and any(tr.word_cost(w, v) <= CLOSE for v in vocab)


def main():
    lines = tr.book_lines()
    by_shabad = collections.defaultdict(set)
    for l in lines:
        by_shabad[l["s"]].update(at.line_keys(l["r"]))
    shabad_of = {l["id"]: l["s"] for l in lines}
    report = {"note": "Per recognizer, over 30-second clips: heard words of 4 or more letters (filler removed), "
                      "how many closely match a word of the shabad being sung, and the same against another "
                      "shabad (chance).", "recognizers": {}}
    for label, suffix in RECOGNIZERS:
        heard = matched = control = clips = clips_with_3 = 0
        tracks = list(ANSWERS.items())
        for n, (track, line_id) in enumerate(tracks):
            vocab = by_shabad[shabad_of[line_id]]
            other = by_shabad[shabad_of[tracks[(n + 1) % len(tracks)][1]]]
            for f in sorted(glob.glob(os.path.join(tr.CLIPS, "%s-*-30.%s.txt" % (track, suffix)))):
                words = tr.heard_words(f)
                words = [w for w in words if len(w) >= MIN_LETTERS]
                hits = sum(1 for w in words if hit(w, vocab))
                control += sum(1 for w in words if hit(w, other))
                heard += len(words)
                matched += hits
                clips += 1
                clips_with_3 += hits >= 3
        report["recognizers"][label] = {"clips": clips, "heard_words": heard, "in_the_shabad": matched,
                                        "share": round(matched / heard, 3) if heard else None,
                                        "control_share": round(control / heard, 3) if heard else None,
                                        "clips_with_3_or_more": clips_with_3}
        print("%-14s %3d clips, %4d words heard, %4d in the shabad (%s; chance %s), %d clips with 3 or more" % (
            label, clips, heard, matched, "%.0f%%" % (100 * matched / heard) if heard else "n/a",
            "%.0f%%" % (100 * control / heard) if heard else "n/a", clips_with_3))
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
