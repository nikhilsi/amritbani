# Data notes

Things found in BaniDB's text while building AmritBani's data. We never hand-edit Gurbani (spec 4.1), so these go back to BaniDB as corrections, and the app shows the text as BaniDB has it until they are fixed upstream.

## Stray Latin letters in Dasam Granth lines (found Nov 28, 2026, data version 2026-11-29)

The validator's character list showed U+00EE (î) 11 times and U+0167 (ŧ) once inside Gurmukhi. They look like leftovers from a conversion out of an older font. Most sit where "ਪ੍ਯਾਰ" would be expected.

| Page | Line ID | Text |
|---|---|---|
| D 357 | 90088 | ਸਭ ਲਾਲਚ ਤਿਆਗ ਦਏ ਗ੍ਰਿਹ ਕੇ ਇਕ ਸ੍ਯਾਮ ਕੇ ਪîਾਰ ਕੀ ਹੈ ਸੁ ਭੁਖੀ ॥੬੩੬॥ |
| D 504 | 96095 | ਲੈ ਅਕ੍ਰੂਰ ਕਉ ਆਪਨੇ ਸੰਗ ਕਹਿਯੋ ਅਰੇ ਕਾਨ੍ਰਹ ਕਹੰŧ ਕਉ ਪਧਾਰਿਯੋ ॥ |
| D 608 | 100346 | ਦੇਖੈ ਧਰੇ ਪîਾਰ ॥੫੬੭॥ |
| D 833 | 111350 | ਜੇ ਜੇ ਸ੍ਯਾਨੇ ਹ੍ਵੈ ਜਗਤ ਮੈ ਤ੍ਰਿਯ ਸੋ ਕਰਤ ਪîਾਰ ॥ |
| D 847 | 112113 | ਰਾਨੀ ਹੂੰ ਚਟਪਟ ਅਟਕ ਨਟ ਸੋ ਕਿਯੋ ਪîਾਰ ॥੧੫॥ |
| D 886 | 114101 | ਰਾਜਾ ਅਧਿਕ ਪîਾਰ ਤਿਹ ਰਾਖੈ ॥ |
| D 891 | 114376 | ਨਾਊ ਕੇ ਇਕ ਪੁਤ੍ਰ ਸੋ ਤਾ ਕੋ ਰਹੈ ਪîਾਰ ॥ |
| D 1027 | 121413 | ਤਿਨ ਪੈਸਨ ਹਿਤ ਤ੍ਯਾਗ ਮੁਹਿ ਅਨਤੈ ਕਿਯੋ ਪîਾਰ ॥੧੫॥ |
| D 1148 | 127693 | ਸੁਤ ਮਾਰਿਯੋ ਸਵਤਿਹ ਸਹਿਤ ਨ੍ਰਿਪ ਸੌ ਕਿਯਾ ਪîਾਰ ॥ |
| D 1213 | 131055 | ਤੈਸੋ ਈ ਤਿਨ ਖੋਜਿ ਨਰ ਤਿਹ ਸੰਗ ਕੀਯਾ ਪîਾਰ ॥੩॥ |
| D 1237 | 132281 | ਮੈ ਇਹ ਬੋਲੀ ਪੂਤ ਕਹਿ ਯਾ ਸੰਗ ਅਤਿ ਮੁਰ ਪîਾਰ ॥ |
| D 1355 | 138400 | ਕੈ ਕਰਿ ਪîਾਰ ਮਿਲੋ ਇਕ ਬਾਰ ਕਿ ਯਾਰ ਬਿਨਾ ਉਰ ਫਾਰਿ ਮਰੌਗੀ ॥੧੪॥ |

To report: BaniDB takes corrections from partners (banidb.com). Nikhil's partner form went in on Nov 28, 2026, and BaniDB approved the project's use of its API on Dec 1.

## A space before a vowel sign in three Dasam Granth lines (found Dec 1, 2026, data version 2026-11-29)

