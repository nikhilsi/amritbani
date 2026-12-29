#!/usr/bin/env python3
"""
Upload Listen's kirtan model (#689) to R2, where the app downloads it on first use (Nikhil, Dec 1: on our R2,
like the audio).

The model: the Core ML copy made by scripts/trials/2026-12-01-kirtan/coreml_convert.py --fp32, with 8-bit
weights and 32-bit math (data/raw/tools/kirtan-model/kirtan-int8-fp32.mlpackage, not committed), and its
vocabulary (edge-vocab.json). Version 1 had 16-bit math, whose output came back as all zeros in the iOS
Simulator's processor-only Core ML (Dec 1); version 2 is right there and on the Mac's every compute unit. Its
source: karansea/indicconformer-stt-pa-ctc-shabad-preview (MIT), Hugging Face revision 5fd2e89e.

Writes to the bucket, under models/<VERSION>/:
- each file of the package, and the vocabulary, with a year-long cache (a new model gets a new VERSION);
- manifest.json last, listing each file's path, size and SHA-256. The app holds its own copy of that list
  (KirtanModelStore.files, with VERSION as KirtanModelStore.version), so a new version means updating both.
Then checks every public address answers with the right size.

Uses the aws command-line tool with the "amritbani-r2" profile, as upload_audio.py does.

Usage: python3 -I scripts/upload_kirtan_model.py [android]

With "android": the Android app's copy instead (#675), one LiteRT file made by
scripts/trials/2026-12-28-android-model/convert.py, kept in data/raw/tools/kirtan-model-android (not committed). Its size
and SHA-256 go into the Android app's KirtanModelStore.kt.
"""
import hashlib
import json
import os
import sys
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import upload_audio as up  # noqa: E402

ROOT = up.ROOT
MODEL_DIR = os.path.join(ROOT, "data", "raw", "tools", "kirtan-model")
VERSION = "kirtan-v2"
PREFIX = "models/%s/" % VERSION
SOURCE = {"model": "karansea/indicconformer-stt-pa-ctc-shabad-preview", "revision": "5fd2e89e3a43d31f47b0fb55fdce5ed50a91283f",
          "license": "MIT", "converted_by": "scripts/trials/2026-12-01-kirtan/coreml_convert.py"}
if sys.argv[1:] == ["android"]:
    MODEL_DIR = os.path.join(ROOT, "data", "raw", "tools", "kirtan-model-android")
    VERSION = "kirtan-android-v1"
    PREFIX = "models/%s/" % VERSION
    SOURCE = dict(SOURCE, converted_by="scripts/trials/2026-12-28-android-model/convert.py")
TYPES = {".json": "application/json", ".bin": "application/octet-stream", ".mlmodel": "application/octet-stream"}


def files():
    """(path in the bucket under PREFIX, local path): the package's files, then the vocabulary."""
    if VERSION == "kirtan-android-v1":
        return [("kirtan-int8.tflite", os.path.join(MODEL_DIR, "kirtan-int8.tflite"))]
    pkg = os.path.join(MODEL_DIR, "kirtan-int8-fp32.mlpackage")
    out = []
    for d, _, names in os.walk(pkg):
        for n in sorted(names):
            local = os.path.join(d, n)
            out.append(("kirtan.mlpackage/" + os.path.relpath(local, pkg), local))
    out.append(("edge-vocab.json", os.path.join(MODEL_DIR, "edge-vocab.json")))
    return sorted(out)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    entries = []
    for rel, local in files():
        entries.append({"path": rel, "bytes": os.path.getsize(local), "sha256": sha256(local)})
        ext = os.path.splitext(local)[1]
        up.aws("s3", "cp", local, "s3://%s/%s%s" % (up.BUCKET, PREFIX, rel),
               "--content-type", TYPES.get(ext, "application/octet-stream"),
               "--cache-control", "public, max-age=31536000, immutable")
        print("uploaded %s (%.1f MB)" % (rel, entries[-1]["bytes"] / 1e6), flush=True)
    manifest = {"version": VERSION, "source": SOURCE, "files": entries, "bytes": sum(e["bytes"] for e in entries)}
    path = os.path.join(MODEL_DIR, "manifest.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
        fh.write("\n")
    up.aws("s3", "cp", path, "s3://%s/%smanifest.json" % (up.BUCKET, PREFIX), "--content-type", "application/json",
           "--cache-control", "public, max-age=300")
    bad = 0
    for e in entries + [{"path": "manifest.json", "bytes": os.path.getsize(path)}]:
        url = up.PUBLIC + PREFIX + e["path"]
        req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": "AmritBani data pipeline (https://amritbani.app)"})
        with urllib.request.urlopen(req, timeout=30) as r:
            size = int(r.headers.get("Content-Length", -1))
        ok = size == e["bytes"]
        bad += not ok
        print("%s %s %d bytes" % ("ok " if ok else "BAD", url, size))
    print("total %.1f MB in %d files" % (manifest["bytes"] / 1e6, len(entries)))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
