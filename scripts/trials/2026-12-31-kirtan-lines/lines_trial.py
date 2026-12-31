#!/usr/bin/env python3
"""
Kirtan lines trial (#804, Dec 31, 2026): when the shabad is known and the whole recording is there, can the
phone tell which line is being sung, with the repeats and the returns to the rahao that kirtan has?

This is the easy half of what live captioning does: Record on a shabad would know the shabad, and the timing
runs after Finish. The kirtan model (the one Find by listening downloads) scores every letter piece about
every 40 to 80 ms. Two ways of turning that into lines are compared:

- "sound": the model's words, as the pipeline's sound keys, aligned to the shabad's text letter by letter.
  The path may jump back to the start of any line or word, at a cost, as in Find by listening's search
  (search.py, after Kirtan Saathi's align.ts), and here the path itself is kept.
- "pieces": no words are read out first. The best path through the shabad's own letter pieces is found
  straight from the model's scores (CTC), with the same jumps, and a filler state for the instruments and
  for anything that isn't in the shabad.

Both then hold a line through short gaps, and stay dark through long ones (DARK). "pieces" also stays dark where
too little of the line was clearly heard (HEARD). Every number uses these rules, and so does the page
(build_page.py). "pieces" also gives the word being sung, from the same path. Scored with the benchmark's own eval.py (frame accuracy, 1 second
steps, 1 second of slack at each change of line) on "Live Gurbani Captioning benchmark v1": four kirtans,
every line marked by hand. An empty answer scores 26%, since gaps between lines accept anything.

The audio and the models are not committed (data/raw/kirtan-bench, data/raw/tools). Writes, committed:
results.json, numbers only.

Usage: data/raw/tools/venv314/bin/python -I scripts/trials/2026-12-31-kirtan-lines/lines_trial.py
"""
import collections
import importlib.util
import json
import math
import os
import re
import sys
import time

import numpy as np
import onnxruntime as ort

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
sys.path.insert(0, os.path.join(ROOT, "scripts", "trials", "2026-12-01-kirtan"))
import audio_tools as at  # noqa: E402
import kirtan_model as km  # noqa: E402
import search as sr  # noqa: E402

BENCH = os.path.join(ROOT, "data", "raw", "kirtan-bench")
TOOLS = os.path.join(ROOT, "data", "raw", "tools")
CACHE = os.path.join(TOOLS, "kirtan-model-2026-12-31", "scores")
MODELS = {"ours (karansea, May 2026)": os.path.join(TOOLS, "kirtan-model", "model.int8.onnx"),
          "v3-kirtan (Nov 2026)": os.path.join(TOOLS, "kirtan-model-2026-12-31", "v3-kirtan", "model.onnx")}
KIRTANS = ["IZOsmkdmmcg", "kZhIA8P6xWI", "kchMJPK9Axs", "zOtIpxMT9hU"]
WINDOW, HOP = 30.0, 25.0

# Jumps, as in search.py's scale: the cost of going to the start of a line, or to a word inside one.
JUMP_LINE, JUMP_WORD = 0.8, 2.0
# "pieces": costs in log-probability. FILLER is what the filler state pays a frame against the model's best guess.
P_NEXT, P_LINE, P_WORD, FILLER = 1.0, 3.0, 6.0, 0.7
# When a line stays dark: after DARK seconds of nothing from the shabad, or when fewer than HEARD of its letter
# pieces were clearly heard (within CLEAR of the model's own best guess). A short line needs 60% of its pieces.
# This is what keeps talk before the singing, and other shabads, dark.
DARK, HEARD, CLEAR = 20.0, 7, -0.7
Step = collections.namedtuple("Step", "t line gap piece word size")      # one moment of the path

spec = importlib.util.spec_from_file_location("bench_eval", os.path.join(BENCH, "bench", "eval.py"))
bench_eval = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench_eval)


def load_vocab():
    return json.load(open(os.path.join(TOOLS, "kirtan-model", "edge-vocab.json"), encoding="utf-8"))


