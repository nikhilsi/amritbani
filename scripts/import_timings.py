#!/usr/bin/env python3
"""
Turn Khalis's timing files into the app's line timings, keyed by line ID (spec 4.4).

Khalis's entries give a start, an end and a position in Khalis's own copy of the bani. The positions
line up with BaniDB for some tracks and not others (Rehras is 33 late after the Savaiya, Kirtan
Sohila is numbered differently), so the import proves the mapping by content:

- The offset between Khalis's position and BaniDB's line is chosen for the whole track at once: the
  cheapest path through the entries, where each entry costs how badly the recognizer's words heard in
  its time window match the line at that offset, and changing the offset costs SWITCH.
- An entry is "proved" when its line matches at BAR or better and no neighbor matches better. A
  stretch of the path at one offset stands when most of its entries are proved; its other entries
  pass too ("path").
- Every reciter of a bani uses Khalis's same copy of it, so a position proved in one voice's recording
  tells which line it is in the others ("sibling"). This covers recordings the recognizer can't
  follow, such as several of Bhai Rajinderpal Singh's. Positions run in text order, which settles any
  disagreement between voices; data/timings/agreement.json records how often they agree.
- Each track's lengths are measured from the lines it times, since a Khalis label can be off.

Needs data/raw/audio/khalis/ (fetch_khalis.py), the BaniDB pull and data/app (build_app_data.py).
Transcribes any track without transcripts first, with both recognizers: Apple's on-device one
(audio_tools.transcribe) and whisper.cpp (audio_tools.transcribe_whisper; brew install whisper-cpp, and
its large-v3-turbo model in data/raw/tools/).

Writes data/timings/<track>.json for the app, and data/timings/tracks.json with each track's voice,
lengths, size, pass rate and untimed lines. Both are committed; build_app_data.py copies them into
the app.

Usage:
    python3 scripts/import_timings.py              # every track
    python3 scripts/import_timings.py 4021 --lines # one track, with every entry printed
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_tools as at  # noqa: E402

ROOT = at.ROOT
KHALIS = os.path.join(ROOT, "data", "raw", "audio", "khalis")
TRANSCRIPTS = os.path.join(ROOT, "data", "raw", "audio", "transcripts")             # Apple's recognizer
WHISPER_TRANSCRIPTS = os.path.join(ROOT, "data", "raw", "audio", "transcripts_whisper")  # whisper.cpp
RAW_BANIS = os.path.join(ROOT, "data", "raw", "banidb", "banis")
APP_BANIS = os.path.join(ROOT, "data", "app", "banis")
OUT = os.path.join(ROOT, "data", "timings")
AUDIO_PATH = "daily/%d.m4a"            # the track's path under https://audio.amritbani.app/
FLAG = {"sgpc": 0, "medium": 1, "taksal": 2, "buddhaDal": 3}

BAR = 0.45          # an entry passes when its heard words match its line at this cost or better
TRACK_BAR = 0.80    # a track passes the import when at least this share of its entries pass
WIDE = 90           # how far to look when nothing near matches (Rehras is 33 off)
SWITCH = 2.5        # changing the offset costs this: a shift must be backed by several lines
TOP = 4             # offsets kept per entry from the quick wide scan
SEGMENT_BAR = 0.5   # a stretch at one offset stands when this share of its entries is proved


def bani_lines(bid):
    """Every line of a bani in BaniDB's order: its index, line ID, sound key, length flags and heading flag."""
    raw = at.load_json(os.path.join(RAW_BANIS, "%03d.json" % bid))["verses"]
    app = at.load_json(os.path.join(APP_BANIS, "%03d.json" % bid))["lines"]
    if len(raw) != len(app):
        sys.exit("bani %d: %d BaniDB lines but %d app lines; rebuild data/app" % (bid, len(raw), len(app)))
    out = []
    for i, (v, a) in enumerate(zip(raw, app)):
        roman = v["verse"]["transliteration"]["english"]
        out.append({"i": i, "id": a["id"], "keys": "".join(at.line_keys(roman)), "len": a["len"],
                    "hd": a.get("hd") or 0, "roman": roman})
    return out


def bigrams(s):
    return {s[i:i + 2] for i in range(len(s) - 1)} or {s}


