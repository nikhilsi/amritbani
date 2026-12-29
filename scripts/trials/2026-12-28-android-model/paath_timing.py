#!/usr/bin/env python3
"""
Android trial (#675, Dec 28, 2026): the timing check on recited paath, part 5 of scripts/trials/2026-12-01-kirtan,
run with the LiteRT copy of the kirtan model and with the Core ML copy the iPhone app downloads (kirtan-v2).

The recordings: part 5's eight (four voices each reading Japji Sahib and Jaap Sahib) and two long ones, Sukhmani
Sahib (87 minutes, one of the four voices) and the first hour of the Sri Guru Granth Sahib reading (a fifth voice).
The answers are Khalis's hand-made line starts, and for the hour the pipeline's own (align_book_audio.py), all in
data/timings.

Two steps, since each engine has its own Python environment:

    <env>/bin/python -I paath_timing.py hear litert <kirtan.tflite> <words folder> [threads] [part parts]
    data/raw/tools/venv/bin/python -I -B paath_timing.py hear coreml <kirtan.mlpackage> <words folder>
        The model hears 30-second windows, one every 25 seconds. The words of each window go to
        <words folder>/<track>.json.

    data/raw/tools/venv/bin/python -I -B paath_timing.py score <name>=<words folder> [...] [--out <file.json>]
        Two measures for each copy:
        1. part 5's check, on its eight: every line placed by the whole-recording aligner, its start compared
           with Khalis's (scripts/calibrate_timing.py).
        2. the app's own recipe (FamilyVoiceTimer.swift, PaathTiming.familyRows), on all ten: the lines it would
           light, and how many of those start within a second of the answer.
        The copy that is only on disk as part 5's transcripts (the ONNX file) is scored as onnx=part5.
"""
import json
import multiprocessing
import os
import shutil
import subprocess
import sys
import tempfile
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
KIRTAN = os.path.join(HERE, "..", "2026-12-01-kirtan")
sys.path[:0] = [os.path.join(HERE, "..", ".."), KIRTAN]
import align_book_audio as ab  # noqa: E402
import audio_tools as at  # noqa: E402
import calibrate_timing as cal  # noqa: E402
import import_timings as imp  # noqa: E402

WINDOW, HOP, RATE, SAMPLES = 30.0, 25.0, 16000, 480000
EIGHT = [1002, 1004, 2002, 2004, 3002, 3004, 4002, 4004]
SUKHMANI, HOUR = 4031, 50001
TRACKS = EIGHT + [SUKHMANI, HOUR]
HOUR_AUDIO = os.path.join(at.ROOT, "data", "raw", "audio", "books-m4a-128k", "sggs-dgs",
                          "AGGS-01 Recital Sri Aad Guru Granth Sahib Paath.m4a")
WORKERS = 4
MAX_CELLS = 11_000_000              # PaathTiming.maxCells: the most work the whole-recording aligner may take


def litert(path, threads):
    """The LiteRT copy behind the two calls kirtan_model.transcribe makes on an onnxruntime session, run through
    CompiledModel on the processor, as the Android app runs it."""
    from ai_edge_litert.compiled_model import CompiledModel
    from ai_edge_litert.hardware_accelerator import HardwareAccelerator
    from ai_edge_litert.options import CpuOptions, Options

    class Session:
        def __init__(self):
            self.model = CompiledModel.from_file(path, options=Options(
                hardware_accelerators=HardwareAccelerator.CPU, cpu_options=CpuOptions(num_threads=threads)))
            key = self.model.get_signature_by_index(0)["key"]
            ins, outs = self.model.get_input_tensor_details(key), self.model.get_output_tensor_details(key)
            self.ins, self.outs = self.model.create_input_buffers(0), self.model.create_output_buffers(0)
            self.audio = next(k for k, d in enumerate(ins.values()) if len(d["shape"]) == 2)
            self.scores = next(k for k, d in enumerate(outs.values()) if len(d["shape"]) == 3)
            self.shape = [int(n) for n in list(outs.values())[self.scores]["shape"]]

        def run(self, _names, feeds):
            audio = feeds["audio"][0]
            n = min(len(audio), SAMPLES)
            x = np.zeros((1, SAMPLES), np.float32)
            x[0, :n] = audio[:n]
            self.ins[self.audio].write(x)
            self.ins[1 - self.audio].write(np.array([n], np.int32))
            self.model.run_by_index(0, self.ins, self.outs)
            return [self.outs[self.scores].read(int(np.prod(self.shape)), np.float32).reshape(self.shape),
                    self.outs[1 - self.scores].read(1, np.int32)]

        def get_outputs(self):
            return [type("Output", (), {"name": n}) for n in ("log_probs", "out_len")]
    return Session()


