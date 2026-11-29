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
            order = {l["id"]: l["i"] for l in imp.bani_lines(t["bani"])}
            shown = [order[row[0]] for row in at.load_json(os.path.join(TIMINGS, "%d.json" % t["track"]))["lines"] if row[3] == 0]
            back = sum(1 for a, b in zip(shown, shown[1:]) if b < a)
            # A reciter may go back to repeat a line; anything more means the mapping broke.
            self.assertLessEqual(back, max(3, len(shown) // 50), "track %d goes back %d times" % (t["track"], back))

    def test_every_conflict_between_voices_was_settled(self):
        report = at.load_json(os.path.join(TIMINGS, "agreement.json"))
        self.assertEqual([c for c in report["conflicts"] if c["kept"] is None], [])


@unittest.skipUnless(os.path.exists(os.path.join(APP, "library.json")), "data/app isn't built")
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
