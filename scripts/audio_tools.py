"""
Shared tools for AmritBani's line timings (spec 4.4): sound keys, word alignment, transcripts.

The sound key, transliteration tables and edit costs are copied from GitaVani's
scripts/build_chant_data.py (same author, MIT), so this pipeline doesn't need a GitaVani checkout.
The word alignment and line starts come from the Nov 28 trial (scripts/trials/2026-11-28-line-timing/).
"""
import json
import os
import re
import subprocess
import tempfile
import unicodedata
from functools import lru_cache

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TOOLS = os.path.join(ROOT, "data", "raw", "tools")
TRANSCRIBER_SRC = os.path.join(ROOT, "scripts", "tools", "transcribe.swift")
TRANSCRIBER = os.path.join(TOOLS, "transcribe")
LOCALE = "hi-IN"          # hi-IN and pa-IN gave identical transcripts in the trial

# --- Devanagari to IAST (from GitaVani) -------------------------------------------------------

VOWELS = {"अ": "a", "आ": "ā", "इ": "i", "ई": "ī", "उ": "u", "ऊ": "ū", "ऋ": "ṛ", "ॠ": "ṝ",
          "ऌ": "ḷ", "ए": "e", "ऐ": "ai", "ओ": "o", "औ": "au", "ऑ": "o", "ऍ": "e"}
SIGNS = {"ा": "ā", "ि": "i", "ी": "ī", "ु": "u", "ू": "ū", "ृ": "ṛ", "ॄ": "ṝ", "ॢ": "ḷ",
         "े": "e", "ै": "ai", "ो": "o", "ौ": "au", "ॉ": "o", "ॅ": "e"}
CONSONANTS = {"क": "k", "ख": "kh", "ग": "g", "घ": "gh", "ङ": "ṅ", "च": "c", "छ": "ch", "ज": "j",
              "झ": "jh", "ञ": "ñ", "ट": "ṭ", "ठ": "ṭh", "ड": "ḍ", "ढ": "ḍh", "ण": "ṇ", "त": "t",
              "थ": "th", "द": "d", "ध": "dh", "न": "n", "प": "p", "फ": "ph", "ब": "b", "भ": "bh",
              "म": "m", "य": "y", "र": "r", "ल": "l", "व": "v", "श": "ś", "ष": "ṣ", "स": "s",
              "ह": "h", "ळ": "ḷ"}
VIRAMA, ANUSVARA, CHANDRABINDU, VISARGA, AVAGRAHA, NUKTA = "्", "ं", "ँ", "ः", "ऽ", "़"


def deva_to_iast(text):
    """Convert Devanagari to IAST. The avagraha becomes an apostrophe."""
    out, i, n = [], 0, len(text)
    while i < n:
        ch = text[i]
        if ch in CONSONANTS:
            base = CONSONANTS[ch]
            i += 1
            if i < n and text[i] == NUKTA:
                i += 1
            if i < n and text[i] in SIGNS:
                out.append(base + SIGNS[text[i]])
                i += 1
            elif i < n and text[i] == VIRAMA:
                out.append(base)
                i += 1
            else:
                out.append(base + "a")
            continue
        if ch in VOWELS:
            out.append(VOWELS[ch])
        elif ch in (ANUSVARA, CHANDRABINDU):
            out.append("ṃ")
        elif ch == VISARGA:
            out.append("ḥ")
        elif ch == AVAGRAHA:
            out.append("'")
        elif ch == "ॐ":
            out.append("oṃ")
        elif ch in (NUKTA, "‌", "‍"):
            pass
        else:
            out.append(ch)
        i += 1
    return "".join(out)


# --- Sound key and edit costs (from GitaVani) ----------------------------------------------------

IAST_FOLD = [("ṛ", "ri"), ("ṝ", "ri"), ("ḷ", "li"), ("ṃ", "m"), ("ḥ", "h"), ("ṅ", "n"), ("ñ", "n"),
             ("ṇ", "n"), ("ṭ", "t"), ("ḍ", "d"), ("ś", "sh"), ("ṣ", "sh"), ("ā", "a"), ("ī", "i"),
             ("ū", "u")]
SOUND_FOLD = [("x", "ks"), ("ksh", "ks"), ("sh", "s"), ("th", "t"), ("dh", "d"), ("bh", "b"), ("ph", "p"),
              ("kh", "k"), ("gh", "g"), ("jh", "j"), ("ch", "c"), ("f", "p"), ("w", "v"), ("ee", "i"),
              ("oo", "u"), ("ri", "r"), ("ru", "r")]


def sound_key(iast):
    """Coarse sound key for IAST and for the recognizer's Hindi-style Roman letters."""
    s = iast.lower()
    for a, b in IAST_FOLD:
        s = s.replace(a, b)
    s = "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c))
    s = re.sub(r"[^a-z]", "", s)
    for a, b in SOUND_FOLD:
        s = s.replace(a, b)
    return re.sub(r"(.)\1+", r"\1", s)