def coreml(path):
    """The Core ML copy on the processor only, as the iPhone app runs it. Opened from a copy: Core ML Tools rewrites
    a package's Manifest.json when it opens it, and data/raw/tools is left alone."""
    import coremltools as ct
    with tempfile.TemporaryDirectory() as tmp:
        copy = shutil.copytree(path, os.path.join(tmp, os.path.basename(os.path.normpath(path))))
        model = ct.models.MLModel(copy, compute_units=ct.ComputeUnit.CPU_ONLY)

    class Session:
        def run(self, _names, feeds):
            audio = feeds["audio"][0]
            n = min(len(audio), SAMPLES)
            x = np.zeros((1, SAMPLES), np.float32)
            x[0, :n] = audio[:n]
            out = model.predict({"audio": x, "audio_len": np.array([n], np.int32)})
            return [out["log_probs"], np.array(out["out_len"]).reshape(-1)]

        def get_outputs(self):
            return [type("Output", (), {"name": n}) for n in ("log_probs", "out_len")]
    return Session()


def audio(track):
    return HOUR_AUDIO if track == HOUR else os.path.join(imp.KHALIS, "%d.m4a" % track)


def hear(engine, path, out, threads=2, part=0, parts=1):
    import kirtan_model as km
    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    session = litert(path, threads) if engine == "litert" else coreml(path)
    os.makedirs(out, exist_ok=True)
    for k, track in enumerate(TRACKS):
        done = os.path.join(out, "%d.json" % track)
        if k % parts != part or os.path.exists(done):
            continue
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, "a.wav")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-threads", "1", "-i", audio(track),
                            "-ac", "1", "-ar", str(RATE), wav], check=True)
            samples = km.read_wav(wav)
        windows, start, wall, cpu = [], 0.0, time.time(), time.process_time()
        while start < len(samples) / RATE:
            a = int(start * RATE)
            windows.append([start, km.transcribe(session, vocab, samples[a:a + SAMPLES])])
            start += HOP
        wall, cpu = time.time() - wall, time.process_time() - cpu
        with open(done, "w", encoding="utf-8") as fh:
            json.dump({"track": track, "duration": len(samples) / RATE, "windows": windows}, fh, ensure_ascii=False)
        print("%s %d: %d windows, %.2f s each, %.1f cores busy" % (engine, track, len(windows), wall / len(windows), cpu / wall),
              flush=True)


def heard(folder, track):
    """The recording's words. A word in an overlap is kept from the window where it sits further from
    the edge; the last window keeps to its end (part 5's rule, transcribe_long)."""
    if folder == "part5":
        path = os.path.join(at.ROOT, "data", "raw", "audio", "transcripts_kirtan", "%d.txt" % track)
        return at.read_transcript(path) if os.path.exists(path) else None
    path = os.path.join(folder, "%d.json" % track)
    if not os.path.exists(path):
        return None
    d, edge, words = at.load_json(path), (WINDOW - HOP) / 2, []
    for start, got in d["windows"]:
        lo = 0.0 if start == 0 else edge
        hi = WINDOW - edge if start + WINDOW < d["duration"] else WINDOW
        words += ["%s@%.2f-%.2f" % (w, start + s, start + e) for w, s, e in got if lo <= s < hi]
    with tempfile.NamedTemporaryFile("w", suffix=".txt", encoding="utf-8") as fh:      # read back as part 5 did
        fh.write(" ".join(words))
        fh.flush()
        return at.read_transcript(fh.name)


def affordable(romans, got):
    words = sum(len(at.line_keys(r)) for r in romans)
    return words * (2 * max(250, int(0.15 * max(words, len(got)))) + 1) <= MAX_CELLS


def family_rows(lines, got):
    """PaathTiming.familyRows: the lines the app would light, as (index, start). Three tries, keeping the one that
    lights the most."""
    book = [{"roman": l["roman"], "keys": l["keys"]} for l in lines]
    count = lambda starts: sum(s is not None for s in starts)                              # noqa: E731
    best = ab.lit_starts(book, [got], float("inf"))
    lit = [k for k, s in enumerate(best) if s is not None]
    tries = ([lit[-1] + 1] if lit and lit[-1] + 1 < len(book) else []) + [len(book)]
    for n in tries:
        if affordable([l["roman"] for l in book[:n]], got):
            again = ab.lit_starts(book[:n], [got], 0, exact=True) + [None] * (len(book) - n)
            if count(again) > count(best):
                best = again
    return [(k, s) for k, s in enumerate(best) if s is not None]


