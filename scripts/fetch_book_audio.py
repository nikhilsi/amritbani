#!/usr/bin/env python3
"""
Download the whole-book recordings (spec 4.3, step 7) into data/raw/audio/books/ (not committed).

- Master Darshan Singh Ji, Sri Guru Granth Sahib Ji: archive.org items aggs-00 (an introduction) to
  aggs-56, one MP3 each.
- Master Darshan Singh Ji, Dasam Granth: archive.org items dgs-00 to dgs-57 (part 53 is stored as
  dgs-52_202202), one or more MP3s each, named by what looks like the page each starts on.
- Prof Satnam Singh Sethi, Sri Guru Granth Sahib Ji: 1,430 SikhNet tracks, one per ang
  (scripts/data/sethi_tracks.tsv lists their IDs).

Items are found by creator and checked by title, not just by name: the dgs- names include unrelated
archive.org items. Every archive.org file is checked against its published MD5, and every SikhNet file
against the server's Content-Length. Resumable: a file already on disk and verified is kept.

Writes data/raw/audio/books/files.json: each file's book, voice, source, name, size, seconds, MD5 and
local path.

Usage:
    python3 scripts/fetch_book_audio.py            # everything
    python3 scripts/fetch_book_audio.py sggs dasam  # some of: sggs, dasam, sethi
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "data", "raw", "audio", "books")
SETHI = os.path.join(ROOT, "scripts", "data", "sethi_tracks.tsv")
USER_AGENT = "AmritBani data pipeline (https://amritbani.app)"
SEARCH = "https://archive.org/advancedsearch.php?q=%s&fl%%5B%%5D=identifier&fl%%5B%%5D=title&fl%%5B%%5D=creator&rows=500&output=json"


def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                return json.load(r)
        except Exception as e:
            print("  retry %d for %s: %s" % (attempt + 1, url, e))
            time.sleep(5 * (attempt + 1))
    sys.exit("could not read %s" % url)


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url, path, size=None, digest=None):
    """Download with retries, checked by MD5 when given, else by size. Returns True when fetched now."""
    if os.path.exists(path) and (digest is None or md5(path) == digest) and (size is None or os.path.getsize(path) == size):
        return False
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".part"
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=180) as r, open(tmp, "wb") as f:
                want = int(r.headers.get("Content-Length") or 0) or size
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
            got = os.path.getsize(tmp)
            if want and got != want:
                raise IOError("got %d bytes of %d" % (got, want))
            if digest and md5(tmp) != digest:
                raise IOError("MD5 doesn't match")
            os.replace(tmp, path)
            return True
        except Exception as e:
            print("  retry %d for %s: %s" % (attempt + 1, url, e))
            time.sleep(5 * (attempt + 1))
    sys.exit("could not download %s" % url)


def archive_items(prefix, title_word):
    q = urllib.parse.quote('identifier:%s* AND creator:(Darshan)' % prefix)
    docs = get_json(SEARCH % q)["response"]["docs"]
    items = []
    for d in docs:
        m = re.search(r"\b(\d{2})\b", d.get("title") or "")
        if m and title_word in (d.get("title") or ""):
            items.append((int(m.group(1)), d["identifier"], d["title"]))
    items.sort()
    return items


def fetch_archive(book, prefix, title_word, expected_parts):
    items = archive_items(prefix, title_word)
    numbers = [n for n, _, _ in items]
    if numbers != list(range(expected_parts)):
        sys.exit("%s: expected parts 0 to %d, found %s" % (book, expected_parts - 1, numbers))
    files = []
    for part, ident, title in items:
        meta = get_json("https://archive.org/metadata/%s" % ident)
        for f in meta["files"]:
            if not f["name"].lower().endswith(".mp3"):
                continue
            local = os.path.join(OUT, book, ident, f["name"])
            url = "https://archive.org/download/%s/%s" % (ident, urllib.parse.quote(f["name"]))
            fetched = download(url, local, int(f["size"]), f.get("md5"))
            files.append({"book": book, "voice": "Master Darshan Singh Ji", "part": part, "source": "archive.org",
                          "item": ident, "title": title, "name": f["name"], "bytes": int(f["size"]),
                          "seconds": float(f.get("length") or 0), "md5": f.get("md5"),
                          "path": os.path.relpath(local, ROOT)})
            print("%s part %02d  %-44s %6.1f MB %s" % (book, part, f["name"][:44], int(f["size"]) / 1e6, "fetched" if fetched else "kept"))
    return files


def fetch_sethi():
    files = []
    with open(SETHI, encoding="utf-8") as f:
        rows = [line.rstrip("\n").split("\t") for line in f if line.strip()]
    for track, title, length in rows:
        ang = int(re.search(r"Ang (\d+)", title).group(1))
        local = os.path.join(OUT, "sggs-sethi", "ang_%04d.mp3" % ang)
        fetched = download("https://www.sikhnet.com/gurbani/audio/play/%s" % track, local)
        m, s = (length.split(":") + ["0"])[:2]
        files.append({"book": "sggs-sethi", "voice": "Prof Satnam Singh Sethi", "ang": ang, "source": "SikhNet",
                      "item": track, "title": title, "name": os.path.basename(local), "bytes": os.path.getsize(local),
                      "seconds": int(m) * 60 + int(s), "md5": md5(local), "path": os.path.relpath(local, ROOT)})
        if fetched or ang % 100 == 0:
            print("sethi ang %4d %s" % (ang, "fetched" if fetched else "kept"))
    return files


def main():
    which = set(sys.argv[1:]) or {"sggs", "dasam", "sethi"}
    os.makedirs(OUT, exist_ok=True)
    catalog_path = os.path.join(OUT, "files.json")
    catalog = json.load(open(catalog_path)) if os.path.exists(catalog_path) else []
    keep = [f for f in catalog if {"sggs-dgs": "sggs", "dasam-dgs": "dasam", "sggs-sethi": "sethi"}[f["book"]] not in which]
    if "sggs" in which:
        keep += fetch_archive("sggs-dgs", "aggs-", "Sri Aad Guru Granth Sahib", 57)
    if "dasam" in which:
        keep += fetch_archive("dasam-dgs", "dgs-", "Sri Dasam Guru Granth Sahib", 58)
    if "sethi" in which:
        keep += fetch_sethi()
    with open(catalog_path, "w", encoding="utf-8") as f:
        json.dump(keep, f, ensure_ascii=False, indent=1)
    by_book = {}
    for f in keep:
        b = by_book.setdefault(f["book"], [0, 0, 0.0])
        b[0] += 1; b[1] += f["bytes"]; b[2] += f["seconds"]
    for book, (n, size, secs) in sorted(by_book.items()):
        print("%-11s %4d files, %5.2f GB, %5.1f hours" % (book, n, size / 1e9, secs / 3600))


if __name__ == "__main__":
    main()
