# 1.1: the next release

What the next App Store release carries, since 1.0 (build 6) went live on December 6, 2026. Version 1.1 is build 7. Nikhil called the release on December 30, 2026, so the list is closed. The store's "What's New" is written from it.

## For people using the app

- **A bani's English name.** Bani 67 was "Raag Ramkali (Bhagat Bani)", but it also holds the Sadd and Rai Balvand and Satta's Var. It's now "Raag Ramkali (Sadd, Var and Bhagat Bani)", approved by Nikhil on Dec 6. Punjabi and Hindi show BaniDB's own name, so they don't change. Found by the library check (docs/testing/library-check-2026-12-06.md).
- **Long titles are no longer cut off.** Names like "Ramkali ki Var (Rai Balvand and Satta)" and "Sri Bhagauti Astotar (Sri Hazur Sahib)" ended in "..." in the top bar, even shrunk. A title that doesn't fit on one line now takes two smaller lines, which stay at the standard size so they fit even on a 375-point iPhone (SE, mini) at the largest text sizes (Dec 6, checked on an iPhone SE).

**Found by reading the code for the Android version, fixed December 28** (the lists: docs/android/2026-12-28-iphone-inventory-a.md and -b.md; the review: docs/reviews/2026-12-28-iphone-fixes-review.md):

- **Downloads.** The line moves while files are still arriving; it used to stand still until whole recordings finished. A recording that comes back wrong is tried up to three times, and then the row says how many didn't download (words approved by Nikhil, Dec 28); it used to be dropped without a word. A voice no longer ends one recording short, Stop catches everything, and Remove isn't undone by the bani still playing. Choosing another voice while paused downloads nothing until you tap Play.
- **On any ang, Play starts from there,** as Help says. Paused on Ang 1 and turned to Ang 500, it used to go back to Ang 1.
- **A finished set or book starts over.** Once the Morning set has played to its end, Play starts it again from Japji Sahib; it used to repeat Anand Sahib. A whole book does the same (Nikhil, Dec 28). A line tapped after the end still plays there.
- **The Sehaj Paath keeps its place** when you tap a line to look something up. If the line was in the recording already playing, the place used to move to it.
- **Follow works again after Play** on a line opened from search or Favorites. Coming back to that page no longer jumps to the line again.
- **"Continue from" always shows** when Play starts partway in. After a change to a shorter tradition length it could be missing.
- **Hukamnama.** Touch and hold works on its lines, for Favorites and Share. It says today's "hasn't been posted" only after asking, asks again as soon as the day changes in Amritsar, and tries again when the internet comes back. Home shows no Roman letters under it in Punjabi, and Hindi letters in Hindi.
- **Learn.** "Waiting for Wi-Fi" shows only without Wi-Fi. Slipped words are in a color that can be read, apart from the one for Right. "Learn from here" isn't offered after the last line a lesson has; it used to open the first line.
- **Family voices.** A voice playing while its timing finishes lights up on its own. A timing cut off by closing the app is always tried again at the next launch. Closing the sheet while a chosen file is being brought in saves nothing. The paath can't start under a recording. Next or Previous on headphones can't close a recording or a lesson made inside a set; the recording used to be lost.
- **The share card** shows Hindi letters when they're turned on, and so does the text sent with it (Nikhil, Dec 28). In Punjabi and Hindi the card also cut some Gurbani lines short with "..."; it shows the whole line now.
- **Go to an ang or page.** Open stays gray until the number is one the book has (Nikhil, Dec 28); a wrong one used to close the box without a word. Digits typed on a Punjabi or Hindi keyboard count too.
- **iPad: Go to an ang opens with one tap.** The number pad popped up over the box, and the first tap on Open only closed it. The full keyboard shows now (Dec 30; 1.0 has it too).
- **iPad: every text says iPad,** not phone: the welcome pages, Home's Find by listening row, Help and About (Dec 30).
- **Search in English** reads the curly apostrophe iPhone keyboards type. "Lord's" used to be split in two and find far too much, and 562 lines couldn't be found by a word with an apostrophe.
- **A set's Continue** goes on from where the slider was moved while paused; it used to start from the older saved place.
- **Search says when it stops.** A search shows 200 lines at most. The end of a full list now says so: "Showing the first 200 lines. Type more to see fewer." (Dec 30; words drafted by Claude, on Nikhil's go to finish 1.1.) The Android app has it on main, for its next version.
- **Pause marks.** Help and Settings say the words are colored, which is what the app does; they spoke of small marks (words approved by Nikhil, Dec 28).
- **Small ones.** The Continue row on Home keeps up while a bani plays. Opening a bani during a line that isn't lit lands on that line. Two search results that opened an empty spot are gone. The iPad's texts say iPad. Shared text shows Punjabi translations correctly. Find by listening doesn't say "No shabad stood out" before it has looked.

## Behind the scenes

- The library check (scripts/check_library.py) checks the hand-made library against BaniDB's text: each Dasam Granth opening on its start page and no other, and every line of each book group's banis in that book.
- The player's "Continue from" line has a test name (player.continue). It stays three lines at most: at the largest text size a long line ends in "...", on purpose, since the page above shows it in full and the player stays short (Dec 6).
- The sweep opens a bani with a long name (Ramkali ki Var), so the screenshot review covers long titles.

## The release

- Done December 30: the version, the logic tests, data checks and contrast, all 23 walk-throughs on iPhone and iPad, long titles on the smallest iPhone, the [promise check](testing/promise-check-2026-12-30.md) and the [independent review](reviews/2026-12-30-iphone-1.1-review.md).
- Skipped on Nikhil's word: his own test on his iPhone.
- Done too: the sweeps on iPhone and iPad, on used and brand-new Simulators, with a look at about 400 pictures, and all 23 walk-throughs again on the final build. Uploaded December 30 at 2:51 PM PT, submitted at 3:06 PM PT.