def map_entries(track, lines, entries, gots):
    """Map a track's entries to lines. The offset between Khalis's position and BaniDB's line is chosen
    for the whole track at once: the cheapest path through the entries, where each entry costs how
    badly its heard words match the line at that offset, and changing the offset costs SWITCH. A
    real shift (Rehras's 33 lines) is backed by every line after it; one noisy entry can't move it.
    gots holds one transcript per recognizer; each entry is scored against each and keeps the better."""
    allowed = [l for l in lines if any(l["len"][FLAG[x]] for x in track["lengths"])]
    by_i = {l["i"]: l for l in allowed}
    grams = {l["i"]: bigrams(l["keys"]) for l in allowed if l["keys"]}
    rows = []
    for e in entries:
        pos, start, end = int(e["text"]), float(e["start"]), float(e["end"])
        start, end = min(start, end), max(start, end)   # one Khalis entry (Jaap, track 1004) is written backwards
        rows.append({"pos": pos, "start": start, "end": end,
                     "heard": [h for h in (at.heard_between(g, start, end) for g in gots) if h]})

    # Offsets worth trying: the best few for each entry from a quick wide scan, plus none at all.
    votes = {}
    for r in rows:
        for heard in r["heard"]:
            if len(heard) < 4:
                continue
            hg, base = bigrams(heard), r["pos"] - 1
            scored = [(len(hg & grams[i]) / len(hg | grams[i]), i - base)
                      for i in range(base - WIDE, base + WIDE + 1) if i in grams]
            for _, d in sorted(scored, reverse=True)[:TOP]:
                votes[d] = votes.get(d, 0) + 1
    offsets = sorted({0} | {d for d, n in votes.items() if n >= 3})

    def emit(r, d):
        line = by_i.get(r["pos"] - 1 + d)
        if line is None:
            return 1.2                      # no line there at this track's length
        return min((at.cost(h, line["keys"]) for h in r["heard"]), default=1.0)

    value = {d: emit(rows[0], d) for d in offsets}
    back = []
    for r in rows[1:]:
        best_prev = min(value, key=value.get)
        nxt, came = {}, {}
        for d in offsets:
            stay, jump = value[d], value[best_prev] + SWITCH
            nxt[d], came[d] = (stay, d) if stay <= jump else (jump, best_prev)
            nxt[d] += emit(r, d)
        back.append(came)
        value = nxt
    d = min(value, key=value.get)
    path = [d]
    for came in reversed(back):
        d = came[d]
        path.append(d)
    path.reverse()

    order = {l["i"]: n for n, l in enumerate(allowed)}
    out = []
    for r, d in zip(rows, path):
        i = r["pos"] - 1 + d
        line = by_i.get(i)
        m = {"pos": r["pos"], "start": r["start"], "end": r["end"], "offset": d, "cost": 1.0, "ok": False, "how": "failed"}
        if line is not None:
            k = order[i]
            neighbors = [allowed[j] for j in (k - 1, k + 1) if 0 <= j < len(allowed) and allowed[j]["keys"] != line["keys"]]
            # Proved when either recognizer's words match this line at BAR or better and beat both neighbors.
            scores = [(at.cost(h, line["keys"]), min((at.cost(h, l["keys"]) for l in neighbors), default=1.0))
                      for h in r["heard"]] or [(1.0, 1.0)]
            c, rival = min(scores)
            m.update({"i": i, "id": line["id"], "cost": round(c, 3), "rival": round(rival, 3)})
            if any(c <= BAR and c <= rival for c, rival in scores):
                m.update({"ok": True, "how": "proved"})
        out.append(m)

    # A stretch of the path at one offset stands when most of its entries are proved by content; then
    # its other entries pass too ("path"). A stretch the recognizer couldn't prove waits for siblings.
    k = 0
    while k < len(out):
        j = k
        while j < len(out) and out[j]["offset"] == out[k]["offset"]:
            j += 1
        run = out[k:j]
        proved = sum(1 for m in run if m["how"] == "proved")
        if proved and proved >= SEGMENT_BAR * len(run):
            for m in run:
                if m["how"] == "failed" and m.get("i") is not None:
                    m.update({"ok": True, "how": "path"})
        k = j
    return allowed, out


def prove_track(track):
    """Pass 1: map one track's entries and prove what its own recording can prove."""
    lines = bani_lines(track["bani"])
    entries = at.load_json(os.path.join(KHALIS, "%d.json" % track["track"]))
    audio = os.path.join(KHALIS, "%d.m4a" % track["track"])
    apple = at.read_transcript(at.transcribe(audio, os.path.join(TRANSCRIPTS, "%d.txt" % track["track"])))
    whisper = at.read_transcript(at.transcribe_whisper(audio, os.path.join(WHISPER_TRANSCRIPTS, "%d.txt" % track["track"])))
    allowed, mapped = map_entries(track, lines, entries, [apple, whisper])
    return {"track": track, "lines": lines, "allowed": allowed, "mapped": mapped,
            "heard_words": {"apple": len(apple), "whisper": len(whisper)}}


