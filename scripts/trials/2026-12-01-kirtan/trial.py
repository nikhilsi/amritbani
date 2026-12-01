#!/usr/bin/env python3
"""
Kirtan recognition trial (#674, Dec 1, 2026): can Apple's on-device recognizer, the one the phone has,
hear enough of a sung shabad to find it in the book?

Recordings: data/raw/kirtan-trial/manifest.tsv (not committed), seven kirtan tracks from archive.org,
each titled with its shabad's opening words, by seven different raagi jathas.

For each recording:
- The answer: the shabad whose lines best match the title's words, printed so a person can confirm it.
- Clips of 10, 20 and 30 seconds at up to 10 places spread through the recording (after the first 20
  seconds, which are often an instrumental opening). Each clip is cut out and transcribed alone, the way
  the phone would hear it: with Apple's recognizer (hi-IN, as in the timing pipeline and GitaVani's
  Learn), and with whisper.cpp for comparison.
- The search: what was heard, as sound keys (audio_tools.sound_key, the pipeline's spelling-blind form),
  without whisper's filler words, against every line of both books. Letter triples scored by how rare
  they are (idf) pick the 300 best lines; each is then scored by the share of its words heard in order.
  A shabad scores the sum of its two best lines, since a clip of kirtan holds a line or two, often
  repeated. (The first run, Dec 1, scored on letter triples alone: 1 to 3% found with Apple's recognizer,
  10% with whisper's.)
- A clip counts as found when the top shabad is the answer. The margin is how far the top score is
  above the second shabad's, as a share of the top: the app can use it to say "not sure" instead of
  opening the wrong shabad.

Writes, committed: scripts/trials/2026-12-01-kirtan/results.json (numbers and line IDs only).

Usage:
    python3 -I scripts/trials/2026-12-01-kirtan/trial.py           # transcribe what's missing, then score
    python3 -I scripts/trials/2026-12-01-kirtan/trial.py --apple   # Apple's recognizer only
"""
import collections
import json
import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
import audio_tools as at  # noqa: E402

ROOT = at.ROOT
RAW = os.path.join(ROOT, "data", "raw", "kirtan-trial")
CLIPS = os.path.join(RAW, "clips")
APP = os.path.join(ROOT, "data", "app")
OUT = os.path.join(HERE, "results.json")
LENGTHS = (10, 20, 30)
# Answers checked by hand where the title search picked the wrong line: "Birha Birha" is Sheikh Farid's
# salok on ang 1379. "Sajanra Mera Sajanra" wasn't found under any spelling tried, so it isn't scored.
ANSWERS = {"jamendo-390059": 58618, "jamendo-370597": None}
PLACES = 10
SKIP_START = 20


def book_lines():
    """Every line of both books: ID, shabad, page, source and sound key."""
    out = []
    for source, pages in (("G", 1430), ("D", 1428)):
        for n in range(1, pages + 1):
            for l in at.load_json(os.path.join(APP, "pages", source, "%04d.json" % n))["lines"]:
                key = "".join(at.line_keys(l["r"]))
                if key:
                    out.append({"id": l["id"], "s": (source, l.get("s")), "page": n, "key": key, "g": l["g"], "r": l["r"]})
    return out


def triples(key):
    return {key[i:i + 3] for i in range(len(key) - 2)}


class Index:
    """Letter triples of every line's sound key, each weighted by how rare it is across lines."""

    def __init__(self, lines):
        self.lines = lines
        self.post = collections.defaultdict(list)
        for i, l in enumerate(lines):
            for t in triples(l["key"]):
                self.post[t].append(i)
        n = len(lines)
        self.idf = {t: math.log(n / len(p)) for t, p in self.post.items()}

    def search(self, heard_key, top=3):
        """Shabads by score, best first: [(score, shabad, best line index)]."""
        score = collections.defaultdict(float)
        for t in triples(heard_key):
            w = self.idf.get(t)
            if w is None:
                continue
            for i in self.post[t]:
                score[i] += w
        by_shabad = collections.defaultdict(list)
        for i, s in score.items():
            by_shabad[self.lines[i]["s"]].append((s, i))
        ranked = []
        for shabad, hits in by_shabad.items():
            hits.sort(reverse=True)
            ranked.append((sum(s for s, _ in hits[:2]), shabad, hits[0][1]))
        ranked.sort(reverse=True)
        return ranked[:top]


