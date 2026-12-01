#!/usr/bin/env python3
"""
Build AmritBani's bundled data from the BaniDB pull in data/raw/banidb/ (spec 2, 4.1, 4.2).

Writes data/app/ (not committed; the Xcode build copies it into the app):
  pages/G/0001.json ... pages/D/1428.json   one file per ang and Dasam Granth page
  index.json        every line ID with its source and page, sorted by ID
  banis/NNN.json    each bani as a list of line IDs with the four length flags
  bani_only.json    the full lines that exist only in banis (titles, headings, Ardas)
  search.json       first letters, Roman letters and English per book line
  kirtan.json       Listen's search data (#689): per book line with sound keys, its ID, its shabad and
                    its words as sound keys (audio_tools.line_keys), the same lines and keys the Mac
                    kirtan trials searched (scripts/trials/2026-12-01-kirtan/search.py)
  library.json      sets, bani list and groups, raag sections, Dasam compositions
  version.json      data version, fetch date and counts

Writes data/manifest/lines.tsv (committed): line ID, source, page and a short hash of the
Gurmukhi, so validate_app_data.py can report what changed on the next fetch.

One ID per line: a book line keeps its BaniDB book verse ID. A bani line is matched to its book
line by page, text and order, trying Sri Guru Granth Sahib Ji (G) and then the Dasam Granth (D).
A bani line with no book line must be declared in scripts/data/library.json ("bani_only"), and
gets the ID BANI_ONLY_BASE + its bani verse ID. Any other unmatched line stops the build.

Usage:
    python3 scripts/build_app_data.py             # build
    python3 scripts/build_app_data.py --report    # build and print the reports, even with unmatched lines
"""

import hashlib
import json
import os
import re
import shutil
import sys
from datetime import datetime, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RAW = os.path.join(ROOT, "data", "raw", "banidb")
OUT = os.path.join(ROOT, "data", "app")
LIB = os.path.join(ROOT, "scripts", "data", "library.json")
MANIFEST = os.path.join(ROOT, "data", "manifest", "lines.tsv")
PAGES = {"G": 1430, "D": 1428}
BANI_ONLY_BASE = 1_000_000
AUDIO_BASE_URL = "https://audio.amritbani.app/"
# The whole-book voices (spec 4.3), with voice IDs clear of Khalis's: Master Darshan Singh Ji for both
# books, Prof Satnam Singh Sethi as the alternate for Sri Guru Granth Sahib Ji.
BOOK_VOICES = (("sggs-dgs", 101), ("dasam-dgs", 101), ("sggs-sethi", 102))
LANGS = ("en", "hi", "pu")
WORD_MEANINGS = "pss"          # BaniDB's Punjabi word meanings: kept apart from the translations


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dump(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))


def norm(text):
    return re.sub(r"\s+", " ", text or "").strip()


def translations(v):
    """{lang: {key: text}} for the three languages, empty ones left out. Word meanings apart."""
    tr = v.get("translation") or {}
    out, meanings = {}, None
    for lang in LANGS:
        got = {}
        for key, val in (tr.get(lang) or {}).items():
            text = val.get("unicode") if isinstance(val, dict) else val
            text = norm(text)
            if not text:
                continue
            if lang == "pu" and key == WORD_MEANINGS:
                meanings = text
                continue
            got[key] = text
        if got:
            out[lang] = got
    return out, meanings


def slim(v, drops):
    """A line as the app reads it. Short keys keep the bundle small."""
    tl = v.get("transliteration") or {}
    trans, meanings = translations(v)
    for lang, keys in drops.items():
        for key in keys:
            trans.get(lang, {}).pop(key, None)
    trans = {k: d for k, d in trans.items() if d}
    line = {"id": v["verseId"], "g": norm((v.get("verse") or {}).get("unicode")),
            "r": norm(tl.get("english")), "h": norm(tl.get("hindi"))}
    vis = ((v.get("visraam") or {}).get("sttm")) or []
    if vis:
        # BaniDB gives some word positions as strings ("0"); the app wants numbers.
        line["v"] = [[int(x["p"]), x["t"]] for x in vis]
    if v.get("shabadId") is not None:
        line["s"] = v["shabadId"]
    if (v.get("writer") or {}).get("writerId") is not None:
        line["w"] = v["writer"]["writerId"]
    if (v.get("raag") or {}).get("raagId") is not None:
        line["rg"] = v["raag"]["raagId"]
    if trans:
        line["t"] = trans
    if meanings:
        line["pm"] = meanings
    return line


