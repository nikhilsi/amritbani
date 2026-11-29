# Library review (step 9): November 29, 2026

**Reviewer:** an independent agent (Claude Opus) given commits aad9ec7, 22ae0df, e4c9357, 55cb952 and f2e165d, the spec and read-only access to the repo. It built the app and ran the tests. It wrote macOS programs that compile the app's own SearchLogic, ReaderLogic and AppData, and shaped every one of the 128,604 book lines with CoreText, TextKit and SwiftUI's ImageRenderer using the bundled Sant Lipi. It ran search on the real index and fetched BaniDB's Hukamnama. It edited nothing.

**Result:** 16 findings, 5 medium and 11 low. 15 are fixed the same day. Finding 14, search memory, is noted for later. It confirmed:

- the display swap never changes spaces, so pause marks still line up;
- the word joiner draws as nothing, and dandas no longer start lines (990 lines to 0 at 330 pt);
- first-letter keys match the build's, and multi-word English search works;
- the search delay task;
- favorites with bani-only lines;
- share-card theme colors;
- the Hukamnama's Amritsar dates;
- the untimed recording's player;
- that debug aids stay out of release builds, and that the network fetch sends nothing personal.

## Findings and answers

1. **The bindi swap made 30 lines worse and missed dotted circles in Chaupai Sahib, Rehras Sahib and Tav-Prasad Savaiye (medium).** *Fixed* with the reviewer's tested rule, plus one guard:
   - It moves a run of bindi, tippi or addak after the vowel signs, and after a virama and consonant.
   - It draws ੲ or ੳ with a vowel sign as the vowel letter.
   - The guard: a mark between two vowel signs on one letter is left alone.

   *Checked on every book line:* lines with a dotted circle went from 194 to 7, all BaniDB typos, and none draws worse than BaniDB's own order. On the simulator, Ang 386 ("ਜਾਈਂ") and Chaupai Sahib's ॥੩੮੬॥ line draw cleanly. docs/data-notes.md no longer claims the first version fixed it.
2. **English search searched a different translator than the reader shows (medium).** *Fixed:* the index holds every English translation of a line. search.json grew from 16 to 20.6 MB. Tested with Ang 1's default wording.
3. **Roman search missed the common spellings (medium).** *Fixed:*
   - Close spellings come first, then lines whose loose consonant outline matches. The outline drops vowels, h, y, doubled letters, word gaps and the nasal mark, and reads w as v.
   - The index keeps BaniDB's nasal mark as "~" so "amrit" finds "a(n)mirat".
   - A run of one letter finds nothing.
   - Tested on the bundled index: waheguru, satnam, ik onkar, ek onkar, "sukhmani sukh amrit prabh naam", "anand bhaya meri maye" (Anand Sahib's first line), "satgur paya" and "hukmee hovan aakaar".
4. **Save Image from the share sheet could crash without the photo library permission text (medium, plausible).** *Fixed:* NSPhotoLibraryAddUsageDescription is set ("AmritBani saves a line's card to your photos when you choose Save Image."). Listed for Nikhil's OK.
5. **The Hukamnama went stale when the app sat on the home screen (medium).** *Fixed:* it also refreshes when the app comes to the front, still at most every 30 minutes.
6. **The "not today's" note blamed the network while online (low).** *Fixed:* the service remembers whether the last fetch failed. Offline, the note says so; otherwise it says today's hasn't been posted in Amritsar yet.
7. **The home row showed a long heading for about 7% of shabads (low).** *Fixed:* lines naming the Guru (ਮਹਲਾ, ਮਃ) or the house (ਘਰੁ), and lines starting with ਰਾਗੁ or ਸਲੋਕ, count as headings too.
8. **List rows didn't keep dandas attached, and VoiceOver read their Gurmukhi (low).** *Fixed:* search results, favorites and the Hukamnama row keep dandas attached. VoiceOver reads the Roman letters and the place.
9. **Search screen states (low).** *Fixed:* there's no stale "No lines found" while a new search runs. If the index can't be read, the screen says so instead of spinning.
10. **Punjabi translations, word meanings and Gurmukhi names weren't drawn through the display rule (low).** *Fixed:* they are now.
11. **An untimed recording's Continue showed another recording's time, and the home row showed none (low).** *Fixed:* the time shows only for the same recording, and the home row shows it when there's no line.
12. **App text that no longer matched (low).** *Fixed, and listed for Nikhil's OK:*
    - About says the app keeps the text as BaniDB has it and draws some marks where the font needs them.
    - About credits SikhNet (Prof Sethi, Bhai Manjit Singh Bedi) and archive.org (Master Darshan Singh Ji).
    - Place labels read "Dasam Granth, page 45" everywhere.
    - The Favorites hint says "a line on any ang or bani".
13. **Validator and fetch-script gaps (low).** *Fixed:*
    - The validator checks an untimed track's bani, lengths, duration, size, and that no track ID repeats.
    - The fetch script's check mode works on a fresh clone, from the recorded size.
    - A new source download converts again.
14. **Search memory (low).** *Noted:* about 64 MB at peak and about 83 MB after. Precomputing the keys in the pipeline is the fix, if it's needed on older phones.
15. **A line opened from search, favorites or the Hukamnama wasn't marked, and Follow could pull the page away (low).** *Fixed:* the line gets the muted bar, and Follow holds still until you play or tap. Seen on the simulator.
16. **An open share sheet closed when a set moved on (low).** *Fixed:* a set's player owns the sheet.

Also: page buttons said "Page 1,385" (SwiftUI's number format) while titles said "Page 1386". Fixed.
