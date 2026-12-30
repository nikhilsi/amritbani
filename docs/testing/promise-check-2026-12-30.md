# Promise check, December 30, 2026 (iPhone 1.1, build 7)

Layer C in the [test plan](test-plan.md). What changed since 1.0 is in [release-1.1.md](../release-1.1.md).

## What's New (appstore/metadata/whats_new_1.1.txt)

| Line | Proof |
|---|---|
| Play starts from the ang you're on | testPlayStartsFromTheAngOnScreen, testBackOnAPagePlayStartsFromIt |
| When the Morning banis or a whole book end, Play starts them again | testPlayAfterASetEndsStartsItOver, testPlayAfterTheBookEndsStartsItOver |
| The Sehaj Paath keeps its place when you tap a line somewhere else | testATappedLineLeavesTheSehajPaathsPlace |
| Downloads tells you when a recording didn't download | testTheRowSaysWhatDidNotDownload |
| Searching in English finds words with an apostrophe | Logic tests (the curly apostrophe), c0a17cd |
| A shared picture shows the line in full, with Hindi letters if you use them | Looked at on Dec 28 (034e3b5, b815b0c) |
| Touch and hold works on today's Hukamnama | testHukamnamaLines |
| Long bani names are no longer cut off at the top | Looked at on AB iPhone SE on Dec 30: banis 67, 101 and 26 at the default size, XXXL and AX-XL |
| On iPad, Go to an ang opens with one tap | AXe's touches on the on-screen keyboard, iPad Simulator (Dec 30). The walk-through can't show it: the test tool moves the keyboard as it taps |

## App Store description, review notes, privacy page, Help and About

The description's features are the same as in 1.0, and each was checked on December 5. The promise check for the Android app on December 30 went through the same text line by line and found every claim true of the shared features. The review notes still name the current buttons. The privacy page was rewritten for both apps on December 30 and matches: three uses of the internet, nothing collected. Help and Settings say pause words are colored, which is what the app does.
