#!/usr/bin/env python3
"""
Checks the hand-made parts of scripts/data/library.json against BaniDB's own text (Dec 6, 2026), in place of the
Gurmukhi reader planned before launch:

1. Each Dasam Granth composition's start page holds that composition's own opening (its title line, or its
   first line where BaniDB has no title), in BaniDB's text of that page.
2. Every bani in a group named for a book comes from that book: by BaniDB's source for each line, or, where
   BaniDB gives none, by finding the bani's lines in that book's pages.
3. Every bani is in some group, and every set's banis have English names.

The English names themselves are a judgment, not a check: they were compared by hand with BaniDB's
transliterations on Dec 6 (docs/testing/library-check-2026-12-06.md).

Reads data/raw/banidb (BaniDB's pages and banis, fetched by fetch_banidb.py). Exits 1 on any failure.
Usage: python3 -I scripts/check_library.py
"""
import json
import os
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw", "banidb")
LIBRARY = os.path.join(ROOT, "scripts", "data", "library.json")

# Words in each composition's opening, as BaniDB spells them on its start page.
OPENINGS = {
    "Jaap Sahib": "ਜਾਪੁ",
    "Akal Ustat": "ਅਕਾਲ ਉਸਤਤ",
    "Bachitar Natak": "ਬਚਿਤ੍ਰ ਨਾਟਕ",
    "Chandi Charitar Ukti Bilas": "ਉਕਤਿ ਬਿਲਾਸ",
    "Chandi Charitar": "ਅਥ ਚੰਡੀ ਚਰਿਤ੍ਰ ਲਿਖ੍ਯਤੇ",
    "Chandi di Var": "ਚੰਡੀ ਦੀ ਵਾਰ",
    "Gian Prabodh": "ਗਿਆਨ ਪ੍ਰਬੋਧ",
    "Chaubis Avtar": "ਚਉਬੀਸ ਅਉਤਾਰ",
    "Brahma Avtar": "ਬ੍ਰਹਮਾ ਅਵਤਾਰ",
    "Rudra Avtar": "ਰੁਦ੍ਰ ਅਵਤਾਰ",
    "Shabad Hazare Patshahi 10": "ਸਬਦ ॥",
    "33 Savaiye": "ਜਾਗਤ ਜੋਤਿ ਜਪੈ",
    "Khalsa Mahima": "ਜੁੱਧ ਜਿਤੇ ਇਨਹੀ ਕੇ ਪ੍ਰਸਾਦਿ",
    "Shastar Naam Mala": "ਸਸਤ੍ਰ ਨਾਮ ਮਾਲਾ",
    "Charitropakhyan": "ਪਖ੍ਯਾਨ ਚਰਿਤ੍ਰ",
    "Zafarnama": "ਜ਼ਫ਼ਰਨਾਮਹ",
    "Hikayats": "ਹਿਕਾਇਤਾ",
}
# Groups named for a book, and the book's BaniDB source.
BOOK_GROUPS = {
    "From Sri Guru Granth Sahib Ji": "G",
    "Saloks and Savaiye": "G",
    "Vaars": "G",
    "Bhagat Bani by raag": "G",
    "From the Dasam Granth": "D",
}


def same_letters(text):
    """Gurmukhi letters with a dot (ਜ਼, ਫ਼) can be stored as one character or two; compare them alike."""
    return unicodedata.normalize("NFD", text)


def page_lines(source, page):
    with open(os.path.join(RAW, source, "%04d.json" % page)) as f:
        return [item["verse"]["unicode"] for item in json.load(f)["page"]]


def bani(bani_id):
    with open(os.path.join(RAW, "banis", "%03d.json" % bani_id)) as f:
        return json.load(f)


def bani_sources(bani_id):
    """The BaniDB sources of a bani's lines; lines without one are looked up in the books' pages."""
    data = bani(bani_id)
    found, unknown = set(), []
    for v in data["verses"]:
        source = (v["verse"].get("source") or {}).get("sourceId")
        if source:
            found.add(source)
        else:
            unknown.append(v["verse"]["verse"]["unicode"])
    probes = [line for line in unknown if len(line) > 25][:3]
    for source in ("G", "D"):
        if not probes:
            break
        folder = os.path.join(RAW, source)
        for name in sorted(os.listdir(folder)):
            lines = page_lines(source, int(name.split(".")[0]))
            if any(p in lines for p in probes):
                found.add(source)
                break
    return found


def main():
    with open(LIBRARY) as f:
        lib = json.load(f)
    failures = []

    for comp in lib["dasam_compositions"]:
        if comp["name"] not in OPENINGS:
            continue                      # "Further compositions" lists banis, checked below
        lines = page_lines("D", comp["page"])
        opening = same_letters(OPENINGS[comp["name"]])
        if not any(opening in same_letters(line) for line in lines):
            failures.append("%s: page %d doesn't hold its opening (%s)" % (comp["name"], comp["page"], OPENINGS[comp["name"]]))
    names = {c["name"] for c in lib["dasam_compositions"]}
    missing = set(OPENINGS) - names
    if missing:
        failures.append("Dasam Granth compositions without a start page: %s" % ", ".join(sorted(missing)))

    for group in lib["bani_groups"]:
        book = BOOK_GROUPS.get(group["name"])
        if not book:
            continue
        for b in group["banis"]:
            sources = bani_sources(b)
            if sources != {book}:
                failures.append("%s: %s (bani %d) comes from %s" % (group["name"], lib["bani_names_en"][str(b)], b, sorted(sources) or "nowhere found"))

    grouped = {b for g in lib["bani_groups"] for b in g["banis"]}
    loose = sorted(int(k) for k in lib["bani_names_en"] if int(k) not in grouped)
    if loose:
        failures.append("Banis in no group: %s" % loose)
    for s in lib["sets"]:
        for b in s["banis"]:
            if str(b) not in lib["bani_names_en"]:
                failures.append("Set %s: bani %d has no English name" % (s["name"], b))

    for line in failures:
        print("FAIL", line)
    print("library check %s: %d Dasam Granth start pages, %d groups" % (
        "failed" if failures else "passed", len(OPENINGS), len(lib["bani_groups"])))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