def _sub(a, b):
    if a == b:
        return 0.0
    return 0.5 if a in "aeiou" and b in "aeiou" else 1.0


def _indel(c):
    return 0.3 if c in "ahmy" else 1.0   # sandhi often adds or drops these


@lru_cache(maxsize=200_000)
def cost(a, b):
    """Normalized weighted edit distance between two sound keys (0 the same, 1 unrelated)."""
    if not a or not b:
        return 1.0
    n, m = len(a), len(b)
    prev = [0.0] * (m + 1)
    for j in range(1, m + 1):
        prev[j] = prev[j - 1] + _indel(b[j - 1])
    for i in range(1, n + 1):
        cur = [prev[0] + _indel(a[i - 1])] + [0.0] * m
        for j in range(1, m + 1):
            cur[j] = min(prev[j - 1] + _sub(a[i - 1], b[j - 1]),
                         prev[j] + _indel(a[i - 1]),
                         cur[j - 1] + _indel(b[j - 1]))
        prev = cur
    return min(1.0, prev[m] / max(n, m))


# --- Text to keys (from the trial) -----------------------------------------------------------

def gurmukhi_to_deva(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == "ੰ":        # tippi
            out.append("ं")
        elif ch == "ੱ":      # addak (doubles the next consonant): drop
            continue
        elif ch in ("ੲ", "ੳ"):   # iri, ura bearers
            out.append("अ" if ch == "ੲ" else "उ")
        elif ch == "ੴ":
            out.append("ओं")
        elif 0x0A00 <= o <= 0x0A6F:
            out.append(chr(o - 0x100))
        else:
            out.append(ch)
    return "".join(out)


def key_of(word):
    """Sound key for a recognizer word, which may come back in Roman, Devanagari or Gurmukhi letters."""
    if re.search(r"[਀-੿]", word):
        word = deva_to_iast(gurmukhi_to_deva(word))
    elif re.search(r"[ऀ-ॿ]", word):
        word = deva_to_iast(word)
    return sound_key(word)


def roman_words(line):
    """BaniDB's Roman letters for a line, as words without punctuation or verse numbers."""
    line = line.replace("(n)", "n").replace("(N)", "n")
    return [w for w in (re.sub(r"[^A-Za-z']", "", t) for t in line.split()) if w]


def line_keys(roman):
    return [k for k in (sound_key(w) for w in roman_words(roman)) if k]


# --- Transcripts ---------------------------------------------------------------------------------

def transcriber():
    """The compiled transcriber, built from scripts/tools/transcribe.swift on first use."""
    if not os.path.exists(TRANSCRIBER) or os.path.getmtime(TRANSCRIBER) < os.path.getmtime(TRANSCRIBER_SRC):
        os.makedirs(TOOLS, exist_ok=True)
        subprocess.run(["swiftc", "-O", "-parse-as-library", TRANSCRIBER_SRC, "-o", TRANSCRIBER], check=True)
    return TRANSCRIBER


def transcribe(audio_path, out_path):
    """Word-timed transcript of a recording, cached at out_path. Converts to 16 kHz mono WAV first."""
    if os.path.exists(out_path) and os.path.getsize(out_path) > 0:
        return out_path
    tool = transcriber()
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "audio.wav")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", audio_path, "-ac", "1", "-ar", "16000", wav], check=True)
        r = subprocess.run([tool, LOCALE, wav], capture_output=True, text=True, env=dict(os.environ, TIMINGS="1"))
        if r.returncode != 0 or "ERROR" in r.stdout:
            raise RuntimeError("transcriber failed on %s: %s %s" % (audio_path, r.stdout[-500:], r.stderr[-500:]))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path + ".part", "w", encoding="utf-8") as f:
        f.write(r.stdout)
    os.replace(out_path + ".part", out_path)
    return out_path


WHISPER = "whisper-cli"                                              # brew install whisper-cpp
WHISPER_MODEL = os.path.join(TOOLS, "ggml-large-v3-turbo.bin")    # whisper.cpp's large-v3-turbo, from its Hugging Face page


def transcribe_whisper(audio_path, out_path):
    """A second recognizer: whisper.cpp in Hindi mode, written in the same word@start-end form as
    transcribe(). It hears recordings Apple's recognizer can't follow (several of Bhai Rajinderpal
    Singh's). Punjabi mode was slower and fell into repeating syllables on the same audio."""
    if os.path.exists(out_path) and os.path.getsize(out_path) > 0:
        return out_path
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "audio.wav")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", audio_path, "-ac", "1", "-ar", "16000", wav], check=True)
        base = os.path.join(tmp, "out")
        r = subprocess.run([WHISPER, "-m", WHISPER_MODEL, "-f", wav, "-l", "hi", "-ml", "1", "-sow", "-mc", "0",
                            "-dtw", "large.v3.turbo", "-oj", "-of", base, "-np"],
                           capture_output=True, encoding="utf-8", errors="replace")
        if r.returncode != 0 or not os.path.exists(base + ".json"):
            raise RuntimeError("whisper failed on %s: %s" % (audio_path, r.stderr[-500:]))
        # Word-sized segments sometimes cut a letter in half; read tolerantly and drop the pieces.
        with open(base + ".json", encoding="utf-8", errors="replace") as f:
            segments = json.load(f)["transcription"]
    words = []
    for seg in segments:
        text = seg["text"].replace("\ufffd", "").strip()
        if text and " " not in text:
            words.append("%s@%.2f-%.2f" % (text, seg["offsets"]["from"] / 1000, seg["offsets"]["to"] / 1000))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path + ".part", "w", encoding="utf-8") as f:
        f.write("whisper hi %s\n   timings: %s\n" % (os.path.basename(audio_path), " ".join(words)))
    os.replace(out_path + ".part", out_path)
    return out_path