# Words whisper writes over music and silence that no singer sang: "कर दो" closes most of its segments, and
# "subscribe" comes from video captions it learned from.
FILLER = ({"कर", "दो"}, {"सब्सक्राइब", "सबस्क्राइब", "subscribe"})


def heard_words(path):
    """What was heard, as sound keys, without whisper's filler and with a sung word held over and over
    kept at most twice in a row."""
    got = at.read_transcript(path)
    raw = [w.strip(",.।") for _k, _s, _e, w in got]
    keep = []
    for i, (k, _s, _e, w) in enumerate(got):
        r = raw[i]
        if r in FILLER[1] or r.lower() in FILLER[1]:
            continue
        pair = {r, raw[i + 1]} if i + 1 < len(raw) else set()
        prev = {raw[i - 1], r} if i > 0 else set()
        if r in FILLER[0] and (pair == FILLER[0] or prev == FILLER[0]):
            continue
        if len(keep) >= 2 and keep[-1] == k and keep[-2] == k:
            continue
        keep.append(k)
    return keep


def heard_key(path):
    return "".join(heard_words(path))


_cost_cache = {}


def word_cost(a, b):
    c = _cost_cache.get((a, b))
    if c is None:
        c = _cost_cache[(a, b)] = at.cost(a, b)
    return c


def in_order(line_words, heard):
    """How many of a line's words were heard in order: the longest common run, a word counting as heard at
    the pipeline's word bar (audio_tools.GOOD_WORD)."""
    n, m = len(line_words), len(heard)
    prev = [0] * (m + 1)
    for i in range(1, n + 1):
        cur = [0] * (m + 1)
        for j in range(1, m + 1):
            if word_cost(line_words[i - 1], heard[j - 1]) <= at.GOOD_WORD:
                cur[j] = prev[j - 1] + 1
            else:
                cur[j] = max(prev[j], cur[j - 1])
        prev = cur
    return prev[m]


def rerank(index, heard, top_lines=300, top=3):
    """The letter-triple search narrows the book to its best lines; each is then scored by the share of
    its words heard in order, lines of under four words counting for less. A shabad scores its two best
    lines."""
    key = "".join(heard)
    score = collections.defaultdict(float)
    for t in triples(key):
        w = index.idf.get(t)
        if w is None:
            continue
        for i in index.post[t]:
            score[i] += w
    best = sorted(score, key=score.get, reverse=True)[:top_lines]
    by_shabad = collections.defaultdict(list)
    for i in best:
        words = at.line_keys(index.lines[i]["r"])
        if not words:
            continue
        v = in_order(words, heard) / len(words) * min(1.0, len(words) / 4)
        by_shabad[index.lines[i]["s"]].append((v, i))
    ranked = []
    for shabad, hits in by_shabad.items():
        hits.sort(reverse=True)
        ranked.append((sum(v for v, _ in hits[:2]), shabad, hits[0][1]))
    ranked.sort(reverse=True)
    return ranked[:top]


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True, check=True)
    return float(r.stdout.strip())


def clip(src, start, length, out):
    if not os.path.exists(out):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(length), "-i", src,
                        "-ac", "1", "-ar", "16000", out], check=True)
    return out


