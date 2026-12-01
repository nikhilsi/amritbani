#!/usr/bin/env python3
"""
Kirtan trial, part 5 (#689, Dec 1, 2026): the kirtan model and the search (search.py) on the public kirtan
benchmark, listening the way the app would.

The benchmark: "Live Gurbani Captioning benchmark v1" (github.com/karanbirsingh/live-gurbani-captioning-
benchmark-v1, code MIT, annotations CC BY 4.0, pinned at 5cfa23d). Four kirtan recordings with every line
marked by hand, each also started 33% and 66% of the way in: 12 cases. Kirtan Saathi reports 88.9% on it
and the paper's reference system 57.9%, as frame accuracy with line tracking. This trial asks a simpler
question, the one the Listen button answers: is the right shabad first, or in the top three, and how soon?

Every STEP seconds after listening starts (from MIN_HEARD on), the most recent WINDOW seconds go through the
kirtan model (kirtan_model.py) and the search. Not committed: the audio, in data/raw/kirtan-bench/audio.

Writes, committed: scripts/trials/2026-12-01-kirtan/bench.json (numbers only).

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/bench.py [--coreml]
       --coreml runs the 8-bit Core ML copy of the model (coreml_convert.py) instead of onnxruntime and
       writes bench-coreml.json.
"""
import glob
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

import json as _json  # noqa: E402
import onnxruntime as ort  # noqa: E402

BENCH = os.path.join(tr.ROOT, "data", "raw", "kirtan-bench")
OUT = os.path.join(HERE, "bench.json")
STEP, WINDOW, MIN_HEARD = 5.0, 30.0, 10.0


def heard_keys(words):
    return [k for k in (at.key_of(w) for w, _s, _e in words) if k]


def coreml_transcriber(vocab, package="kirtan-int8-fp32.mlpackage"):
    """A Core ML copy of the model, as a function from samples to words, decoded as kirtan_model does. By
    default the one the app downloads: 8-bit weights, 32-bit math (coreml_convert.py --fp32)."""
    import coremltools as ct
    import numpy as np
    model = ct.models.MLModel(os.path.join(km.MODEL_DIR, package))
    samples_max = 30 * 16000

    def run(samples):
        x = np.zeros(samples_max, dtype=np.float32)
        n = min(len(samples), samples_max)
        x[:n] = samples[:n]
        out = model.predict({"audio": x[None, :], "audio_len": np.array([n], dtype=np.int32)})
        lp = out["log_probs"][0]
        frames = int(np.array(out["out_len"]).reshape(-1)[0])
        frame_sec = (n / 16000) / frames if frames else 0.04
        blank = lp.shape[1] - 1
        best = lp[:frames].argmax(axis=1)
        words, cur, start, prev = [], "", None, -1
        for t, v in enumerate(best):
            if v != prev and v != blank:
                piece = vocab[v]
                if piece.startswith("\u2581"):
                    if cur:
                        words.append((cur, start, t * frame_sec))
                    cur, start = piece[1:], t * frame_sec
                else:
                    if start is None:
                        start = t * frame_sec
                    cur += piece
            prev = v
        if cur:
            words.append((cur, start, frames * frame_sec))
        return [w for w in words if w[0]]
    return run


def main():
    coreml = "--coreml" in sys.argv[1:]
    vocab = _json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    if coreml:
        transcribe = coreml_transcriber(vocab)
    else:
        session = ort.InferenceSession(km.check("model.int8.onnx"), providers=["CPUExecutionProvider"])
        transcribe = lambda samples: km.transcribe(session, vocab, samples)  # noqa: E731
    lines = tr.book_lines()
    search = sr.Search(lines)
    report = {"note": "Listening as the app would: every %ds, the last %ds of audio (at least %ds heard). first: the "
                      "right shabad first; top3: in the top three; first_right_after: seconds of listening until "
                      "it first came first; settled_after: until it came first and stayed first for the rest."
                      % (STEP, WINDOW, MIN_HEARD), "cases": []}
    for gt_path in sorted(glob.glob(os.path.join(BENCH, "bench", "test", "*.json"))):
        gt = json.load(open(gt_path))
        right = ("G", gt["segments"][0]["shabad_id"])
        audio = km.read_wav(os.path.join(BENCH, "audio", gt["video_id"] + "_16k.wav"))
        start = gt["uem"]["start"]
        end = min(gt["uem"]["end"], len(audio) / 16000)
        steps = []
        t = start + MIN_HEARD
        while t <= end:
            a = max(start, t - WINDOW)
            words = transcribe(audio[int(a * 16000):int(t * 16000)])
            ranked = search.find(heard_keys(words))
            names = [s for _, s in ranked]
            margin = ranked[0][0] - ranked[1][0] if len(ranked) > 1 else 0.0
            steps.append({"heard_for": round(t - start, 1), "first": bool(names) and names[0] == right,
                          "top3": right in names, "margin": round(margin, 3),
                          "top": list(names[0]) if names else None})
            t += STEP
        first = next((s["heard_for"] for s in steps if s["first"]), None)
        settled = None
        for k in range(len(steps)):
            if all(s["first"] for s in steps[k:]):
                settled = steps[k]["heard_for"]
                break
        case = {"case": os.path.basename(gt_path)[:-5], "shabad": right[1], "steps": len(steps),
                "first": sum(s["first"] for s in steps), "top3": sum(s["top3"] for s in steps),
                "first_right_after": first, "settled_after": settled, "timeline": steps}
        report["cases"].append(case)
        print("%-22s shabad %5d: first %3d of %3d, top three %3d; first right after %s s, settled after %s s" % (
            case["case"], right[1], case["first"], case["steps"], case["top3"], first, settled), flush=True)
    allsteps = [s for c in report["cases"] for s in c["timeline"]]
    wrong = [s["margin"] for s in allsteps if not s["first"]]
    safe = max(wrong, default=0.0)
    report["total"] = {"steps": len(allsteps), "first": sum(s["first"] for s in allsteps),
                       "top3": sum(s["top3"] for s in allsteps),
                       "highest_margin_on_a_wrong_first": safe,
                       "right_and_above_it": sum(1 for s in allsteps if s["first"] and s["margin"] > safe)}
    tt = report["total"]
    print("total: first %d of %d (%.0f%%), top three %d (%.0f%%); highest margin on a wrong first %.3f, right above it %d"
          % (tt["first"], tt["steps"], 100 * tt["first"] / tt["steps"], tt["top3"], 100 * tt["top3"] / tt["steps"],
             safe, tt["right_and_above_it"]))
    with open(OUT.replace(".json", "-coreml.json") if coreml else OUT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
