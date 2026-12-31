#!/usr/bin/env python3
"""
Harder checks on the kirtan lines trial (#804, Dec 31, 2026; lines_trial.py). Each part runs on its own, so
they can run side by side:

  hall     The four marked kirtans as a phone in a hall might record them, saved as the app saves (AAC, mono,
           64 kbps): echo, people chatting, hiss, all three together, and other people reciting Gurbani close
           by. Scored against the same marks. The two "all three" halls are drawn three times for the app's model.
  other    A recording that goes on into a different shabad: how much of that part lights up by mistake, and
           what going dark after a gap costs on the right part.
  youtube  Five kirtans nobody has marked (Dec 5's, data/raw/kirtan-youtube). No score. Two models and two
           methods time them on their own; where they agree is a sign, not a proof.
  coreml   The four marked kirtans through the Core ML copy the iPhone app downloads. Needs the older venv
           (coremltools): data/raw/tools/venv/bin/python.

Usage: data/raw/tools/venv314/bin/python -I scripts/trials/2026-12-31-kirtan-lines/checks.py <part>
Writes, committed: checks-<part>.json, numbers only.
"""
import glob
import json
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lines_trial as lt  # noqa: E402
import kirtan_model as km  # noqa: E402

WORK = os.path.join(lt.TOOLS, "kirtan-model-2026-12-31", "audio")
YOUTUBE = {"8xMlYrj0qx8": ("Tati Vao Na Lagai", "G", 3085), "hGejVZooL5c": ("Mera Baid Guru Govinda", "G", 2333),
           "wzNXsdqoj1A": ("Koi Bole Ram Ram", "G", 3297), "iPmq5zZn4g8": ("Thir Ghar Baiso", "G", 628),
           "rs4UwmifaU8": ("Mitar Pyare Nu", "D", 9470)}
TRACKERS = {"sound": lt.track_sound, "pieces": lt.track_pieces}


def truth(k):
    return json.load(open(os.path.join(lt.BENCH, "bench", "test", k + ".json"), encoding="utf-8"))


def bench_wav(k):
    return os.path.join(lt.BENCH, "audio", k + "_16k.wav")


def score(gt, segs):
    pred = {"video_id": gt["video_id"], "shabad_id": gt["segments"][0]["shabad_id"], "segments": segs}
    return lt.bench_eval.score_video(gt, pred, collar=1)


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(16000)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())


def shabad_lines(book, shabad):
    """BaniDB's lines of a shabad, in order, without the heading: (index, Gurmukhi, Roman, English)."""
    rows = []
    for f in sorted(glob.glob(os.path.join(lt.ROOT, "data", "raw", "banidb", book, "*.json"))):
        text = open(f, encoding="utf-8").read()
        if '"shabadId": %d,' % shabad in text or '"shabadId":%d,' % shabad in text:
            rows += [v for v in json.loads(text)["page"] if v["shabadId"] == shabad]
    return [(i, v["verse"]["unicode"], v["transliteration"]["en"], (v["translation"]["en"] or {}).get("bdb") or "")
            for i, v in enumerate(rows) if i]


