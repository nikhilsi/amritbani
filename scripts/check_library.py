#!/usr/bin/env python3
"""
Checks the hand-made parts of scripts/data/library.json against BaniDB's own text (Dec 6, 2026), in place of the
Gurmukhi reader planned before launch:

1. Each Dasam Granth composition's opening (its title line, or its first line where BaniDB has no title) is on
   its start page and no other page. Every composition in the library needs one.
2. Every line of every bani in a group named for a book is in that book's pages. (BaniDB keeps a bani's
   source once, not per line, and a bani can mix books: Rehras Sahib holds Benti Chaupai from the Dasam
   Granth.)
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

# Each composition's opening, as BaniDB spells it on its start page: a whole line (True) or part of one
# (False). Each appears on that one page of the Dasam Granth and no other, so a moved start page fails
# (review of 0afc313: shorter phrases also appeared on other pages, and some moves passed).
OPENINGS = {
    "Jaap Sahib": ("ਜਾਪੁ ॥", True),
    "Akal Ustat": ("ਅਕਾਲ ਉਸਤਤ ॥", True),
    "Bachitar Natak": ("ਅਥ ਬਚਿਤ੍ਰ ਨਾਟਕ ਗ੍ਰੰਥ ਲਿਖ੍ਯਤੇ", False),
    "Chandi Charitar Ukti Bilas": ("ਅਥ ਚੰਡੀ ਚਰਿਤ੍ਰ ਉਕਤਿ ਬਿਲਾਸ ਲਿਖ੍ਯਤੇ", False),
    "Chandi Charitar": ("ਅਥ ਚੰਡੀ ਚਰਿਤ੍ਰ ਲਿਖ੍ਯਤੇ", False),
    "Chandi di Var": ("ਚੰਡੀ ਦੀ ਵਾਰ ॥", True),
    "Gian Prabodh": ("ਅਥ ਗਿਆਨ ਪ੍ਰਬੋਧ ਗ੍ਰੰਥ ਲਿਖ੍ਯਤੇ", False),
    "Chaubis Avtar": ("ਅਥ ਚਉਬੀਸ ਅਉਤਾਰ ਕਥਨੰ", False),
    "Brahma Avtar": ("ਬ੍ਰਹਮਾ ਅਵਤਾਰ ॥", True),
    "Rudra Avtar": ("ਰੁਦ੍ਰ ਅਵਤਾਰ ॥", True),
    "Shabad Hazare Patshahi 10": ("ਸਬਦ ॥", True),
    "33 Savaiye": ("ਜਾਗਤ ਜੋਤਿ ਜਪੈ ਨਿਸ ਬਾਸੁਰ", False),
    "Khalsa Mahima": ("ਜੁੱਧ ਜਿਤੇ ਇਨਹੀ ਕੇ ਪ੍ਰਸਾਦਿ", False),
    "Shastar Naam Mala": ("ਸਸਤ੍ਰ ਨਾਮ ਮਾਲਾ ॥", True),
    "Charitropakhyan": ("ਅਥ ਪਖ੍ਯਾਨ ਚਰਿਤ੍ਰ ਲਿਖ੍ਯਤੇ", False),
    "Zafarnama": ("ਜ਼ਫ਼ਰਨਾਮਹ ॥", True),
    "Hikayats": ("ਹਿਕਾਇਤਾ ॥", True),
}
# The library's entry for the compositions appended on page 1428, which lists banis rather than an opening.
APPENDED = "Further compositions"
# Groups named for a book, and the book's folder in BaniDB's data.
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


def book_pages(source):
    """Every page of a book: page number to its lines, letters compared alike."""
    folder = os.path.join(RAW, source)
    pages = {}
    for name in sorted(os.listdir(folder)):
        with open(os.path.join(folder, name)) as f:
            pages[int(name.split(".")[0])] = [same_letters(i["verse"]["unicode"]) for i in json.load(f)["page"]]
    return pages


def bani_lines(bani_id):
    with open(os.path.join(RAW, "banis", "%03d.json" % bani_id)) as f:
        return [same_letters(v["verse"]["verse"]["unicode"]) for v in json.load(f)["verses"]]


def main():
    with open(LIBRARY) as f:
        lib = json.load(f)
    failures = []
    books = {source: book_pages(source) for source in ("G", "D")}
    lines_in = {source: {line for page in pages.values() for line in page} for source, pages in books.items()}

    checked = 0
    for comp in lib["dasam_compositions"]:
        if comp["name"] == APPENDED:
            continue                      # its banis are checked with the Dasam Granth group below
        if comp["name"] not in OPENINGS:
            failures.append("%s: no opening to check it by (add one to OPENINGS)" % comp["name"])
            continue
        phrase, whole = OPENINGS[comp["name"]]
        phrase = same_letters(phrase)
        found = [p for p, lines in books["D"].items() if any((l == phrase) if whole else (phrase in l) for l in lines)]
        if found != [comp["page"]]:
            failures.append("%s: its opening is on page %s, the library says %d" % (comp["name"], found or "none", comp["page"]))
        checked += 1

    group_banis = 0
    for group in lib["bani_groups"]:
        book = BOOK_GROUPS.get(group["name"])
        if not book:
            continue
        for b in group["banis"]:
            lines = bani_lines(b)
            # A short first line may be a title BaniDB gives an excerpt, not in the book: Barah Maha Savaiya,
            # a passage of Krishna Avtar, opens with "ਬਾਰਹ ਮਾਹ ॥".
            if lines and len(lines[0]) <= 25 and lines[0] not in lines_in[book]:
                lines = lines[1:]
            missing = [line for line in lines if line not in lines_in[book]]
            if missing:
                failures.append("%s: %s (bani %d) has %d lines not in that book, such as %s" % (
                    group["name"], lib["bani_names_en"][str(b)], b, len(missing), missing[0][:40]))
            group_banis += 1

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
    print("library check %s: %d Dasam Granth start pages, %d banis in book groups" % (
        "failed" if failures else "passed", checked, group_banis))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
