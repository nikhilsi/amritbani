#!/usr/bin/env python3
"""
Test answers for the apps' ports of scripts/kirtan_timing.py (#804). Tati Vao Na Lagai (data/raw/kirtan-youtube),
cut to cover what matters: 20 seconds of talk, singing with repeats, 26 seconds of talk (so the line goes dark),
singing again. The model's scores are kept only for the shabad's own pieces, the blank and each frame's best, in
steps of 1/256, so both ports read exactly the numbers the Python read. Also the letter pieces of lines from all
over both books, to check the words are cut the same way.

Writes, committed: ios/AmritBaniTests/Fixtures/kirtan-timing.json
Usage: data/raw/tools/venv314/bin/python -I scripts/trials/2026-12-31-kirtan-lines/fixture.py
"""
import base64
import glob
import json
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "..")]
import checks as ck  # noqa: E402
import kirtan_timing as kt  # noqa: E402
import lines_trial as lt  # noqa: E402

OUT = os.path.join(lt.ROOT, "ios", "AmritBaniTests", "Fixtures", "kirtan-timing.json")
KIRTAN = "8xMlYrj0qx8"
CUTS = [(0, 20), (48, 98), (0, 26), (98, 128)]          # seconds


def main():
    vocab = lt.load_vocab()
    index = {p: i for i, p in enumerate(vocab)}
    mname = next(iter(lt.MODELS))
    lp, frame = lt.model_scores(mname, lt.MODELS[mname], os.path.join(lt.ROOT, "data", "raw", "kirtan-youtube", KIRTAN + ".wav"))
    assert frame == kt.FRAME
    lp = np.concatenate([lp[int(a / frame):int(b / frame)] for a, b in CUTS])
    lines = [g for _i, g, _r, _e in ck.shabad_lines(*ck.YOUTUBE[KIRTAN][1:])]
    used = sorted({p for g in lines for w in kt.spoken(g) for p in kt.pieces(w, index)} | {256})
    q = np.clip(np.round(lp * 256), -32000, 0).astype(np.int16)
    top = q.argmax(axis=1)
    full = np.full(q.shape, -32000, dtype=np.int16)
    full[:, used] = q[:, used]
    full[np.arange(len(q)), top] = q.max(axis=1)
    duration = round(len(q) * frame, 2)
    want = kt.time_shabad((full.astype(float) / 256).tolist(), lines, vocab, duration)
    # Lines from all over both books, without the ones in the shabad above.
    rng, sample = random.Random(804), []
    for book in "GD":
        for f in rng.sample(sorted(glob.glob(os.path.join(lt.ROOT, "data", "app", "pages", book, "*.json"))), 30):
            sample.append(rng.choice(json.load(open(f, encoding="utf-8"))["lines"])["g"])
    sample += [w for w in ("ਸ਼ਾਹ ਜ਼ੋਰ ਖ਼ੁਦਾਇ ਫ਼ਕੀਰ ਗ਼ਰੀਬ",)]                # the dotted letters
    data = {"note": "scripts/trials/2026-12-31-kirtan-lines/fixture.py", "vocab": vocab, "lines": lines, "duration": duration,
            "frames": len(q), "used": used, "top": top.tolist(), "topScore": q.max(axis=1).tolist(),
            "scores": base64.b64encode(q[:, used].tobytes()).decode(), "rows": want,
            "words": [{"g": g, "pieces": [kt.pieces(w, index) for w in kt.spoken(g)]} for g in sample]}
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
        fh.write("\n")
    print("%d KB, %d frames, %d rows" % (os.path.getsize(OUT) // 1000, len(q), len(want)))
    for r in want:
        print("  ", r)


if __name__ == "__main__":
    main()
