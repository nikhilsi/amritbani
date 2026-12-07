# 1.1: the next release

What the next App Store release carries, since 1.0 (build 6) went live on December 6, 2026. Nothing here is on the App Store or TestFlight yet. Each change is committed when it's made, tested and reviewed as usual; this list grows until Nikhil calls the release. The TestFlight note and the store's "What's New" are written from it.

## For people using the app

- **A bani's English name.** Bani 67 was "Raag Ramkali (Bhagat Bani)", but it also holds the Sadd and Rai Balvand and Satta's Var. It's now "Raag Ramkali (Sadd, Var and Bhagat Bani)", approved by Nikhil on Dec 6. Punjabi and Hindi show BaniDB's own name, so they don't change. Found by the library check (docs/testing/library-check-2026-12-06.md).
- **Long titles are no longer cut off.** Names like "Ramkali ki Var (Rai Balvand and Satta)" and "Sri Bhagauti Astotar (Sri Hazur Sahib)" ended in "..." in the top bar, even shrunk. A title that doesn't fit on one line now takes two smaller lines, which stay at the standard size so they fit even on a 375-point iPhone (SE, mini) at the largest text sizes (Dec 6, checked on an iPhone SE).

## Behind the scenes

- The library check (scripts/check_library.py) checks the hand-made library against BaniDB's text: each Dasam Granth opening on its start page and no other, and every line of each book group's banis in that book.
- The player's "Continue from" line has a test name (player.continue). It stays three lines at most: at the largest text size a long line ends in "...", on purpose, since the page above shows it in full and the player stays short (Dec 6).
- The sweep opens a bani with a long name (Ramkali ki Var), so the screenshot review covers long titles.

## Before release

- Set the version (MARKETING_VERSION) to 1.1 and the next build number.
- The full test pass (docs/testing/test-plan.md), the promise check, and Nikhil's OK on the TestFlight note and "What's New".