def first_letters(gurmukhi):
    out = []
    for tok in gurmukhi.split():
        for ch in tok:
            if "ਅ" <= ch <= "ਹ" or ch in "ਖ਼ਗ਼ਜ਼ੜਫ਼ੲੳੴ":
                out.append(ch)
                break
    return "".join(out)


def roman_key(roman):
    """Lowercase Roman letters and spaces, with BaniDB's nasal mark "(n)" kept as "~": search reads it
    as an n, and the loose outline drops it, so "amrit" finds "a(n)mirat" (step 9 review, finding 3)."""
    return re.sub(r"[^a-z~ ]", "", roman.lower().replace("(n)", "~")).strip()


def main():
    report_only = "--report" in sys.argv
    lib = load(LIB)
    drops = lib.get("drop_translations") or {}
    declared = {int(b): set(ids) for b, ids in (lib.get("bani_only") or {}).items()}
    fetch_info = load(os.path.join(RAW, "fetch_info.json"))

    if os.path.isdir(OUT):
        shutil.rmtree(OUT)

    # Pass 1: the books.
    page_text = {}                 # (src, page) -> [(normalized gurmukhi, id), ...]
    index, manifest, search = [], [], {"ids": [], "fl": [], "r": [], "en": []}
    kirtan = {"ids": [], "s": [], "w": []}
    pair_seen, pair_same = {}, {}
    counts = {}
    raag_angs = {}                 # raag ID -> [first ang, last ang], from the lines themselves
    for src, last in PAGES.items():
        n_lines = 0
        for page in range(1, last + 1):
            raw = load(os.path.join(RAW, src, "%04d.json" % page)).get("page") or []
            lines = []
            for v in raw:
                full, _ = translations(v)
                for lang, d in full.items():
                    keys = sorted(d)
                    for i, a in enumerate(keys):
                        for b in keys[i + 1:]:
                            k = (lang, a, b)
                            pair_seen[k] = pair_seen.get(k, 0) + 1
                            pair_same[k] = pair_same.get(k, 0) + (d[a] == d[b])
                line = slim(v, drops)
                lines.append(line)
                if src == "G" and line.get("rg"):
                    span = raag_angs.setdefault(line["rg"], [page, page])
                    span[0], span[1] = min(span[0], page), max(span[1], page)
                index.append([line["id"], src, page])
                manifest.append("%d\t%s\t%d\t%s" % (line["id"], src, page,
                                                    hashlib.sha1(line["g"].encode("utf-8")).hexdigest()[:12]))
                en = line.get("t", {}).get("en", {})
                search["ids"].append(line["id"])
                search["fl"].append(first_letters(line["g"]))
                search["r"].append(roman_key(line["r"]))
                # Every English translation, so a search finds the words of whichever translator the reader
                # shows (step 9 review, finding 2: indexing only BaniDB's first missed the default one).
                search["en"].append(" / ".join(t for t in en.values() if t).lower())
                words = at.line_keys(line["r"])
                if words:
                    kirtan["ids"].append(line["id"])
                    kirtan["s"].append(line["s"])
                    kirtan["w"].append(" ".join(words))
            page_text[(src, page)] = [(l["g"], l["id"]) for l in lines]
            dump(os.path.join(OUT, "pages", src, "%04d.json" % page), {"source": src, "page": page, "lines": lines})
            n_lines += len(lines)
        counts[src] = n_lines
        print("%s: %d pages, %d lines" % (src, last, n_lines))

    ids = [x[0] for x in index]
    dupes = len(ids) - len(set(ids))
    if dupes:
        print("WARNING: %d line IDs appear on more than one page" % dupes)
    index.sort()
    dump(os.path.join(OUT, "index.json"), {"ids": [x[0] for x in index], "src": [x[1] for x in index],
                                           "page": [x[2] for x in index]})
    dump(os.path.join(OUT, "search.json"), search)
    dump(os.path.join(OUT, "kirtan.json"), kirtan)

    # Pass 2: the banis.
    bani_list = load(os.path.join(RAW, "banis.json"))
    unmatched, bani_only, bani_summ = [], {}, []
    for b in bani_list:
        bid = b["ID"]
        data = load(os.path.join(RAW, "banis", "%03d.json" % bid))
        last_idx = {}
        out_lines, matched = [], 0
        for item in data.get("verses") or []:
            v = item["verse"]
            text = norm((v.get("verse") or {}).get("unicode"))
            page = v.get("pageNo")
            found = None
            if page:
                for src in ("G", "D"):
                    cands = page_text.get((src, page))
                    if not cands:
                        continue
                    hits = [i for i, (t, _) in enumerate(cands) if t == text]
                    if not hits:
                        continue
                    after = [i for i in hits if i > last_idx.get((src, page), -1)]
                    i = after[0] if after else hits[0]
                    last_idx[(src, page)] = i
                    found = cands[i][1]
                    break
            if found is not None:
                lid = found
                matched += 1
            elif v["verseId"] in declared.get(bid, set()):
                lid = BANI_ONLY_BASE + v["verseId"]
                bani_only[str(lid)] = slim(dict(v, verseId=lid), drops)
            else:
                lid = None
                unmatched.append((bid, b.get("transliteration") or b.get("token"), v["verseId"], page, text))
            out_lines.append({"id": lid, "len": [item.get("existsSGPC", 0), item.get("existsMedium", 0),
                                                 item.get("existsTaksal", 0), item.get("existsBuddhaDal", 0)],
                              "hd": item.get("header", 0), "pg": item.get("paragraph")})
        info = data.get("baniInfo") or {}
        dump(os.path.join(OUT, "banis", "%03d.json" % bid),
             {"id": bid, "name": {"g": info.get("unicode") or b.get("gurmukhiUni"), "r": info.get("english") or b.get("transliteration")},
              "lines": out_lines})
        bani_summ.append({"id": bid, "g": b.get("gurmukhiUni"), "r": b.get("transliteration"),
                          "h": (b.get("transliterations") or {}).get("hindi"), "lines": len(out_lines), "matched": matched})
    dump(os.path.join(OUT, "bani_only.json"), bani_only)

    # Library and version.
    # Raag sections: BaniDB's list, with ang ranges taken from the lines (its "RaagWithPage" text is
    # malformed for one raag) and English names spelled to match the bani names.
    raag_names = lib.get("raag_names_en") or {}
    raag_names_g = lib.get("raag_names_g") or {}
    raags = sorted(({"id": r["RaagID"], "g": raag_names_g.get(str(r["RaagID"])) or norm(r.get("RaagUnicode")),
                     "e": raag_names.get(str(r["RaagID"])) or r.get("RaagEnglish"),
                     "angs": raag_angs[r["RaagID"]]}
                    for r in load(os.path.join(RAW, "raags.json")).get("rows") or [] if r["RaagID"] in raag_angs),
                   key=lambda r: (r["angs"][0], r["id"]))
    names_en = lib.get("bani_names_en") or {}
    dump(os.path.join(OUT, "library.json"), {
        "sets": lib.get("sets", []), "bani_groups": lib.get("bani_groups", []),
        "banis": [{"id": s["id"], "g": s["g"], "r": s["r"], "h": s["h"], "e": names_en.get(str(s["id"]))} for s in bani_summ],
        "raags": raags, "dasam_compositions": lib.get("dasam_compositions", []),
        "translators": lib.get("translators", {})})
    version = {"data_version": fetch_info["fetched_at"][:10], "fetched_at": fetch_info["fetched_at"],
               "built_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
               "lines": counts, "banis": len(bani_list), "bani_only_lines": len(bani_only)}
    dump(os.path.join(OUT, "version.json"), version)

    # Recordings and their line timings (spec 4.3, 4.4): import_timings.py writes data/timings/, which
    # is committed; the app gets the tracks that passed the import and their timing files.
    timings_dir = os.path.join(ROOT, "data", "timings")
    catalog_path = os.path.join(timings_dir, "tracks.json")
    if os.path.exists(catalog_path):
        tracks = [t for t in load(catalog_path) if t.get("status") == "passed"]
        keep = ("track", "bani", "voice", "voice_id", "lengths", "file", "duration", "bytes", "source", "pass_rate")
        # Recordings with no line timings (spec 3.3; fetch_untimed_audio.py): they play with the text shown
        # and nothing lit.
        untimed_path = os.path.join(timings_dir, "untimed.json")
        untimed = load(untimed_path) if os.path.exists(untimed_path) else []
        dump(os.path.join(OUT, "audio.json"), {"base_url": AUDIO_BASE_URL,
                                               "tracks": [{k: t[k] for k in keep} for t in tracks]
                                               + [dict({k: t[k] for k in keep}, timed=False) for t in untimed]})
        os.makedirs(os.path.join(OUT, "timings"), exist_ok=True)
        for t in tracks:
            name = "%d.json" % t["track"]
            shutil.copy(os.path.join(timings_dir, name), os.path.join(OUT, "timings", name))
        print("audio: %d tracks with timings, %d without" % (len(tracks), len(untimed)))

        # The whole books (step 7, align_book_audio.py): each book's index in books/<key>.json and its
        # recordings' timings beside the daily ones, in the same form.
        catalog = load(os.path.join(OUT, "audio.json"))
        catalog["books"] = []
        os.makedirs(os.path.join(OUT, "books"), exist_ok=True)
        for key, voice_id in BOOK_VOICES:
            path = os.path.join(timings_dir, "books", "%s.json" % key)
            if not os.path.exists(path):
                continue
            b = load(path)
            dump(os.path.join(OUT, "books", "%s.json" % key), {
                "key": key, "source": b["source"], "voice": b["voice"], "voice_id": voice_id,
                "recordings": [{k: r[k] for k in ("track", "file", "source", "duration", "bytes", "first_line", "last_line", "pages", "pass_rate")}
                               for r in b["recordings"]],
                "page_starts": b["page_starts"]})
            for r in b["recordings"]:
                shutil.copy(os.path.join(timings_dir, "books", key, "%d.json" % r["track"]),
                            os.path.join(OUT, "timings", "%d.json" % r["track"]))
            lines = sum(r["lines"] for r in b["recordings"])
            lit = sum(r["lit"] for r in b["recordings"])
            catalog["books"].append({"key": key, "source": b["source"], "voice": b["voice"], "voice_id": voice_id,
                                     "recordings": len(b["recordings"]), "bytes": sum(r["bytes"] for r in b["recordings"]),
                                     "duration": round(sum(r["duration"] for r in b["recordings"]), 1),
                                     "pass_rate": round(lit / max(1, lines), 3)})
            print("audio: %s, %d recordings, %.1f%% of lines lit" % (key, len(b["recordings"]), 100 * lit / max(1, lines)))
        dump(os.path.join(OUT, "audio.json"), catalog)

    # Reports.
    print("banis: %d, lines matched to the books: %d of %d, declared bani-only: %d, unmatched: %d"
          % (len(bani_list), sum(s["matched"] for s in bani_summ), sum(s["lines"] for s in bani_summ),
             len(bani_only), len(unmatched)))
    print("translation pairs that are mostly identical (lines where both exist):")
    for k in sorted(pair_seen, key=lambda k: -pair_same[k] / pair_seen[k]):
        rate = pair_same[k] / pair_seen[k]
        if rate >= 0.5 and pair_seen[k] >= 100:
            print("  %s: %s = %s on %.1f%% of %d lines" % (k[0], k[1], k[2], 100 * rate, pair_seen[k]))
    if unmatched:
        by_bani = {}
        for bid, name, vid, page, text in unmatched:
            by_bani.setdefault(bid, []).append((vid, page, text))
        print("unmatched bani lines (declare them in library.json bani_only if they truly exist only in the bani):")
        for bid, rows in by_bani.items():
            print("  bani %d: %d lines" % (bid, len(rows)))
            for vid, page, text in rows[:6]:
                print("    verse %d, page %s: %s" % (vid, page, text[:70]))
        print("suggested bani_only: " + json.dumps({str(b): [r[0] for r in rows] for b, rows in by_bani.items()}))

    if not report_only:
        os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
        with open(MANIFEST, "w", encoding="utf-8") as f:
            f.write("\n".join(sorted(manifest, key=lambda r: int(r.split("\t")[0]))) + "\n")
        if unmatched:
            print("BUILD STOPPED: %d bani lines have no book line and are not declared." % len(unmatched))
            sys.exit(1)
    print("data version %s written to data/app/" % version["data_version"])


if __name__ == "__main__":
    main()
