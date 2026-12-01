#!/usr/bin/env python3
"""
Kirtan trial, part 8 (#667, Dec 1, 2026): can the kirtan model time recited paath, so the phone could time a
family member's recording with the model Find by listening already downloads?

The same check calibrate_timing.py ran for Apple's recognizer and whisper (spec 4.4): the model's word times
on Khalis's four Japji Sahib and four Jaap Sahib recordings, aligned to BaniDB's text with the pipeline's
whole-recording aligner (audio_tools.line_starts), and each line's start compared with Khalis's hand-made
start. The model hears 30-second windows that overlap by 5 seconds; a word in an overlap is kept from the
window where it sits further from the edge.

Writes (not committed): data/raw/audio/transcripts_kirtan/<track>.txt, in the pipeline's transcript form.
Writes, committed: scripts/trials/2026-12-01-kirtan/paath_timing.json (numbers only).

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/paath_timing.py
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import calibrate_timing as cal  # noqa: E402
import kirtan_model as km  # noqa: E402

import onnxruntime as ort  # noqa: E402

OUT_DIR = os.path.join(at.ROOT, "data", "raw", "audio", "transcripts_kirtan")
REPORT = os.path.join(HERE, "paath_timing.json")
WINDOW, HOP = 30.0, 25.0


def transcribe_long(session, vocab, samples):
    """Word times over a whole recording from overlapping 30-second windows."""
    words, start = [], 0.0
    total = len(samples) / 16000
    while start < total:
        a, b = int(start * 16000), int(min(total, start + WINDOW) * 16000)
        got = km.transcribe(session, vocab, samples[a:b])
        lo = 0.0 if start == 0 else (WINDOW - HOP) / 2
        hi = WINDOW - (WINDOW - HOP) / 2 if start + WINDOW < total else WINDOW
        for w, s, e in got:
            if lo <= s < hi:
                words.append((w, start + s, start + e))
        start += HOP
    return words


def main():
    session = ort.InferenceSession(km.check("model.int8.onnx"), providers=["CPUExecutionProvider"])
    vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
    os.makedirs(OUT_DIR, exist_ok=True)
    tracks = [t for t in at.load_json(os.path.join(imp.OUT, "tracks.json")) if t["bani"] in cal.BANIS]
    rows, report = [], {"note": "Kirtan model word times aligned with audio_tools.line_starts, against Khalis's line "
                                "starts (as calibrate_timing.py).", "tracks": []}
    for t in tracks:
        out = os.path.join(OUT_DIR, "%d.txt" % t["track"])
        if not os.path.exists(out):
            with tempfile.TemporaryDirectory() as tmp:
                wav = os.path.join(tmp, "a.wav")
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(imp.KHALIS, "%d.m4a" % t["track"]),
                                "-ac", "1", "-ar", "16000", wav], check=True)
                words = transcribe_long(session, vocab, km.read_wav(wav))
            with open(out, "w", encoding="utf-8") as fh:
                fh.write("kirtan-model %d\n   timings: %s\n" % (t["track"], " ".join("%s@%.2f-%.2f" % w for w in words)))
        got = at.read_transcript(out)
        r = cal.track_rows(t, got, "kirtan")
        rows += r
        s = cal.summarize(r)
        report["tracks"].append({"track": t["track"], "bani": t["bani"], "voice": t["voice"], "lines": s["lines"],
                                 "median_error": s["median_error"], "within_1s": s["within_1s_of_placed"],
                                 "checked_pass_share": s["rules"]["half_words_and_content_check"]["pass_share"]})
        print("kirtan  %d bani %d %-24s %3d lines  median %.2f s  %.0f%% within 1 s  check passes %.0f%%" % (
            t["track"], t["bani"], t["voice"], s["lines"], s["median_error"] or 0, 100 * s["within_1s_of_placed"],
            100 * s["rules"]["half_words_and_content_check"]["pass_share"]), flush=True)
    report["total"] = cal.summarize(rows)
    calib = at.load_json(os.path.join(imp.OUT, "calibration.json"))["recognizers"]
    report["for_comparison"] = {k: {"median_error": v["median_error"], "within_1s_of_placed": v["within_1s_of_placed"],
                                    "checked_pass_share": v["rules"]["half_words_and_content_check"]["pass_share"],
                                    "checked_close_share": v["rules"]["half_words_and_content_check"]["close_share_of_passed"]}
                                for k, v in calib.items()}
    t = report["total"]
    print("total kirtan: median %.2f s, %.1f%% within 1 s; check passes %.1f%%, %.1f%% of those within 1 s" % (
        t["median_error"], 100 * t["within_1s_of_placed"], 100 * t["rules"]["half_words_and_content_check"]["pass_share"],
        100 * t["rules"]["half_words_and_content_check"]["close_share_of_passed"]))
    for k, v in report["for_comparison"].items():
        print("  %-18s median %.2f s, %.1f%% within 1 s; check passes %.1f%%, %.1f%% of those within 1 s" % (
            k, v["median_error"] or 0, 100 * v["within_1s_of_placed"], 100 * v["checked_pass_share"], 100 * v["checked_close_share"]))
    with open(REPORT, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1)
        fh.write("\n")


if __name__ == "__main__":
    main()
