# Reader review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus), given the step 3 commits, the spec and read-only access to the repo and the built data. It built the app, ran the tests, checked the data with Python and compiled the app's model and logic files in a scratch program. It edited nothing.

**Result:** 10 findings. All 10 accepted and fixed the same day. Each was checked against the data or the code before fixing.

## Findings and answers

**1. Pause marks dropped on 290 lines.** BaniDB gives 395 word positions as strings (`"0"`), which the app read as a kind, not a position. Jaap Sahib had no pause marks at all.
*Fixed:* the build writes numbers, the app accepts both, and the validator fails on a non-numeric position. A data test checks that every line BaniDB marks in Japji, Jaap, Tav-Prasad Savaiye, Chaupai and Anand Sahib shows its pauses.

**2. No pauri or verse breaks in several daily banis.** Breaks came only from a change of shabad ID, and many banis keep one ID across their pauris (Anand Sahib: 2 breaks against 42 paragraph changes).
*Fixed:* the build keeps BaniDB's `paragraph` number for each bani line, and a break goes where it changes. A data test checks the break counts.

**3. A quick change of tradition length could show the wrong length.** A cancelled load could still fill the screen.
*Fixed:* the result is dropped when its task was cancelled.

**4. The translator picker offered translators a line doesn't have** (on Dasam Granth pages, for example).
*Fixed:* the reader's picker lists only translators present on the lines on screen, and hides when there's one. Settings keeps the full list as a preference.

**5. Two raag names misspelled in Gurmukhi** in BaniDB's raag list.
*Fixed:* `raag_names_g` in the library file, taken from BaniDB's own text (the heading on ang 1125, bani 78's name). Reported in `docs/data-notes.md`.

**6. Two Dasam Granth lines have no text** (75028 on page 11, 105805 on page 709).
*Fixed:* the reader skips lines with no Gurmukhi; the library file lists the two as known, and the validator fails on any other. Reported in `docs/data-notes.md`.

**7. The validator checked translator names on angs 1 to 99 only.**
*Fixed:* it checks every page and the bani-only lines. That found `bvs`, an unnamed Punjabi key on one bani-only line, now dropped.

**8. Main-actor isolation warnings** on the reader logic called off the main thread.
*Fixed:* the extension is `nonisolated`. The build has no warnings.

**9. Accessibility.** Gurmukhi names ignored Dynamic Type, the ang grid didn't grow, headings had no header trait.
*Fixed:* scaled sizes for every Gurmukhi name, a grid that grows with the text size, and the header trait on heading lines.

**10. Gaps against spec 3.1.** Dasam Granth compositions opened only their first page, and page 1428 wasn't listed.
*Fixed:* each composition opens a page grid. Page 1428's appended compositions are listed as the three banis BaniDB also has for them (Ugardanti and the two Sri Bhagauti Astotars), which reads better than its 15 shabads, most of them three-line ਦੋਹਰਾ. Spec 3.1 updated.

**Minor note:** the page cache grew without a limit. *Fixed:* it clears after 60 pages.

## Checked and fine (reviewer)

Raag ang ranges, the bani-to-book mapping, the sorted line index, translator keys after decoding, the four banis that vary by length, the two alerts on the home screen, per-route state in the page reader, and Sukhmani Sahib's 2,019 lines in a lazy stack.
