#!/usr/bin/env python3
"""
Android trial (#675, Dec 28, 2026): the LiteRT copy of the kirtan model (convert.py) on the same public
benchmark, listening the same way, as scripts/trials/2026-12-01-kirtan/bench.py. One part of the 12 cases
per run, so several can run at once.

Usage: <env>/bin/python -I scripts/trials/2026-12-28-android-model/bench.py <kirtan-int8.tflite> <part> <parts> <out.json>
"""
import glob
import json
import os
import sys

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
sys.path[:0] = [os.path.join(ROOT, "scripts"), os.path.join(ROOT, "scripts", "trials", "2026-12-01-kirtan")]
import bench as b  # noqa: E402
import kirtan_model as km  # noqa: E402
import search as sr  # noqa: E402
import trial as tr  # noqa: E402
from ai_edge_litert.interpreter import Interpreter  # noqa: E402

SAMPLES = 480000


class Session:
    """The LiteRT model behind the two calls kirtan_model.transcribe makes on an onnxruntime session."""
    def __init__(self, path):
        self.model = Interpreter(path, num_threads=2)
        self.model.allocate_tensors()
        self.inputs = {d["dtype"]: d["index"] for d in self.model.get_input_details()}
        outs = self.model.get_output_details()
        self.scores = next(d["index"] for d in outs if len(d["shape"]) == 3)
        self.length = next(d["index"] for d in outs if len(d["shape"]) == 1)

    def run(self, _names, feeds):
        audio = feeds["audio"][0]
        n = min(len(audio), SAMPLES)
        x = np.zeros(SAMPLES, np.float32)
        x[:n] = audio[:n]
        self.model.set_tensor(self.inputs[np.float32], x[None])
        self.model.set_tensor(self.inputs[np.int32], np.array([n], np.int32))
        self.model.invoke()
        return [self.model.get_tensor(self.scores), self.model.get_tensor(self.length)]

    def get_outputs(self):
        return [type("Output", (), {"name": n}) for n in ("log_probs", "out_len")]


def main():
    path, part, parts, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    session, search, checks = Session(path), sr.Search(tr.book_lines()), []
    for k, gt_path in enumerate(sorted(glob.glob(os.path.join(b.BENCH, "bench", "test", "*.json")))):
        if k % parts != part:
            continue
        gt = json.load(open(gt_path))
        right = ("G", gt["segments"][0]["shabad_id"])
        audio = km.read_wav(os.path.join(b.BENCH, "audio", gt["video_id"] + "_16k.wav"))
        start, end = gt["uem"]["start"], min(gt["uem"]["end"], len(audio) / 16000)
        t = start + b.MIN_HEARD
        while t <= end:
            a = max(start, t - b.WINDOW)
            ranked = search.find(b.heard_keys(km.transcribe(session, vocab, audio[int(a * 16000):int(t * 16000)])))
            names = [s for _, s in ranked]
            checks.append({"case": os.path.basename(gt_path)[:-5], "first": bool(names) and names[0] == right,
                           "top3": right in names,
                           "margin": round(ranked[0][0] - ranked[1][0], 3) if len(ranked) > 1 else 0.0})
            t += b.STEP
    json.dump(checks, open(out, "w"))
    print("part %d: first %d of %d, top three %d" % (part, sum(c["first"] for c in checks), len(checks),
                                                     sum(c["top3"] for c in checks)))


if __name__ == "__main__":
    main()
