#!/usr/bin/env python3
"""
Timing a recording of one shabad, kirtan included (#804, docs/record-shabad-spec.md R1): the reference for the
apps' own code (KirtanTiming.swift, KirtanTiming.kt). From the trial in scripts/trials/2026-12-31-kirtan-lines.

The kirtan model scores every letter piece 25 times a second. The shabad is known, so the best path through the
shabad's own pieces is found (a Viterbi search): it can stay, go on to the next piece, or go from the end of any
word to the start of any line or word at a cost, since kirtan repeats lines and goes back to the rahao. A filler
stands for instruments, talk and anything else that isn't in the shabad.

What comes out is the rows the apps already play (TrackTiming): line, start, end, flag, row, word starts. A line
sung again is another row. So is a line whose words go back, since a row holds each word once. A row with flag 1
is dark: more than DARK seconds without the shabad, or a line too little of which was clearly heard.
"""
import math
import re
import unicodedata

FRAME = 0.04                            # seconds a frame of the model's scores lasts
NEXT, LINE, WORD, FILLER = 1.0, 3.0, 6.0, 0.7     # what moving costs, in log-probability; the filler's is per frame
DARK, LEAST = 20.0, 1.0                 # seconds
CLEAR = -0.7                            # a piece is clearly heard within this of the model's best guess
HEARD, SHARE = 7, 0.4                   # pieces clearly heard for a line to light, or this share of a short line
LOW = -1e9


def spoken(gurmukhi):
    """A line's spoken words, as ReaderLogic.spokenWordIndices counts them."""
    def letter(c):
        v = ord(c)
        return 0x0A05 <= v <= 0x0A39 or 0x0A59 <= v <= 0x0A5E or 0x0A72 <= v <= 0x0A74
    return [w for w in gurmukhi.split() if any(letter(c) for c in w)]


def pieces(word, index):
    """A word as the model's letter pieces, the longest first. Characters it doesn't have are left out. The text
    has ਸ਼ as one character and the model as two, the letter and its dot, so the word is taken apart first."""
    s, out = "▁" + re.sub(r"[^ਁ-ੵ]", "", unicodedata.normalize("NFD", word)), []
    while s:
        for k in range(len(s), 0, -1):
            if s[:k] in index:
                out.append(index[s[:k]])
                s = s[k:]
                break
        else:
            s = s[1:]
    return out


class Tracker:
    """The path, found frame by frame. `lines` is a list of lines, each a list of words, each a list of pieces."""

    def __init__(self, lines, blank=256):
        self.blank = blank
        self.piece, self.line, self.word, self.jump, self.ends, self.step, self.same = [], [], [], [], [], [], []
        self.size = []                                  # pieces in each line
        self.words = [len(words) for words in lines]    # spoken words in each line
        for li, words in enumerate(lines):
            first = len(self.piece)
            for wn, ids in enumerate(words):
                for k, p in enumerate(ids):
                    new_line = len(self.piece) == first
                    self.same.append(bool(self.piece) and self.piece[-1] == p)
                    self.step.append(NEXT if new_line else 0.0)
                    self.jump.append(LINE if new_line else WORD if k == 0 else math.inf)
                    self.piece.append(p)
                    self.line.append(li)
                    self.word.append(wn)
                    self.ends.append(k == len(ids) - 1)
            self.size.append(len(self.piece) - first)
        m = len(self.piece)
        self.on, self.off, self.fil = [LOW] * m, [LOW] * m, 0.0
        self.back = []                                  # per frame: a code per piece, the jump's source, the filler's

    def feed(self, e):
        """One frame of log-probabilities."""
        m, on, off, fil = len(self.piece), self.on, self.off, self.fil
        top = max(e)
        # The best word end to leave from.
        be, bv = 0, LOW * 2
        for j in range(m):
            v = max(on[j], off[j]) if self.ends[j] else LOW
            if v > bv:
                be, bv = j, v
        src = be if on[be] >= off[be] else m + be
        leave, source = (bv, src) if bv >= fil else (fil, 2 * m)
        codes, new_on, new_off = [0] * m, [0.0] * m, [0.0] * m
        for j in range(m):
            s = e[self.piece[j]]
            a = on[j]
            b = (off[j - 1] if j else LOW) - self.step[j]
            c = LOW if j == 0 or self.same[j] else on[j - 1] - self.step[j]
            d = leave - self.jump[j]
            best, code = a, 0
            if b > best: best, code = b, 1
            if c > best: best, code = c, 2
            if d > best: best, code = d, 3
            new_on[j] = best + s
            blank_from_on = on[j] > off[j]
            new_off[j] = (on[j] if blank_from_on else off[j]) + e[self.blank]
            codes[j] = code | (4 if blank_from_on else 0) | (8 if s - top >= CLEAR else 0)
        fil_stays = fil >= bv
        self.back.append((codes, source, 2 * m if fil_stays else src))
        self.on, self.off, self.fil = new_on, new_off, (fil if fil_stays else bv) + top - FILLER

    def path(self):
        """(frame, piece, clearly heard) for every frame spent on a piece, in time order."""
        m = len(self.piece)
        if not self.back or not m:
            return []
        s, best = 0, LOW * 2
        for j, v in enumerate(self.on + self.off + [self.fil]):
            if v > best:
                s, best = j, v
        out = []
        for t in range(len(self.back) - 1, -1, -1):
            codes, source, fil_source = self.back[t]
            if s == 2 * m:
                s = fil_source
            elif s >= m:
                s = s - m if codes[s - m] & 4 else s
            else:
                out.append((t, s, bool(codes[s] & 8)))
                code = codes[s] & 3
                s = s if code == 0 else m + s - 1 if code == 1 else s - 1 if code == 2 else source
        out.reverse()
        return out


