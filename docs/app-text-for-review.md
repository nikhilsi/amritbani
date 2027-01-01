# App text: the first drafts, kept as a record

**Superseded Nov 29, 2026.** Nikhil found the sentences below broke his writing rules (comma joins, payoff clauses). Every sentence and phrase in the app was rewritten under the rules and approved card by card: docs/app-text-review-2.json is the approved text, and it is built into the app. The TestFlight texts are in appstore/metadata. This file stays as the record of where each string lives; its wording is the old wording. It covers the screens built by Nov 29. The words for later screens are in their specs: the word highlight (spec.md 3.2), Find by listening (listen-spec.md), family voices (family-voice-spec.md), Learn (learn-spec.md) and recording a shabad (record-shabad-spec.md).

Drafted Nov 28, 2026 (steps 5 and 6). The first two sections are already in the build and can change once he's read them. The Help entries aren't built yet. Rule: app text gets his OK (CenterEye writing-rules, rule 28).

## In the player

| Where | Text |
|---|---|
| Under the controls, before playing, when there's a saved place | Continue from: *the saved line's Roman letters* · Start over |
| Right of the controls | Follow |
| Under the controls | Voice: *the reciter's name*, a button with a menu when there's more than one voice (changed after phone test round 1); else just the name |
| The gear's Options panel, on a reading screen | a Voice section listing the voices, with a check on the one playing (Nikhil, Nov 29; the Aa menu became the gear after phone test round 4) |
| Under that, when the chosen voice doesn't recite this length | *Bhai Jarnail Singh* at *Taksal* length |
| Under the controls, in a set | *Morning* · *2* of *5* |
| Instead of the player, when no recording has this length | No recording at this length |
| Above the player, when something else is playing | Playing: *Japji Sahib* · Pause |
| When the stream fails (offline) | The recording couldn't play. Check your internet connection and tap Play to try again. |

## On the home screen and the set screen

| Where | Text |
|---|---|
| Home, top row | Continue (or Continue *Morning*) · *the bani's name* · *the saved line* |
| Set screen, top row | Play all, or Continue: *Jaap Sahib* · Start over, or Playing: *Jaap Sahib* |

## The whole books (step 8, built)

| Where | Text |
|---|---|
| Sri Guru Granth Sahib Ji and Dasam Granth screens, top row | Play all, or Continue Sehaj Paath: *Ang 123* · Play from *Ang 1*, or Playing: *Ang 123* (the Dasam Granth says *page 45*). Changed Nov 29 with the separate Sehaj Paath place. |
| Home, top row, after a book | Continue · *Sri Guru Granth Sahib Ji, Ang 123* (or *Dasam Granth, page 45*) · *the saved line* |
| Under a page's player | *Sri Guru Granth Sahib Ji* · *the reciter's name* (a menu: Master Darshan Singh Ji, Prof Satnam Singh Sethi) |
| Lock screen, while a book plays | *Ang 123* (or *Dasam Granth, page 45*), with the reciter and the book's name |
| A line playing whose timing didn't pass | No words: a thin muted bar in the margin instead of the highlight |

| On an ang holding the book's saved line, before playing | Continue from: *the saved line* · Top of the ang (the Dasam Granth: Top of the page) |

The book screens have no "Start over"; "Play from Ang 1" plays from the top. That doesn't fully protect a Sehaj Paath's place, though: the book keeps one place, and any Play or line tap anywhere in it moves the place once it plays (step 8 review, finding 5). Whether to keep a separate Sehaj Paath place was Nikhil's call. He chose one in phone round 3.

## Settings, Downloads (step 8, built)

| Where | Text |
|---|---|
| Settings row | Downloads · Keep voices and whole books on this iPhone |
| Sections | Daily banis · Whole books |
| A row | *Bhai Rajinderpal Singh* · *8 banis* · *188.3 MB*, or *Sri Guru Granth Sahib Ji* · *Master Darshan Singh Ji* · *1.6 GB* |
| Under a row | Downloading: *X* of *Y*, or Waiting for Wi-Fi: *X* of *Y*, or On this iPhone, or *X* of *Y* on this iPhone |
| Buttons | Download · Stop · Remove |
| Footer | Downloads here use Wi-Fi only, and carry on with the phone locked. Free on this iPhone: *X*. |
| Not enough room | Not enough space · *Sri Guru Granth Sahib Ji, Master Darshan Singh Ji,* needs *1.6 GB*. After what's already downloading, and 300 MB kept free for the iPhone itself, there's room for *1.2 GB*. |
| Before removing | Remove *Sri Guru Granth Sahib Ji, Master Darshan Singh Ji,* from this iPhone? · It plays from the internet again, and can be downloaded again here. · Remove |

