#!/usr/bin/env python3
"""
Kirtan lines trial (#804): one page to hear the result. Three recordings, each with its shabad's lines. The line
being sung is lit and so is the word, as the app would light them (lines_trial.py's "pieces" with the model the
app has). The sound is inside the page, so it's one file. Not committed: it goes to ~/Downloads.

Usage: data/raw/tools/venv314/bin/python -I scripts/trials/2026-12-31-kirtan-lines/build_page.py
"""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import checks as ck  # noqa: E402
import lines_trial as lt  # noqa: E402

OUT = os.path.expanduser("~/Downloads/AmritBani-kirtan-lines-test.html")
YOUTUBE = os.path.join(lt.ROOT, "data", "raw", "kirtan-youtube")
HALL = "kchMJPK9Axs"
# Button, what to expect, the recording, its shabad, and the second to start at.
PAGES = [("1. A clear kirtan", "He repeats lines and goes back to earlier ones. The light should go back with him.",
          os.path.join(YOUTUBE, "iPmq5zZn4g8.wav"), ("G", 628), 0),
         ("2. Talking first", "He is telling a story when this starts. Nothing should light up until he sings, about 10 seconds in.",
          os.path.join(YOUTUBE, "8xMlYrj0qx8.wav"), ("G", 3085), 40),
         ("3. A noisy hall", "I added echo and people talking to this one. Some lines will stay dark. A lit line should be the right one.",
          None, None, 0)]


def roman_words(text):
    """BaniDB's Roman words, one for each Gurmukhi word, without dandas, numbers and rahaau."""
    text = text.replace("(n)", "n").replace("(N)", "n")
    return [w for w in re.sub(r"[|0-9]", " ", text).split() if w != "rahaau"]


def item(title, note, wav, shabad, start):
    if wav is None:
        wav, shabad = ck.hall_wav("all three", HALL), ("G", ck.truth(HALL)["segments"][0]["shabad_id"])
    lines = ck.shabad_lines(*shabad)
    mname = next(iter(lt.MODELS))
    lp, frame = lt.model_scores(mname, lt.MODELS[mname], wav)
    path = lt.track_pieces(lp, lt.load_vocab(), frame, [(i, g) for i, g, _r, _e in lines])
    shown = []
    for i, g, r, e in lines:
        gw, rw = lt.clean(g), roman_words(r)
        if len(gw) != len(rw):
            sys.exit("line %d: %d Gurmukhi words, %d Roman" % (i, len(gw), len(rw)))
        shown.append({"i": i, "g": gw, "r": rw, "e": re.sub(r"\s*\|\|.*$", "", e)})
    with tempfile.TemporaryDirectory() as tmp:
        m4a = os.path.join(tmp, "a.m4a")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "aac", "-b:a", "48k", "-af", "loudnorm=I=-18",
                        "-ar", "16000", "-movflags", "+faststart", m4a], check=True)
        sound = base64.b64encode(open(m4a, "rb").read()).decode()
    return {"title": title, "note": note, "start": start, "sound": sound, "lines": shown,
            "segs": [[s["start"], s["end"], s["line_idx"]] for s in lt.segments(path, len(lp) * frame)],
            "words": lt.word_starts(path)}


def main():
    with ProcessPoolExecutor(3) as pool:
        items = list(pool.map(item, *zip(*PAGES)))
    page = open(os.path.join(HERE, "page.html"), encoding="utf-8").read()
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(page.replace("/*DATA*/[]", json.dumps(items, ensure_ascii=False).replace("</", "<\\/")))
    print(OUT, "%.1f MB" % (os.path.getsize(OUT) / 1e6))
    for it in items:
        print(it["title"], [(round(s), round(e), i) for s, e, i in it["segs"]][:9])


if __name__ == "__main__":
    main()