def model_scores(name, path, wav):
    """The model's log-probabilities for a whole recording, (frames, pieces), and the seconds a frame lasts.
    The model hears 30-second windows that overlap by 5; each frame comes from the window it sits deeper in."""
    os.makedirs(CACHE, exist_ok=True)
    cache = os.path.join(CACHE, "%s-%s.npz" % (re.sub(r"\W+", "_", name), os.path.basename(wav)[:-4]))
    if os.path.exists(cache):
        z = np.load(cache)
        return z["lp"], float(z["frame"])
    options = ort.SessionOptions()
    options.intra_op_num_threads = 2                    # several of these run side by side
    session = ort.InferenceSession(path, options, providers=["CPUExecutionProvider"])
    audio = km.read_wav(wav)
    total, start, parts, frame = len(audio) / 16000, 0.0, [], None
    edge = (WINDOW - HOP) / 2
    names = [o.name for o in session.get_outputs()]
    while True:
        x = audio[int(start * 16000):int(min(total, start + WINDOW) * 16000)]
        out = session.run(None, {"audio": x[None, :], "audio_len": np.array([len(x)], dtype=np.int64)})
        n = int(out[names.index("out_len")][0])
        lp = out[names.index("log_probs")][0][:n]
        if frame is None:
            frame = round((len(x) / 16000) / n, 3)
        last = start + WINDOW >= total
        a = 0 if start == 0 else int(round(edge / frame))
        # A middle window gives exactly HOP seconds of frames. Rounding its two ends apart from each other gave
        # one frame too many each time, up to a second by the end of a recording (the review's find).
        b = n if last else int(round(edge / frame)) + int(round(HOP / frame))
        parts.append(lp[a:b])
        if last:
            break
        start += HOP
    lp = np.concatenate(parts).astype(np.float32)
    np.savez_compressed(cache, lp=lp, frame=frame)
    return lp, frame


def words_from(lp, vocab, frame):
    """The words the model heard, best piece per frame, with start and end seconds."""
    blank, words, cur, start, prev = lp.shape[1] - 1, [], "", None, -1
    end = 0.0
    for t, v in enumerate(lp.argmax(axis=1)):
        if v != prev and v != blank:
            piece = vocab[v]
            if piece.startswith("▁"):
                if cur:
                    words.append((cur, start, end))
                cur, start = piece[1:], t * frame
            else:
                start = t * frame if start is None else start
                cur += piece
        if v != blank:
            end = (t + 1) * frame
        prev = v
    if cur:
        words.append((cur, start, end))
    return [w for w in words if w[0]]


def clean(text):
    """A line's words in Gurmukhi, without dandas, numbers and the word rahao."""
    text = re.sub(r"[॥।੦-੯0-9;,.|]", " ", text)
    return [w for w in text.split() if w != "ਰਹਾਉ"]


# --- "sound" ---------------------------------------------------------------------------------------------

def track_sound(lp, vocab, frame, lines):
    """Line index per heard letter: (seconds, line) pairs along the best path."""
    ref, line_of, jump = [], [], []
    for li, text in lines:
        for wn, w in enumerate(clean(text)):
            for k, c in enumerate(sr.codes(at.key_of(w))):
                ref.append(c)
                line_of.append(li)
                jump.append(JUMP_LINE if wn == 0 and k == 0 else JUMP_WORD if k == 0 else np.inf)
    ref, jump = np.array(ref), np.array(jump)
    q, when = [], []
    for w, s, e in words_from(lp, vocab, frame):
        cs = sr.codes(at.key_of(w))
        for k, c in enumerate(cs):
            q.append(c)
            when.append(s + (e - s) * k / max(1, len(cs)))
    n, m = len(q), len(ref)
    # h[j]: best path so far ending with the heard letter i on reference letter j. No restart from zero: the
    # whole recording is one path, and heard letters that fit nothing are paid for as skips.
    back = np.zeros((n, m), dtype=np.int32)
    h = -jump.copy()
    h[~np.isfinite(h)] = -1e9
    skip = np.zeros(m)
    for i, c in enumerate(q):
        sub = sr.SUB[c, ref]
        best = int(h.argmax())
        diag = np.concatenate([[-1e9], h[:-1]]) + sub
        gap2 = np.concatenate([[-1e9, -1e9], h[:-2] + sr.GAP[ref[1:-1]]]) + sub      # one text letter not heard
        up = h + sr.GAP[c]
        hop = h[best] - jump + sub
        stack = np.stack([diag, gap2, up, hop])
        pick = stack.argmax(axis=0)
        idx = np.arange(m)
        back[i] = np.choose(pick, [idx - 1, idx - 2, idx, np.full(m, best)])
        good = pick != 2
        skip = good
        h = stack[pick, idx]
        back[i][~skip] = -(back[i][~skip] + 2)       # marked: this heard letter fits nothing here
    path, j = [], int(h.argmax())
    for i in range(n - 1, -1, -1):
        b = back[i][j]
        if b <= -2:
            continue                                  # skipped letter, same place
        path.append(Step(when[i], line_of[j], 0.0, j, 0, 0))
        j = max(0, b)
    path.reverse()
    return path


