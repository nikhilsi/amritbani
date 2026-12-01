#!/usr/bin/env python3
"""
Calibrate our line-timing tool against Khalis's hand-made timings (spec 4.4).

Runs the tool (audio_tools.line_starts: the recognizer's word times aligned to BaniDB's text) on the
Khalis recordings of Japji Sahib and Jaap Sahib, and compares each line's start with Khalis's start
for the same line (import_timings.py's mapping, passed entries only). It reports the error spread and,
for two candidate rules for passing a line, how many lines pass and how many of those start within
1 second of Khalis. The chosen rule is what step 7 uses on recordings with no timing file.

Needs import_timings.py to have run. Writes data/timings/calibration.json (committed).

Usage:
    python3 scripts/calibrate_timing.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402

BANIS = (2, 4)              # Japji Sahib and Jaap Sahib, four voices each
CLOSE = 1.0                 # seconds: a start this close to Khalis's counts as right
MIN_HEARD = 0.25            # a recognizer that heard under this share of a track's words isn't used on it


def pct(values, q):
    v = sorted(values)
    return v[min(len(v) - 1, int(q * len(v)))] if v else None


def rule_results(rows, rule):
    passed = [r for r in rows if rule(r)]
    close = [r for r in passed if abs(r["error"]) <= CLOSE]
    return {"lines": len(rows), "passed": len(passed), "pass_share": round(len(passed) / max(1, len(rows)), 3),
            "close_share_of_passed": round(len(close) / max(1, len(passed)), 3)}


def track_rows(t, got, recognizer):
    lines = imp.bani_lines(t["bani"])
    allowed = [l for l in lines if any(l["len"][imp.FLAG[x]] for x in t["lengths"])]
    timing = at.load_json(os.path.join(imp.OUT, "%d.json" % t["track"]))
    khalis_start = {}                       # by bani row: a bani can hold the same line twice
    for _line_id, start, _end, flag, row in (r[:5] for r in timing["lines"]):
        if flag == 0:
            khalis_start.setdefault(row, start)
    ours = at.line_starts([l["roman"] for l in allowed], got)
    expected = sum(len(at.line_keys(l["roman"])) for l in allowed)
    deaf = len(got) < MIN_HEARD * expected      # heard almost nothing: every line fails for this recognizer
    rows = []
    for k, (l, o) in enumerate(zip(allowed, ours)):
        if l["i"] not in khalis_start:
            continue
        if o["guessed"] or deaf:
            # A line the tool couldn't place counts as a failure, not a line left out (reader review, Nov 28).
            rows.append({"track": t["track"], "recognizer": recognizer, "line": l["i"], "error": float("inf"),
                         "matched": 0, "words": o["words"], "cost": 1.0, "rival": 0.0, "guessed": True})
            continue
        heard = at.heard_between(got, o["start"], o["end"])
        c = at.cost(heard, l["keys"])
        neighbors = [allowed[j]["keys"] for j in (k - 1, k + 1) if 0 <= j < len(allowed) and allowed[j]["keys"] != l["keys"]]
        rival = min((at.cost(heard, n) for n in neighbors), default=1.0)
        rows.append({"track": t["track"], "recognizer": recognizer, "line": l["i"],
                     "error": round(o["start"] - khalis_start[l["i"]], 2),
                     "matched": o["matched"], "words": o["words"], "cost": c, "rival": rival})
    return rows


def summarize(rows):
    half = lambda r: r["matched"] * 2 >= r["words"]                                     # noqa: E731
    checked = lambda r: half(r) and r["cost"] <= imp.BAR and r["cost"] <= r["rival"]  # noqa: E731
    errs = [abs(r["error"]) for r in rows if r["error"] != float("inf")]
    return {"lines": len(rows), "placed": len(errs), "median_error": pct(errs, 0.5), "p90_error": pct(errs, 0.9), "p95_error": pct(errs, 0.95),
            "within_1s_of_placed": round(sum(1 for e in errs if e <= CLOSE) / max(1, len(errs)), 3),
            "rules": {"half_words_matched": rule_results(rows, half),
                      "half_words_and_content_check": rule_results(rows, checked)}}


def main():
    tracks = [t for t in at.load_json(os.path.join(imp.OUT, "tracks.json")) if t["bani"] in BANIS]
    sources = {"apple": imp.TRANSCRIPTS, "whisper": imp.WHISPER_TRANSCRIPTS}
    report = {"what": "Our tool's line starts against Khalis's on Japji Sahib and Jaap Sahib, per recognizer (spec 4.4).",
              "close_seconds": CLOSE, "recognizers": {}, "tracks": []}
    all_rows = {}
    for name, folder in sources.items():
        rows = []
        for t in tracks:
            got = at.read_transcript(os.path.join(folder, "%d.txt" % t["track"]))
            r = track_rows(t, got, name)
            rows += r
            s = summarize(r)
            report["tracks"].append({"track": t["track"], "bani": t["bani"], "voice": t["voice"], "recognizer": name,
                                     "lines": s["lines"], "median_error": s["median_error"], "within_1s": s["within_1s_of_placed"],
                                     "checked_pass_share": s["rules"]["half_words_and_content_check"]["pass_share"]})
            print("%-7s %d bani %d %-24s %3d lines  median %.2f s  %.0f%% within 1 s  check passes %.0f%%" % (
                name, t["track"], t["bani"], t["voice"], s["lines"], s["median_error"] or 0, 100 * s["within_1s_of_placed"],
                100 * s["rules"]["half_words_and_content_check"]["pass_share"]))
        report["recognizers"][name] = summarize(rows)
        all_rows[name] = rows
    # The rule step 7 uses: Apple's start when its line passes the check, else whisper's when that passes.
    checked = lambda r: r["matched"] * 2 >= r["words"] and r["cost"] <= imp.BAR and r["cost"] <= r["rival"]  # noqa: E731
    by_line = {}
    for name in ("apple", "whisper"):
        for r in all_rows[name]:
            by_line.setdefault((r["track"], r["line"]), {})[name] = r
    combined = []
    for pair in by_line.values():
        pick = next((pair[n] for n in ("apple", "whisper") if n in pair and checked(pair[n])), None)
        combined.append(pick or dict(next(iter(pair.values())), cost=1.0))
    report["recognizers"]["apple_then_whisper"] = summarize(combined)
    with open(os.path.join(imp.OUT, "calibration.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    print(json.dumps(report["recognizers"], indent=1))


if __name__ == "__main__":
    main()
