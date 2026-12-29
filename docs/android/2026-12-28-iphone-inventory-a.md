# AmritBani iPhone inventory, part A

> A snapshot of the iPhone app at b61a344. Most of the bugs it lists were fixed the same evening for 1.1, and a few behaviors changed (docs/release-1.1.md). Where they differ, the code wins: Android matches the app as it is on main.

Everything except audio playback, downloads, Find by listening, Learn and family voices. Read from main at b61a344 on Dec 28, 2026, with the unreleased 1.1 fixes. The app was not built or run; three Swift text rules were checked in a scratch script outside the repo. Behavior comes from the code; file sizes and counts come from data/app on disk.

**How citations work.** `File.swift:12` means that file under `ios/AmritBani/AmritBani/`. File names are unique there. A bare number such as (47-99) means the file named most recently in that section or its heading (LibraryView.swift in sections 6 and 7). "pt" is an iOS point (use dp for layout and sp for text). Text in quotes is the English key in `Localizable.xcstrings`; every key has Punjabi and Hindi.

**Where part B meets this.** The bottom bar (PlayerBar), PlaybackService, DownloadsView, FindByListeningView, LessonView and the family voice screens are the other half. This file says when each one shows and what the screens here pass to it.

---

## 1. App shell and navigation

### Launch

1. The Sant Lipi font registers, then the stores are created: downloads, family voices, data, playback, settings, theme, Hukamnama (AmritBaniApp.swift:21-31).
2. `DataService` starts loading at once (DataService.swift:28-31). Until `library` is set, the root shows a spinner with "Loading…" (ContentView.swift:62). On failure it shows a warning triangle, "Unable to load" and the reason (ContentView.swift:46-60). The two reasons are "The Gurbani data is missing from this build." and "The Gurbani data couldn't be read: %@" (DataService.swift:36, 57). There is no retry button.
3. After launch, in the background: remove downloaded audio this build doesn't list, then time any family voices left unfinished (AmritBaniApp.swift:41-48).
4. When the app stops being active it saves the playing place. When it becomes active it refreshes the Hukamnama (AmritBaniApp.swift:50-54).
5. The app always opens on Home. No screen, scroll position or search is restored after the process ends. Reading without audio saves no place: only playback writes places.

### Onboarding gate

If `hasSeenOnboarding` is false, onboarding covers the whole screen on first appearance (ContentView.swift:87-96). Section 15 has the pages.

### Navigation

- One stack with Home at the root. No tabs. Routes are listed at ContentView.swift:4-20: settings, help, about, character check (debug), downloads, favorites, hukamnama, family voices, line(id), set(key), setPlayer(key, bani or none), bani(id), allBanis, raags, raag(id), page(source, number), dasam, dasamComposition(start page).
- The stack has no limit and no duplicate check. Favorites opened from a line that was opened from Favorites pushes a second Favorites.
- `navigate()` puts the keyboard away before pushing (ContentView.swift:148-154). Home rows, search results, the heart, the gear and Help all go through it. This exists because iOS turned search back on after returning Home.
- The house (goHome) empties the stack and also clears and closes Home's search (ContentView.swift:71-74, LibraryView.swift:212-215). Back does not clear the search: the words, results and list position stay (LibraryView.swift:14, 376-379).
- Going Home never stops playback.
- `line(id)` finds the book page by line ID and opens it at that line (ContentView.swift:255-259). An ID in no book shows an empty screen, but nothing in the app links to one.

### Global settings effects

- Changing the tradition length or any voice, from any screen, moves whatever is loaded in the player (ContentView.swift:104-107, 192-224):
  - A set is rebuilt with the new choices.
  - A single bani moves to its new recording from the same line. It keeps playing if it was playing and stays paused if it was paused.
  - If no reciter has that length, the player unloads and the place is kept.
  - A whole book isn't touched here (its key matches no set); the page reader handles book voices.

### Orientation and devices

iPhone: portrait and both landscapes. iPad: all four. iPhone and iPad (project.pbxproj:366-367, 381). iOS 17 and later (project.pbxproj:280). No deep links, widgets, notifications or share extension.

---

## 2. Top bar and titles

**Same bar on every screen** (AppToolbar.swift:28-70):

| Where | Left | Right |
|---|---|---|
| Home | Help ("?" in a circle) | heart, gear (Settings) |
| Most screens | system Back, then house | heart, gear (Settings) |
| Bani, set player, book page, Hukamnama | Back, house | heart, gear (opens the Options panel, labeled "Options") |
| Settings | Back, house | heart only |
| Favorites | Back, house | gear only |

- The heart is filled when `favoriteLines` isn't empty (AppToolbar.swift:52), even if none of those lines are in the data.
- Heart and gear are 16 pt apart. VoiceOver names: "Home", "Favorites", "Settings", "Options", "Help".

**Titles** (AppToolbar.swift:78-136). Always a small centered title, never a large one.

1. Try one line in headline style (17 pt semibold).
2. If that doesn't fit the width, use up to two centered lines in footnote semibold (13 pt), shrinking to 60% at the smallest.
3. The one-line form grows with the text size up to the largest standard size (xxxLarge). The two-line form never grows past the default size (`large`), so long names fit a 375 pt phone.
4. Color: the theme's primary text. The drawn title is hidden from VoiceOver; the system title underneath is what VoiceOver and the Back button read.

Test names: banis 67, 101 and 26 (40, 38 and 38 letters) and "Family voices" in Punjabi and Hindi. Room between the buttons is about 125 pt (AppToolbar.swift:80).

The bar's background is the theme's page color, solid (ThemeManager.swift:25-36).

---

## 3. Themes

Four themes, in this order: Sattva, Parchment, Dusk, Lotus (AppTheme.swift:70). Default Parchment; an unknown saved name also gives Parchment (AppTheme.swift:72-74, ThemeManager.swift:12-17). Saved under `selectedTheme` as "sattva", "parchment", "dusk" or "lotus".

Hex values rounded from the code's fractions (AppTheme.swift:22-68):

| | Page | Text | Second text | Accent | Card | Highlight | Margin bar |
|---|---|---|---|---|---|---|---|
| Sattva | #FFFFFF | #1A1A1A | #666666 | #007B7B | #F5F5F5 | #D9F0EF | #008080 |
| Parchment | #F5F0E8 | #3E2C1C | #776351 | #925B11 | #EDE7DD | #F6DFB7 | #9E5E0D |
| Dusk | #1C1C2E | #E8E4DC | #A89880 | #D4A843 | #28283B | #3A3350 | #D4A843 |
| Lotus | #FFF5E6 | #4A1C1C | #785E45 | #B84700 | #F9EDDC | #FCD9B0 | #BD4500 |

Rules:
- The app ignores the phone's own light or dark setting. Dusk forces dark system parts (keyboard, menus, sheets); the other three force light (ContentView.swift:77, ThemeManager.swift:8-10).
- Text on an accent fill is black when the accent's luminance is over 0.179, else white. Today: white in Sattva, Parchment and Lotus, black in Dusk (AppTheme.swift:77-88).
- Bordered buttons use the primary text color, not the accent; filled ones use the on-accent color; disabled ones keep the system gray (ButtonLabels.swift:3-29).
- Text contrast is at least 4.5:1 everywhere; the bar is at least 3:1 against the highlight (AppTheme.swift:3-6). `scripts/check_theme_contrast.py` checks it.
- Lists: page color behind, card color on rows. Dividers are the second text color at 30%.
- The app-wide tint is the accent (ContentView.swift:76).

