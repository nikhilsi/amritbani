# Punjabi and Hindi review (Nov 29, #657)

An independent review of the change that adds Punjabi and Hindi as app languages. The reviewer built the app, compared the compiler's extracted keys with the String Catalog, checked every placeholder and plural, and ran the logic tests. Each finding and what was done about it:

## Confirmed

1. **Hindi readers saw no translation on much of Nitnem and all of the Dasam Granth.** BaniDB has no Hindi translation on Dasam Granth lines (Jaap Sahib 0 of 781 lines, Benti Chaupai 0 of 163, Tav-Prasad Savaiye 0 of 40), and none on Ardas or Gur Mantar. With Hindi as the starting translation, those banis showed nothing under each line. **Fixed:** a line with no translation in the chosen language shows the English one (`ReaderLogic.shownTranslation`, with a test). This also helps anyone who picks Hindi or Punjabi on purpose.
2. **The home Continue row named the set in English** ("ਜਾਰੀ ਰੱਖੋ: Morning"). **Fixed:** it uses the set's translated name.
3. **The Translation buttons in Settings stayed in English.** **Fixed.**
4. **The share card named the translator in English.** **Fixed:** the name follows the app language, like the pickers.
5. **VoiceOver read the reciter's name in English.** **Fixed.**
6. **One Debug-only line had no translation.** **Fixed.**

## Lower confidence

7. **Roman letters showed in Continue rows, "Continue from", search results and favorites even where Roman letters now start off.** **Fixed:** these rows show the reader's own letters. That means Roman in English, Hindi letters in Hindi, and Gurmukhi only in Punjabi.
8. **The Punjabi bani header could be blank if a bani had no Gurmukhi name.** Every bani has one today. **Fixed anyway:** it falls back to the usual header.
9. **Existing testers' options change when the app switches language.** Expected: the starting choices follow the app language until the reader picks their own. Testers on Punjabi or Hindi phones were running the app in English before, so the whole app changes language at the same moment. No change.
10. **Translated text went through Markdown in a few rows.** It was harmless today. **Fixed:** those rows show their text as is.

## Checked and fine

- No placeholder, positional index or plural mistakes in any Punjabi or Hindi value.
- Every name in the data has its Punjabi and Hindi entries.
- The page and ang labels match their keys.
- The quoted button names in Help match the real labels.