def main():
    args = sys.argv[1:]
    apple_only = "--apple" in args
    lengths = (30,) if "--30" in args else LENGTHS
    recognizers = [("apple", at.transcribe)] + ([] if apple_only else [("whisper", at.transcribe_whisper)])
    lines = book_lines()
    index = Index(lines)
    os.makedirs(CLIPS, exist_ok=True)
    tracks = [row.rstrip("\n").split("\t") for row in open(os.path.join(RAW, "manifest.tsv"), encoding="utf-8")]
    report = {"note": "Kirtan recognition trial (#674). found: the top shabad is the title's shabad. "
                      "margin: (top score - second shabad's score) / top score.",
              "tracks": [], "summary": {}}
    rows = []
    for ident, _name, _size, _md5, title in tracks:
        src = os.path.join(RAW, ident + ".mp3")
        # The answer: the title's words, searched the same way.
        title_words = title.split(" - ")[1].replace("(Classical Kirtan) ", "").replace("(Must Listen) ", "")
        answer = index.search("".join(at.sound_key(w) for w in title_words.lower().split()), top=3)
        best = answer[0]
        if ident in ANSWERS:
            if ANSWERS[ident] is None:
                print("%s  title %r: answer not known, not scored" % (ident, title_words))
                continue
            i = next(k for k, l in enumerate(lines) if l["id"] == ANSWERS[ident])
            best = (0.0, lines[i]["s"], i)
        line = lines[best[2]]
        print("%s  title %r -> %s ang/page %d line %d: %s" % (ident, title_words, best[1][0], line["page"], line["id"], line["r"]))
        dur = duration(src)
        span = max(1.0, dur - SKIP_START - max(LENGTHS))
        starts = [round(SKIP_START + span * k / (PLACES - 1)) for k in range(PLACES)]
        track = {"id": ident, "title": title_words, "answer_shabad": list(best[1]), "answer_line": line["id"],
                 "seconds": round(dur), "clips": []}
        for start in starts:
            for length in lengths:
                wav = clip(src, start, length, os.path.join(CLIPS, "%s-%d-%d.wav" % (ident, start, length)))
                for name, fn in recognizers:
                    txt = fn(wav, os.path.join(CLIPS, "%s-%d-%d.%s.txt" % (ident, start, length, name)))
                    heard = heard_words(txt)
                    key = "".join(heard)
                    ranked = rerank(index, heard) if len(key) >= 3 else []
                    found = bool(ranked) and ranked[0][1] == best[1]
                    margin = (ranked[0][0] - ranked[1][0]) / ranked[0][0] if len(ranked) > 1 and ranked[0][0] else (1.0 if ranked else 0.0)
                    row = {"start": start, "length": length, "recognizer": name, "heard_letters": len(key),
                           "found": found, "margin": round(margin, 3),
                           "top_line": lines[ranked[0][2]]["id"] if ranked else None}
                    track["clips"].append(row)
                    rows.append(row)
        report["tracks"].append(track)
    for name, _ in recognizers:
        for length in lengths:
            sel = [r for r in rows if r["recognizer"] == name and r["length"] == length]
            found = [r for r in sel if r["found"]]
            wrong = [r for r in sel if not r["found"]]
            # The margin above which every answer was right, and how many clips clear it.
            safe = max((r["margin"] for r in wrong), default=0.0)
            sure = [r for r in sel if r["margin"] > safe]
            report["summary"]["%s %ds" % (name, length)] = {
                "clips": len(sel), "found": len(found), "share": round(len(found) / max(1, len(sel)), 3),
                "highest_margin_on_a_wrong_answer": safe, "clips_above_it": len(sure),
                "median_margin_found": round(sorted(r["margin"] for r in found)[len(found) // 2], 3) if found else None}
    for k, v in report["summary"].items():
        print("%-12s found %3d of %3d (%.0f%%); highest margin on a wrong answer %.2f; %d clips above it"
              % (k, v["found"], v["clips"], 100 * v["share"], v["highest_margin_on_a_wrong_answer"], v["clips_above_it"]))
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
