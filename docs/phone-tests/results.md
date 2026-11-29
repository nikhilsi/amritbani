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
