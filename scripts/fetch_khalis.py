#!/usr/bin/env python3
"""
Download Khalis Foundation's recordings of the daily banis (spec 4.2, 4.3).

Reads Khalis's public audio list for each bani in the sets (users.khalis.net/audios/<bani id>) and
downloads every track (.m4a) and its timing file (.json) into data/raw/audio/khalis/ (not committed).
A track listed under several lengths downloads once. Resumable: a file already on disk with the
listed size is kept.

Writes data/raw/audio/khalis/tracks.json: one entry per track with its bani, voice, lengths, source
links, duration, and the local file names and sizes.

Usage:
    python3 scripts/fetch_khalis.py
"""
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "data", "raw", "audio", "khalis")
LIB = os.path.join(ROOT, "scripts", "data", "library.json")
MANIFEST_URL = "https://users.khalis.net/audios/%d"
# Khalis's length names, mapped to BaniDB's (spec 4.3): short is SGPC, long is Taksal, xlong is Buddha Dal.
LENGTHS = {"short": "sgpc", "medium": "medium", "long": "taksal", "xlong": "buddhaDal"}
USER_AGENT = "AmritBani data pipeline (https://amritbani.app)"


def get(url, timeout=60):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def remote_size(url):
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=60) as r:
        return int(r.headers.get("Content-Length") or 0) or None


def download(url, path, keep_existing=True):
    """Download to path through a temporary file, checked against the server's Content-Length (a
    connection cut short doesn't raise in urllib). A file already on disk at the server's size is kept
    when keep_existing. Returns the size in bytes."""
    want = remote_size(url)
    if keep_existing and os.path.exists(path) and want and os.path.getsize(path) == want:
        return want
    tmp = path + ".part"
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
            got = os.path.getsize(tmp)
            if want and got != want:
                raise IOError("got %d bytes of %d" % (got, want))
            os.replace(tmp, path)
            return got
        except Exception as e:  # network hiccups: wait and retry
            print("  retry %d for %s: %s" % (attempt + 1, url, e))
            time.sleep(3 * (attempt + 1))
    sys.exit("could not download %s" % url)


def sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    os.makedirs(os.path.join(OUT, "manifests"), exist_ok=True)
    lib = json.load(open(LIB, encoding="utf-8"))
    bani_ids = sorted({b for s in lib["sets"] for b in s["banis"]})
    tracks = {}
    for bid in bani_ids:
        try:
            raw = get(MANIFEST_URL % bid)
        except urllib.error.HTTPError as e:
            if e.code == 404:   # Khalis has no recording of this bani (Dukh Bhanjani Sahib, spec 4.3)
                print("bani %d: no Khalis recording" % bid)
                continue
            raise
        with open(os.path.join(OUT, "manifests", "%03d.json" % bid), "wb") as f:
            f.write(raw)
        data = json.loads(raw).get("data") or {}
        for kh_len, entry in data.items():
            for a in (entry or {}).get("artists") or []:
                t = tracks.setdefault(a["trackId"], {
                    "track": a["trackId"], "bani": bid, "voice": a["name"], "voice_id": a["artistId"],
                    "lengths": [], "link": a["link"], "timing_link": a.get("lyricsUrl"),
                    "duration": a.get("durationSeconds"), "size_mb": a.get("sizeMb")})
                if t["bani"] != bid:
                    sys.exit("track %d is listed under two banis (%d and %d)" % (a["trackId"], t["bani"], bid))
                t["lengths"].append(LENGTHS.get(kh_len, kh_len))
        print("bani %d: %d tracks so far" % (bid, len(tracks)))

    total = 0
    for i, t in enumerate(sorted(tracks.values(), key=lambda t: t["track"]), 1):
        audio = os.path.join(OUT, "%d.m4a" % t["track"])
        timing = os.path.join(OUT, "%d.json" % t["track"])
        t["bytes"] = download(t["link"], audio)
        t["sha1"] = sha1(audio)
        t["file"] = os.path.basename(audio)
        if t.get("timing_link"):
            download(t["timing_link"], timing, keep_existing=False)   # small, and Khalis may correct them
            t["timing_file"] = os.path.basename(timing)
        total += t["bytes"]
        print("%2d/%d  %d  bani %3d  %-24s %-28s %6.1f MB" % (i, len(tracks), t["track"], t["bani"], t["voice"],
                                                             ",".join(t["lengths"]), t["bytes"] / 1e6))
    with open(os.path.join(OUT, "tracks.json"), "w", encoding="utf-8") as f:
        json.dump(sorted(tracks.values(), key=lambda t: t["track"]), f, ensure_ascii=False, indent=1)
    print("%d tracks, %.0f MB, written to %s" % (len(tracks), total / 1e6, os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
