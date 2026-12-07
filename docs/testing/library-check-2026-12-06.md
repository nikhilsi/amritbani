# Library check, December 6, 2026

The hand-made parts of `scripts/data/library.json` checked against BaniDB's own text, in place of the Gurmukhi reader planned before launch. The Gurbani text itself is BaniDB's, untouched. This covers only what was made by hand: the English bani names, the groups and sets, and the Dasam Granth composition start pages.

`python3 -I scripts/check_library.py` runs the checks that can be automated. Run it after any change to library.json or to BaniDB's data. It passed on Dec 6. After its review, it was made stricter, and it fails on nine broken copies:
- six moved start pages, including moves to pages where a shorter phrase also appears;
- Rehras Sahib, which holds Benti Chaupai from the Dasam Granth, put in the Guru Granth group;
- Japji Sahib in the Dasam Granth group;
- a composition with no opening to check it by.

## Dasam Granth start pages: all 17 right

Each composition's opening appears on its start page and on no other page of the Dasam Granth, in BaniDB's text. Examples:
- Bachitar Natak on page 39: "ਅਥ ਬਚਿਤ੍ਰ ਨਾਟਕ ਗ੍ਰੰਥ ਲਿਖ੍ਯਤੇ ॥"
- Akal Ustat on page 11: "ਅਕਾਲ ਉਸਤਤ ॥"
- 33 Savaiye on page 712: "ਸ੍ਰੀ ਮੁਖਵਾਕ ਪਾਤਸਾਹੀ ੧੦ ॥ ਸਵੈਯਾ ॥ ਜਾਗਤ ਜੋਤਿ ਜਪੈ..."
- Khalsa Mahima on page 716: "ਜੁੱਧ ਜਿਤੇ ਇਨਹੀ ਕੇ ਪ੍ਰਸਾਦਿ..."
- Zafarnama on page 1389: "ਜ਼ਫ਼ਰਨਾਮਹ ॥"

## Groups and sets: right

- Every line of every bani in the groups named for a book is in that book's pages. Those groups are From Sri Guru Granth Sahib Ji, Saloks and Savaiye, Vaars, Bhagat Bani by raag, and From the Dasam Granth.
  - BaniDB keeps a bani's source once, not per line, and a bani can mix books, so the check looks for every line.
  - Barah Maha Savaiya, a passage of Krishna Avtar (Dasam Granth page 383 on), opens with a title BaniDB adds, "ਬਾਰਹ ਮਾਹ ॥". The check allows a short title like that as a bani's first line, and nothing else.
- Every bani is in a group.
- The five sets match common practice:
  - Morning has the five banis of the Nitnem: Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Benti Chaupai Sahib and Anand Sahib.
  - Evening is Rehras Sahib, and night is Kirtan Sohila.
  - For hard times is Dukh Bhanjani Sahib, and for peace is Sukhmani Sahib.

## English names: all match in meaning, one imprecise

All 104 were compared by hand with BaniDB's transliteration of each bani's Gurmukhi name. Differences are naming conventions: "Kirtan Sohila" for BaniDB's "Sohila Sahib", "Mahala 5" for "mahalaa panjavaa", and "(Bhagat Bani)" for the bhagats' writings in each raag.

One is imprecise. Bani 67, "Raag Ramkali (Bhagat Bani)", is BaniDB's "ਰਾਗੁ ਰਾਮਕਲੀ (ਸਦੁ)", and it holds three things:
- the Sadd (page 923);
- Rai Balvand and Satta's Var (pages 966 to 968);
- the bhagats' bani in Raag Ramkali (pages 968 to 974).
The name covered the third only. Nikhil approved "Raag Ramkali (Sadd, Var and Bhagat Bani)" on Dec 6, for 1.1 (docs/release-1.1.md). Its review noted that Raag Ramkali has three Vars (banis 99, 100 and 101) and this one holds only Rai Balvand and Satta's; the name keeps "Var" short, and the full Var is its own bani (101).
