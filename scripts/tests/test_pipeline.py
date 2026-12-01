"""
Pipeline tests (spec 7): the Khalis position-to-line mapping, the sibling proofs, and the data the app
gets. Standard library only.

Run from the repo root:  python3 -m unittest discover -s scripts/tests -v
The data checks skip when data/timings or data/app isn't there.
"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import audio_tools as at  # noqa: E402
import import_timings as imp  # noqa: E402
import align_book_audio as ab  # noqa: E402
import word_timings as wt  # noqa: E402

ROOT = os.path.join(HERE, "..", "..")
TIMINGS = os.path.join(ROOT, "data", "timings")
APP = os.path.join(ROOT, "data", "app")


def line(i, roman, hd=0, flags=(1, 1, 1, 1)):
    return {"i": i, "id": 100 + i, "keys": "".join(at.line_keys(roman)), "len": list(flags), "hd": hd, "roman": roman}


class MappingTests(unittest.TestCase):
    """map_entries on a hand-made bani and a hand-made transcript."""

    ROMANS = ["ik oankaar satigur prasaadh", "aadh sach jugaadh sach", "hai bhee sach naanak hosee bhee sach",
              "sochai soch na hovee je sochee lakh vaar", "chupai chup na hovee je laai rahaa liv taar"]

    def transcript(self, order):
        got, t = [], 0.0
        for i in order:
            for w in self.ROMANS[i].split():
                got.append((at.sound_key(w), t, t + 0.4, w))
                t += 0.5
            t += 0.5
        return got

    def entries_for(self, order, positions):
        out, t = [], 0.0
        for i, pos in zip(order, positions):
            n = len(self.ROMANS[i].split())
            out.append({"text": str(pos), "start": t, "end": t + 0.5 * n + 0.5})
            t += 0.5 * n + 0.5
        return out

    def test_positions_that_line_up(self):
        lines = [line(i, r) for i, r in enumerate(self.ROMANS)]
        order = [0, 1, 2, 3, 4]
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, self.entries_for(order, [1, 2, 3, 4, 5]), [self.transcript(order)])
        self.assertEqual([m["i"] for m in mapped], order)
        self.assertTrue(all(m["how"] == "proved" for m in mapped))

    def test_a_shifted_copy_is_found_by_content(self):
        # Khalis's copy numbers these lines 31 to 35: the content still finds lines 0 to 4.
        lines = [line(i, r) for i, r in enumerate(self.ROMANS)]
        order = [0, 1, 2, 3, 4]
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, self.entries_for(order, [31, 32, 33, 34, 35]), [self.transcript(order)])
        self.assertEqual([m["i"] for m in mapped], order)

    def test_lines_outside_the_tracks_length_are_never_chosen(self):
        lines = [line(i, r, flags=(0, 0, 1, 1) if i == 2 else (1, 1, 1, 1)) for i, r in enumerate(self.ROMANS)]
        order = [0, 1, 3, 4]
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, self.entries_for(order, [1, 2, 4, 5]), [self.transcript(order)])
        self.assertNotIn(2, [m["i"] for m in mapped])


    def test_audio_of_other_words_proves_nothing(self):
        # The recognizer heard a different text entirely: no entry may be proved, and none may light.
        lines = [line(i, r) for i, r in enumerate(self.ROMANS)]
        other = "tav prasaad savaiye sraavag sudh samooh sidhaan ke dhekh firio ghar jog jatee ke".split()
        got = [(at.sound_key(w), 0.5 * k, 0.5 * k + 0.4, w) for k, w in enumerate(other * 3)]
        entries = [{"text": str(p), "start": 4.0 * (p - 1), "end": 4.0 * p} for p in range(1, 6)]
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, entries, [got])
        self.assertEqual([m["how"] for m in mapped if m["how"] in ("proved", "path")], [])

    def test_a_skipped_position_mid_track_shifts_the_offset(self):
        # Khalis's copy skips a position after the third line (as Rehras does near its Savaiya).
        romans = self.ROMANS + ["sochai soch na hovee", "bhukhiaa bhukh na utaree je bannaa pureeaa bhaar",
                                "sahas siaanapaa lakh hoh ta ik na chalai naal", "kiv sachiaaraa hoieeai kiv kooRai tuTai paal",
                                "hukam rajaiee chalanaa naanak likhiaa naal"]
        lines = [line(i, r) for i, r in enumerate(romans)]
        order = list(range(10))
        got, t, entries = [], 0.0, []
        for i in order:
            n = len(romans[i].split())
            for w in romans[i].split():
                got.append((at.sound_key(w), t, t + 0.4, w))
                t += 0.5
            entries.append({"text": str(i + 1 if i < 3 else i + 2), "start": t - 0.5 * n, "end": t + 0.5})
            t += 0.5
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, entries, [got])
        self.assertEqual([m["i"] for m in mapped], order)

    def test_a_backwards_entry_keeps_its_end(self):
        # Jaap Sahib, track 1004, position 373: start 481.335, end 480.951; the end is right.
        lines = [line(i, r) for i, r in enumerate(self.ROMANS)]
        entries = [{"text": "1", "start": 470.0, "end": 478.8}, {"text": "2", "start": 478.8, "end": 481.335},
                   {"text": "3", "start": 481.335, "end": 480.951}, {"text": "4", "start": 480.951, "end": 485.0}]
        _, mapped = imp.map_entries({"lengths": ["sgpc"]}, lines, entries, [[]])
        self.assertAlmostEqual(mapped[2]["end"], 480.951)
        self.assertLess(mapped[2]["start"], mapped[2]["end"])
        self.assertAlmostEqual(mapped[1]["end"], mapped[2]["start"])


class LengthTests(unittest.TestCase):

    LINES = [{"i": 0, "id": 1, "len": [1, 1, 1, 1], "hd": 1}, {"i": 1, "id": 2, "len": [1, 1, 1, 1], "hd": 0},
             {"i": 2, "id": 3, "len": [0, 1, 1, 1], "hd": 0}, {"i": 3, "id": 4, "len": [0, 0, 1, 1], "hd": 0},
             {"i": 4, "id": 5, "len": [0, 0, 0, 1], "hd": 0}]

    def test_a_recording_is_offered_at_the_lengths_it_recites(self):
        lengths, _, gaps = imp.measured_lengths(self.LINES, {1, 2}, ["taksal"])
        self.assertEqual(lengths, ["medium"], "lines 1 and 2 are the Medium body; Khalis's label is overruled")
        self.assertEqual(gaps["medium"], {"missing": [], "outside": []})

    def test_the_label_stands_only_above_the_floor(self):
        # Lines 1 and 3 fit no length (3 is Taksal-only, and 2 is missing), and they are half of Buddha Dal.
        lengths, cover, _ = imp.measured_lengths(self.LINES, {1, 3}, ["buddhaDal"])
        self.assertEqual(cover["buddhaDal"], 0.5)
        self.assertEqual(lengths, [], "half of Buddha Dal is under the floor, and no length fits")


class SiblingTests(unittest.TestCase):

    def ctx(self, track, proved):
        return {"track": {"track": track, "bani": 6, "lengths": ["sgpc"]},
                "mapped": [{"pos": p, "i": i, "how": "proved"} for p, i in proved.items()]}

    def test_voices_that_agree(self):
        proofs, report = imp.sibling_proofs([self.ctx(1, {1: 0, 2: 1, 3: 2}), self.ctx(2, {1: 0, 2: 1})])
        self.assertEqual(proofs[(6, ("sgpc",))], {1: 0, 2: 1, 3: 2})
        self.assertEqual((report["positions_proved_in_two_or_more_tracks"], report["of_those_agreeing"]), (2, 2))

    def test_a_disagreement_is_settled_by_text_order(self):
        # Tav-Prasad Savaiye, Nov 28: one voice put position 2 on line 2, another on line 1; position 3 is line 2.
        proofs, report = imp.sibling_proofs([self.ctx(1, {1: 0, 2: 2, 3: 2}), self.ctx(2, {1: 0, 2: 1, 3: 2})])
        self.assertEqual(proofs[(6, ("sgpc",))][2], 1)
        self.assertEqual(report["conflicts"][0]["kept"], 1)

    def test_a_proof_that_breaks_the_order_is_dropped(self):
        proofs, _ = imp.sibling_proofs([self.ctx(1, {1: 0, 2: 9, 3: 2})])
        self.assertNotIn(2, proofs[(6, ("sgpc",))])


@unittest.skipUnless(os.path.exists(os.path.join(TIMINGS, "tracks.json")), "data/timings isn't built")
class ImportedDataTests(unittest.TestCase):

    def test_every_track_is_recorded_with_a_pass_rate(self):
        tracks = at.load_json(os.path.join(TIMINGS, "tracks.json"))
        self.assertEqual(len(tracks), 27)
        for t in tracks:
            self.assertIn(t["status"], ("passed", "failed"))
            self.assertIsInstance(t["pass_rate"], float)
            self.assertTrue(os.path.exists(os.path.join(TIMINGS, "%d.json" % t["track"])))

    def test_timed_lines_follow_the_text_order(self):
        for t in at.load_json(os.path.join(TIMINGS, "tracks.json")):
            if t["status"] != "passed":
                continue
            shown = [row[4] for row in at.load_json(os.path.join(TIMINGS, "%d.json" % t["track"]))["lines"] if row[3] == 0]
            back = sum(1 for a, b in zip(shown, shown[1:]) if b < a)
            # A reciter may go back to repeat a line; anything more means the mapping broke.
            self.assertLessEqual(back, max(3, len(shown) // 50), "track %d goes back %d times" % (t["track"], back))
            far = [(a, b) for a, b in zip(shown, shown[1:]) if b < a - 3]
            self.assertEqual(far, [], "track %d jumps back more than three lines" % t["track"])

    def test_every_conflict_between_voices_was_settled(self):
        report = at.load_json(os.path.join(TIMINGS, "agreement.json"))
        self.assertEqual([c for c in report["conflicts"] if c["kept"] is None], [])


@unittest.skipUnless(os.path.exists(os.path.join(imp.TRANSCRIPTS, "1021.txt")), "no transcripts in data/raw")
class LiveMappingTests(unittest.TestCase):
    """The mapping itself, rerun on the cached transcripts, so a change to its rules shows here before a
    re-import is committed (pipeline review, Nov 28)."""

    @classmethod
    def setUpClass(cls):
        tracks = {t["track"]: t for t in at.load_json(os.path.join(imp.KHALIS, "tracks.json"))}
        cls.rehras = imp.prove_track(tracks[1021])
        cls.jaap = imp.prove_track(tracks[1004])

    def test_rehras_around_the_skipped_position(self):
        # Khalis skips position 472; the audio at 951 to 959 s is "dohra, raam kathaa..., surag baas...".
        by_pos = {}
        for m in self.rehras["mapped"]:
            by_pos.setdefault(m["pos"], m)
        for pos, line_id in ((469, 87307), (470, 87308), (471, 87309), (488, 87326)):
            self.assertEqual(by_pos[pos].get("id"), line_id, "Rehras position %d" % pos)

    def test_a_wrong_line_is_rarely_proved(self):
        # Score each lit Rehras entry's heard words against the line five further on: the proof rule must
        # turn almost all of those down (the pipeline review measured 5 to 12% slipping through).
        apple = at.read_transcript(os.path.join(imp.TRANSCRIPTS, "1021.txt"))
        whisper = at.read_transcript(os.path.join(imp.WHISPER_TRANSCRIPTS, "1021.txt"))
        allowed = self.rehras["allowed"]
        order = {l["i"]: n for n, l in enumerate(allowed)}
        tried = wrongly = 0
        for m in self.rehras["mapped"]:
            if not m["ok"] or m["i"] not in order or order[m["i"]] + 6 >= len(allowed):
                continue
            heard = [h for h in (at.heard_between(g, m["start"], m["end"]) for g in (apple, whisper)) if h]
            if not heard:
                continue
            k = order[m["i"]] + 5
            wrong, neighbors = allowed[k], (allowed[k - 1], allowed[k + 1])
            scores = [(at.cost(h, wrong["keys"]), min(at.cost(h, n["keys"]) for n in neighbors)) for h in heard]
            tried += 1
            wrongly += any(c <= imp.BAR and c <= rival for c, rival in scores)
        self.assertGreater(tried, 300)
        self.assertLess(wrongly / tried, 0.15, "%d of %d wrong lines proved" % (wrongly, tried))

    def test_the_long_recording_aligner_holds_its_place(self):
        # Step 7's windowed aligner on Sukhmani Sahib (87 minutes, Bhai Rajinderpal Singh), with Khalis's
        # hand-made starts as the answer: Apple's recognizer must put 90% of all lines within a second.
        t = [x for x in at.load_json(os.path.join(TIMINGS, "tracks.json")) if x["track"] == 4031][0]
        allowed = [l for l in imp.bani_lines(31) if any(l["len"][imp.FLAG[x]] for x in t["lengths"])]
        truth = {}
        for _lid, start, _end, flag, row in (r[:5] for r in at.load_json(os.path.join(TIMINGS, "4031.json"))["lines"]):
            if flag == 0:
                truth.setdefault(row, start)
        got = at.read_transcript(os.path.join(imp.TRANSCRIPTS, "4031.txt"))
        res = at.long_line_starts([l["roman"] for l in allowed], got)
        close = sum(1 for l, o in zip(allowed, res) if l["i"] in truth and o["start"] is not None and abs(o["start"] - truth[l["i"]]) <= 1.0)
        self.assertGreaterEqual(close / len(truth), 0.90)

    def test_jaap_numbering_matches_banidb(self):
        # Khalis numbers Jaap Sahib as BaniDB does, so a lit entry at position p is line p - 1.
        lit = [m for m in self.jaap["mapped"] if m["ok"]]
        straight = sum(1 for m in lit if m["i"] == m["pos"] - 1)
        self.assertGreaterEqual(straight / len(lit), 0.99)


@unittest.skipUnless(os.path.exists(os.path.join(APP, "library.json")), "data/app isn't built")
class BookAlignmentTests(unittest.TestCase):
    """Step 7's book aligner on a Khalis recording of a bani that sits whole in the book, with Khalis's
    hand-made starts as the answer."""

    def test_sukhmani_found_and_timed_in_the_whole_book(self):
        lines = ab.book_lines("G")
        first_of_page = {}
        for l in lines:
            first_of_page.setdefault(l["page"], l["i"])
        t = [x for x in at.load_json(os.path.join(TIMINGS, "tracks.json")) if x["track"] == 4031][0]
        gots = [at.read_transcript(os.path.join(d, "4031.txt")) for d in (imp.TRANSCRIPTS, imp.WHISPER_TRANSCRIPTS)]
        truth = {}
        for line_id, start, _end, flag, _row in (r[:5] for r in at.load_json(os.path.join(TIMINGS, "4031.json"))["lines"]):
            if flag == 0:
                truth.setdefault(line_id, start)
        true_start = min(l["i"] for l in lines if l["id"] in truth)
        lo = ab.footing(lines, gots, first_of_page[262] + 40)        # a guess 40 lines late
        self.assertEqual(lo, true_start)
        span = lines[lo:ab.span_end(lines, lo, t["duration"])]
        timed = ab.time_lines(span, gots, t["duration"])
        self.assertTrue(all(a[1] < b[1] for a, b in zip(timed, timed[1:])), "starts rise with the text")
        self.assertTrue(all(a[2] == b[1] for a, b in zip(timed, timed[1:])), "entries back to back")
        lit = [(span[k]["id"], start) for k, start, _, flag in timed if flag == 0]
        in_bani = [(i, start) for i, start in lit if i in truth]
        self.assertEqual(len(in_bani), len(lit), "nothing lit outside the bani")
        self.assertGreaterEqual(len(in_bani) / len(truth), 0.90)
        close = sum(1 for i, start in in_bani if abs(start - truth[i]) <= 1.0)
        self.assertGreaterEqual(close / len(in_bani), 0.95)


class AppDataTests(unittest.TestCase):

    def test_dropped_translations_are_gone(self):
        drops = at.load_json(os.path.join(ROOT, "scripts", "data", "library.json"))["drop_translations"]
        for n in (1, 500, 1430):
            for l in at.load_json(os.path.join(APP, "pages", "G", "%04d.json" % n))["lines"]:
                for lang, keys in drops.items():
                    for key in keys:
                        self.assertNotIn(key, (l.get("t") or {}).get(lang, {}))


if __name__ == "__main__":
    unittest.main()


def heard(*words):
    """A hand-made transcript: (word, start) pairs, each word 0.3 s long."""
    return [(at.key_of(w), t, t + 0.3, w) for w, t in words]


class WordTimingTests(unittest.TestCase):
    """word_timings.py (#673) on hand-made lines and transcripts."""

    WORDS = ["sochai", "soch", "na", "hoviee"]

    def test_heard_words_start_where_they_were_heard(self):
        got = heard(("soch", 10.1), ("soch", 10.9), ("na", 11.4), ("hoe", 11.7))
        starts, used, _ = wt.time_entry(self.WORDS, 10.0, 12.5, [got, []])
        self.assertEqual(used, 0)
        self.assertEqual(starts[0], 10.0, "the first word starts with the line")
        self.assertEqual(starts[1:3], [10.9, 11.4])

    def test_an_unheard_word_goes_between_its_neighbors_by_length(self):
        # "na" has no heard start: it sits between "soch" (10.9) and "hoviee" (11.8), after soch's 4 letters.
        starts, heard_count = wt.place_words(self.WORDS, [10.0, 10.9, None, 11.8], 10.0, 12.5)
        self.assertAlmostEqual(starts[2], 10.9 + 0.9 * 4 / 6)
        self.assertEqual(starts[3], 11.8)
        self.assertEqual(heard_count, 2, "word 1 doesn't count")

    def test_two_words_heard_as_one_start_together_in_order(self):
        # The recognizer heard "na hoviee" as one word: the aligner gives it to both. The first takes its
        # start and the second is placed after it, before the line ends.
        got = heard(("sochai", 10.0), ("soch", 10.9), ("hoviee", 11.8))
        starts, _, per = wt.time_entry(self.WORDS, 10.0, 12.5, [got])
        self.assertEqual(per[0][2:], [11.8, None])
        self.assertEqual(starts, sorted(starts))
        self.assertLess(starts[3], 12.5)

    def test_only_word_one_heard_lights_the_whole_line(self):
        # Word 1 always starts with the line, so hearing it says nothing about the others (review finding 2).
        got = heard(("sochai", 10.0))
        starts, _, _ = wt.time_entry(self.WORDS, 10.0, 12.5, [got])
        self.assertIsNone(starts)

    def test_words_heard_at_one_instant_dont_count_as_heard(self):
        # A recognizer that stamps several words with the same start heard nothing to place them by.
        got = [(at.key_of(w), 10.5, 10.5, w) for w in self.WORDS]
        starts, _, _ = wt.time_entry(self.WORDS, 10.0, 12.5, [got])
        self.assertIsNone(starts)

    def test_apple_first_whisper_when_apple_falls_short(self):
        apple = heard(("sochai", 10.0), ("na", 11.4), ("hoviee", 11.8))
        whisper = heard(("sochai", 10.0), ("soch", 10.8), ("na", 11.3), ("hoviee", 11.7))
        _, used, _ = wt.time_entry(self.WORDS, 10.0, 12.5, [apple, whisper])
        self.assertEqual(used, 0, "Apple heard 2 of words 2 to 4: enough, so it's used though whisper heard more")
        _, used, _ = wt.time_entry(self.WORDS, 10.0, 12.5, [heard(("sochai", 10.0)), whisper])
        self.assertEqual(used, 1)

    def test_every_word_stays_lit_long_enough_to_show(self):
        # Words crowded at 10.0, 10.02 and 10.05 spread to at least MIN_WORD apart; the last keeps room before
        # the line's end (review finding 3).
        starts = wt.spread([10.0, 10.02, 10.05, 10.5], 10.9)
        gaps = [b - a for a, b in zip(starts, starts[1:] + [10.9])]
        self.assertTrue(all(g >= wt.MIN_WORD - 1e-9 for g in gaps), gaps)
        self.assertEqual(starts[0], 10.0)
        self.assertIsNone(wt.spread([10.0, 10.1, 10.2, 10.3], 10.5), "four words can't each have 0.15 s in 0.5 s")

    def test_spoken_words_skip_dandas_and_numbers(self):
        self.assertEqual(wt.spoken_count("ਚੁਪੈ ਚੁਪ ਨ ਹੋਵਈ ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥੧॥"), 9)
        self.assertEqual(wt.spoken_count("ੴ ਸਤਿ ਨਾਮੁ ॥"), 3)
        self.assertEqual(wt.spoken_roman("ma(n)tr ||1||"), ["mantr"])
        self.assertEqual(wt.spoken_count("ਆਸਾ ਮਹਲਾ ੧ ॥"), 2, "the number isn't counted, so a heading like this lights whole")

    def test_words_split_as_the_app_splits_them(self):
        # A space before a vowel sign (a BaniDB typo on Dasam Granth page 35) stays inside one word, as Swift
        # keeps the space and the sign together as one character. So do the zero-width joiners.
        self.assertEqual(wt.app_words("ਨਾਸੇ ਸ ੁਬ੍ਰਿਤ ਸੁਬਾਸੇ"), ["ਨਾਸੇ", "ਸ ੁਬ੍ਰਿਤ", "ਸੁਬਾਸੇ"])
        self.assertEqual(wt.app_words("ਸਤਿ  ਨਾਮੁ ॥"), ["ਸਤਿ", "ਨਾਮੁ", "॥"], "a double space gives no empty word")
        self.assertEqual(wt.app_words("ਕ \u200cਖ"), ["ਕ \u200cਖ"])
