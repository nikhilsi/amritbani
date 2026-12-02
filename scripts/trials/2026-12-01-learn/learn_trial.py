#!/usr/bin/env python3
"""
Learn trial on the Mac (#645, docs/learn-spec.md): how well the kirtan model, run on the phone, can mark each word
of a line a learner recites, before Nikhil's own voice tests it on the iPhone (L7).

Khalis's four reciters of Japji Sahib stand in: Bhai Jarnail Singh (1002) is the voice being learned from, and
each of the other three (2002, 3002, 4002) is a learner reciting the line correctly. For every line all four
recite with a passing timing:

- the reference take (1002's line) marks the words the model can't hear reliably as Not checked, as GitaVani's
  Learn does with its reciter's audio;
- each learner take is scored: every other word should come out Right;
- two planted mistakes per take: a word of the line swapped for a word from another line (a wrong word), and a
  word from another line added to the text (a word the learner skipped). That word should come out Slipped.

Scoring is the timing's own: the line's spoken Roman words to sound keys, the heard words to sound keys
(audio_tools.key_of), aligned with audio_tools.align_words; a word is Right when its cost is at most the bar.

Writes, committed: scripts/trials/2026-12-01-learn/learn_trial.json (numbers only), learn_trial-strict.json with
--strict. With --fixture, writes the app's test answers instead: ios/AmritBaniTests/Fixtures/learn-scoring.json, the
strict alignment's word costs for 40 takes (the words, the heard keys, the costs), for LearnScorerTests.
Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-learn/learn_trial.py [--strict | --fixture]
"""
import json
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "2026-12-01-kirtan"))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import word_timings as wt  # noqa: E402
import kirtan_model as km  # noqa: E402

import onnxruntime as ort  # noqa: E402

REFERENCE, LEARNERS, BANI = 1002, (2002, 3002, 4002), 2
BARS = (0.35, 0.40, 0.45, 0.55)
OUT = os.path.join(HERE, "learn_trial.json")


def load(track):
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "a.wav")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(imp.KHALIS, "%d.m4a" % track), "-ac", "1", "-ar", "16000", wav],
                       check=True)
        return km.read_wav(wav)


def lit_rows(track):
    """Khalis's own timing for the recording: row -> (start, end) for lines that pass."""
    timing = at.load_json(os.path.join(imp.OUT, "%d.json" % track))
    return {int(r[4]): (r[1], r[2]) for r in timing["lines"] if r[3] == 0}


def heard(session, vocab, samples, span):
    a, b = int(span[0] * 16000), int(span[1] * 16000)
    words = km.transcribe(session, vocab, samples[a:b])
    return [(k, s, e, w) for w, s, e in words for k in [at.key_of(w)] if k]


def align_strict(exp, got):
    """audio_tools.align_words without its two-words-to-one-heard move: for timing, two words run together
    are one place, but a learner who skipped a word mustn't have it merged into its neighbor."""
    n, m = len(exp), len(got)
    INF = float("inf")
    D = {(0, 0): (0.0, None)}
    get = lambda i, j: D.get((i, j), (INF, None))[0]          # noqa: E731
    for i in range(n + 1):
        for j in range(m + 1):
            if i == 0 and j == 0:
                continue
            best, how = INF, None
            if i > 0 and j > 0:
                c = get(i - 1, j - 1) + at.cost(exp[i - 1][1], got[j - 1][0])
                if c < best: best, how = c, (1, 1)
            if i > 0 and j > 1:
                c = get(i - 1, j - 2) + at.cost(exp[i - 1][1], got[j - 2][0] + got[j - 1][0]) + 0.1
                if c < best: best, how = c, (1, 2)
            if i > 0:
                c = get(i - 1, j) + 0.9
                if c < best: best, how = c, (1, 0)
            if j > 0:
                c = get(i, j - 1) + 0.7
                if c < best: best, how = c, (0, 1)
            D[(i, j)] = (best, how)
    i, j, match = n, m, {}
    while i > 0 or j > 0:
        di, dj = D[(i, j)][1]
        if di and dj:
            match[i - 1] = at.cost(exp[i - 1][1], "".join(got[k][0] for k in range(j - dj, j)))
        i, j = i - di, j - dj
    return match


STRICT = False


def costs(words, got):
    """Each expected word's cost against the heard words (1 when unmatched)."""
    exp = [(0, at.sound_key(w)) for w in words]
    if not got:
        return [1.0] * len(words)
    if STRICT:
        match = align_strict(exp, got)
        return [match.get(k, 1.0) for k in range(len(words))]
    match = at.align_words(exp, got)
    return [match[k][2] if k in match else 1.0 for k in range(len(words))]