def answers(track):
    """The recording's voice, its lines, and the start of each line that has one, by the line's index."""
    if track == HOUR:
        r = next(r for r in at.load_json(os.path.join(ab.OUT, "sggs-dgs.json"))["recordings"] if r["track"] == track)
        voice, name, lines = r["voice"], "first hour of the book", ab.book_lines("G")[r["first_line"]:r["last_line"] + 1]
        timing = os.path.join(ab.OUT, "sggs-dgs", "%d.json" % track)
    else:
        t = next(t for t in at.load_json(os.path.join(imp.OUT, "tracks.json")) if t["track"] == track)
        lines = [l for l in imp.bani_lines(t["bani"]) if any(l["len"][imp.FLAG[x]] for x in t["lengths"])]
        voice, name = t["voice"], {2: "Japji Sahib", 4: "Jaap Sahib", 31: "Sukhmani Sahib"}[t["bani"]]
        timing = os.path.join(imp.OUT, "%d.json" % track)
    starts = {}
    for _id, start, _end, flag, row in (x[:5] for x in at.load_json(timing)["lines"]):
        if flag == 0:
            starts.setdefault(row, start)
    return voice, name, lines, starts


def score_one(job):
    """One copy on one recording: part 5's rows, and the numbers to report."""
    name, folder, track = job
    got = heard(folder, track)
    if got is None:
        return name, [], None
    voice, what, lines, starts = answers(track)
    lit = [(lines[k]["i"], start) for k, start in family_rows(lines, got) if lines[k]["i"] in starts]
    r = {"track": track, "what": what, "voice": voice, "words_expected": sum(len(at.line_keys(l["roman"])) for l in lines),
         "words_heard": len(got), "lines": len(starts), "app_lit": len(lit),
         "app_lit_within_1s": sum(abs(start - starts[i]) <= cal.CLOSE for i, start in lit)}
    rows = []
    if track in EIGHT:
        t = next(t for t in at.load_json(os.path.join(imp.OUT, "tracks.json")) if t["track"] == track)
        rows = cal.track_rows(t, got, name)
        s = cal.summarize(rows)
        check = s["rules"]["half_words_and_content_check"]
        r.update(median_error=s["median_error"], within_1s=s["within_1s_of_placed"], checked_pass_share=check["pass_share"],
                 checked_close_share=check["close_share_of_passed"])
    return name, rows, r


def score(copies, out):
    report = {"note": "Line starts against the answers. median_error, within_1s and checked: part 5's measure "
                      "(calibrate_timing.py). app_lit: the lines the app's recipe lights, and how many of those start "
                      "within 1 s of the answer.", "copies": {}}
    with multiprocessing.Pool(WORKERS) as pool:
        done = pool.map(score_one, [(name, folder, track) for name, folder in copies for track in TRACKS], chunksize=1)
    for name, _folder in copies:
        mine = [(rows, r) for n, rows, r in done if n == name and r]
        for _rows, r in mine:
            print("%-8s %-24s %-24s heard %5d of %5d words | app lights %4d of %4d lines, %5.1f%% of those within 1 s" % (
                name, r["what"], r["voice"], r["words_heard"], r["words_expected"], r["app_lit"], r["lines"],
                100 * r["app_lit_within_1s"] / max(1, r["app_lit"]))
                + (" | part 5: median %.2f s, %.1f%% within 1 s, check passes %.1f%%, %.1f%% of those within 1 s" % (
                    r["median_error"], 100 * r["within_1s"], 100 * r["checked_pass_share"], 100 * r["checked_close_share"])
                   if "within_1s" in r else ""))
        total = cal.summarize([x for rows, _r in mine for x in rows])
        eight = {k: sum(r[k] for _rows, r in mine if r["track"] in EIGHT) for k in ("lines", "app_lit", "app_lit_within_1s")}
        check = total["rules"]["half_words_and_content_check"]
        print("%-8s the eight: app lights %d of %d, %.1f%% of those within 1 s | part 5: median %.2f s, %.1f%% within 1 s, check passes "
              "%.1f%%, %.1f%% of those within 1 s\n" % (
                  name, eight["app_lit"], eight["lines"], 100 * eight["app_lit_within_1s"] / eight["app_lit"], total["median_error"],
                  100 * total["within_1s_of_placed"], 100 * check["pass_share"], 100 * check["close_share_of_passed"]))
        report["copies"][name] = {"recordings": [r for _rows, r in mine], "eight_part5": total, "eight_app": eight}
    if out:
        with open(out, "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=1)
            fh.write("\n")


def main():
    if sys.argv[1] == "hear":
        hear(sys.argv[2], sys.argv[3], sys.argv[4], *(int(x) for x in sys.argv[5:]))
    else:
        args = sys.argv[2:]
        out = args.pop(args.index("--out") + 1) if "--out" in args else None
        score([a.split("=", 1) for a in args if a != "--out"], out)


if __name__ == "__main__":
    main()