def report(part, data):
    with open(os.path.join(HERE, "checks-%s.json" % part), "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=1, ensure_ascii=False)
        fh.write("\n")


# --- hall -------------------------------------------------------------------------------------------------

# Echo seconds; whose voices; how many dB they and the hiss are below the kirtan.
HALLS = {"clean": None, "echo": (1.2, None, 0, 99), "chatter": (0, "chat", 12, 99), "hiss": (0, None, 0, 20),
         "all three": (1.2, "chat", 12, 20), "all three, loud": (2.0, "chat", 6, 14),
         "others reciting": (0, "paath", 12, 99)}
CHAT = ["Did you find parking? We had to walk all the way from the school.",
        "The kids want to go downstairs and eat first. Tell them ten more minutes.",
        "Call your brother and ask him what time they are coming tomorrow.",
        "I saw her last week at the store, she has a new job in the city now.",
        "Can you hold this for a second? I need to find my phone.",
        "It was raining so hard on the way here that we almost turned around."]
DRAWS = {"all three": 3, "all three, loud": 3}


def crowd(kind, n, rng):
    """Voices laid over each other: the Mac's own voices chatting, or four reciters of other banis."""
    os.makedirs(WORK, exist_ok=True)
    path = os.path.join(WORK, "crowd-%s.npy" % kind)
    if not os.path.exists(path):
        size, mix = 600 * 16000, np.zeros(600 * 16000)
        if kind == "chat":
            sources = [["say", "-v", v, "-r", str(170 + 8 * i), "-o", "OUT.aiff", " ".join(CHAT[i % 6:] + CHAT[:i % 6])]
                       for i, v in enumerate(["Samantha", "Daniel", "Karen", "Moira", "Rishi", "Tessa", "Fred", "Kathy"])]
        else:
            sources = [os.path.join(lt.ROOT, "data", "raw", "audio", "khalis", "%d.m4a" % t) for t in (1002, 2004, 3006, 4009)]
        with tempfile.TemporaryDirectory() as tmp:
            for i, src in enumerate(sources):
                wav = os.path.join(tmp, "v.wav")
                if kind == "chat":
                    out = os.path.join(tmp, "v.aiff")
                    subprocess.run([out if a == "OUT.aiff" else a for a in src], check=True)
                    src = out
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-ac", "1", "-ar", "16000", wav], check=True)
                v = km.read_wav(wav)
                mix += np.resize(np.roll(v, -(i * 7 * 16000) % len(v)), size) / v.std()
        np.save(path, (mix / mix.std()).astype(np.float32))
    mix = np.load(path)
    return np.resize(np.roll(mix, -int(rng.integers(len(mix)))), n)


def in_hall(x, rng, echo, voices, voices_db, hiss_db):
    y = x.astype(np.float64)
    if echo:
        n = int(echo * 16000)
        room = rng.standard_normal(n) * 10 ** (-3 * np.arange(n) / n)    # dies away by 60 dB over `echo` seconds
        size = 1 << int(np.ceil(np.log2(len(x) + n)))
        wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(room, size), size)[:len(x)]
        y = 0.5 * x + 0.5 * wet * (x.std() / wet.std())
    level = y.std()
    if voices:
        y = y + crowd(voices, len(x), rng) * level * 10 ** (-voices_db / 20)
    y = y + rng.standard_normal(len(x)) * level * 10 ** (-hiss_db / 20)
    return 0.05 * y / y.std()


def hall_wav(name, k, draw=0):
    if HALLS[name] is None:
        return bench_wav(k)
    wav = os.path.join(WORK, "%s-%s%s.wav" % (name.replace(",", "").replace(" ", "_"), k, "-draw%d" % draw if draw else ""))
    if not os.path.exists(wav):
        raw, m4a = wav + ".raw.wav", wav + ".m4a"
        write_wav(raw, in_hall(km.read_wav(bench_wav(k)), np.random.default_rng(100 * draw + lt.KIRTANS.index(k)),
                               *HALLS[name]))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-c:a", "aac", "-b:a", "64k", m4a], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", m4a, "-ac", "1", "-ar", "16000", wav], check=True)
        os.remove(raw)
    return wav


def lit_and_right(gt, segs):
    """Seconds inside a marked line (a second in from its ends): how many, how many are lit, how many of those
    show the right line."""
    want = lt.bench_eval.segments_to_frames([{**s, "start": s["start"] + 1, "end": s["end"] - 1} for s in gt["segments"]],
                                            int(gt["total_duration"]))
    got = lt.bench_eval.segments_to_frames(segs, int(gt["total_duration"]))
    pairs = [(w, g) for w, g in zip(want, got) if w is not None]
    return len(pairs), sum(g is not None for _w, g in pairs), sum(w == g for w, g in pairs)