# --- "pieces" --------------------------------------------------------------------------------------------

def to_pieces(words, vocab_index):
    """Words as the model's letter pieces, longest piece first."""
    out = []
    for w in words:
        s = "▁" + w
        ids = []
        while s:
            for k in range(len(s), 0, -1):
                if s[:k] in vocab_index:
                    ids.append(vocab_index[s[:k]])
                    s = s[k:]
                    break
            else:
                s = s[1:]
        out.append(ids)
    return out


def track_pieces(lp, vocab, frame, lines):
    """The best path through the shabad's pieces, a Viterbi search over the model's scores. Each step has the
    seconds, the line and word, how far its piece was from the model's own best guess there, which piece it
    is, and how many pieces its line has."""
    index = {p: i for i, p in enumerate(vocab)}
    blank = lp.shape[1] - 1
    piece, line_of, start_cost, word_end, word_of = [], [], [], [], []
    line_first = {}
    for li, text in lines:
        for wn, ids in enumerate(to_pieces(clean(text), index)):
            for k, p in enumerate(ids):
                if li not in line_first:
                    line_first[li] = len(piece)
                piece.append(p)
                line_of.append(li)
                word_of.append(wn)
                start_cost.append(P_LINE if wn == 0 and k == 0 else P_WORD if k == 0 else np.inf)
                word_end.append(k == len(ids) - 1)
    piece, line_of = np.array(piece), np.array(line_of)
    start_cost, word_end = np.array(start_cost), np.array(word_end)
    m, T = len(piece), len(lp)
    same = np.concatenate([[False], piece[1:] == piece[:-1]])
    line_break = np.concatenate([[True], line_of[1:] != line_of[:-1]])
    # States: 0..m-1 on a piece, m..2m-1 on the blank after it, 2m filler.
    F = 2 * m
    on, off, fil = np.full(m, -1e9), np.full(m, -1e9), 0.0
    back = np.zeros((T, 2 * m + 1), dtype=np.int32)
    idx = np.arange(m)
    for t in range(T):
        e = lp[t]
        ends = np.where(word_end, np.maximum(on, off), -1e9)
        be = int(ends.argmax())
        from_word = (be if on[be] >= off[be] else m + be)
        leave, src = (ends[be], from_word) if ends[be] >= fil else (fil, F)
        # onto piece j: stay, from the blank before, from the piece before, or a jump
        prev_on = np.concatenate([[-1e9], on[:-1]])
        prev_off = np.concatenate([[-1e9], off[:-1]])
        step = np.where(line_break, P_NEXT, 0.0)
        opts = np.stack([on, prev_off - step, np.where(same, -1e9, prev_on - step), leave - start_cost])
        pick = opts.argmax(axis=0)
        new_on = opts[pick, idx] + e[piece]
        back[t, :m] = np.choose(pick, [idx, m + idx - 1, idx - 1, np.full(m, src)])
        o2 = np.stack([off, on])
        p2 = o2.argmax(axis=0)
        new_off = o2[p2, idx] + e[blank]
        back[t, m:F] = np.where(p2 == 0, m + idx, idx)
        if fil >= ends[be]:
            new_fil, back[t, F] = fil, F
        else:
            new_fil, back[t, F] = ends[be], from_word
        new_fil += float(e.max()) - FILLER
        on, off, fil = new_on, new_off, new_fil
    all_ = np.concatenate([on, off, [fil]])
    s = int(all_.argmax())
    path = []
    for t in range(T - 1, -1, -1):
        if s < m:
            path.append(Step(t * frame, int(line_of[s]), float(lp[t][piece[s]] - lp[t].max()), int(s), word_of[s],
                             int((line_of == line_of[s]).sum())))
        s = int(back[t, s])
    path.reverse()
    return path


