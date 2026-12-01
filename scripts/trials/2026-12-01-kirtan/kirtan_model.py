#!/usr/bin/env python3
"""
Kirtan trial, part 3 (#689, Dec 1, 2026): a speech model trained on kirtan, run on the trial's clips.

The model: karansea/indicconformer-stt-pa-ctc-shabad-preview (MIT), a fine-tune of AI4Bharat's Punjabi
IndicConformer, as the int8 ONNX file Kirtan Saathi ships (184 MB), pinned to Hugging Face revision
5fd2e89e and checked by SHA-256. Its input is 16 kHz audio and its output is a score per letter piece every
40 ms or so (256 SentencePiece pieces plus the CTC blank), so the audio preprocessing is inside the model.
This file reads the best piece per frame, drops repeats and blanks (greedy CTC), joins the pieces into
Gurmukhi words with their start times, and writes them in the timing pipeline's transcript form
("word@start-end"), so heard.py and trial.py read them like the other recognizers.

Needs onnxruntime and numpy, kept out of the system Python in data/raw/tools/venv (dev tools on the Mac
only; the app has none of this):
    python3 -m venv data/raw/tools/venv && data/raw/tools/venv/bin/pip install onnxruntime numpy

Usage:
    data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/kirtan_model.py [clip.wav ...]
    (no arguments: every clip in data/raw/kirtan-trial/clips without a .kirtan-model.txt yet)
"""
import glob
import hashlib
import json
import os
import sys
import time
import wave

import numpy as np
import onnxruntime as ort

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
MODEL_DIR = os.path.join(ROOT, "data", "raw", "tools", "kirtan-model")
CLIPS = os.path.join(ROOT, "data", "raw", "kirtan-trial", "clips")
SHA256 = {"model.int8.onnx": "5f9e41d867dee2883796e290eef85abc11cbd32fe0f10c1f763a638d824634f9",
          "edge-vocab.json": "1e50a56595c6b2471b02152419d86f1e6275cfbe8ec4241cc6856730a6d00ea9"}
SUFFIX = ".kirtan-model.txt"


def check(name):
    path = os.path.join(MODEL_DIR, name)
    h = hashlib.sha256(open(path, "rb").read()).hexdigest()
    if h != SHA256[name]:
        sys.exit("%s: checksum %s, expected %s" % (name, h, SHA256[name]))
    return path


def read_wav(path):
    with wave.open(path, "rb") as w:
        if w.getframerate() != 16000 or w.getnchannels() != 1 or w.getsampwidth() != 2:
            sys.exit("%s: expected 16 kHz mono 16-bit" % path)
        pcm = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16)
    return pcm.astype(np.float32) / 32768.0


def transcribe(session, vocab, samples):
    """Gurmukhi words with their start and end, in seconds from the clip's start."""
    out = session.run(None, {"audio": samples[None, :], "audio_len": np.array([len(samples)], dtype=np.int64)})
    names = [o.name for o in session.get_outputs()]
    log_probs = out[names.index("log_probs")][0]
    frames = int(out[names.index("out_len")][0])
    frame_sec = (len(samples) / 16000) / frames if frames else 0.04
    blank = log_probs.shape[1] - 1
    best = log_probs[:frames].argmax(axis=1)
    words, cur, start, prev = [], "", None, -1
    for t, v in enumerate(best):
        if v != prev and v != blank:
            piece = vocab[v]
            if piece.startswith("▁"):                 # a new word starts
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


def main():
    session = ort.InferenceSession(check("model.int8.onnx"), providers=["CPUExecutionProvider"])
    vocab = json.load(open(check("edge-vocab.json"), encoding="utf-8"))
    paths = sys.argv[1:] or sorted(p for p in glob.glob(os.path.join(CLIPS, "*.wav"))
                                   if not os.path.exists(p[:-4] + SUFFIX))
    seconds = []
    for p in paths:
        samples = read_wav(p)
        t0 = time.time()
        words = transcribe(session, vocab, samples)
        seconds.append((time.time() - t0, len(samples) / 16000))
        with open(p[:-4] + SUFFIX, "w", encoding="utf-8") as fh:
            fh.write("kirtan-model %s\n   timings: %s\n" % (
                os.path.basename(p), " ".join("%s@%.2f-%.2f" % (w, s, e) for w, s, e in words)))
    if seconds:
        spent = sum(s for s, _ in seconds)
        audio = sum(a for _, a in seconds)
        print("%d clips, %.0f s of audio in %.1f s (%.3f s per audio second)" % (len(seconds), audio, spent, spent / audio))


if __name__ == "__main__":
    main()