def hall_one(job):
    name, mname, k, draw = job
    gt = truth(k)
    lp, frame = lt.model_scores(mname, lt.MODELS[mname], hall_wav(name, k, draw))
    least = int(os.environ.get("HEARD", lt.HEARD))               # to try another rule without editing the file
    segs = lt.segments(lt.track_pieces(lp, lt.load_vocab(), frame, lt.singable(gt)), gt["total_duration"], least=least)
    s = score(gt, segs)
    return job, (s["correct"], s["total"]) + lit_and_right(gt, segs)


def hall():
    from concurrent.futures import ProcessPoolExecutor
    for kind in ("chat", "paath"):
        crowd(kind, 1, np.random.default_rng(0))
    ours = next(iter(lt.MODELS))
    jobs = [(n, m, k, d) for n in HALLS for m in lt.MODELS for k in lt.KIRTANS
            for d in range(DRAWS.get(n, 1) if m == ours else 1)]
    sounds = sorted({(n, k, d) for n, _m, k, d in jobs})
    with ProcessPoolExecutor(7) as pool:
        list(pool.map(hall_wav, *zip(*sounds)))                  # the audio first: both models read the same files
        rows = dict(pool.map(hall_one, jobs))
    out = {}
    for name in HALLS:
        for mname in lt.MODELS:
            for d in range(DRAWS.get(name, 1) if mname == ours else 1):
                got = [rows[(name, mname, k, d)] for k in lt.KIRTANS]
                c, t, want, lit, right = (sum(g[i] for g in got) for i in range(5))
                line = {"score": round(100 * c / t, 1), "lit": round(100 * lit / want, 1),
                        "right_when_lit": round(100 * right / max(1, lit), 1),
                        "by_kirtan": [round(100 * g[0] / g[1], 1) for g in got]}
                out["%s | %s | draw %d" % (name, mname, d)] = line
                print("%-16s %-8s draw %d  score %5.1f, lit %5.1f%%, right when lit %5.1f%%  %s" % (
                    name, mname[:8], d, line["score"], line["lit"], line["right_when_lit"], line["by_kirtan"]), flush=True)
    report("hall", out)


# --- other ------------------------------------------------------------------------------------------------

def other():
    """The first kirtan runs on into the next one. Every rule is tried on the same paths."""
    mname, paths = next(iter(lt.MODELS)), []
    for i, k in enumerate(lt.KIRTANS):
        gt, nxt = truth(k), lt.KIRTANS[(i + 1) % 4]
        a, frame = lt.model_scores(mname, lt.MODELS[mname], bench_wav(k))
        b, _ = lt.model_scores(mname, lt.MODELS[mname], bench_wav(nxt))
        path = lt.track_pieces(np.concatenate([a, b]), VOCAB, frame, lt.singable(gt))
        paths.append((gt, path, len(a) * frame, (len(a) + len(b)) * frame))
    out = {}
    for dark in (20.0,):
        for least in (None, 4, 5, 6, 7, 8, 10):
            right = seen = wrong = after = 0
            for gt, path, cut, total in paths:
                segs = lt.segments(path, total, dark=dark, least=least)
                got = score(gt, [{**s, "end": min(s["end"], cut)} for s in segs if s["start"] < cut])
                right, seen = right + got["correct"], seen + got["total"]
                wrong += sum(max(0, s["end"] - max(cut, s["start"])) for s in segs)
                after += total - cut
            row = {"right_part": round(100 * right / seen, 1), "other_shabad_lit": round(100 * wrong / after, 1)}
            out["dark after %s, heard %s" % (dark, least)] = row
            print("dark after %-5s heard %-5s right part %5.1f%%, other shabad lit by mistake %5.1f%%" % (
                dark, least, row["right_part"], row["other_shabad_lit"]), flush=True)
    report("other", out)


# --- youtube ----------------------------------------------------------------------------------------------

