# Audio pipeline review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus) with read-only access to the repo, the Khalis audio and timing files, both transcripts, BaniDB's bani text and the committed timings. It re-ran the mapping read-only and reproduced all 27 committed timing files exactly, then attacked them. It edited nothing.

**Result:** 8 findings. All accepted and fixed the same day. The first two changed what we could honestly claim: before the review, the commit and the task note said every track was "100%, every line proved by its own audio", and that wasn't true.

## Findings and answers

**1. Wrong lines in Bhai Jarnail Singh's Taksal Rehras (track 1021).** Khalis skips position 472, so positions 469 to 471 sit one line off from everything after them. Three entries is too short a detour for the whole-track path to afford, so 469 and 470 lit Anand Sahib lines 32 lines further down, and 471 was a line late. Line 438 went untimed.
*Fixed:* after the path, a detour repair looks within 40 lines for a line the heard words match clearly (cost 0.30 or less) and much better (by 0.20). A run of two or more entries pointing to the same new offset moves there, and up to three neighbors come along when their line at the new offset fits better. A lone look-alike, as in Jaap Sahib, stays put. Positions 469 to 471 and 488 now match the reviewer's anchors, and a test reruns the mapping to check them.

**2. The proof claims were weaker than stated.** The proof rule passes a deliberately wrong line 5 to 12% of the time (14 to 20% in Jaap). Stretch entries passed with nothing heard. TRACK_BAR never bit. "2,016 of 2,016 agree" could not fail.
*Fixed:* stretch entries with nothing heard are "unheard" and stretch entries a neighbor's text beats are "doubtful"; both stay dark unless another voice proved that position. Only content proofs lend to other voices. tracks.json and the import's output count every category. The honest totals: 92.7% proved by their own audio, 6.1% by stretch, 1.1% borrowed, 0.1% dark. The spec says the agreement figure is a consistency check, not a proof. A test scores each Rehras entry against a wrong line and fails if more than 15% would be proved, so a loosened bar now breaks a test.

**3. Timings keyed by line ID, which repeats inside banis.** Rehras holds line 471 three times; Anand, Kirtan Sohila and Sukhmani repeat lines too.
*Fixed:* each timing row carries the line's place in the bani ([line, start, end, flag, row]). The validator checks each row points at its line, and the app lights, scrolls, taps and resumes by row.

**4. Measured lengths.** Bibi Indermohan Kaur's Medium Rehras recites 4 Taksal-only lines; the fallback to Khalis's label had no floor; untimed body lines weren't recorded.
*Fixed:* the fallback needs 85% coverage, and tracks.json lists, for each offered length, the lines it misses and the lines it times outside that length. Those outside lines don't show at that length; the highlight goes dark while they're recited. Noted in spec 4.4.

**5. The backwards Jaap entry was repaired the wrong way.** Its end is right and its start is the typo.
*Fixed:* the import keeps the end and splits the time with the entry before. The validator rejects overlapping entries.

**6. Calibration.** 91.3% left out 172 lines neither recognizer placed; Apple was trusted on a track where it heard 47 words.
*Fixed:* unplaced lines count as failures, and a recognizer that heard under a quarter of a track's words isn't used on it. Corrected figures: 88.1% of lines pass, 95.3% of those within a second.

**7. Download and upload checks.** Khalis's sizes are in MiB, a cut-short download didn't raise, timing files weren't re-fetched, and uploads were skipped on size alone. The commit's "matching checksum" was a manual sample, not in the script.
*Fixed:* downloads are checked against the server's Content-Length; timing files are always re-fetched; uploads check each file's sha1 against the fetch's record and store it on the object, and a file is skipped only when size and sha1 both match. All 27 were re-uploaded with their sha1.

**8. Tests wouldn't catch a mapping regression.**
*Fixed:* the tests rerun the real mapping on the cached transcripts (the Rehras anchors, Jaap's one-to-one numbering, the wrong-line proof rate), check measured lengths, the backwards entry and a mid-track shift on made-up data, and reject back-jumps of more than three lines. Breaking the proof bar, the switch cost or the clear-match bar now fails tests. With an infinite switch cost the mapping still comes out right, because the detour repair corrects every misplaced run.
