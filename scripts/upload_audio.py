#!/usr/bin/env python3
"""
Copy the daily-bani recordings to AmritBani's Cloudflare R2 bucket (spec 4.2, 4.3), then check that
each one answers at its public address, https://audio.amritbani.app/<file>.

Uploads every track in data/timings/tracks.json whose import passed, from data/raw/audio/khalis/,
after checking each file against the sha1 fetch_khalis.py recorded. The sha1 is stored on the object
as metadata; a file already in the bucket at the same size and sha1 is skipped.

Uses the aws command-line tool with the "amritbani-r2" profile, which holds the bucket's access key
(never in this repo). Nothing goes to Amazon: R2 speaks the same upload protocol, and the endpoint
below is Cloudflare's.

Usage:
    python3 scripts/upload_audio.py            # upload and check
    python3 scripts/upload_audio.py --check    # only check the public addresses
"""
import hashlib
import json
import os
import subprocess
import sys
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CATALOG = os.path.join(ROOT, "data", "timings", "tracks.json")
LOCAL = os.path.join(ROOT, "data", "raw", "audio", "khalis")
BUCKET = "amritbani-audio"
ENDPOINT = "https://58ada9261161c4454f308218ac672f8c.r2.cloudflarestorage.com"
PROFILE = "amritbani-r2"
PUBLIC = "https://audio.amritbani.app/"


def aws(*args, check=True):
    return subprocess.run(["aws", *args, "--endpoint-url", ENDPOINT, "--profile", PROFILE],
                          capture_output=True, text=True, check=check)


def remote_object(key):
    """(size, sha1 from our metadata) for an object in the bucket, or (None, None)."""
    r = aws("s3api", "head-object", "--bucket", BUCKET, "--key", key, check=False)
    if r.returncode != 0:
        return None, None
    head = json.loads(r.stdout)
    return head.get("ContentLength"), (head.get("Metadata") or {}).get("sha1")


def sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def public_size(key):
    req = urllib.request.Request(PUBLIC + key, method="HEAD", headers={"User-Agent": "AmritBani upload check"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, int(r.headers.get("Content-Length") or 0), r.headers.get("Content-Type")
    except urllib.error.HTTPError as e:
        return e.code, 0, None


def main():
    only_check = "--check" in sys.argv
    tracks = [t for t in json.load(open(CATALOG, encoding="utf-8")) if t["status"] == "passed"]
    bad = 0
    for t in tracks:
        key, path = t["file"], os.path.join(LOCAL, "%d.m4a" % t["track"])
        size, digest = os.path.getsize(path), sha1(path)
        if digest != t["sha1"]:
            sys.exit("%s doesn't match the checksum fetch_khalis.py recorded; refetch before uploading" % path)
        if not only_check:
            # Skip only when the bucket holds this exact file: same size and the sha1 we stored with it.
            # A changed file under the same name would otherwise sit behind a year-long cache.
            if remote_object(key) == (size, digest):
                action = "already there"
            else:
                aws("s3", "cp", path, "s3://%s/%s" % (BUCKET, key), "--content-type", "audio/mp4",
                    "--cache-control", "public, max-age=31536000, immutable", "--metadata", "sha1=" + digest)
                action = "uploaded"
        else:
            action = "checked"
        status, length, ctype = public_size(key)
        ok = status == 200 and length == size
        bad += not ok
        print("%-14s %-20s %6.1f MB  public %s %s%s" % (action, key, size / 1e6, status, ctype,
                                                        "" if ok else "  SIZE MISMATCH" if status == 200 else "  NOT SERVED"))
    print("%d tracks, %d problems" % (len(tracks), bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