Decided (Nikhil, Nov 29): these downloads stay Wi-Fi only (a book is 0.8 to 3.2 GB); playing still streams and keeps recordings over any connection. Each daily-bani voice downloads as a whole (all its banis), not bani by bani, for now.

After round 8: on a phone with "Allow More Data on 5G" on, iOS treats 5G like Wi-Fi, so these downloads run over 5G there and the row never says Waiting for Wi-Fi (Nikhil: fine, an edge case). The footer "Downloads here use Wi-Fi only" overstates it there. A softer wording for Nikhil's review: "Downloads here wait for Wi-Fi, unless your iPhone is set to use more data on 5G."

## Getting around (phone test round 4, built)

| Where | Text |
|---|---|
| Home, title | AmritBani, with ਅੰਮ੍ਰਿਤ ਬਾਣੀ as the heading under it (the English line under the heading is gone, Nikhil, Nov 29) |
| Every screen but Home, top left beside Back | A house (VoiceOver: Home); one tap goes home |
| Every screen, top right | A heart, filled once there are favorites (VoiceOver: Favorites), and a gear. Favorites itself has no heart, and Settings no gear. |
| The gear, on Home and the lists | opens Settings (VoiceOver: Settings) |
| The gear, on a bani, an ang, a Dasam Granth page or the Hukamnama | opens Options (VoiceOver: Options) |
| Options panel | Options · Done · Voice · Under each line: Roman letters, Hindi letters, Word meanings (Punjabi), Pause marks · Translation: English, Hindi, Punjabi, None, then the translators · Text size: Smaller, Larger · Length (on a bani whose length varies) · All settings |
| Home list (Nikhil's option A, after round 5) | Three groups, no headers. First: Continue and the Hukamnama. Second, one line each: Morning · *5 banis*, Evening · *Rehras Sahib*, Night · *Kirtan Sohila*, For hard times · *Dukh Bhanjani Sahib*, For peace · *Sukhmani Sahib* (a set's one bani, or its count). Third: All banis · *104*, Sri Guru Granth Sahib Ji · *1430 angs*, Dasam Granth · *1428 pages*. Gone from Home: the Favorites row (the heart), the Sets, Banis and book headers, the bani names under each set, and Browse by raag, Browse by composition, Go to an ang and Go to a page (each book's own screen has them). Since Dec 5 (build 5, #711), Find by listening has a group of its own after the first: a sound-wave icon, Find by listening · Hold your phone near kirtan. |

## Search (step 9, built)

| Where | Text |
|---|---|
| Home, the search bar (phone test round 4, as in GitaVani) | the search field; the results take the home list's place while you type. On iPhone with iOS 26 or later the bar is at the bottom; elsewhere it's at the top. |
| From the first tap, next to the field (phone test round 5): just above the keyboard, and the search bar on iPhone with iOS 26 or later; at the top on iPad | First letters · Roman · English, and under them: ssnh finds sochai soch na hoviee · Words as they sound, like waheguru or sat naam · Words from the translation, like true name. Since Dec 5 they sit in one rounded box in the search field's glass (on iOS 17 and 18, the card color with a thin edge), with a microphone for Find by listening beside the three choices. |
| Search field | First letters, like ਸਸਨਹ or ssnh · Words in Roman letters · English words |
| A result | *the line in Gurmukhi* · *its Roman letters* · Ang *1* (or Dasam Granth, page *45*) |
| Nothing found | No lines found |

## Favorites and sharing (step 9, built)

| Where | Text |
|---|---|
| Touch and hold a line, in any reader | Play from this line · Add to Favorites (or Remove from Favorites) · Share |
| Home row (gone after round 4: Favorites is the heart) | ~~Favorites · *the count*~~ |
| Favorites, empty | No favorites yet · Touch and hold any line, then Add to Favorites. |
| The share card | *Sri Guru Granth Sahib Ji, Ang 81* (or *Japji Sahib, Ang 2*) · *the line* · *its Roman letters, when they're on* · *its Hindi letters, when they're on* · *the translation, with its translator* · AmritBani |
| The shared text, under the card | *the line* · *Roman letters* · *Hindi letters* · "*translation*" (*translator*) · *place* · Shared from AmritBani |

## Today's Hukamnama (step 9, built)

| Where | Text |
|---|---|
| Home row | Hukamnama · *Sunday, November 29* · *the shabad's first verse* · *its Roman letters* |
| Its screen | Hukamnama · Hukamnama from Sri Harmandir Sahib · *Sunday, November 29* · *the shabad* · Open Ang *609* |
| When the one kept isn't today's in Amritsar | The newest one AmritBani has. It's fetched again when the iPhone is online. |

The day follows Amritsar, so in North America it changes during the evening. Before the first fetch succeeds, the row doesn't show.

## Dukh Bhanjani Sahib (step 9, built)

| Where | Text |
|---|---|
| The player, for a recording with no line timings | Previous and Next become 15-second skips (VoiceOver: Back 15 seconds · Forward 15 seconds); Follow is hidden |
| Before playing, with a saved place | Continue from: *2:04* · Start over |
| Under the player | Bhai Manjit Singh Bedi |

Nothing lights and a tap on a line doesn't play, since the recording is sung (spec 3.3, open question 8).

## Changed after the step 9 review (needs Nikhil's OK; About was approved before)

| Where | Text |
|---|---|
| About, Gurbani text | ... BaniDB is the Khalis Foundation's Gurbani database. AmritBani keeps the text exactly as BaniDB has it. Where BaniDB writes a vowel mark in an older typing order, the app draws the mark where the font needs it, without changing the text. |
| About, Recitations | The daily banis are recited by Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh, from the Khalis Foundation. Master Darshan Singh Ji recites both books, from archive.org. Prof Satnam Singh Sethi also recites Sri Guru Granth Sahib Ji, and Bhai Manjit Singh Bedi recites Dukh Bhanjani Sahib, both from SikhNet. |
| iOS's photo permission, the first time Save Image is chosen | AmritBani saves a line's card to your photos when you choose Save Image. |
| Hukamnama, when it isn't today's and the iPhone is online | Today's hasn't been posted in Amritsar yet. This is the one before. |
| Search, when its index can't be read | Search isn't available in this build. |
| Favorites, empty | No favorites yet · Touch and hold a line on any ang or bani, then Add to Favorites. |

## Help entries (drafted Nov 28, before they were built)

- **Reading options.** The gear in any reader holds the voice, the letters, the translation and translator, word meanings, text size and, where it varies, the length. All settings is at the bottom.
- **Turning pages.** On an ang or a Dasam Granth page, swipe sideways or use the buttons at the bottom.
- **Playing a bani.** Tap Play at the bottom of a bani. The line being recited is highlighted and the page follows it. Tap any line to play from there. Turn off Follow to read ahead.
- **Sets.** Play all on a set plays its banis one after another. Previous and Next move by line, and on into the next bani.
- **Speed.** Tap 1x to slow the paath to 0.25x or speed it up to 2x. The voice keeps its pitch.
- **Voices.** Tap the reciter's name to choose another voice, where there is one. AmritBani remembers your choice for each bani.
- **Continue.** AmritBani remembers where you stopped in each bani and set. The home screen offers the last one.
- **Offline.** A recording stays on your phone after it first plays, so it works without the internet after that.
- **Favorites and sharing.** Touch and hold any line to keep it in Favorites, or to share it as a card with its translation. The heart at the top of every screen opens Favorites.
- **Hukamnama.** The home screen shows today's Hukamnama from Sri Harmandir Sahib, by Amritsar's date. AmritBani keeps the last one, so it shows without the internet too.
- **Search.** The search bar on the home screen searches every line of both books, without the internet: by the first letter of each word (in Gurmukhi or Roman letters), by words in Roman letters, or by English words.
- **The whole books.** Play all on Sri Guru Granth Sahib Ji or the Dasam Granth plays the book from the top; Continue picks up where you stopped, ang by ang. On any ang, Play plays from there, and the page turns with the recitation. Prof Satnam Singh Sethi is a second voice for Sri Guru Granth Sahib Ji.