def youtube():
    out = {}
    for ident, (title, book, shabad) in YOUTUBE.items():
        lines = [(i, g) for i, g, _r, _e in shabad_lines(book, shabad)]
        runs = {}
        for mname in lt.MODELS:
            wav = os.path.join(lt.ROOT, "data", "raw", "kirtan-youtube", ident + ".wav")
            lp, frame = lt.model_scores(mname, lt.MODELS[mname], wav)
            total = len(lp) * frame
            for tname, tracker in TRACKERS.items():
                segs = lt.segments(tracker(lp, VOCAB, frame, lines), total, least=lt.HEARD if tname == "pieces" else None)
                runs[(mname[:4], tname)] = (segs, lt.bench_eval.segments_to_frames(segs, int(total)))
        names = list(runs)
        agree = {}
        for a in range(len(names)):
            for b in range(a + 1, len(names)):
                x, y = runs[names[a]][1], runs[names[b]][1]
                both = [(p, q) for p, q in zip(x, y) if p is not None and q is not None]
                agree["%s/%s with %s/%s" % (names[a] + names[b])] = round(
                    100 * sum(p == q for p, q in both) / max(1, len(both)), 1)
        main_run = runs[names[1]]
        lit = 100 * sum(f is not None for f in main_run[1]) / max(1, len(main_run[1]))
        out[ident] = {"title": title, "seconds": round(total), "lit": round(lit, 1), "agree": agree}
        print("%-24s %4d s, lit %3.0f%%, ours and v3 agree %5.1f%% (pieces), pieces and sound %5.1f%%" % (
            title, total, lit, agree["ours/pieces with v3-k/pieces"], agree["ours/sound with ours/pieces"]))
        print("     ", [(round(s["start"]), s["line_idx"]) for s in main_run[0]], flush=True)
    report("youtube", out)


# --- coreml -----------------------------------------------------------------------------------------------

def coreml():
    import coremltools as ct
    model = ct.models.MLModel(os.path.join(lt.TOOLS, "kirtan-model", "kirtan-int8-fp32.mlpackage"))
    right = seen = 0
    row = {}
    for k in lt.KIRTANS:
        cache = os.path.join(lt.CACHE, "coreml-%s.npz" % k)
        if not os.path.exists(cache):
            audio = km.read_wav(bench_wav(k))
            total, start, parts, frame, edge = len(audio) / 16000, 0.0, [], None, (lt.WINDOW - lt.HOP) / 2
            while True:
                x = np.zeros(int(lt.WINDOW * 16000), dtype=np.float32)
                part = audio[int(start * 16000):int(min(total, start + lt.WINDOW) * 16000)]
                x[:len(part)] = part
                got = model.predict({"audio": x[None, :], "audio_len": np.array([len(part)], dtype=np.int32)})
                n = int(np.array(got["out_len"]).reshape(-1)[0])
                frame = frame or round(len(part) / 16000 / n, 3)
                last = start + lt.WINDOW >= total
                a, b = 0 if start == 0 else round(edge / frame), n if last else round(edge / frame) + round(lt.HOP / frame)
                parts.append(got["log_probs"][0][a:b])
                if last:
                    break
                start += lt.HOP
            np.savez_compressed(cache, lp=np.concatenate(parts).astype(np.float32), frame=frame)
        z = np.load(cache)
        gt = truth(k)
        got = score(gt, lt.segments(lt.track_pieces(z["lp"], VOCAB, float(z["frame"]), lt.singable(gt)), gt["total_duration"]))
        row[k] = got["frame_accuracy"]
        right, seen = right + got["correct"], seen + got["total"]
    print("the app's Core ML copy: %.1f%%  %s" % (100 * right / seen, list(row.values())))
    report("coreml", {"total": round(100 * right / seen, 1), "by_kirtan": row})


if __name__ == "__main__":
    VOCAB = lt.load_vocab()
    {"hall": hall, "other": other, "youtube": youtube, "coreml": coreml}[sys.argv[1]]()
