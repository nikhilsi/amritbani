#!/usr/bin/env python3
"""
Prepare the whole-book recordings for the app (spec 4.2, 4.4, step 7). Stages:

  convert     every downloaded MP3 (fetch_book_audio.py) to AAC .m4a at a constant bitrate, with
              its index at the front, so seeking lands exactly and streaming starts at once
              (data/raw/audio/books-m4a/, not committed)
  transcribe  each converted file with both recognizers, Apple's and whisper.cpp, cached in
              data/raw/audio/transcripts-books/ and transcripts-books-whisper/

The alignment (where each part starts in the book, line and ang timings) is align_book_audio.py.

Usage:
    python3 scripts/prepare_book_audio.py convert [--jobs N]
    python3 scripts/prepare_book_audio.py transcribe [apple|whisper] [book ...]   # books: sggs-dgs dasam-dgs sggs-sethi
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
# Apple's AAC encoder (ffmpeg's aac_at), constant bitrate. Speech at 64 kbps mono is clear and keeps
# both of Master Darshan Singh Ji's books to about 3 GB. Prof Sethi's angs are 24 kbps, 11 kHz sources:
# the same rate and bitrate keeps what's there at the same size (a 32 kbps, 22 kHz copy was 30% bigger
# for nothing you can hear).
# Master Darshan Singh Ji: 128 kbps stereo (Nikhil, Nov 29, by ear). The first cut was 64 kbps mono,
# and on the phone it sounded thin; side by side, 128 and 192 sounded the same to him, and his Dasam Granth
# originals are 128 kbps. His copies go to a new folder and new R2 keys, so no phone or cache keeps a
# 64 kbps copy.
BITRATE = {"sggs-dgs": "128k", "dasam-dgs": "128k", "sggs-sethi": "24k"}
RATE = {"sggs-dgs": "44100", "dasam-dgs": "44100", "sggs-sethi": "11025"}
CHANNELS = {"sggs-dgs": "2", "dasam-dgs": "2", "sggs-sethi": "1"}
FOLDER = {"sggs-dgs": "books-m4a-128k", "dasam-dgs": "books-m4a-128k", "sggs-sethi": "books-m4a"}


def catalog():
    return at.load_json(os.path.join(BOOKS, "files.json"))


def m4a_path(f):
    return os.path.join(ROOT, "data", "raw", "audio", FOLDER[f["book"]], f["book"],
                        os.path.splitext(os.path.basename(f["path"]))[0] + ".m4a")


def convert_one(f):
    src, out = os.path.join(ROOT, f["path"]), m4a_path(f)
    if os.path.exists(out) and os.path.getsize(out) > 0:
        return None
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-vn", "-ac", CHANNELS[f["book"]], "-ar", RATE[f["book"]],
                    "-c:a", "aac_at", "-aac_at_mode", "cbr", "-b:a", BITRATE[f["book"]], "-movflags", "+faststart", out + ".part.m4a"], check=True)
    os.replace(out + ".part.m4a", out)
    return out


def convert(jobs=1):
    """Every file not converted yet, `jobs` at a time (each ffmpeg uses about one core)."""
    from concurrent.futures import ThreadPoolExecutor
    todo = [f for f in catalog() if not (os.path.exists(m4a_path(f)) and os.path.getsize(m4a_path(f)) > 0)]
    print("converting %d files, %d at a time" % (len(todo), jobs), flush=True)
    done = 0
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for out in pool.map(convert_one, todo):
            done += 1
            if out and (done % 10 == 0 or done == len(todo)):
                print("converted %d of %d: %s" % (done, len(todo), os.path.relpath(out, ROOT)), flush=True)
    print("convert done")


def transcribe(which, books=None):
    for i, f in enumerate(catalog(), 1):
        if books and f["book"] not in books:
            continue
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
        try:
            jobs = int(sys.argv[sys.argv.index("--jobs") + 1]) if "--jobs" in sys.argv else 1
        except (IndexError, ValueError):
            jobs = 0
        if jobs < 1:
            sys.exit("--jobs needs a whole number of 1 or more, like --jobs 10")
        convert(jobs)
    elif stage == "transcribe":
        transcribe(sys.argv[2] if len(sys.argv) > 2 else "apple", set(sys.argv[3:]) or None)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
