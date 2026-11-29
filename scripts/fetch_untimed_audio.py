#!/usr/bin/env python3
"""
Recordings with no line timings (spec 3.3), listed in scripts/data/library.json "untimed_tracks": today,
Bhai Manjit Singh Bedi's Dukh Bhanjani Sahib from SikhNet, which is sung and can't drive the highlight.

For each: download from SikhNet (checked against the size listed), convert to AAC .m4a with Apple's
encoder at the source's own sample rate, bitrate and channels, upload to R2 with its sha1, check the
public address, and write data/timings/untimed.json (committed) for build_app_data.py.

Usage:
    python3 scripts/fetch_untimed_audio.py            # fetch, convert, upload, check
    python3 scripts/fetch_untimed_audio.py --check    # only check the public addresses
"""
import json
import os
import subprocess
import sys
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import upload_audio as up  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LIB = os.path.join(ROOT, "scripts", "data", "library.json")
RAW = os.path.join(ROOT, "data", "raw", "audio", "untimed")
OUT = os.path.join(ROOT, "data", "timings", "untimed.json")
USER_AGENT = "AmritBani data pipeline (https://amritbani.app)"


def probe(path, entries):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", entries, "-of", "json", path],
                       capture_output=True, text=True, check=True)
    return json.loads(r.stdout)


def main():
    only_check = "--check" in sys.argv
    tracks = json.load(open(LIB, encoding="utf-8"))["untimed_tracks"]
    os.makedirs(RAW, exist_ok=True)
    out, bad = [], 0
    for t in tracks:
        src = os.path.join(RAW, "%d.mp3" % t["track"])
        m4a = os.path.join(RAW, "%d.m4a" % t["track"])
        if not only_check:
            if not (os.path.exists(src) and os.path.getsize(src) == t["bytes_at_source"]):
                req = urllib.request.Request("https://www.sikhnet.com/gurbani/audio/play/%d" % t["sikhnet_track"],
                                             headers={"User-Agent": USER_AGENT})
                with urllib.request.urlopen(req, timeout=300) as r, open(src + ".part", "wb") as f:
                    f.write(r.read())
                if os.path.getsize(src + ".part") != t["bytes_at_source"]:
                    sys.exit("%d: got %d bytes, expected %d" % (t["track"], os.path.getsize(src + ".part"), t["bytes_at_source"]))
                os.replace(src + ".part", src)
                if os.path.exists(m4a):
                    os.remove(m4a)          # a new source: convert it again (step 9 review, finding 13)
            if not os.path.exists(m4a):
                s = probe(src, "stream=sample_rate,channels,bit_rate")["streams"][0]
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-vn", "-ac", str(s["channels"]),
                                "-ar", str(s["sample_rate"]), "-c:a", "aac_at", "-aac_at_mode", "cbr",
                                "-b:a", str(int(s["bit_rate"])), "-movflags", "+faststart", m4a + ".part.m4a"], check=True)
                os.replace(m4a + ".part.m4a", m4a)
        if only_check and not os.path.exists(m4a):
            # A fresh clone has no local file: check the public address against the size recorded.
            recorded = {r["track"]: r for r in (json.load(open(OUT, encoding="utf-8")) if os.path.exists(OUT) else [])}
            if t["track"] not in recorded:
                sys.exit("%d: no local file and nothing recorded in %s" % (t["track"], OUT))
            status, length, ctype = up.public_size(t["file"])
            ok = status == 200 and length == recorded[t["track"]]["bytes"]
            bad += not ok
            print("%d %s: public %s %s%s" % (t["track"], t["voice"], status, ctype, "" if ok else "  PROBLEM"))
            out.append(recorded[t["track"]])
            continue
        size, digest = os.path.getsize(m4a), up.sha1(m4a)
        if not only_check and up.remote_object(t["file"]) != (size, digest):
            up.aws("s3", "cp", m4a, "s3://%s/%s" % (up.BUCKET, t["file"]), "--content-type", "audio/mp4",
                   "--cache-control", "public, max-age=31536000, immutable", "--metadata", "sha1=" + digest)
        status, length, ctype = up.public_size(t["file"])
        ok = status == 200 and length == size
        bad += not ok
        duration = float(probe(m4a, "format=duration")["format"]["duration"])
        print("%d %s: %.0f s, %.1f MB, public %s %s%s" % (t["track"], t["voice"], duration, size / 1e6, status, ctype, "" if ok else "  PROBLEM"))
        out.append({"track": t["track"], "bani": t["bani"], "voice": t["voice"], "voice_id": t["voice_id"],
                    "lengths": t["lengths"], "file": t["file"], "duration": round(duration, 3), "bytes": size,
                    "source": t["source"], "pass_rate": 0.0, "timed": False, "sha1": digest})
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
