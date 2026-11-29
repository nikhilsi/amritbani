#!/usr/bin/env python3
"""
Prepare the whole-book recordings for the app (spec 4.2, 4.4, step 7). Stages:

  convert     every downloaded MP3 (fetch_book_audio.py) to AAC .m4a at a constant bitrate, mono, with
              its index at the front, so seeking lands exactly and streaming starts at once
              (data/raw/audio/books-m4a/, not committed)
  transcribe  each converted file with both recognizers, Apple's and whisper.cpp, cached in
              data/raw/audio/transcripts-books/ and transcripts-books-whisper/

The alignment (where each part starts in the book, line and ang timings) is align_book_audio.py.

Usage:
    python3 scripts/prepare_book_audio.py convert
    python3 scripts/prepare_book_audio.py transcribe [apple|whisper]
"""
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402

ROOT = at.ROOT
BOOKS = os.path.join(ROOT, "data", "raw", "audio", "books")
M4A = os.path.join(ROOT, "data", "raw", "audio", "books-m4a")
APPLE = os.path.join(ROOT, "data", "raw", "audio", "transcripts-books")
WHISPER = os.path.join(ROOT, "data", "raw", "audio", "transcripts-books-whisper")
# Speech at 64 kbps mono AAC is clear and keeps both books to about 3 GB. Prof Sethi's angs are
# 24 kbps sources: 32 kbps keeps them as they are.
BITRATE = {"sggs-dgs": "64k", "dasam-dgs": "64k", "sggs-sethi": "32k"}


def catalog():
    return at.load_json(os.path.join(BOOKS, "files.json"))


def m4a_path(f):
    return os.path.join(M4A, f["book"], os.path.splitext(os.path.basename(f["path"]))[0] + ".m4a")


def convert():
    for i, f in enumerate(catalog(), 1):
        src, out = os.path.join(ROOT, f["path"]), m4a_path(f)
        if os.path.exists(out) and os.path.getsize(out) > 0:
            continue
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-vn", "-ac", "1", "-ar", "44100",
                        "-c:a", "aac", "-b:a", BITRATE[f["book"]], "-movflags", "+faststart", out + ".part.m4a"], check=True)
        os.replace(out + ".part.m4a", out)
        if i % 50 == 0 or f["book"] != "sggs-sethi":
            print("converted %d: %s" % (i, os.path.relpath(out, ROOT)), flush=True)
    print("convert done")


def transcribe(which):
    for i, f in enumerate(catalog(), 1):
        audio = m4a_path(f)
        if not os.path.exists(audio):
            continue
        name = os.path.splitext(os.path.basename(audio))[0] + ".txt"
        t0 = time.time()
        if which == "apple":
            at.transcribe(audio, os.path.join(APPLE, f["book"], name))
        else:
            at.transcribe_whisper(audio, os.path.join(WHISPER, f["book"], name))
        if time.time() - t0 > 5:
            print("%s %d %s %.0f s audio in %.0f s" % (which, i, name, f["seconds"], time.time() - t0), flush=True)
    print("transcribe %s done" % which)


def main():
    stage = sys.argv[1] if len(sys.argv) > 1 else ""
    if stage == "convert":
        convert()
    elif stage == "transcribe":
        transcribe(sys.argv[2] if len(sys.argv) > 2 else "apple")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
