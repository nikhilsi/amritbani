#!/usr/bin/env python3
"""
Pull the Gurbani text AmritBani needs from BaniDB's public API into data/raw/banidb/ (not committed).

What it fetches:
  - /v2/banis            the list of banis          -> banis.json
  - /v2/banis/{id}       every bani's lines         -> banis/{id:03d}.json
  - /v2/raags            raag sections               -> raags.json
  - /v2/angs/{n}/G       Sri Guru Granth Sahib Ji    -> G/{n:04d}.json   (angs 1 to 1430)
  - /v2/angs/{n}/D       Dasam Granth                -> D/{n:04d}.json   (pages 1 to 1428)

It resumes: a file that already holds valid data is skipped. It paces itself under BaniDB's
per-address limit and backs off on HTTP 429 or a server error. It writes fetch_info.json last,
with the fetch date and counts, which build_app_data.py stamps into the data version.

Pure standard library. Usage:
    python3 scripts/fetch_banidb.py            # fetch everything missing
    python3 scripts/fetch_banidb.py --only G   # one part: banis, raags, G or D
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "data", "raw", "banidb")
API = "https://api.banidb.com/v2"
HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; data-pipeline)", "Accept": "application/json"}
PAUSE = 0.7            # seconds between requests: about 85 a minute, under BaniDB's 100 a minute
RETRIES = 6
PAGES = {"G": 1430, "D": 1428}


def get(url):
    delay = 5.0
    for attempt in range(1, RETRIES + 1):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 504) and attempt < RETRIES:
                print("  %s: HTTP %d, waiting %.0f s" % (url, e.code, delay), flush=True)
                time.sleep(delay)
                delay *= 2
                continue
            raise
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as e:
            if attempt < RETRIES:
                print("  %s: %s, waiting %.0f s" % (url, e, delay), flush=True)
                time.sleep(delay)
                delay *= 2
                continue
            raise


def valid(path, key):
    if not os.path.exists(path):
        return False
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        return bool(data.get(key)) if isinstance(data, dict) else bool(data)
    except (json.JSONDecodeError, OSError):
        return False


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    os.replace(tmp, path)


def fetch(path, url, key):
    if valid(path, key):
        return "skip"
    save(path, get(url))
    time.sleep(PAUSE)
    return "new"


def main():
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    counts = {}

    if only in (None, "banis"):
        listing = os.path.join(OUT, "banis.json")
        fetch(listing, API + "/banis", None)
        with open(listing, encoding="utf-8") as f:
            ids = [b["ID"] for b in json.load(f)]
        new = 0
        for i, bid in enumerate(ids, 1):
            new += fetch(os.path.join(OUT, "banis", "%03d.json" % bid), "%s/banis/%d" % (API, bid), "verses") == "new"
            if i % 20 == 0:
                print("banis: %d of %d" % (i, len(ids)), flush=True)
        counts["banis"] = len(ids)
        print("banis: %d (%d new)" % (len(ids), new), flush=True)

    if only in (None, "raags"):
        fetch(os.path.join(OUT, "raags.json"), API + "/raags", None)
        print("raags: done", flush=True)

    for src, last in PAGES.items():
        if only not in (None, src):
            continue
        new = 0
        for n in range(1, last + 1):
            new += fetch(os.path.join(OUT, src, "%04d.json" % n), "%s/angs/%d/%s" % (API, n, src), "page") == "new"
            if n % 100 == 0:
                print("%s: %d of %d" % (src, n, last), flush=True)
        counts[src] = last
        print("%s: %d pages (%d new)" % (src, last, new), flush=True)

    if only is None:
        save(os.path.join(OUT, "fetch_info.json"),
             {"fetched_at": datetime.now(timezone.utc).isoformat(timespec="seconds"), "api": API, "counts": counts})
        print("fetch_info.json written", flush=True)


if __name__ == "__main__":
    main()
