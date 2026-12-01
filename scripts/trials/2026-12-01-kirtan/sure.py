#!/usr/bin/env python3
"""
Kirtan trial, part 7 (#689, Dec 1, 2026): does the "sure" rule hold on recordings it wasn't tuned on?

On the benchmark (bench.py), whenever the top shabad led the second by more than about 0.10, it was right.
That bar was found on the same four recordings. Here it meets 30 more: kirtan tracks of 2.5 to 12 minutes
from the same archive.org collection as trial.py, each titled with its shabad (data/raw/kirtan-trial2/
manifest.tsv, not committed). Most are by two jathas, since that's what the collection holds.

The answer key: each title's shabad, found by search and checked by hand (ANSWERS). "Birha Birha" is
Sheikh Farid's salok on ang 1379, as in trial.py. Two titles fit two shabads each, and either counts.
Three tracks aren't scored, because the title doesn't settle the shabad: "Pritam Ke Desh Kaise" (not found
in either book), "Bawre" (one word) and "Sada Ang Sange".

It listens as the app would, with the 8-bit Core ML model (coreml_convert.py) and search.py: from the start,
a third of the way in and two thirds in, every 5 seconds over the last 30 seconds. For each bar, it counts
the "sure" answers and how many name the title's shabad. Every sure answer that names another shabad is
listed with its text, to check by hand: raagis sometimes sing lines from other banis.

Writes, committed: scripts/trials/2026-12-01-kirtan/sure.json (numbers, shabad IDs and line text only).

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/sure.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import audio_tools as at  # noqa: E402
import trial as tr  # noqa: E402
import search as sr  # noqa: E402
import kirtan_model as km  # noqa: E402
import bench  # noqa: E402

RAW = os.path.join(tr.ROOT, "data", "raw", "kirtan-trial2")
OUT = os.path.join(HERE, "sure.json")
STEP, WINDOW, MIN_HEARD = 5.0, 30.0, 10.0
BARS = (0.08, 0.10, 0.12, 0.15, 0.20)

# Track: the shabads that count as right, as (source, BaniDB shabad ID).
ANSWERS = {
    "jamendo-387416": [("G", 4234)], "jamendo-390571": [("D", 7426)], "jamendo-387973": [("G", 1366)],
    "jamendo-378043": [("G", 5299)], "jamendo-250716": [("G", 1066)], "jamendo-349302": [("G", 2316)],
    "jamendo-347209": [("G", 5286)], "jamendo-345062": [("G", 1490)], "jamendo-377648": [("G", 2830)],
    "jamendo-306767": [("G", 4082)], "jamendo-363938": [("G", 76)], "jamendo-377258": [("G", 2772)],
    "jamendo-347210": [("G", 2599)], "jamendo-360042": [("G", 2404)], "jamendo-312360": [("G", 2593)],
    "jamendo-359318": [("G", 5246)], "jamendo-372530": [("G", 4581), ("G", 4382)],
    "jamendo-379972": [("G", 2784)], "jamendo-309647": [("G", 41), ("G", 1123)], "jamendo-388517": [("G", 2513)],
    "jamendo-339142": [("G", 180)], "jamendo-381752": [("G", 747)], "jamendo-371600": [("G", 2586)],
    "jamendo-314913": [("G", 2161)], "jamendo-362104": [("G", 560)], "jamendo-385044": [("G", 78)],
    "jamendo-373918": [("D", 9468)],
}


def wav(ident):
    import subprocess
    out = os.path.join(RAW, ident + "_16k.wav")
    if not os.path.exists(out):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(RAW, ident + ".mp3"), "-ac", "1",
                        "-ar", "16000", out], check=True)
    return out


def main():
    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    transcribe = bench.coreml_transcriber(vocab)
    lines = tr.book_lines()
    search = sr.Search(lines)
    first_line = {}
    for l in lines:
        first_line.setdefault(l["s"], l)
    titles = {r.split("\t")[0]: r.split("\t")[4] for r in open(os.path.join(RAW, "manifest.tsv"), encoding="utf-8")}
    steps = []
    for ident, right in ANSWERS.items():
        audio = km.read_wav(wav(ident))
        dur = len(audio) / 16000
        for frac in (0.0, 1 / 3, 2 / 3):
            start = dur * frac
            t = start + MIN_HEARD
            while t <= dur:
                a = max(start, t - WINDOW)
                heard = [k for k in (at.key_of(w) for w, _s, _e in transcribe(audio[int(a * 16000):int(t * 16000)])) if k]
                ranked = search.find(heard)
                if ranked:
                    top = ranked[0][1]
                    margin = ranked[0][0] - (ranked[1][0] if len(ranked) > 1 else 0.0)
                    steps.append({"track": ident, "start": round(frac, 2), "heard_for": round(t - start, 1),
                                  "top": list(top), "right": top in right, "margin": round(margin, 3)})
                t += STEP
        done = [s for s in steps if s["track"] == ident]
        print("%s %-36s first right %3d of %3d" % (ident[8:], titles[ident].split(" - ")[1][:36],
                                                   sum(s["right"] for s in done), len(done)), flush=True)
    report = {"note": "Sure answers by bar (lead of the top shabad over the second), on 27 titled kirtan tracks "
                      "the bar wasn't tuned on.", "bars": {}, "sure_but_other": []}
    for bar in BARS:
        sure = [s for s in steps if s["margin"] > bar]
        report["bars"][str(bar)] = {"checks": len(steps), "sure": len(sure), "sure_right": sum(s["right"] for s in sure),
                                    "right_overall": sum(s["right"] for s in steps)}
        print("bar %.2f: %4d of %4d checks sure, %4d of them the title's shabad (%.1f%%)" % (
            bar, len(sure), len(steps), sum(s["right"] for s in sure),
            100 * sum(s["right"] for s in sure) / max(1, len(sure))))
    seen = set()
    for s in steps:
        if s["margin"] > BARS[1] and not s["right"]:
            key = (s["track"], tuple(s["top"]))
            if key in seen:
                continue
            seen.add(key)
            l = first_line[tuple(s["top"])]
            report["sure_but_other"].append({"track": s["track"], "title": titles[s["track"]].split(" - ")[1],
                                             "named": s["top"], "margin": s["margin"], "its_text": l["r"][:80],
                                             "times": sum(1 for x in steps if x["track"] == s["track"] and x["top"] == s["top"]
                                                          and x["margin"] > BARS[1])})
    for x in report["sure_but_other"]:
        print("  sure but other: %-28s named %s %s x%d: %s" % (x["title"][:28], x["named"][0], x["named"][1], x["times"], x["its_text"][:60]))
    report["steps"] = steps
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1, ensure_ascii=False)
        fh.write("\n")


if __name__ == "__main__":
    main()
