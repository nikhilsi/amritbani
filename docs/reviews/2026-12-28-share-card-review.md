# The share card: review, December 28, 2026

**Answers.** 1 to 3 are fixed. 4 is in docs/data-notes.md: the text is used exactly as BaniDB has it.

---

## Review of 034e3b5, the share card (Dec 28)

Read only. Nothing was built or run, the new test included. Widths were measured outside the app with the Mac's system fonts and Sant Lipi, so they are close, not exact.

### Must

None.

### Should

1. **The place line has no protection, though the comment and the commit message say every text does.** LineActions.swift:78 to 80 (place), 114 to 116 (translator) and 119 (app name) have no `.fixedSize`, and the place isn't centered if it wraps. All fit on one line today. The closest is "Sri Bhagauti Astotar (Sri Hazur Sahib), Dasam Granth, page 1428": about 409 of the 416 points there are. In bold it measures about 419, so it would wrap or be cut if the picture follows the phone's Bold Text setting (I did not check whether it does). Fix: give the place and the translator the same `.multilineTextAlignment(.center)` and `.fixedSize(horizontal: false, vertical: true)`. Then the comment is true.
2. **NOW.md line 20 is out of date.** It still lists "Hindi letters on the share card" as left for Nikhil.

### Nit

3. The Android inventory (docs/android/2026-12-28-iphone-inventory-a.md, lines 500, 501 and 744) says the card and its text have no Hindi letters. It is a dated snapshot of b61a344, so it isn't wrong, but the Android spec should take the card from the code as it is now.

### Not from this commit

4. Some translations stop mid sentence in our data, so they do on the card and in the reader too. 30 Faridkot Teeka translations are exactly 1,000 characters long; the ones I looked at end mid sentence (line 5589). Some BaniDB English ones stop at about 255 (lines 87760, 84676, 75362). I found no such limit in our scripts, so it probably comes from the source.

### Checked and fine

- **Long lines and translations.** Every text that wraps today now has `.fixedSize`. The longest Gurmukhi line is 143 characters, about 4 lines on the card.
- **Tallest card.** The longest translation is 1,649 characters (Hindi, Prof. Sahib Singh, line 5591, Ang 137). By estimate that card is about 980 points, or 2,900 pixels at scale 3. No card in the data comes near thousands of points, so I see no size problem.
- **The translator's name.** The longest, "BaniDB (based on Dr. Sant Singh Khalsa)", is about 210 points wide.
- **The text.** By reading, it is the same as before apart from the Hindi letters: same order, quotes, brackets, line breaks and ending. No line in the data has a line break inside it, and empty Roman or Hindi letters add no blank line.
- **Callers.** The bani reader (in a set too), the book reader, the Hukamnama and the debug card all go through `ShareItem.make`, which reads both switches from settings. Nothing else builds the card.
- **Order and size.** Hindi letters come after the Roman ones, as in the reader, at nearly the same ratio.
- **Docs.** spec.md 3.8, release-1.1.md and app-text-for-review.md match the code.
- **Pictures.** The bottom row shows the whole line in all four cards, and Hindi letters in three.
