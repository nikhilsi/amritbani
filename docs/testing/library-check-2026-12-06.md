# Library check, December 6, 2026

The hand-made parts of `scripts/data/library.json` checked against BaniDB's own text, in place of the Gurmukhi reader planned before launch. The Gurbani text itself is BaniDB's, untouched. This covers only what was made by hand: the English bani names, the groups and sets, and the Dasam Granth composition start pages.

`python3 -I scripts/check_library.py` runs the checks that can be automated. Run it after any change to library.json or to BaniDB's data. It passed on Dec 6, and it fails on a copy with a moved start page or a bani in the wrong book's group.

## Dasam Granth start pages: all 17 right

Each composition's start page holds its own opening in BaniDB's text. Examples:
- Bachitar Natak on page 39: "ਅਥ ਬਚਿਤ੍ਰ ਨਾਟਕ ਗ੍ਰੰਥ ਲਿਖ੍ਯਤੇ ॥"
- Akal Ustat on page 11: "ਅਕਾਲ ਉਸਤਤ ॥"
- 33 Savaiye on page 712: "ਸ੍ਰੀ ਮੁਖਵਾਕ ਪਾਤਸਾਹੀ ੧੦ ॥ ਸਵੈਯਾ ॥ ਜਾਗਤ ਜੋਤਿ ਜਪੈ..."
- Khalsa Mahima on page 716: "ਜੁੱਧ ਜਿਤੇ ਇਨਹੀ ਕੇ ਪ੍ਰਸਾਦਿ..."
- Zafarnama on page 1389: "ਜ਼ਫ਼ਰਨਾਮਹ ॥"

## Groups and sets: right

- Every bani in the groups named for a book comes from that book: From Sri Guru Granth Sahib Ji, Saloks and Savaiye, Vaars, Bhagat Bani by raag, and From the Dasam Granth. BaniDB gives a source for each line. For Barah Maha Savaiya it gives none, and its lines were found on Dasam Granth page 383, in Krishna Avtar.
- Every bani is in a group.
- The sets match common practice. Morning has the five banis of the Nitnem: Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Benti Chaupai Sahib and Anand Sahib. Evening is Rehras Sahib and night is Kirtan Sohila.

## English names: all match in meaning, one imprecise

All 104 were compared by hand with BaniDB's transliteration of each bani's Gurmukhi name. Differences are naming conventions: "Kirtan Sohila" for BaniDB's "Sohila Sahib", "Mahala 5" for "mahalaa panjavaa", and "(Bhagat Bani)" for the bhagats' writings in each raag.

One is imprecise. Bani 67, "Raag Ramkali (Bhagat Bani)", is BaniDB's "ਰਾਗੁ ਰਾਮਕਲੀ (ਸਦੁ)", and it holds three things:
- the Sadd (page 923);
- Rai Balvand and Satta's Var (pages 966 to 968);
- the bhagats' bani in Raag Ramkali (pages 968 to 974).
The name covers the third only. Renaming it is Nikhil's call on wording.
