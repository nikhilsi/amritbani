# Phone test results

Each round's tests are in `round-N.json`; pages build to `~/Downloads/amritbani-phone-test-round-N.html`.

## Round 1, Nov 29: Japji Sahib on Nikhil's iPhone 15 Pro

All five passed: plays and lights, the locked phone, speed, Siri or a call, Continue.

Noticed:
1. The voice choice (the reciter's name under the player) was hard to tap with the controls around it.
2. Choosing another voice while it played did nothing; pausing first worked.

Done: the voice is now a button on its own line under the player ("Voice: ..."), and also a Voice section in the Aa menu (Nikhil's call: both, one in the moment and one with every option). Both use plain buttons. The likely cause of 2: the old picker was rebuilt ten times a second while playing (the time slider redraws the bar), and lost the choice; the new button is its own view that doesn't redraw with the clock. Round 2 checks it.