---

## 4. Fonts and text size

### Gurmukhi font

- Sant Lipi variable font, one weight axis, 100 to 900, **default 100**, too thin to read. Every use must ask for a weight: 400 normally, 500 for headings and the Home heading (GurmukhiFont.swift:8-12, 31-39; ReaderComponents.swift:32; LibraryView.swift:433).
- The font has Gurmukhi, Devanagari dandas (U+0964, U+0965), digits, period, equals and the dotted circle. It has **no** Latin letters, no word joiner (U+2060) and no ❁ (U+2741). Those come from the system font by fallback. Checked in the font's own character table.
- Used for: Gurmukhi lines, word meanings, Gurmukhi names, the share card. **Not** used for Punjabi translations or for the app's Punjabi interface text; those use the system font (ReaderComponents.swift:46-47).

### Reading size

- `fontSize`, 16 to 34. Default 20 on iPhone, 24 on iPad (AppSettings.swift:78, 86). Not written until changed.
- Settings slider: steps of 1. Options panel buttons: steps of 2, held to the range (AppSettings.swift:80-82, ReadingOptionsSheet.swift:94-98).
- What's drawn is `fontSize × dynamicTypeScale` (AppSettings.swift:72-76). The scale is how far iOS grows 16 pt of body text, divided by 16 (ContentView.swift:36, 97, 101-103). It isn't saved and updates live.
- There is no upper limit on the product. At the largest accessibility size the scale is roughly 3, so 34 becomes about 100 pt.

Call the drawn size S. Sizes inside a line (ReaderComponents.swift:29-56):

| Part | Font | Size |
|---|---|---|
| Gurmukhi | Sant Lipi 400 | S |
| Gurmukhi heading | Sant Lipi 500, centered | 0.9 S |
| Roman letters | system | 0.70 S |
| Hindi letters | system | 0.72 S |
| Translation | system, 2 pt extra line spacing | 0.74 S |
| Word meanings | Sant Lipi 400 | 0.66 S |

Spacing: Gurmukhi extra line spacing 0.15 S; between the parts 0.22 S; above a line 0.7 S, or 1.3 S at a break (ReaderComponents.swift:30-34; BaniReaderView.swift:155; PageReaderView.swift:115).

### Where text stops growing

| Part | Limit | Source |
|---|---|---|
| One-line title | xxxLarge | AppToolbar.swift:133 |
| Two-line title | large (default) | AppToolbar.swift:130 |
| Search choices' example line and sound-wave button | first accessibility size | LibraryView.swift:277, 295 |
| Player bar | first accessibility size; Play button at most 64 pt | PlayerBar.swift:89, 139 |
| Share card | fixed sizes, never grows | LineActions.swift:77-117 |
| Theme swatch ੴ and the two ੳ by the slider | fixed (22, 15, 30) | ThemePickerView.swift:30, FontSizeView.swift:15, 22 |

Layout changes at accessibility sizes: Home rows put the detail under the name (LibraryView.swift:466-482); theme swatches go to one column (ThemePickerView.swift:15-16); page grid cells grow with body text (BrowseViews.swift:335-339).

### iOS text styles used, at the default size

