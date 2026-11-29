# Navigation review (phone test rounds 4 and 5): November 29, 2026

**Reviewer:** an independent agent (Claude Opus) given the uncommitted change and read-only access to the repo. It built the app and ran the logic tests. It made a scratch copy of the project with logging and scripted navigation, and ran it on the iPhone 17 Pro Max and iPad Pro 11-inch simulators (iOS 26.3). It edited nothing.

**The change:** after round 4, Nikhil's calls H1 and O1 plus two GitaVani patterns:
- a house beside Back on every screen but Home;
- one gear on every screen, opening Settings, or on a reading screen the Options panel in place of the Aa menu;
- a heart beside the gear for Favorites, with the Favorites row gone from Home;
- search as the standard search bar on Home, in place of the Search screen.

It also covered `prepare_book_audio.py convert --jobs N`.

**Result:** 9 findings: 1 high on iPad, 2 medium, 1 low-medium and 5 low. All 9 are fixed the same day, finding 7 by Nikhil's call.

The reviewer confirmed:
- the house shows beside Back on every pushed screen and not on Home;
- going home keeps the paath playing and doesn't touch the Sehaj Paath place;
- the environment reaches pushed screens and sheets;
- the Options panel has everything the Aa menu had, with stable bindings, and doesn't redraw on each playback tick;
- the saved search choice carries over;
- nothing refers to the removed Search screen or Aa menu;
- the converter has no race between threads.

## Findings and answers

1. **On iPad the search choices never showed, so the search mode couldn't be changed (high on iPad).** *Fixed* together with round 5's T26. Nikhil found iOS's choices at the top easy to miss, far from the bar at the bottom, and they didn't show on the first tap. His call S1: AmritBani's own First letters, Roman and English sit just above the search bar and the keyboard from the first tap, with one example line for the chosen way. *Checked* on the simulators: on iPhone they sit right above the bar; on iPad, whose bar is at the top right, they sit just above the keyboard.
2. **Results turned into a spinner on every keystroke and every return to Home, losing the place in the list (medium).** *Fixed:* a search runs only when the way or the words change. Earlier results stay on screen while a new search runs. The spinner shows only before the first results. "No lines found" shows only for the words typed now.
3. **The house landed on search results, not Home (medium).** *Fixed:* the house also clears the search, and Back keeps it. The debug `-ABQuery` aid now runs once, not each time Home comes back.
4. **In a set's player, the Options panel closed when the set moved on to its next bani (low-medium).** *Fixed* the way step 9's finding 16 fixed the share sheet. The set's player holds the panel, outside the reader it swaps. The panel's contents have one id, so the next bani's options replace the last bani's without closing it. An open panel also follows the reader's lines, voice and length as they change. Round 6 checks it on the phone.
5. **The app text said "at the bottom" and "every screen", which isn't always true (low).** *Fixed:*
   - The bar is at the bottom on iPhone with iOS 26 or later and at the top elsewhere.
   - Favorites has no heart and Settings has no gear.
   - The choices sit above the bar and the keyboard.
6. **Voice and translator rows in the Options panel were accent-colored like buttons (low).** *Fixed:* plain text color, with a check on the one chosen.
7. **Home says AmritBani twice: the bar title over the header's English line (low).** *Fixed by Nikhil's call:* the English line under the Gurmukhi heading is gone; the bar title stays.
8. **`--jobs` with no number or 0 crashed (low).** *Fixed:* a clear message. The progress order and stopping on the first failure are as before, and are fine for a one-time job.
9. **The search index loaded on the first letter, not when search opened; the favorites count left Home (low).** *Fixed:* the index loads when the bar is tapped. The count isn't needed: the heart fills once there are favorites.

## Not checked by the reviewer

- iOS 17 and 18, which have no simulator runtime here.
- Real taps: everything was driven by debug launch arguments.
- Changing the voice from the panel while audio plays on a phone.
- The Dusk theme.

Round 6 covers what a phone can.

## Re-review of the fixes and the launch clean-up

The same reviewer re-checked the fixes and reviewed one new piece: a launch clean-up. Saved recordings are kept by their server path, so an update that moves a recording (like the 128 kbps re-encode) would leave the old file on the phone for good. Nikhil's rule: if it can hit production users, the app clears at launch.

It ran the clean-up end to end on the simulator. It planted listed and unlisted files and a symlink; after launch, only the unlisted regular files were gone. A file the build lists can't be removed: paths are compared with links resolved on both sides, so a mismatch can only keep a file. It also confirmed:
- the set's Options panel updates in place when the set moves on, and a voice chosen then is saved for the new bani;
- Back keeps the search results without searching again;
- the choices show on iPhone and iPad.

7 findings, all fixed or answered the same day:

1. **After the house, search could switch itself back on (medium).** It happened when a result was opened with the keyboard still up: iOS re-activated the field after Home appeared. *Fixed:* a result puts the keyboard away before it opens, so the house lands on a clean Home. Back now returns to the results without the keyboard. Round 6 checks it on the phone.
2. **A late download from an older build could mark a track as saved when it isn't (low-medium, older than this change).** Track numbers are reused across the move. *Fixed:* a landed download is checked on disk again next time, not taken as saved. Downloads the clean-up stops are dropped and stop counting as queued, as when stopped by hand.
3. **A data build that lost its book list would have deleted every downloaded book (low).** *Fixed:* the clean-up doesn't run when audio.json lists no tracks or no books (tested). validate_app_data.py now checks that every recording path is plain and unique and that the books are listed (1,788 paths pass).
4. **Going back to an older build deletes downloads only newer builds list (low).** *Accepted:* testers don't go back, and the files download again.
5. **Old results showed briefly for a new search (low).** *Fixed:* results clear when the field is emptied, and old results stay only while the words are being changed.
6. **On iPad with a keyboard of its own, the choices sat at the very bottom, far from the field at the top (low).** *Fixed:* on iPad they sit at the top, under the field. *Checked* on the iPad simulator. The app text says where they sit on each device.
7. **The deleting step had no test (low).** *Fixed:* the choice of files moved to `PlaybackLogic.unlistedFiles`. A test plants files in a temporary folder under /var (a link to /private/var, as on the phone): listed files, unlisted files, a name with a space, a symlink and a folder that isn't there. 53 tests pass.

On Nikhil's phone, before the round 6 build, the Audio folder held five old 64 kbps copies (about 139 MB) beside the listed files. They're checked after the build's first launch.

## Final pass, with Nikhil's home screen (option A)

After round 5 Nikhil found Home cluttered and chose option A. Home now has three plain groups:
- Continue and today's Hukamnama;
- the time-of-day sets, one line each;
- All banis and the two books.

The section headers, the bani lists under each set, and Browse and Go to went to each book's own screen. The reviewer confirmed:
- all seven re-review fixes;
- that nothing reachable before is now unreachable;
- that the rewritten Continue and Hukamnama block changed only indentation;
- that a first launch with no Continue or Hukamnama leaves no empty gap.

3 findings, all fixed the same day:

1. **At the largest text sizes the set rows squeezed their names and details (low).** *Fixed:* there the detail goes under the name. The Gurmukhi heading now follows the phone's text size, which it didn't before this change. *Checked* at the largest accessibility size on the simulator.
2. **VoiceOver read AmritBani twice at the top (low).** *Fixed:* VoiceOver skips the heading, since the bar's title says it.
3. **On a large iPhone turned sideways, the search choices would have moved to the top, away from the bar (low).** *Fixed:* where they sit depends on the device (iPad or iPhone), not the screen width.
