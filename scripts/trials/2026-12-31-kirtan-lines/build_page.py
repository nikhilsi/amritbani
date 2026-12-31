#!/usr/bin/env python3
"""
Kirtan lines trial (#804): one page to hear the result. Seven recordings, each with its shabad's lines, the line
being sung lit as the app would light it (lines_trial.py's "pieces", the model the app has, checks.py's rules
for going dark). The sound is inside the page, so it's one file. Not committed: it goes to ~/Downloads.

Usage: data/raw/tools/venv314/bin/python -I scripts/trials/2026-12-31-kirtan-lines/build_page.py
"""
import base64
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import checks as ck  # noqa: E402
import lines_trial as lt  # noqa: E402

OUT = os.path.expanduser("~/Downloads/AmritBani-kirtan-lines-test.html")
HALLS = [("Noisy hall 1", "kchMJPK9Axs"), ("Noisy hall 2", "zOtIpxMT9hU")]     # one that goes well, and the hardest
SINGERS = {"8xMlYrj0qx8": "Bhai Harjinder Singh", "hGejVZooL5c": "Bhai Rai Singh Ji", "wzNXsdqoj1A": "Bhai Jaswinder Singh Ji",
           "iPmq5zZn4g8": "Bhai Sarabjit Singh Ji", "rs4UwmifaU8": "Bhai Harjinder Singh Ji, live with an orchestra"}
ORDER = ["iPmq5zZn4g8", "hGejVZooL5c", "8xMlYrj0qx8", "wzNXsdqoj1A", "rs4UwmifaU8"]


def item(title, note, wav, lines):
    mname, vocab = next(iter(lt.MODELS)), lt.load_vocab()
    lp, frame = lt.model_scores(mname, lt.MODELS[mname], wav)
    path = lt.track_pieces(lp, vocab, frame, [(i, g) for i, g, _r, _e in lines])
    segs = lt.segments(path, len(lp) * frame)
    with tempfile.TemporaryDirectory() as tmp:
        m4a = os.path.join(tmp, "a.m4a")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "aac", "-b:a", "48k", "-af", "loudnorm=I=-18",
                        "-ar", "16000", "-movflags", "+faststart", m4a], check=True)
        sound = base64.b64encode(open(m4a, "rb").read()).decode()
    return {"title": title, "note": note, "sound": sound,
            "lines": [{"i": i, "g": g, "r": r.replace("(n)", "n").replace("(N)", "n"), "e": e} for i, g, r, e in lines],
            "segs": [[s["start"], s["end"], s["line_idx"]] for s in segs]}


def noisy(title, k):
    gt = ck.truth(k)
    lines = ck.shabad_lines("G", gt["segments"][0]["shabad_id"])
    if {i for i, *_ in lines} != {l["line_idx"] for l in gt["lines"]} - {0}:
        sys.exit("the benchmark counts this shabad's lines another way")
    return item(title, "Echo, people chatting and hiss, added by computer", ck.hall_wav("all three", k), lines)


def youtube(k):
    title, book, shabad = ck.YOUTUBE[k]
    return item(title, SINGERS[k], os.path.join(lt.ROOT, "data", "raw", "kirtan-youtube", k + ".wav"),
                ck.shabad_lines(book, shabad))


def main():
    with ProcessPoolExecutor(7) as pool:
        jobs = [pool.submit(youtube, k) for k in ORDER] + [pool.submit(noisy, *h) for h in HALLS]
        items = [j.result() for j in jobs]
    page = open(os.path.join(HERE, "page.html"), encoding="utf-8").read()
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(page.replace("/*DATA*/[]", json.dumps(items, ensure_ascii=False).replace("</", "<\\/")))
    print(OUT, "%.1f MB" % (os.path.getsize(OUT) / 1e6))


if __name__ == "__main__":
    main()