def copy_key(track):
    """Which of Khalis's copies of a bani a track's positions count in. Khalis numbers Rehras's SGPC
    copy differently from its long copy (positions 487 to 490 are Anand Sahib lines in one and the
    Savaiya in the other), so proofs are shared only between tracks Khalis lists under the same lengths."""
    return (track["bani"], tuple(sorted(track["lengths"])))


def sibling_proofs(ctxs):
    """Every reciter of a bani uses Khalis's same copy of it, so a position proved by content in one
    voice's recording tells which line that position is in every voice's. Returns
    {copy_key: {position: line index}} and agreement figures (positions proved in two or more tracks)."""
    seen = {}
    for c in ctxs:
        for m in c["mapped"]:
            if m.get("how") in ("proved", "path"):
                seen.setdefault(copy_key(c["track"]), {}).setdefault(m["pos"], {}).setdefault(m["i"], set()).add(c["track"]["track"])
    proofs, shared, agree, conflicts = {}, 0, 0, []
    for copy, positions in seen.items():
        # Positions run in text order, so a position's line must fall strictly between the lines of
        # the positions around it. That settles a disagreement between voices, and drops a proof that
        # breaks the order (a short entry whose window caught the next line), before any vote.
        order = sorted(positions)
        firm = {pos: next(iter(by_line)) for pos, by_line in positions.items() if len(by_line) == 1}
        resolved = {}
        for k, pos in enumerate(order):
            by_line = positions[pos]
            tracks = set().union(*by_line.values())
            if len(tracks) > 1:
                shared += 1
                agree += len(by_line) == 1
            lo = max((firm[p] for p in order[:k] if p in firm), default=-1)
            hi = min((firm[p] for p in order[k + 1:] if p in firm), default=10 ** 9)
            fits = [i for i in by_line if lo < i < hi]
            if len(by_line) > 1:
                conflicts.append({"bani": copy[0], "lengths": list(copy[1]), "position": pos, "lines": {i: sorted(t) for i, t in by_line.items()},
                                  "kept": fits[0] if len(fits) == 1 else None})
            if len(fits) == 1:
                resolved[pos] = fits[0]
        proofs[copy] = resolved
    return proofs, {"positions_proved_in_two_or_more_tracks": shared, "of_those_agreeing": agree, "conflicts": conflicts}


def measured_lengths(lines, timed, labeled):
    """The tradition lengths a recording covers, from the lines it times: a length counts when the
    recording times at least 95% of that length's lines (headings aside) and almost nothing outside it.
    Falls back to Khalis's label when no length fits."""
    coverage, fits = {}, []
    for name, flag in FLAG.items():
        at_length = {l["i"] for l in lines if l["len"][flag]}
        body = {l["i"] for l in lines if l["len"][flag] and not l["hd"]}
        cover = len(timed & body) / max(1, len(body))
        outside = len(timed - at_length) / max(1, len(timed))
        coverage[name] = round(cover, 3)
        if cover >= 0.95 and outside <= 0.02:
            fits.append(name)
    return (fits or labeled), coverage