def read_transcript(path):
    """The recognizer's words as (sound key, start, end, raw word), in time order."""
    text = open(path, encoding="utf-8").read()
    got = []
    for w, s, e in re.findall(r"(\S+)@(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)", text):
        k = key_of(w)
        if k:
            got.append((k, float(s), float(e), w))
    got.sort(key=lambda g: g[1])
    return got


# --- Word alignment and line starts (from the trial) -----------------------------------------

GOOD_WORD = 0.45   # a matched word counts when its normalized cost is at most this


def align_words(exp, got):
    """Banded word-level alignment of expected words to heard words (one-to-one, one-to-two,
    two-to-one). exp: [(line index, key)]; got: [(key, start, end, raw)].
    Returns {expected index: (first heard index, last heard index, cost)}."""
    n, m = len(exp), len(got)
    band = max(250, int(0.15 * max(n, m)))
    INF = float("inf")
    D = {(0, 0): (0.0, None)}

    def get(i, j):
        return D.get((i, j), (INF, None))[0]

    for i in range(0, n + 1):
        center = int(i * m / max(n, 1))
        for j in range(max(0, center - band), min(m, center + band) + 1):
            if i == 0 and j == 0:
                continue
            best, how = INF, None
            if i > 0 and j > 0:
                c = get(i - 1, j - 1) + cost(exp[i - 1][1], got[j - 1][0])
                if c < best: best, how = c, (1, 1)
            if i > 0 and j > 1:
                c = get(i - 1, j - 2) + cost(exp[i - 1][1], got[j - 2][0] + got[j - 1][0]) + 0.1
                if c < best: best, how = c, (1, 2)
            if i > 1 and j > 0:
                c = get(i - 2, j - 1) + cost(exp[i - 2][1] + exp[i - 1][1], got[j - 1][0]) + 0.1
                if c < best: best, how = c, (2, 1)
            if i > 0:
                c = get(i - 1, j) + 0.9
                if c < best: best, how = c, (1, 0)
            if j > 0:
                c = get(i, j - 1) + 0.7
                if c < best: best, how = c, (0, 1)
            if how:
                D[(i, j)] = (best, how)

    i, j = n, min(range(max(0, m - band), m + 1), key=lambda jj: get(n, jj))
    match = {}
    while i > 0 or j > 0:
        di, dj = D[(i, j)][1]
        if di and dj:
            c = cost("".join(exp[k][1] for k in range(i - di, i)), "".join(got[k][0] for k in range(j - dj, j)))
            for k in range(i - di, i):
                match[k] = (j - dj, j - 1, c)
        i, j = i - di, j - dj
    return match


def line_starts(romans, got):
    """Our tool's timing for a list of lines (their Roman letters) in one recording.
    Returns [{start, end, matched, words}] per line; lines with no matched word are spaced evenly
    between their neighbors and marked guessed."""
    exp = [(li, k) for li, r in enumerate(romans) for k in line_keys(r)]
    match = align_words(exp, got) if exp and got else {}
    n = len(romans)
    starts, ends, matched = [None] * n, [None] * n, [0] * n
    for k, (gs, ge, c) in sorted(match.items()):
        if c > GOOD_WORD:
            continue
        li = exp[k][0]
        matched[li] += 1
        if starts[li] is None:
            starts[li] = got[gs][1]
        ends[li] = got[ge][2]
    guessed = [s is None for s in starts]
    i = 0
    while i < n:
        if starts[i] is None:
            j = i
            while j < n and starts[j] is None:
                j += 1
            lo = ends[i - 1] if i > 0 and ends[i - 1] else 0.0
            hi = starts[j] if j < n else (ends[i - 1] or lo) + 3.0 * (j - i)
            for k in range(i, j):
                starts[k] = lo + (hi - lo) * (k - i) / (j - i)
                ends[k] = lo + (hi - lo) * (k - i + 1) / (j - i)
            i = j
        else:
            i += 1
    return [{"start": starts[i], "end": ends[i], "matched": matched[i], "words": len(line_keys(romans[i])),
             "guessed": guessed[i]} for i in range(n)]


def heard_between(got, start, end, pad=0.25):
    """The heard words whose middle falls inside [start - pad, end + pad], as one sound key."""
    return "".join(k for k, s, e, _ in got if start - pad <= (s + e) / 2 <= end + pad)


def load_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)
