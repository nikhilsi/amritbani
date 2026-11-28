#!/usr/bin/env python3
"""Trial check, modeled on build_line_timings.py --verify.

Usage: python3 -I verify.py <timings.json> <audio.wav> <locale> <transcribe binary> <cut dir> <report.json>

Every line is cut out by its timing and transcribed alone. A line passes when its transcript
matches its own text at least MIN_SCORE and no worse than either neighbour's text.
"""
import array
import json
import os
import re
import subprocess
import sys
import wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import align  # noqa: E402  (key_of, roman_words)
sys.path.insert(0, os.environ.get("GITAVANI_SCRIPTS", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..", "gitavani", "scripts")))
import build_chant_data as chant  # noqa: E402

RATE = 16000
MIN_SCORE = 0.6
BATCH = 60


def line_key(roman):
    return "".join(chant.sound_key(w) for w in align.roman_words(roman))


def heard_key(text):
    return "".join(align.key_of(w) for w in text.split())


def score(exp, got):
    if not exp:
        return 1.0
    c, _ = chant.align(exp, got)
    return max(0.0, 1 - c / len(exp))


def main():
    tpath, wav, loc, binary, cut_dir, report = sys.argv[1:7]
    lines = json.load(open(tpath, encoding="utf-8"))
    with wave.open(wav) as w:
        samples = array.array("h", w.readframes(w.getnframes()))
    os.makedirs(cut_dir, exist_ok=True)
    paths = []
    for i, ln in enumerate(lines):
        p = os.path.join(cut_dir, "L%03d.wav" % (i + 1))
        with wave.open(p, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(samples[int(ln["start"] * RATE):int(ln["end"] * RATE)].tobytes())
        paths.append(p)

    heard = {}
    todo = [p for p in paths if os.path.getsize(p) > RATE // 5 * 2 + 44]
    for p in paths:
        if p not in todo:
            heard[os.path.basename(p)[:-4]] = ""
    stalls = {}
    while todo:
        batch = todo[:BATCH]
        try:
            out = subprocess.run([binary, loc] + batch, capture_output=True, text=True,
                                 timeout=60 + 4 * len(batch)).stdout
        except subprocess.TimeoutExpired as e:
            out = e.stdout.decode() if isinstance(e.stdout, bytes) else (e.stdout or "")
        done = {}
        for row in out.splitlines():
            m = re.match(r"\S+ (L\d+)\.wav: (.*)", row)
            if m:
                done[m.group(1)] = m.group(2)
        rest = []
        for p in batch:
            name = os.path.basename(p)[:-4]
            if name in done:
                heard[name] = done[name]
            else:
                rest.append(p)
        if rest:
            stalls[rest[0]] = stalls.get(rest[0], 0) + 1
            if stalls[rest[0]] >= 2:
                heard[os.path.basename(rest[0])[:-4]] = ""
                rest = rest[1:]
        todo = rest + todo[BATCH:]

    keys = [line_key(ln["roman"]) for ln in lines]
    results, passed = [], 0
    for i, ln in enumerate(lines):
        text = heard.get("L%03d" % (i + 1), "")
        hk = heard_key(text)
        own = score(keys[i], hk)
        nb = [score(keys[j], hk) for j in (i - 1, i + 1) if 0 <= j < len(lines)]
        ok = own >= MIN_SCORE and all(o <= own for o in nb)
        passed += ok
        results.append({"line": i + 1, "id": ln["id"], "start": ln["start"], "end": ln["end"],
                        "own": round(own, 2), "neighbours": [round(o, 2) for o in nb], "pass": ok,
                        "roman": ln["roman"], "heard": text})
    print("%s: lines checked %d, passed %d (%.0f%%)" % (loc, len(lines), passed, 100 * passed / len(lines)))
    best_nb = sum(1 for r in results if all(o <= r["own"] for o in r["neighbours"]))
    print("%s: lines matching their own text better than both neighbours: %d" % (loc, best_nb))
    json.dump(results, open(report, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