largeTitle 34, title 28, title2 22, title3 20, headline 17 semibold, body 17, subheadline 15, footnote 13, caption 12, caption2 11. (Apple's published sizes, not in the code.)

---

## 5. App language and names

- The app runs in English, Punjabi (pa) or Hindi (hi), as iOS picks from the phone's languages or the per-app setting. Anything else gives English (AppLanguage.swift:6-8).
- Defaults that follow the language **until the person changes them** (AppLanguage.swift:9-12, AppSettings.swift:88-90):

| | English | Punjabi | Hindi |
|---|---|---|---|
| Roman letters | on | off | off |
| Hindi letters | off | off | on |
| Translation | en | pu | hi |

  These aren't stored until changed, so switching the app's language later moves them too. "No translation" is stored as an empty string, which must not be read as "not set".

- Data language keys: Punjabi is `pu` in the data and `pa` in the app language.

**Names** (AppLanguage.swift:27-57):

| Name | English | Punjabi | Hindi |
|---|---|---|---|
| Bani | English name, else BaniDB Roman | Gurmukhi | Hindi letters |
| Raag | English | Gurmukhi from the data | catalog entry in Hindi letters |
| Set, group, composition, reciter, translator | the English name is looked up in the string catalog; missing gives English | same | same |

All names in library.json and audio.json have catalog entries today (checked).

- Gurmukhi subtitle under a name: shown in English and Hindi, left out in Punjabi, since the name is already Gurmukhi (BrowseViews.swift:196, 240, 277; BaniReaderView.swift:374-388).
- **Short rows that name a line** use the reader's own letters: Roman in English, Hindi letters in Hindi, Gurmukhi only in Punjabi (AppLanguage.swift:15-25). This ignores the Roman and Hindi letter switches. Used by Home's Continue, "Continue from", search results and favorites. The Hukamnama row on Home breaks this rule (see Bugs, 1).
- Numbers are written as plain digits with no thousands separator everywhere (for example PageReaderView.swift:361).

---

## 6. Home (LibraryView)

Title "AmritBani". Grouped rows on cards, groups close together (LibraryView.swift:182).

1. **Heading** "ਅੰਮ੍ਰਿਤ ਬਾਣੀ", centered, Sant Lipi 500 at 34 pt scaled with largeTitle, hidden from VoiceOver (427-438).
2. **Now group.** Either row can be missing; with both missing there's no gap.
   - **Continue** (section below).
   - **Hukamnama**, only once one is stored.
3. **Find by listening** row: sound-wave icon, "Find by listening", "Hold your phone near kirtan". Opens its sheet (127-151, 207-209).
4. **Sets**, in library order: Morning, Evening, Night, For hard times, For peace. Detail at the right: the bani's name when the set has one, else "5 banis" (plural key) (153-163, 440-444).
5. **Library**: "All banis" with the count (104), "Sri Guru Granth Sahib Ji" with "1430 angs", "Dasam Granth" with "1428 pages" (165-179).

Each row is a button with a small chevron (footnote semibold, second color at 60%, hidden from VoiceOver).

### Continue row (47-99, 405-425)

Tapping opens a screen. It never starts playback.

- **A book was last played** (`lastSet` starts with "book.") and its line can be found: "Continue", then "Sri Guru Granth Sahib Ji, Ang N" or "Dasam Granth, page N", then the line, one line cut short. While the book is loaded it uses the line playing now, so the row keeps up; otherwise the saved line. Opens that page. The page opens at its top, not at the line.
- **Otherwise the last bani**, if its place is still saved: "Continue", or "Continue Morning" when it was played in a set; the bani's name; then the saved line, or the time as M:SS when there's no line and at least 1 second was played. Opens the set's player, or the bani.
- Icon: a speaker while that item is playing, else a play circle.
- `lastBani` and `lastSet` count only when their saved place still exists (PlaybackService.swift:701-711). Finishing a bani clears its place, so the row goes away.

### Hukamnama row (100-123, 390-403)

"Hukamnama · Sunday, December 6", then the first real line in Sant Lipi (18 pt × scale, at most two lines), then its Roman letters (one line).

**Picking the line:** look at the first 6 line IDs. Skip headings. Use the first that isn't one, else the first line. A line is a heading if any of these holds:
- three or fewer words contain a Gurmukhi letter (U+0A05 to U+0A39);
- a word is exactly ਮਹਲਾ, ਮਃ or ਘਰੁ;
- the line starts with ਰਾਗੁ or ਸਲੋਕ.

Port note: Swift's prefix check compares whole letters with their vowel signs, so ਸਲੋਕੁ does **not** start with ਸਲੋਕ (checked in Swift). Kotlin's `startsWith` says it does.

---

## 7. Search on Home

### Where it is

- iPhone: the field is at the bottom with iOS 26 and later, at the top before that. iPad: top right (LibraryView.swift:186-199). Decided by device, not width.
- Tapping the field opens the **choices box**: three segments "First letters", "Roman", "English", a sound-wave button (at least 44 × 44) that opens Find by listening, and an example line (257-321).
- iPhone: the box sits just above the field and keyboard. iPad: under the field, at the right, at most 460 pt wide (300-312).
- In a short window (iPhone sideways) the example line goes and the padding tightens (259-261, 281, 299).
- All three examples take up space and only one shows, so the box never changes height (282-290).
- The chosen way is saved as `searchMode` ("firstLetters", "roman", "english"), default first letters (19).
- Autocorrect and capitals are off (200-201).

| Way | Field prompt | Example |
|---|---|---|
| First letters | "First letters, like ਸਸਨਹ or ssnh" | "ssnh finds sochai soch na hoviee" |
| Roman | "Words in Roman letters" | "Words as they sound, like waheguru or sat naam" |
| English | "English words" | "Words from the translation, like true name" |

### What shows

- While the trimmed text isn't empty, results replace all of Home's rows (37, 252). With the field open but empty, Home's rows stay and still work.
- The index starts loading when the field opens, not at the first letter (210-211).
- A search runs 200 ms after the last change, off the main thread, and a newer one cancels it (376-388).
- States, in order (331-367):
  1. index unreadable: "Search isn't available in this build." (never retried);
  2. finished with nothing: "No lines found";
  3. nothing yet: spinner;
  4. results.
- Old results stay on screen while a new search runs. They clear when the field is emptied (216-223).
- The same words and way are not searched again on return to Home.
- A result row (LineRow.swift): Gurmukhi at 19 pt × scale with dandas kept attached, the reader's letters (at most two lines), then "Ang N" or "Dasam Granth, page N" in the accent. English search does not show the English that matched.
- Tapping puts the keyboard away and opens the page at the line.
- At most **200** results, in line ID order, so Sri Guru Granth Sahib Ji always comes before the Dasam Granth. Nothing says when more exist. "s" matches 62,759 lines; 200 show.

### Matching rules (SearchLogic.swift) to port exactly

`search.json` holds four equal lists: `ids`, `fl` (Gurmukhi first letters), `r` (Roman, lowercase, nasal written "~"), `en` (both English translators' text joined by " / ", lowercase). Bani-only lines aren't in it.

**First letters.** If the query has any Gurmukhi character, remove spaces, apply the letter key, and look for it anywhere in the line's key. Otherwise keep only a to z, remove spaces, and look for it anywhere in the line's Roman initials (52-57).
- Letter key (85-103): ਆ ਐ ਔ to ਅ; ਇ ਈ ਏ to ੲ; ਉ ਊ ਓ to ੳ; ਖ਼ ਗ਼ ਜ਼ ਫ਼ ਲ਼ ਸ਼ to ਖ ਗ ਜ ਫ ਲ ਸ; a separate nukta (U+0A3C) is dropped; everything else stays, vowel signs included. So whole Gurmukhi words with vowel signs find nothing.
- Roman initials: the first letter of each word after "(n)" and "~" become "n" (106-109, 128-130).

**Roman.** Two passes; the second adds lines not already found (58-69):
1. *Close spelling* (134-148), used when at least 2 letters: letters only; aa to a, ee to i, oo to u, w to v, in that order; then drop an h after any of b c d g j k p s t; then drop a letter equal to the one just kept; collapse spaces. Contained anywhere, across words.
2. *Loose outline* (114-125), used when at least 3 letters: drop "(n)" and "~"; w to v; keep only consonants, without h and y; drop a consonant equal to the last one **kept**, even with vowels between, so "nanak" gives "nk". No spaces. "waheguru" and "vaahiguroo" both give "vgr".

**English.** Lowercase, split on anything that isn't a letter or `'`. Every word must appear somewhere in the line, as part of a word is enough (70-77).

Port notes:
- Lowercase with a fixed locale. Accented letters such as é count as outside a to z and are dropped (checked in Swift).
- Swift's "contains" and "starts with" compare whole letters with their vowel signs; Kotlin's compare code by code. The keys here hold no vowel signs, so search gives the same results, but the heading rule in section 6 doesn't.
- Kotlin tests can reuse SearchLogicTests.swift, including the nine common spellings.

---

## 8. Browsing

All lists: page color behind, card rows, headline names, chevrons.

### Set screen (BrowseViews.swift:3-93)

- **Top rows:**

| State | Rows |
|---|---|
| This set is playing | "Playing: <bani>", opens the player |
| A saved place, not playing (paused counts) | "Continue: <bani>" and "Start over" |
| No place | "Play all" |
| No bani of the set has a recording at this length | "No recording at this length" |

- Continue picks up at the saved bani. If that bani has no recording at the length now chosen, it goes to the next bani in the set that has one, from its top. If none does, the row reads "Play all" (PlaybackLogic.swift:155-163).
- "Start over" and "Play all" clear the set's place and start at the first bani. No question is asked. All three open the player.
- The playlist leaves out banis with no recording at the length.
- **Rows:** each bani; tapping opens the set's player on it without playing. A speaker marks the bani loaded, even when paused.

### Set player (BrowseViews.swift:95-152)

The bani reader (section 9) inside a set. Which bani opens: the one tapped, else the one loaded in this set, else the saved one (or the next playable one), else the first (118-126).

It switches to another bani when:
- the set moves on, only with Follow on (135-138);
- Follow is turned on (141-144);
- Next, Previous or the lock screen jumps to another bani, even with Follow off (147-150).

The share sheet and the Options panel belong to the set player, so they stay open when the bani switches (131-134).

### All banis (BrowseViews.swift:154-204)

Title "Banis". Seven groups in this order with counts: Nitnem 9, Often read 13, From Sri Guru Granth Sahib Ji 20, Saloks and Savaiye 9, Vaars 23, Bhagat Bani by raag 22, From the Dasam Granth 8. Every one of the 104 banis is in exactly one group. Headers: footnote semibold, accent, not in capitals. Row: the name, with the Gurmukhi name under it (16 pt scaled).

### Sri Guru Granth Sahib Ji (BrowseViews.swift:206-261)

Play rows (below), then "Go to an ang", then 46 sections: name, Gurmukhi under it, "Angs 14 to 93" at the right, or "Ang 1429" for one page. The 46 include the opening and closing sections, not only the 31 raags. Sections overlap: an ang can be in up to three.

### A raag and a composition (BrowseViews.swift:263-355)

Name, Gurmukhi (raags only), the range, then a grid of page numbers. Content at most 720 pt wide. Cells: at least 64 pt wide, 44 pt tall, both growing with body text; 10 pt gaps; 8 pt corners; same-width digits; numbers shrink to 70% before being cut. VoiceOver reads "Ang N" or "Page N".

### Dasam Granth (BrowseViews.swift:357-425)

Play rows, "Go to a page", 17 compositions with "Pages 1 to 10", then a section headed "Further compositions, page 1428" that lists banis 53, 25 and 26 as bani links.

- A composition runs from its start to the page before the next one starts. "Further compositions" counts as the next one, so Hikayats ends at 1427 (ReaderLogic.swift:127-134).
- A page belongs to the last composition that starts on or before it. Most start partway down a page, and the page shows only the later name (ReaderLogic.swift:122-125).

### Go to an ang or page (BrowseViews.swift:435-460)

A dialog: title, "Sri Guru Granth Sahib Ji has 1430 angs." or "The Dasam Granth has 1428 pages.", a number field with the hint "1 to 1430", Open and Cancel. Open trims spaces and needs a whole number in range. **Anything else closes the dialog with no message.** The field empties each time.

### Play rows for a whole book: the Sehaj Paath (BrowseViews.swift:468-543)

Hidden when the book has no audio. Its place is kept apart from the book's ordinary place (`sehaj.G`, `sehaj.D`).

| State | Rows |
|---|---|
| This book is playing | "Playing: Ang N", opens the page being recited |
| A Sehaj Paath place | "Continue Sehaj Paath: Ang N" and "Play from Ang 1" |
| None | "Play all" |

- For the Dasam Granth the page word is lowercase in these rows: "page 1".
- "Play from Ang 1" asks first when the place is past page 1: "Start again from Ang 1?", "Your Sehaj Paath is at Ang N. This moves it to Ang 1.", "Start from Ang 1", Cancel.
- The page of a place: its line's page, else the first page of its recording (DataService.swift:226-233).
- Playing opens the page.
- Voices for a book: Master Darshan Singh Ji first, then by number. If the chosen voice's file can't be read, the first voice whose file can (DataService.swift:194-206).

---

## 9. Bani reader (BaniReaderView)

### What's on the page, top to bottom (131-176)

1. **Header**, centered. English and Hindi: name (title2 semibold), Gurmukhi under it (22 pt × scale). Punjabi: the Gurmukhi name once (26 pt × scale) (372-404).
2. For the banis whose length varies: "SGPC length · Change", which opens the length sheet (389-398).
3. **One-time length note** (406-428): "This is the SGPC length. Your tradition may recite more of <bani>." with "Change length" and "OK". Shows when the length varies, `hasSeenLengthNote` is false, and the length isn't Buddha Dal (136). Either button sets the flag, once for all four banis.
4. The lines, or a spinner, or "This bani couldn't be read."

Side padding 10, bottom 48, at most 720 pt wide and centered.

### Which lines (ReaderLogic.swift:154-176, DataService.swift:93-119)

- Read off the main thread. The bani file gives line IDs; each resolves from its book page, or from `bani_only.json` for IDs of 1,000,000 and up.
- Keep a line when its flag for the chosen length is 1. Flags: SGPC, Medium, Taksal, Buddha Dal, in that order (AppSettings.swift:107-115).
- Skip lines that don't resolve and lines with no Gurmukhi.
- `baniRow` is the line's place in the **full** list, before the length filter. Timings and places use it, since a bani can repeat a line ID.
- **Heading:** `hd` above 0. Centered, smaller, weight 500.
- **Extra space above** when the line is a heading, or its paragraph number (`pg`) differs from the line before, or its shabad differs. The first line has none unless it's a heading.
- **Length varies** when any line's flags differ from the first line's (16-19). In the data that's exactly banis 9, 21, 22 and 23. Lines at each length: Chaupai 104, 104, 130, 173; Rehras 309, 340, 442, 524; Aarti 83, 83, 62, 231; Sohila 55, 62, 87, 146.

### Opening position (188-192)

When the lines load: if this bani's recording is loaded in the player, center the **lit** row; otherwise center the saved row. If neither exists, the top. This happens with Follow off too. It also happens again after a length change, since the rows change.

### The bottom of the screen (194-225)

From top to bottom:
1. "Playing: <title>" with Pause, when something else is playing.
2. The player bar, when there's a recording at this length.
3. Or "No recording at this length", when the bani has recordings only at other lengths. Today that's Rehras, Chaupai and Sohila at Buddha Dal, and Sohila at Medium.
4. Or nothing, for a bani with no recordings. 95 of the 104 have none; the nine with recordings are 2, 4, 6, 9, 10, 21, 23, 31 and 36.

What it passes to the bar: the voice, the voices at this length sorted by number, a note such as "Bhai Jarnail Singh at Taksal length" when the voice wanted doesn't have this length, the "Continue from" line, Follow, and Learn when there are lines to teach.

**"Continue from"** (317-329): shown only when this recording isn't loaded.
- With line timings: the saved row, else the saved line ID, in the reader's letters.
- Without timings, or with no line saved: the time as M:SS, only for the same recording and only past 0.

### Tapping and playing (331-370)

- Tap a line: play from it, or from the next line the recording times. If this recording is loaded, just move there and play. Nothing happens without a recording or without timings.
- In a set, playing loads the whole set at this bani.
- Play resumes from the saved place; "Start over" clears the bani's place first.
- Follow on: each new line played, lit or not, scrolls to the center, 0.35 s, or a jump with Reduce Motion (177-187).
- Turning Follow on goes straight to the line playing.
- **Follow off also turns off the highlight and the muted bar** (149-153).

### Learn, family voices, screen awake

Learn and Add a family voice open from here (238-248; part B). The screen stays on only while this bani's own recording is playing (128-129, 229-231; ScreenAwake.swift).

### Length sheet (294-314)

Half or full height. An explanation, the four lengths with what each means, Done. Choosing applies at once, to text and recording, everywhere.

| Length | Detail |
|---|---|
| SGPC | The Akal Takht (SGPC) standard. |
| Medium | Often read by the Akhand Kirtani Jatha and others. |
| Taksal | Often read by Damdami Taksal and others. |
| Buddha Dal | Longest. Most common in the Buddha Dal. |

---

## 10. Book page reader (PageReaderView)

One ang (G, 1 to 1430) or Dasam Granth page (D, 1 to 1428). Title "Ang N" or "Page N".

### Layout (84-136)

Header: book name (footnote semibold, accent), "Ang N" (title2 semibold), then the context: all raag sections on the ang joined by " · ", or the Dasam Granth composition. Then the lines, then buttons "Ang N-1" and "Ang N+1", hidden at the ends of the book. Side padding 20 (the bani reader has 10), bottom 40, at most 720 pt wide.

Lines: Gurmukhi must not be empty; extra space where the shabad changes; no headings on book pages (ReaderLogic.swift:178-187).

### Turning pages

- **Swipe sideways** (187-194): counts when the finger moves more than 80 pt across and more than 1.5 times as far across as up or down. Left is next. No animation. It covers the page only, not the player bar.
- Buttons at the bottom.
- A new page opens at its top, or at the line playing when Follow turned it (141-148).
- Turning pages stays on one screen: Back leaves the reader.

### Opened at a line (search, favorites, the Hukamnama)

- Scrolls the line to the center and marks it with the muted bar (113, 137-140).
- **Follow is held** (26-28, 40): a book already playing won't pull the page away. The hold ends on a play started here, a tapped line, or turning Follow on (155, 309, 347).

### Playing (68-82, 195-219, 268-352)

- "Loaded" means this book, in the voice chosen now.
- Not loaded, and the saved line is on this page: "Continue from: <line>" and "Top of the ang"; Play resumes there.
- Not loaded otherwise: Play starts at the top of this page.
- Loaded: Play and Pause act on wherever the book is, not on this page (see Bugs, 2).
- Tap a line: plays from it in the first recording that covers the page and times the line. If none does: "This line has no recording." above the bar for 4 seconds, read out by VoiceOver.
- Any play here leaves the Sehaj Paath's place alone, except resuming when the saved place matches the Sehaj Paath's: same recording and less than 10 seconds apart (302-308). Tapping a line leaves the Sehaj Paath only once something plays.
- With Follow on, the page turns when the recitation reaches another page.
- **Early start rule** (29-35, 157-184): on some pages the first line is dark, so Play starts one line early, on the page before. Follow doesn't turn back; it waits until the recitation reaches this page. Moving playback back past the starting row ends the wait.
- Next, Previous or the lock screen moving to another recording turns the page even with Follow off, unless held (230-237).
- Changing the voice while playing carries on from the same line. While paused it unloads. If the new voice can't place the line, it stops (220-229).
- Lines light by line ID here, by row in a bani.

---

## 11. Drawing a line (GurbaniLineView and ReaderLogic)

### Parts, in order (ReaderComponents.swift:29-56)

Gurmukhi; Roman if on; Hindi letters if on; translation if any; Punjabi word meanings if on and present. Gurmukhi and the translation use the primary color. The other three use the second color, or the primary color on the lit line, since the second falls under 4.5:1 there (21-24).

### Lit and marked (61-69)

- **Lit:** highlight color behind, 8 pt corners, and a 4 pt margin bar.
- **Marked:** the line playing whose timing failed the check, or a line opened from a link. No highlight; a 2 pt bar in the second text color.

### Pause marks (78-104, ReaderLogic.swift:57-75)

There is no mark drawn. The **word before the pause changes color**: main pause ("v") in the bar color, light pause ("y") in the second text color. Positions count space-separated words from 0. On by default.

### The word being recited (77-109, 121-136)

Page color text on the bar color. All of these must hold: the line is lit; "Highlight each word" is on; the number of word times equals the number of spoken Gurmukhi words; and, for Roman and Hindi, that script has the same number of spoken words. It overrides a pause color.

A word is spoken when it has a letter: Gurmukhi U+0A05 to 0A39, 0A59 to 0A5E, 0A72 to 0A74; Roman A to Z; Hindi U+0904 to 0939, 0950, 0958 to 0961, 0972 to 097F, and ੴ (0A74). Dandas and numbers aren't.

**Port trap: splitting into words.** Swift splits by whole letters, so a space followed by a combining vowel sign isn't a split (checked in Swift). Kotlin's `split(" ")` would split there. Seven lines are affected: Gurmukhi on Dasam Granth pages 35, 77 and 1138, and four in Hindi letters. ReaderLogicTests.swift has the case.

### Drawing order fix: displayGurmukhi (ReaderLogic.swift:199-246)

BaniDB types some marks in an old order that fonts draw on a dotted circle. Only the drawing changes; the data, search and IDs don't.
1. A run of bindi, tippi or addak (0A02, 0A70, 0A71) moves after the vowel signs that follow (0A3E to 0A4C, 0A51, 0A75), and after a virama and consonant (0A4D plus a consonant). Skip when it sits between two vowel signs.
2. ੲ plus ਿ ੀ ੇ becomes ਇ ਈ ਏ. ੳ plus ੁ ੂ ੋ becomes ਉ ਊ ਓ.

It changes 185 book lines, 1,683 lines' Punjabi translations and 10 lines' word meanings (counted). Applied to Gurmukhi, translations, word meanings and names. Seven lines still show a dotted circle on iOS, all BaniDB typos.

### Dandas (ReaderLogic.swift:248-278)

A line must never break before । or ॥, or inside "॥੧॥". The app puts a word joiner (U+2060) after the space before a danda, and after a danda inside a word. A no-break space draws too narrow in Sant Lipi.

### Translation rule (ReaderLogic.swift:23-46)

1. None chosen: nothing.
2. The chosen language: the preferred translator if this line has it, else the first in library order that it has.
3. Otherwise English by the same rule. So a line can show English among Hindi lines.

Library order: English BaniDB (based on Dr. Sant Singh Khalsa), Bhai Manmohan Singh. Hindi Prof. Sahib Singh, Sant Singh. Punjabi Prof. Sahib Singh, Faridkot Teeka, Bhai Manmohan Singh.

The Dasam Granth has no Hindi, one Punjabi translator, and no English on 34,099 of its 68,096 lines. Those lines show nothing when the choice is English or Hindi.

### VoiceOver (70-75)

Each line is one element. It reads the Roman letters, then the translation shown; it does so in every app language and with Roman letters off. It never reads the Gurmukhi, Hindi letters or word meanings. Lines with neither are skipped (the 24 ❁ separators). Headings are marked as headings. The lit or marked line is "selected". Extra actions: "Play from this line", "Learn from here".

---

## 12. Touch and hold, and sharing

**Menu** on every line in the bani and book readers (LineActions.swift:18-39), in order: "Play from this line" (only with a playable, timed recording), "Learn from here" (only when the bani has lesson lines), "Add to Favorites" or "Remove from Favorites", "Share". The Hukamnama screen's lines have no menu and no tap.

**Share** sends a picture and the same words as text (48-64, 119-131).

- **Card** (67-117): 480 pt wide drawn at 3x, so 1440 pixels; height fits. Theme's page color, 32 pt padding, all centered: place (13 semibold, accent); Gurmukhi (Sant Lipi 24); Roman (14) if the switch is on; a 60 × 1 rule at 30% accent; translation (15); translator (11); "AmritBani" (11 medium, accent). Fixed sizes. No Hindi letters or word meanings.
- **Text:** Gurmukhi, Roman if on, the translation in quotes with the translator in brackets, the place, a blank line, "Shared from AmritBani".
- **Place:** in a bani "Japji Sahib, Ang 2" or "Jaap Sahib, Dasam Granth, page 3", or just the bani's name for a bani-only line (BaniReaderView.swift:356-360). On a book page "Sri Guru Granth Sahib Ji, Ang N" or "Dasam Granth, page N".

---

## 13. Options panel (ReadingOptionsSheet)

Half height, can be pulled to full. Title "Options", Done. Opens from the gear on readers and the Hukamnama. Everything applies at once.

1. **Voice**: shown when there's more than one voice, or on a bani. The voices with a check on the one playing, then "Add a family voice" on banis only, even banis with no recording. That sheet opens after this panel closes.
2. **Under each line**: Roman letters, Hindi letters, Word meanings (Punjabi), Pause marks.
3. **Translation**: English, Hindi, Punjabi, None. Under it, the translators **that the lines on screen have**, only when there's more than one. The check is on the preferred one if present here, else the first.
4. **Text size**: Smaller and Larger, 2 pt steps, off at 16 and 34.
5. **Length**: only where the bani's length varies.
6. "All settings": closes the panel and opens Settings.

While open it follows the reader: new lines, voice or length update it in place (BaniReaderView.swift:249-252). The voice choice is saved per bani, or per book.

---

## 14. Hukamnama

### Fetching (HukamnamaService.swift)

- `GET https://api.banidb.com/v2/hukamnamas/today`, 20 second limit, Accept JSON. Only the date (`date.gregorian`), `isLatest` and each verse's `verseId` are used. The text comes from the app. Missing `isLatest` counts as true. No verse IDs counts as a failure (70-86).
- Tried when Home appears and when the app comes to the front (LibraryView.swift:185; AmritBaniApp.swift:53).
- Skipped when the stored one is marked latest and dated today in Amritsar (Asia/Kolkata). Otherwise at most every 30 minutes, counting failures. With nothing stored, every chance is tried (50-56).
- Stored under `hukamnama` as JSON: year, month, day, lineIds, isLatest. A failure keeps the last one.
- Day name: weekday, month and day in the app's language, in Amritsar's time zone (99-110).

### Screen (HukamnamaView.swift)

"Hukamnama from Sri Harmandir Sahib", the day, the lines drawn as in the readers, then "Open Ang N", which opens the page at the first line. When the date isn't today's in Amritsar, one of:
- after a failed fetch: "This is the newest one AmritBani has. A new one comes when the iPhone is online." ("iPad" on an iPad);
- otherwise: "Today's hasn't been posted in Amritsar yet. This is the one before."

Follows all reading choices. Options has no voice section. No audio, tapping or menu.

---

## 15. Favorites, Settings, About, Help, onboarding

### Favorites (FavoritesView.swift)

- Line IDs, newest first, under `favoriteLines`. Adding puts it at the front; no limit (AppSettings.swift:57-70).
- IDs not in the data are hidden but kept.
- Rows look like search results. Tapping opens the **book page**, even for a line saved from a bani. Bani-only lines show but don't open.
- Swipe to delete, by ID. No undo, sorting or export.
- Empty: a heart, "No favorites yet", "Touch and hold any line. Then tap Add to Favorites."

### Settings (SettingsView.swift), top to bottom

1. **Language**: the language named in itself, "Opens iOS Settings, where you can choose English, ਪੰਜਾਬੀ or हिन्दी." and a note on adding Punjabi or Hindi to the iPhone first. Opens the app's page in iOS Settings (145-180).
2. **Theme**: four swatches showing ੴ and an accent bar; the chosen one outlined. Two columns, or one at accessibility sizes. Fades over 0.3 s. VoiceOver: "Dusk theme, selected".
3. **Font size**: slider, a preview "ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥" at the true size, "Preview at 20 points" (the unscaled number).
4. **Highlight each word**, "While the paath plays".
5. **Under each line**: Roman letters, Hindi letters, Word meanings, Pause marks, each with a detail line.
6. **Translation**: four segments, then a Translator menu when the language has more than one. Unlike the Options panel, it lists every translator in the library.
7. **Tradition length**: note and the four choices.
8. **Downloads**, "Keep reciters and whole books on this iPhone".
9. **Family voices**, only once there's a recording.
10. **About AmritBani**, then **Help**. Debug builds add Character check.

Page background, no cards. Segments are at least 44 pt tall.

### About (AboutView.swift)

Drop icon, "AmritBani" (serif bold, 24 scaled), ਅੰਮ੍ਰਿਤ ਬਾਣੀ, "Version 1.0 (6)". Then About, Gurbani text with "This copy was fetched on 2026-11-29." (the raw date) and a BaniDB link, Recitations, Font, Privacy, and "Write to us: support@amritbani.app" (opens mail). Link rows are at least 44 pt tall. All but the drop and names is body text in the catalog.

### Help (HelpView.swift)

"How AmritBani works", then 21 entries in this order, each an icon, title and paragraph read as one by VoiceOver: Following along, Find by listening, Learn, Family voices, Highlight each word, Sets, The whole books, Reciters, Speed, Letters and translations, Pause marks, Your tradition's length, Turning pages, Search, Favorites and sharing, Today's Hukamnama, Without the internet, Continue, Going home, Themes and text size, Questions. No links; the email address is plain text.

### Onboarding (OnboardingView.swift)

- Three pages: AmritBani (drop), Nitnem (play), Settings (gear). Swipe, or Next; the last button reads "Get started". Skip on the first two; on the last it's invisible but keeps its space, so the button doesn't move (72-88).
- Gold #F29E1F icon and button, black button text. System background and text, not the theme's colors. On a first run the theme is Parchment, so it's light.
- Text scrolls when large; at normal sizes it sits about a third of the way down; at most 560 pt wide (98-127).
- Can't be swiped away. Finishing or skipping sets `hasSeenOnboarding`. Nothing in the app shows it again.

---

## 16. Debug aids

Debug builds only, by launch argument. The iPhone's tests depend on them, so an Android twin will want the same set (as intent extras):
-ABOpen <screen>, -ABFavorites, -ABCard, -ABQuery, -ABListen, -ABListenFile, -ABOptions, -ABAddVoice, -ABLearn, -ABPlay, -ABPlayRow, -ABHukamnama <date:first-last> (never fetches), -ABOnboardingPage, -ABBaseURL, -ABChar, -ABTimeVoice, -ABDownload, -ABStopAfter (ContentView.swift:108-145, LibraryView.swift:203-247, BaniReaderView.swift:253-271, HukamnamaService.swift:29-46 and others). Any saved key can also be set, such as -hasSeenOnboarding YES.

The **Character check** screen lists the 81 characters in the text, rarest first, with a sample line each (CharacterCheckView.swift). Three aren't in Sant Lipi: U+00EE (11 uses), U+0167 (1) and U+2741 (26). `DebugLog` appends JSON lines to a file.

Test names used by the UI tests: gurbani.line, home.preview, home.findByListening, home.set.<key>, home.allBanis, home.granth, home.dasam, search.listen, line.preview, player.*.

---

## 17. Data rules

- JSON keys are snake_case, read as camelCase (`base_url`, `bani_groups`, `dasam_compositions`, `pass_rate`) (AppData.swift:6-13).
- Pages: `pages/G/0001.json`; four digits. Banis: `banis/002.json`; three digits.
- Line fields: `id`, `g` Gurmukhi, `r` Roman, `h` Hindi letters, `v` pauses, `s` shabad, `w` writer, `rg` raag, `t` translations by language then translator, `pm` word meanings. Only `id`, `g`, `r`, `h` are always there.
- `v` is a list of [position, "v" or "y"]. The reader also accepts a position sent as text (AppData.swift:141-156). The data has none today.
- Pages in memory: when 60 are cached, all are dropped and it starts again (DataService.swift:78-80). Banis read by the reader aren't cached.
- `index.json` maps every line ID to book and page by binary search (AppData.swift:93-109).
- Missing `audio.json` isn't an error: the app runs without players. Any of library, version or index missing is an error.

---

## 18. Text in the String Catalog

- 385 keys; one is empty (from an unlabeled switch). **384 have both Punjabi and Hindi.** All 383 single entries in each are marked translated.
- English has its own entry for 26: 25 written out, nearly all to number their placeholders, and the one plural.
- **One plural key**, "%lld banis", with one and other forms in all three languages.
- 61 keys have placeholders. Punjabi and Hindi often change their order (for example "%3$lld of %2$lld"), so numbered placeholders are needed. Numbers are mostly passed as text to avoid commas. One key has a literal percent sign.
- 87 keys are marked manual: names from the data that code looks up by the English name.
- "sign‑in" uses a no-break hyphen (U+2011) in two keys.
- **Text that names Apple things** and needs new wording on Android: seven keys mention iPhone, iOS, iCloud or Voice Memos. Two of them are in this half: the language texts in Settings. Other keys take the device name, "iPhone" or "iPad", in place of "%@"; in this half, the Hukamnama's "when the %@ is online" and Settings' "on this %@".
- Info.plist strings, translated: microphone use, and saving a card to Photos.

---

## 19. Everything stored

UserDefaults keys. Part B's are listed for completeness.

| Key | Type | Default | What |
|---|---|---|---|
| hasSeenOnboarding | bool | false | |
| selectedTheme | text | parchment | |
| fontSize | number | 20, iPad 24 | 16 to 34 |
| showRoman | bool | by language | |
| showHindi | bool | by language | |
| translationLanguage | text | by language | en, hi, pu, or empty for none |
| preferredTranslators | text map | empty | by language |
| showWordMeanings | bool | false | |
| showVisraam | bool | true | pause marks |
| highlightWords | bool | true | |
| traditionLength | text | sgpc | sgpc, medium, taksal, buddhaDal |
| preferredVoices | text to number | empty | by bani ID as text, or book.G, book.D |
| favoriteLines | number list | empty | newest first |
| followAlong | bool | true | one for all readers |
| hasSeenLengthNote | bool | false | one for four banis |
| searchMode | text | firstLetters | |
| hukamnama | JSON | none | |
| playbackSpeed (B) | number | 1 | |
| place.bani.<id> (B) | JSON | none | track, seconds, lineId, row |
| place.set.<key> (B) | JSON | none | also book.G, book.D, sehaj.G, sehaj.D |
| place.lastBani, place.lastSet (B) | | none | |
| learnProgress, hasSeenNotChecked (B) | | | |

All are in the phone's normal backup.

---

## 20. Info.plist, privacy and assets

- Background mode: audio. Microphone and add-to-Photos permission text. No encryption to declare. Blank launch screen.
- Privacy manifest: no tracking, no data collected; reasons for UserDefaults, disk space and file times.
- Assets: app icon 1024 × 1024 (35 KB), lock screen art 512 × 512 (29 KB), an accent color equal to Parchment's. Icons are SF Symbols, not files.
- Font: SantLipi-VF.ttf, 56 KB, with its license file.
- App ID com.nikhilsi.AmritBani, version 1.0 build 6; debug builds use a separate ID and the name "AmritBani (test)".

---

## iOS-only pieces

| iOS piece | Behavior to keep |
|---|---|
| Per-app language through iOS Settings | English, Punjabi, Hindi; defaults that follow the language until changed; the language named in itself. The iPhone needs the language added to the phone first; Android's own app-language setting doesn't, so that note likely goes. Needs new text. |
| String Catalog, English text as the key | Names from the data are looked up by English name at run time. Android needs a map from data names to string resources, falling back to English. |
| Locale-aware date template | "Sunday, December 6" in the app's language, on Amritsar's date. |
| Titles by ViewThatFits | Measure one line first; else two small lines that ignore the text size; shrink to 60%. The screen reader must hear the title once. |
| Dynamic Type | Up to about 3x. Android's font scale stops at 2x and, from Android 14, large text grows less than small. `scaledFontSize` must be built on Android's scale once, not twice. Test 34 at the largest scale. |
| Accessibility size threshold | iOS has a named point where layouts change (detail under the name, one-column themes, limits). Android needs a chosen font scale for it. |
| Variable font | Android draws a variable font at a chosen weight only from Android 8 (API 26). Below that it would draw at 100. GitaVani's minimum is 26. |
| CoreText shaping | Which lines draw on a dotted circle was measured on iOS. Android shapes text differently: recheck all lines, the font fallback for ❁ and U+2060, and that no danda starts a line. |
| Search field at the bottom, Liquid Glass | One field, choices box beside it, solid page color behind so results don't show through. The glass itself needn't carry over. Before iOS 26 it is a card with a hairline edge. |
| Search turning itself back on | An iOS fault. Keep the result: leaving Home closes the keyboard; the house clears search; Back keeps it. |
| Swipe sideways to turn pages | Android's Back gesture starts at both screen edges. A swipe from an edge must not also turn the page. |
| Sheets at half and full height | Options and length. Options must survive the set moving on. |
| Context menu | Touch and hold; also reachable by the screen reader. |
| Share sheet, ImageRenderer | Draw the card off screen at 1440 pixels wide; send picture and text together. Many Android apps take only one of them. Saving to Photos is the receiving app's job, so that permission isn't needed. |
| Forced light or dark | System bars, keyboard, dialogs and menus follow the theme, not the phone. |
| Reduce Motion | Android's twin is animations turned off. Jump instead of gliding. |
| `scrollTo` with a centered anchor | Compose lists scroll to a top edge; centering needs the row's height. |
| Idle timer | Keep the screen on while any reader asks, by holder, since the new reader appears before the old one goes. |
| VoiceOver traits and actions | Heading, selected, custom actions, announcement of the 4-second note. |
| Back button menus | iOS lists earlier screens on a long press. Android has system Back; nothing to copy. |
| iPhone or iPad in the text | `UIDevice.model` fills "%@". |
| iPad | Reading at most 720 pt wide, font 24 to start, search at the top right with a 460 pt box. No split view: it's the phone layout, wider. |
| scenePhase | Save the place on leaving; refresh the Hukamnama on return. |

---

## Memory and startup

Sizes from data/app: 4,760 files, 174.2 MB. Each file deflated on its own totals 48.1 MB.

| File | On disk | When read | Thread | Kept |
|---|---|---|---|---|
| library.json | 22 KB | launch | background | always |
| version.json | 173 B | launch | background | always |
| index.json | 1.86 MB | launch | background | always |
| audio.json | 6 KB | launch, twice (again for the clean-up) | background | always |
| books, 3 files | 44, 84, 277 KB | launch clean-up; then a book's screen or page | background; then **main** | always, per voice |
| pages/G, 1,430 | 100.9 MB; average 71 KB, largest 105 KB | page opened; any line shown in a row | **main** | up to 60, then all dropped |
| pages/D, 1,428 | 30.3 MB; average 21 KB, largest 168 KB | same | **main** | same |
| banis, 104 | 1.1 MB; largest 90 KB | bani opened | background | the reader keeps its own lines |
| bani_only.json | 36 KB | first bani-only line | background in the reader, **main** in rows | in rows, yes |
| timings, 1,787 | 12.9 MB; largest 123 KB | playing, or a set screen | **main** | by the player |
| search.json | **20.6 MB** (a comment says 16) | search field opened | background | **until the app closes** |
| kirtan.json | 6.0 MB | each listen | background | no; peaks near 140 MB |
| charset.json | 24 KB | debug screen | main | no |

A bani reads every page it touches: Sukhmani 35 pages, 2.3 MB; Rehras 35 pages, 1.5 MB; Dukh Bhanjani 25 pages, 1.7 MB.

### On a small Android heap

GitaVani's Android 8 emulator gives apps 48 MB, and reading a 36 MB file into one string crashed it (gitavani docs/android-architecture.md).

1. **search.json is the problem.** Read as text it's 20 to 40 MB before parsing. The five prepared lists, as ordinary strings, come to about 35 MB on Android (about 41 MB on iOS), plus 8 MB for the raw Roman while preparing. That doesn't fit in 48 MB, and is a lot for 128 MB. Estimates, from string lengths plus usual object overhead. Options for the spec:
   - keep the keys as packed bytes: about 0.8 + 0.8 + 4.1 + 1.5 + 11.3 MB plus offsets, near 21 MB;
   - leave the English, over half of it, on disk and scan it from there;
   - prepare the keys in the build, not on the phone;
   - load one way of searching at a time, and free it when search closes.
2. **index.json** is 128,499 entries. As boxed lists it's many MB; as number arrays about 1 MB.
3. **Pages** decode to about 100 KB each (35 KB for the Dasam Granth; largest near 290 KB). Sixty come to about 6 MB, 9 at most. Use a cache sized in bytes that drops the oldest page.
4. **Sukhmani** holds about 4 MB of pages while loading and 2,019 rows after.
5. Move every "main" read above off the main thread. They're quick on an iPhone; on a slow phone they would stutter. The worst are Favorites, search rows while scrolling, and the set screen.
6. 4,760 small files are fine as app assets. Android compresses them, near the 48 MB above.

---

## Possible bugs in the iPhone app

Nothing was changed. "Confirmed" means the code does it; none was seen running.

1. **Home's Hukamnama row shows Roman letters in Punjabi and Hindi.** Confirmed (LibraryView.swift:112-118). It uses `line.r`, not the reader's letters. The language review's finding 7 fixed this for Continue, search and favorites; this row was missed. In Punjabi it should show none; in Hindi, Hindi letters.
2. **On an ang, Play can start somewhere else.** Confirmed (PageReaderView.swift:73, 213; PlayerBar.swift:85). Play Ang 1, pause, go to Ang 500, tap Play: the book resumes at Ang 1 and, with Follow on, the page turns back. Help says "On any ang, Play starts from there." Tapping a line works. "Top of the ang" isn't offered then either.
3. **Follow stays held after pause and play.** Confirmed (PageReaderView.swift:28, 166). Open a line from search while the same book is loaded, then use the bar's Play or Pause: Follow shows on, but the page never follows until you tap a line or turn Follow off and on. The code's own comment says playing should end it.
4. **"Continue from" can be missing though Play resumes midway.** Confirmed (BaniReaderView.swift:318-329, 340). Save a place at a longer length, on a line the shorter length doesn't have, then switch. The bar shows no "Continue from" and no "Start over", but Play starts at the next line, partway in. Rehras, Chaupai and Sohila.
5. **Opening a bani during a dark line opens at the top.** Confirmed (BaniReaderView.swift:190). It uses the lit row, which is empty then, not the row playing. The next line fixes it if Follow is on.
6. **The Hukamnama screen's lines can't be saved or shared.** Confirmed (HukamnamaView.swift:40-43). Help and the empty Favorites screen say "Touch and hold any line."
7. **The Hukamnama screen can give the wrong reason.** Confirmed (HukamnamaService.swift:54-55, HukamnamaView.swift:28-30). If the date passes midnight in Amritsar with the app open, it says today's "hasn't been posted", though the app hasn't asked. After a failure it says one comes when the phone is online, but it won't try for 30 minutes.
8. **Two Hukamnama requests on a first launch.** Confirmed by reading (HukamnamaService.swift:54; AmritBaniApp.swift:53; LibraryView.swift:185). With nothing stored, the 30-minute limit doesn't apply, and launch asks from two places. Harmless.
9. **Shared text skips the drawing fix for translations.** Confirmed (LineActions.swift:61). The card fixes the mark order, the text doesn't. 1,683 lines have such a Punjabi translation; they may show dotted circles where it's pasted.
10. **The share card ignores Hindi letters.** Confirmed (LineActions.swift:49-60, 69-117). In Hindi, where they're on by default, the card has none. May be intended.
11. **iPad text says iPhone.** Confirmed (SettingsView.swift:164). The note on adding a language says "your iPhone".
12. **"Small marks" that aren't there.** Confirmed (HelpView.swift:72, SettingsView.swift:30, ReaderComponents.swift:78-98). Help and Settings speak of marks; the app colors the word instead, so the pause relies on color alone.
13. **An empty search result.** Confirmed in code and data. Two Dasam Granth lines have no Gurmukhi. Line 105805 (page 709) can be found in English ("the lord is one the victory is of the lord."): the row shows only the page, and the page doesn't show the line.
14. **Favorites slows down past 60 different pages.** Confirmed (DataService.swift:79, FavoritesView.swift:10). Each redraw reads every favorite's page on the main thread, and the cache empties itself partway.
15. **The set screen reads its timing files again and again.** Confirmed (BrowseViews.swift:14-21). The playlist is rebuilt several times per redraw, on the main thread. Small files, so likely not noticed.
16. **"This bani couldn't be read." never clears.** Confirmed (BaniReaderView.swift:276-281). If a read fails once and a length change then works, both show. Needs a damaged file.
17. **Going back to a page opened from search may jump to the line again.** Suspected (PageReaderView.swift:137-140). The scroll runs each time the page appears. Read on, open Favorites, come back.
18. **Home's Continue line may be out of date while a bani plays.** Suspected (LibraryView.swift:83). Nothing tells the row that the saved line changed until play or pause.
19. **"Go to" says nothing for a wrong number.** Confirmed (BrowseViews.swift:449-454). 1431 just closes the dialog. May be intended.
20. **Search doesn't say it stopped at 200.** Confirmed (SearchLogic.swift:40). Common words never reach the Dasam Granth.

**Known gap, not new:** the spec's button for the nearest length when none is recorded (spec 3.6) was left for later in the breaker pass, finding 5.

---

## Not determined

- iOS's exact growth curve for reading text; the "about 3x" is from Apple's published sizes, not measured.
- Which lines draw wrongly on Android. Needs a run over every line there.
- Whether VoiceOver offers Favorites and Share as actions on a line; the code adds only Play and Learn.
- Bugs 17 and 18: need the app running.
- Whether a reader under another screen keeps turning pages with the recitation.
- Search speed on a slow phone. The iPhone's figure is about a second to prepare and at most 156 ms a search (breaker pass).
- Behavior on iOS 17 and 18: never run, by the review notes.