Found while timing words (#673). Each line has a space between a letter and its vowel sign, so the sign stands alone. On screen the app keeps the space and the sign together as one word, and the word step does the same (`app_words` in scripts/word_timings.py). These lines light as whole lines.

| Page | Line ID | Text |
|---|---|---|
| D 35 | 75906 | ਦਾਮਨੀ ਪ੍ਰਹਾਸੇ ਸੁਕ ਸਰ ਨਾਸੇ ਸ ੁਬ੍ਰਿਤ ਸੁਬਾਸੇ ਦੁਸਟ ਗ੍ਰਸੇ ॥ |
| D 77 | 78178 | ਚੰਡ ਕੋਪ ਕਰਿ ਚੰਡਿਕ ਾ ਏ ਆਯੁਧ ਕਰਿ ਲੀਨ ॥ |
| D 1138 | 127190 | ਸੁਨਹੁ ਮਿਤ੍ਰਨੀ ਆਜ ੁ ਜੁਗਨਿ ਮੈ ਹੋਇ ਹੌ ॥ |

## English translations out of step at the start of the Hikayats (found Nov 28, 2026)

On Dasam Granth page 1394, lines 20 to 26 (the closing lines of Zafarnama's praise, just before the first Hikayat), the English translations belong to later lines. Line 21, "ਅਰਾਗੋ ਅਰੂਪੋ ਅਰੇਖੋ ਅਰੰਗ ॥", a line about the formless Lord, carries "The King had four sons,". To check how far the shift runs, then report.

## Translation source not confirmed: Punjabi on Dasam Granth lines

BaniDB keys the Punjabi translation on Dasam Granth lines as `ss`, the same key as Prof. Sahib Singh's Sri Guru Granth Sahib Darpan. Its source for the Dasam Granth isn't named in BaniDB's source table. Those lines carry no other Punjabi, so the app shows no translator picker on them.

## Raag names in BaniDB's raag list (found Nov 28, 2026)

Two Gurmukhi names in `/v2/raags` are wrong: raag 28 is "ਰਾਗੁ  ਭੈਰੳ" (two spaces, and ੳ where the text has ਉ, as in the heading "ਰਾਗੁ ਭੈਰਉ ਮਹਲਾ ੧" on ang 1125), and raag 41 is "ਸਲੋਕ ਸੇਖ ਫਰੀਦ ਕ" (cut short; bani 78 is "ਸਲੋਕ ਸੇਖ ਫਰੀਦ ਕੇ"). The English page range for raag 11 ends in a stray "</". The app overrides the two names in `scripts/data/library.json` and takes ang ranges from the lines.

## Lines with no text (found Nov 28, 2026)

Dasam Granth line 75028 (page 11) and line 105805 (page 709) have empty Gurmukhi and Roman letters. 105805 still carries an English translation ("The Lord is One the Victory is of the Lord."). The reader skips both; `known_empty_lines` in the library file lists them.

## Word positions as strings (found Nov 28, 2026)

395 `sttm` pause marks give the word position as a string ("0") instead of a number: 111 on angs, 284 on Dasam Granth pages. The build converts them.

## Khalis timing files (found Nov 28, 2026)

- The timing file for Bhai Jarnail Singh's Jaap Sahib (track 1004) has one entry written backwards: position 373 runs from 481.335 to 480.951 seconds. The end is right (the next line starts there, and the recognizers hear the line just before it); the start is the typo. The import splits the time with the entry before.
- Bibi Indermohan Kaur's Rehras Sahib is listed under "long" (Taksal), but it recites BaniDB's Medium length: it times every Medium line and 79.5% of the Taksal lines. Her Kirtan Sohila is listed under short and medium but skips the 7 Medium-only lines. The import measures each track's lengths from the lines it times (`data/timings/tracks.json`, `lengths` and `khalis_lengths`).
- Khalis numbers its SGPC copy of Rehras Sahib differently from its long copy: positions 487 to 490 are Anand Sahib lines in one and the Savaiya in the other. Within one copy, every voice agrees (2,016 of 2,016 shared positions).

## Marks in an older typing order (Nov 28)

BaniDB keeps the typing order of the old ASCII Gurmukhi fonts on a few hundred lines, and Unicode shaping draws those marks on a dotted circle in the middle of a word:

- a bindi, tippi or addak before a vowel sign ("ਗੁਣਂੀ", "ਸੱੁਧ") or before a virama and consonant ("ਸਤੱ੍ਰੁਨ", in Chaupai Sahib and Rehras Sahib);
- a vowel sign on ੲ or ੳ ("ਜਾੲਂੀ", a whole shabad on Ang 386), which Unicode asks to write as the vowel letter (ਈ).

The data stays exactly as BaniDB has it. The app changes only the drawing (`ReaderLogic.displayGurmukhi`):

1. It moves the mark after the vowel signs, or after the virama and consonant.
2. It draws ੲ or ੳ with a vowel sign as the vowel letter.

It never touches spaces, so the pause-mark word positions still line up. Search and timings use the text as it is.

The first version (Nov 28) only swapped a bindi or tippi before one vowel sign. The step 9 review shaped every book line with CoreText and Sant Lipi and found that it made 30 lines worse and missed others.

Measured on every book line after the fix:

- Lines with a dotted circle went from 194 to 7, and no line draws worse than BaniDB's own order.
- The 7 left are BaniDB typos: a vowel sign after a space, or two vowel signs on one letter ("ਤਾਂੈ"). They're left alone; moving a mark there only draws worse.
- The same drawing applies to Punjabi translations, word meanings, and bani and raag names.

It has shipped in the app since 1.0, and About tells people about it.

## A danda never starts a line (Nov 28)

The reader and the share card keep a danda (। or ॥, often with a verse number) on the same line as the word before it, as printed Gurbani does. The space before it is followed by a word joiner (U+2060), which allows no break beside it. A no-break space would do the same, but it draws narrow in Sant Lipi. This is drawing only: the text, the pause-mark word positions and search are untouched.

## Translations that stop mid sentence (Dec 28)

Some of BaniDB's translations end where a length limit cut them, in the source as well as here (our scripts have no such limit). They're used as they are.

- Faridkot Teeka, Punjabi (`ft`): 30 lines are exactly 1,000 characters long and stop there. For example lines 5589, 28490, 29288 and 47642.
- English (`bdb`): about 23 lines of 254 or 255 characters end without closing punctuation. For example lines 75336, 75362, 75393, 84676, 87760 and 92893.
- English (`ms`): lines 36172 and 41917, the same way.

To report to BaniDB with the others.
