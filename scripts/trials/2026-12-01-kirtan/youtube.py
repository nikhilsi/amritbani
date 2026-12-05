"""
Kirtan trial, part 6 (Dec 5, 2026, #689): Find by listening on five YouTube kirtans chosen for phone round 11
(card T48), each titled with its shabad. It listens the way the app does: every 5 seconds over the last 30
seconds, from the start to the end of each track, with the Core ML model the app downloads and search.py.

Audio: saved with yt-dlp and converted to 16 kHz mono WAV in data/raw/kirtan-youtube (not committed).
Writes, committed: youtube.json (numbers and shabad IDs only).

Usage: data/raw/tools/venv/bin/python -I scripts/trials/2026-12-01-kirtan/youtube.py
"""
import json, os, sys
T = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(T, "..", "..")); sys.path.insert(0, T)
import audio_tools as at, trial as tr, search as sr, kirtan_model as km, bench
K = os.path.join(tr.ROOT, "data", "raw", "kirtan-youtube")
TRACKS = [("8xMlYrj0qx8", "Tati Vao Na Lagai", ("G", 3085), "Ang 819"),
          ("hGejVZooL5c", "Mera Baid Guru Govinda", ("G", 2333), "Ang 618"),
          ("wzNXsdqoj1A", "Koi Bole Ram Ram", ("G", 3297), "Ang 885"),
          ("iPmq5zZn4g8", "Thir Ghar Baiso", ("G", 628), "Ang 201"),
          ("rs4UwmifaU8", "Mitar Pyare Nu", ("D", 9470), "Dasam page 711")]
STEP, WINDOW, MIN_HEARD, LIKELY = 5.0, 30.0, 10.0, 0.10
vocab = json.load(open(km.check("edge-vocab.json"), encoding="utf-8"))
transcribe = bench.coreml_transcriber(vocab)
lines = tr.book_lines(); search = sr.Search(lines)
where = {}
for l in lines:
    where.setdefault(l["s"], l)
out = []
for ident, name, right, want in TRACKS:
    audio = km.read_wav(os.path.join(K, ident + ".wav")); dur = len(audio) / 16000
    t, steps = MIN_HEARD, []
    while t <= dur:
        a = max(0.0, t - WINDOW)
        heard = [k for k in (at.key_of(w) for w, _s, _e in transcribe(audio[int(a*16000):int(t*16000)])) if k]
        ranked = search.find(heard)
        if ranked:
            top = tuple(ranked[0][1]); top3 = [tuple(r[1]) for r in ranked[:3]]
            margin = ranked[0][0] - (ranked[1][0] if len(ranked) > 1 else 0.0)
            steps.append({"t": round(t), "top": top, "in3": right in top3, "right": top == right, "margin": round(margin, 3)})
        t += STEP
    n = len(steps); likely = [s for s in steps if s["margin"] > LIKELY]
    first = next((s["t"] for s in likely if s["right"]), None)
    wrong = {}
    for s in likely:
        if not s["right"]:
            wrong.setdefault(s["top"], []).append(s["t"])
    print(f"\n{name} ({want}), {dur/60:.1f} min, {n} checks")
    print(f"  right shabad first: {sum(s['right'] for s in steps)} of {n} ({100*sum(s['right'] for s in steps)/max(1,n):.0f}%); in the top three: {sum(s['in3'] for s in steps)}")
    print(f"  marked Likely: {len(likely)}, of them right: {sum(s['right'] for s in likely)}; first Likely and right at {first} s")
    for top, ts in wrong.items():
        l = where[top]
        print(f"  Likely but other: {top[0]} {top[1]} (page {l['page']}) x{len(ts)} at {ts[:6]} s: {l['r'][:60]}")
    print("  timeline (R right first, 3 in top three, . other; * Likely):", "".join(("R" if s["right"] else "3" if s["in3"] else ".") + ("*" if s["margin"] > LIKELY else "") for s in steps))
    out.append({"id": ident, "name": name, "steps": steps})
json.dump(out, open(os.path.join(T, "youtube.json"), "w"), default=list, indent=1)