def finish_track(ctx, proofs, show_lines=False):
    """Pass 2: apply the other voices' proofs, then write up the track."""
    track, lines, allowed, mapped = ctx["track"], ctx["lines"], ctx["allowed"], ctx["mapped"]
    by_index = {l["i"]: l for l in lines}
    allowed_set = {l["i"] for l in allowed}
    known = proofs.get(copy_key(track), {})
    for m in mapped:
        if m["pos"] not in known or known[m["pos"]] not in allowed_set:
            continue
        i = known[m["pos"]]
        if m.get("how") in ("proved", "path") and m.get("i") == i:
            continue
        if m.get("how") in ("proved", "path"):
            m["overruled"] = m.get("i")                # this track's mapping broke the order the voices agree on
        m.update({"i": i, "id": by_index[i]["id"], "ok": True, "how": "sibling"})
    timed = {m["i"] for m in mapped if m.get("i") is not None and m["ok"]}
    untimed = [l for l in allowed if l["i"] not in timed]
    count = lambda how: sum(1 for m in mapped if m.get("how") == how)   # noqa: E731
    passed = sum(1 for m in mapped if m["ok"])
    backwards = sum(1 for a, b in zip(mapped, mapped[1:]) if a.get("i") is not None and b.get("i") is not None and b["i"] < a["i"])
    summary = {
        "track": track["track"], "bani": track["bani"], "voice": track["voice"], "voice_id": track["voice_id"],
        "lengths": track["lengths"], "file": AUDIO_PATH % track["track"], "duration": track["duration"],
        "bytes": track["bytes"], "sha1": track["sha1"], "source": "Khalis Foundation",
        "heard_words": ctx["heard_words"], "entries": len(mapped),
        "proved": count("proved"), "by_path": count("path"), "by_sibling": count("sibling"),
        "overruled": sum(1 for m in mapped if "overruled" in m), "passed": passed,
        "proof_rate": round(count("proved") / max(1, len(mapped)), 3), "pass_rate": round(passed / max(1, len(mapped)), 3),
        "lines_at_length": len(allowed), "untimed_lines": len(untimed),
        "untimed_headings": sum(1 for l in untimed if l["hd"]), "repeats_or_jumps_back": backwards,
    }
    summary["lengths"], summary["length_coverage"] = measured_lengths(lines, timed, track["lengths"])
    summary["khalis_lengths"] = track["lengths"]
    summary["status"] = "passed" if summary["pass_rate"] >= TRACK_BAR else "failed"
    timing = {"track": track["track"], "bani": track["bani"],
              "lines": [[m["id"], round(m["start"], 2), round(m["end"], 2), 0 if m["ok"] else 1]
                        for m in sorted(mapped, key=lambda m: m["start"]) if m.get("id") is not None]}
    if show_lines:
        for m in mapped:
            line = by_index.get(m.get("i"))
            print("%-8s pos %4d -> line %4s  cost %.2f rival %.2f  %7.1f  %s" % (
                m.get("how", "failed"), m["pos"], m.get("i"), m["cost"], m.get("rival", 1), m["start"],
                (line or {}).get("roman", "")[:60]))
        for l in untimed:
            print("untimed line %d%s: %s" % (l["i"], " (heading)" if l["hd"] else "", l["roman"][:70]))
    return summary, timing


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    show = "--lines" in sys.argv
    every = at.load_json(os.path.join(KHALIS, "tracks.json"))
    chosen = [t for t in every if not args or str(t["track"]) in args]
    # Siblings prove each other, so a bani's tracks always import together.
    banis = {t["bani"] for t in chosen}
    tracks = [t for t in every if t["bani"] in banis]
    ctxs = [prove_track(t) for t in tracks]
    proofs, agreement = sibling_proofs(ctxs)
    os.makedirs(OUT, exist_ok=True)
    catalog_path = os.path.join(OUT, "tracks.json")
    catalog = {t["track"]: t for t in (at.load_json(catalog_path) if os.path.exists(catalog_path) else [])}
    for ctx in ctxs:
        t = ctx["track"]
        summary, timing = finish_track(ctx, proofs, show and str(t["track"]) in args)
        catalog[t["track"]] = summary
        with open(os.path.join(OUT, "%d.json" % t["track"]), "w", encoding="utf-8") as f:
            json.dump(timing, f, separators=(",", ":"))
        print("%d bani %3d %-24s %4d entries: %4d proved, %3d by path, %3d by sibling, %5.1f%% passed, %3d untimed (%d headings), lengths %s%s, %s" % (
            t["track"], t["bani"], t["voice"], summary["entries"], summary["proved"], summary["by_path"],
            summary["by_sibling"], 100 * summary["pass_rate"], summary["untimed_lines"], summary["untimed_headings"],
            ",".join(summary["lengths"]), "" if summary["lengths"] == t["lengths"] else " (Khalis: %s)" % ",".join(t["lengths"]),
            summary["status"]))
    with open(catalog_path, "w", encoding="utf-8") as f:
        json.dump([catalog[k] for k in sorted(catalog)], f, ensure_ascii=False, indent=1)
    with open(os.path.join(OUT, "agreement.json"), "w", encoding="utf-8") as f:
        json.dump(agreement, f, indent=1)
    print("positions proved in two or more tracks: %d, agreeing: %d, conflicts: %d" % (
        agreement["positions_proved_in_two_or_more_tracks"], agreement["of_those_agreeing"], len(agreement["conflicts"])))


if __name__ == "__main__":
    main()