# --- Lines on a clock ------------------------------------------------------------------------------------

def heard(run, least):
    """Whether enough of the line was clearly heard: `least` of its letter pieces, or 60% of a short line's."""
    clear = {s.piece for s in run if s.gap >= CLEAR}
    return len(clear) >= min(least, math.ceil(0.6 * run[0].size))


def sung(path, dark=DARK, least=HEARD):
    """The path cut into runs of one line, without the runs that are too short or not clearly heard."""
    runs = []
    for s in path:
        if runs and runs[-1][-1].line == s.line and (dark is None or s.t - runs[-1][-1].t <= dark):
            runs[-1].append(s)
        else:
            runs.append([s])
    return [r for r in runs if r[-1].t - r[0].t >= 1.0 and (least is None or heard(r, least))]


def segments(path, total, dark=DARK, least=HEARD):
    """When each line is lit. A line is held until the next one is heard, but not through more than `dark`
    seconds of nothing from the shabad: then it goes dark a second after it was last heard."""
    merged = []
    for r in sung(path, dark, least):
        s, e, li = r[0].t, r[-1].t, r[0].line
        if merged and merged[-1][2] == li and (dark is None or s - merged[-1][1] <= dark):
            merged[-1][1] = e
        else:
            merged.append([s, e, li])
    out = []
    for i, (s, e, li) in enumerate(merged):
        end = merged[i + 1][0] if i + 1 < len(merged) else total
        if dark is not None and end - e > dark:
            end = e + 1.0
        out.append({"start": round(s, 2), "end": round(end, 2), "line_idx": int(li)})
    return out


def word_starts(path):
    """When each word is sung, repeats included: (seconds, line, word number)."""
    out, last = [], None
    for r in sung(path):
        for s in r:
            if last is None or (s.line, s.word) != (last.line, last.word) or s.piece < last.piece:
                out.append((round(s.t, 2), s.line, s.word))
            last = s
        last = None
    return out


def singable(gt):
    """The shabad's lines without its heading (raag and mahalla), which isn't sung."""
    return [(l["line_idx"], l.get("text") or l["banidb_gurmukhi"]) for l in gt["lines"] if l["line_idx"] != 0]


def main():
    vocab = load_vocab()
    report = {"kirtans": KIRTANS, "results": []}
    for mname, mpath in MODELS.items():
        for tname, tracker in (("sound", track_sound), ("pieces", track_pieces)):
            row, right, seen = {}, 0, 0
            for k in KIRTANS:
                gt = json.load(open(os.path.join(BENCH, "bench", "test", k + ".json"), encoding="utf-8"))
                lp, frame = model_scores(mname, mpath, os.path.join(BENCH, "audio", k + "_16k.wav"))
                t0 = time.time()
                path = tracker(lp, vocab, frame, singable(gt))
                segs = segments(path, gt["total_duration"], least=HEARD if tname == "pieces" else None)
                took = time.time() - t0
                sid = gt["segments"][0]["shabad_id"]
                got = bench_eval.score_video(gt, {"video_id": k, "shabad_id": sid, "segments": segs}, collar=1)
                row[k] = got["frame_accuracy"]
                right, seen = right + got["correct"], seen + got["total"]
                if "-v" in sys.argv:
                    print("   ", k, "%.1f s" % took, [(s["start"], s["line_idx"]) for s in segs])
            total = round(100 * right / seen, 1)
            report["results"].append({"model": mname, "tracker": tname, "by_kirtan": row, "total": total})
            print("%-28s %-7s %5.1f%%   %s" % (mname, tname, total, "  ".join("%5.1f" % row[k] for k in KIRTANS)), flush=True)
    with open(os.path.join(HERE, "results.json"), "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1, ensure_ascii=False)
        fh.write("\n")


if __name__ == "__main__":
    main()