def fixture(session, vocab, audio, rows, lines, common):
    """The strict alignment's costs on 40 takes, with a planted skipped word in every fourth, for the Swift port."""
    rng = random.Random(2)
    cases = []
    for r in common[:40]:
        words = wt.spoken_roman(lines[r]["roman"])
        got = heard(session, vocab, audio[2002], rows[2002][r])
        if len(cases) % 4 == 3:
            words = words[:1] + ["vaahiguroo"] + words[1:]
        exp = [(0, at.sound_key(w)) for w in words]
        match = align_strict(exp, got) if got else {}
        cases.append({"words": words, "heard": [g[0] for g in got], "costs": [match.get(k) for k in range(len(words))],
                      "planted": len(cases) % 4 == 3, "ref": list(rows[REFERENCE][r]), "take": list(rows[2002][r])})
    path = os.path.join(at.ROOT, "ios", "AmritBaniTests", "Fixtures", "learn-scoring.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump({"note": "Generated by scripts/trials/2026-12-01-learn/learn_trial.py --fixture.", "cases": cases}, fh)
        fh.write("\n")
    print("wrote %d cases" % len(cases))


def main():
    global STRICT
    STRICT = "--strict" in sys.argv
    session = ort.InferenceSession(km.check("model.int8.onnx"), providers=["CPUExecutionProvider"])
    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    lines = {l["i"]: l for l in imp.bani_lines(BANI)}
    audio = {t: load(t) for t in (REFERENCE,) + LEARNERS}
    rows = {t: lit_rows(t) for t in audio}
    common = sorted(set.intersection(*(set(r) for r in rows.values())))
    if "--fixture" in sys.argv:
        return fixture(session, vocab, audio, rows, lines, common)
    pool = [w for r in common for w in wt.spoken_roman(lines[r]["roman"])]
    rng = random.Random(1)
    takes = []
    for r in common:
        words = wt.spoken_roman(lines[r]["roman"])
        if len(words) < 2:
            continue
        ref = costs(words, heard(session, vocab, audio[REFERENCE], rows[REFERENCE][r]))
        for t in LEARNERS:
            got = heard(session, vocab, audio[t], rows[t][r])
            right = costs(words, got)
            # A wrong word: one word swapped for a word from another line with a different key.
            k = rng.randrange(len(words))
            other = rng.choice([w for w in pool if at.sound_key(w) != at.sound_key(words[k])])
            wrong = costs(words[:k] + [other] + words[k + 1:], got)[k]
            # A skipped word: a word from another line added to the text at a random place.
            j = rng.randrange(len(words) + 1)
            extra = rng.choice([w for w in pool if at.sound_key(w) not in {at.sound_key(x) for x in words}])
            skipped = costs(words[:j] + [extra] + words[j:], got)[j]
            takes.append({"row": r, "learner": t, "ref": ref, "right": right, "wrong": wrong, "skipped": skipped,
                          "wrong_at": k})
        print("row %d done" % r, flush=True) if r % 50 == 0 else None
    report = {"note": "Khalis reciters as learners (see the docstring). Costs are the timing's own word cost, 0 to 1.",
              "lines": len({t["row"] for t in takes}), "takes": len(takes), "bars": {}}
    for bar in BARS:
        checked = right = 0
        not_checked = 0
        wrong_caught = wrong_n = skip_caught = skip_n = 0
        for t in takes:
            for c_ref, c in zip(t["ref"], t["right"]):
                if c_ref > bar:
                    not_checked += 1
                    continue
                checked += 1
                right += c <= bar
            # A planted word is judged only where the line's other words were heard (the take counts).
            if t["ref"][t["wrong_at"]] <= bar:
                wrong_n += 1
                wrong_caught += t["wrong"] > bar
            skip_n += 1
            skip_caught += t["skipped"] > bar
        report["bars"][str(bar)] = {
            "words_checked": checked, "not_checked": not_checked,
            "not_checked_share": round(not_checked / max(1, checked + not_checked), 3),
            "right_on_correct_takes": round(right / max(1, checked), 3),
            "wrong_word_caught": round(wrong_caught / max(1, wrong_n), 3),
            "skipped_word_caught": round(skip_caught / max(1, skip_n), 3)}
        print("bar %.2f: %s" % (bar, report["bars"][str(bar)]), flush=True)
    report["alignment"] = "strict (no two-words-to-one move)" if STRICT else "audio_tools.align_words"
    out = OUT.replace(".json", "-strict.json") if STRICT else OUT
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
