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

To report: BaniDB takes corrections from partners (banidb.com). Nikhil's partner form went in on Nov 28, 2026.

## English translations out of step at the start of the Hikayats (found Nov 28, 2026)

On Dasam Granth page 1394, lines 20 to 26 (the closing lines of Zafarnama's praise, just before the first Hikayat), the English translations belong to later lines. Line 21, "ਅਰਾਗੋ ਅਰੂਪੋ ਅਰੇਖੋ ਅਰੰਗ ॥", a line about the formless Lord, carries "The King had four sons,". To check how far the shift runs, then report.

## Translation source not confirmed: Punjabi on Dasam Granth lines

BaniDB keys the Punjabi translation on Dasam Granth lines as `ss`, the same key as Prof. Sahib Singh's Sri Guru Granth Sahib Darpan. Its source for the Dasam Granth isn't named in BaniDB's source table. Those lines carry no other Punjabi, so the app shows no translator picker on them.