def rows(tracker, duration):
    """[line, start, end, flag, word 2's start, ...] in time order, lines counted from 0."""
    t = tracker
    runs = []
    for step in t.path():
        f, j, _clear = step
        if runs and t.line[runs[-1][-1][1]] == t.line[j] and (f - runs[-1][-1][0]) * FRAME <= DARK:
            runs[-1].append(step)
        else:
            runs.append([step])
    kept = []
    for r in runs:
        size = t.size[t.line[r[0][1]]]
        clear = len({j for _f, j, c in r if c})
        if (r[-1][0] - r[0][0]) * FRAME >= LEAST and clear >= min(HEARD, math.ceil(SHARE * size)):
            kept.append(r)
    passes = []                                         # (line, [(word, frame it starts)], last frame)
    for r in kept:
        prev = None
        for f, j, _c in r:
            if prev is None or j < prev:                # the start of a run, or the words go back
                passes.append((t.line[j], [(t.word[j], f)], f))
            elif t.word[j] != t.word[prev]:
                passes[-1][1].append((t.word[j], f))
            passes[-1] = (passes[-1][0], passes[-1][1], f)
            prev = j
    out = []
    for i, (li, words, last) in enumerate(passes):
        start = words[0][1] * FRAME
        end = passes[i + 1][1][0][1] * FRAME if i + 1 < len(passes) else duration
        dark = end - last * FRAME > DARK
        lit_end = last * FRAME + 1.0 if dark else end
        count = t.words[li]
        starts, k = [], 0
        for w in range(count):
            # A word not sung in this pass: with the next one that was, or at the end, so it never lights.
            while k < len(words) and words[k][0] < w:
                k += 1
            starts.append(words[k][1] * FRAME if k < len(words) else lit_end)
        starts[0] = start
        out.append([li, r2(start), r2(lit_end), 0] + [r2(x) for x in starts[1:]])
        if dark:
            out.append([li, r2(lit_end), r2(end), 1])
    return out


def r2(x):
    return math.floor(x * 100 + 0.5) / 100


def time_shabad(scores, gurmukhi_lines, vocab, duration):
    """Rows for a recording's scores (frames by pieces) against a shabad's lines."""
    index = {p: i for i, p in enumerate(vocab)}
    t = Tracker([[pieces(w, index) for w in spoken(g)] for g in gurmukhi_lines], blank=len(scores[0]) - 1)
    for e in scores:
        t.feed(e)
    return rows(t, duration)
