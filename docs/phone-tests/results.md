# Phone test results

Each round's tests are in `round-N.json`; pages build to `~/Downloads/amritbani-phone-test-round-N.html`.

## Round 1, Nov 29: Japji Sahib on Nikhil's iPhone 15 Pro

All five passed: plays and lights, the locked phone, speed, Siri or a call, Continue.

Noticed:
1. The voice choice (the reciter's name under the player) was hard to tap with the controls around it.
2. Choosing another voice while it played did nothing; pausing first worked.

Done: the voice is now a button on its own line under the player ("Voice: ..."), and also a Voice section in the Aa menu (Nikhil's call: both, one in the moment and one with every option). Both use plain buttons. The likely cause of 2: the old picker was rebuilt ten times a second while playing (the time slider redraws the bar), and lost the choice; the new button is its own view that doesn't redraw with the clock. Round 2 checks it.

## Round 2, Nov 29: voices and the Morning set

All five passed: changing the voice while playing from the player and from the Aa menu, changing the translator while playing, the Morning set moving on by itself, and with the phone locked.

Noticed: dragging the position slider while playing didn't move the audio. Same cause as round 1's voice menu: the slider's binding was rebuilt ten times a second during play and lost the drag. Done: the slider keeps a steady value of its own that follows the clock and moves the audio when you let go. Round 3 checks it.

## Round 3, Nov 29: the slider and the whole book

Passed: the slider moves the audio while playing, playing Ang 100 with the page turning to 101, switching to Prof Sethi, Continue in the book.

- **T15, the sound:** Master Darshan Singh Ji sounded thin or muddy at 64 kbps mono. Nikhil compared four samples of the same minute (the 256 kbps original, 64k mono, 128k stereo, 192k stereo) and chose 128 kbps stereo: no difference he could hear between 128 and 192, and his Dasam Granth originals are 128. Both books are re-encoded to new R2 keys. The new copies line up with the old to 0 ms, same length, so every timing stays.
- **D1, the Sehaj Paath place:** option 3, a separate Sehaj Paath place. Play all and Continue on a book's screen play the Sehaj Paath and keep its place apart; playing a shabad from search, favorites or a browsed ang, or tapping a line, leaves it alone. Picking up from the home screen's Continue at the same spot carries it on.

## Round 4, Nov 29: the rest of the library

All six passed: search by first letters, by Roman letters and English, favorites and sharing, today's Hukamnama, Dukh Bhanjani Sahib, and the Sehaj Paath place.

Noticed:
1. No clear way home: Back had to be tapped several times, and Home didn't look like home.
2. The gear (only on Home) and the Aa (only on reading screens, and holding more than fonts) were confusing.
3. GitaVani puts search in the standard bar at the bottom, and a heart beside the gear for Favorites; AmritBani broke both, and mixed Favorites into the home list.

Done (Nikhil's calls H1 and O1, plus both GitaVani patterns):
- A house at the top left of every screen but Home goes home in one tap. Home has the title AmritBani.
- One gear on every screen. On Home and the lists it opens Settings. On a bani, an ang, a Dasam Granth page or the Hukamnama it opens Options: the voice, the letters, the translation and translator, text size, the length where it varies, and All settings. The Aa is gone.
- A heart beside the gear on every screen opens Favorites, filled once there are some. The Favorites row left the home list.
- Search is the bar at the bottom of Home, with First letters, Roman and English above the results. The separate Search screen is gone.

## Round 5, Nov 29: getting around, and the sound

Passed: home in one tap, the heart, the gear's Options on a reading screen (voice, Hindi letters and text size while playing; Length on Rehras Sahib; All settings), the gear opening Settings elsewhere, and Master Darshan Singh Ji's 128 kbps sound with the lighting in step. After this, the old 64 kbps Sri Guru Granth Sahib Ji copies were deleted from R2 and the Mac.

- **T26, search at the bottom:** the First letters, Roman and English choices at the top of the screen were barely noticeable, far from the search bar at the bottom. They also didn't show when the search bar on Home was first tapped. Nikhil suggested putting them right over the search bar.

## Round 6, Nov 29: search choices, Back and the house, Options in a set

Passed: the search choices right above the bar (T28), Back keeping the search and the house clearing it (T29), and the Options panel staying open while a set moved on to its next bani (T30). T31, the new home screen, had no answer and carries into round 7.

The launch clean-up worked on the phone: after this build's first launch, the five old 64 kbps Sri Guru Granth Sahib Ji copies (about 139 MB) were gone from the app's Audio folder, and all 14 recordings it still lists were untouched (listed with devicectl before and after).

## Round 7, Nov 29: the home screen and the Dasam Granth

All three passed: the new home screen feels right (T31), a Dasam Granth page plays in Master Darshan Singh Ji's voice at 128 kbps, lights and turns (T32), and the Dasam Granth's Play all and Continue work (T33). After this, the Dasam Granth's old 64 kbps copies were deleted from R2 and the Mac.

## Round 8, Nov 29: downloads

Passed: downloading a voice (T34), listening with no internet, and the right message for an ang that isn't on the phone (T35), and removing a voice (T37).

- **T36, a whole book:** with Wi-Fi turned off at about 530 MB, the row never said Waiting for Wi-Fi, and Prof Sethi's book carried on to the end (all 1,430 files on the phone by 2:51 PM, listed with devicectl).
  - The likely cause: the app asks iOS to avoid costly networks, and with "Allow More Data on 5G" on (common on unlimited plans), iOS counts 5G as not costly, like Wi-Fi.
  - Nikhil's call: not worth fixing, an edge case. Only phones whose own setting allows more 5G data download over it; on a capped plan the download waits for Wi-Fi.
  - Stop wasn't confirmed on the phone. On the simulator it stopped every file after it, with the app in front and after a trip to the background (debug aid `-ABStopAfter`).

## Round 9, Nov 29: the last checks for steps 6, 8 and 9

All three passed: a length change while Rehras Sahib plays (Taksal moves to Bhai Jarnail Singh from about the same line; Buddha Dal pauses with No recording at this length and keeps the place), Continue after the app was fully closed (Ang 201, the same line), and today's Hukamnama with the phone offline. Steps 6 (#641), 8 (#643) and 9 (#644) close.
