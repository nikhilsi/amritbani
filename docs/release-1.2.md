# iPhone 1.2: what's in it

Build 8, from commit da63519, submitted to Apple on December 31, 2026, at 6:45 PM PT. It goes live by itself when approved. iPhone and iPad first, Android after: Nikhil's go on December 31, 2026, for both platforms and everything the release needs. The store's "What's New" is written from this (appstore/metadata/whats_new_1.2.txt).

## For people using the app

- **Record a shabad, live kirtan included** ([#804's spec](record-shabad-spec.md)). Find by listening has a Record button on each shabad it shows, and while it's listening the recording starts with up to 30 seconds already heard. On any ang, touch and hold a line and choose Record this shabad, then record or choose a recording. Most lines and words light as they're sung, repeats included.
- **My recordings,** beside Favorites behind the heart, and on Home once there is one: play, Rename, Share, Remove. Family voices are there too, and no longer in Settings.
- **A call in the middle of a recording no longer loses what came before it.** In 1.1, Resume started a family voice over.
- **A recording that can't be saved is kept,** with Try again. 1.1 deleted it. New words: "This couldn't be saved. Try again."
- **A recording is kept if iOS closes the app in the middle of it,** and is in the list at the next launch.
- **Learn** no longer risks closing the app when EarPods go in between takes.

## Checks

- 108 logic tests, the data checks, contrast, 28 walk-throughs on iPhone and iPad, the sweeps, and five tests on a real iPhone 18 Pro Max with kirtan from the Mac's speakers ([test plan](testing/test-plan.md)). The sweeps ran on used and brand-new Simulators. The phone tests ran before the last small change to Resume; that one was tried with Pause and Resume on a Simulator and the Mac's microphone.
- The Release build was opened on a Simulator that evening, after it was sent: the welcome and Home are there, and the test switches do nothing.
- An update from 1.1 with a family voice: it's there, and its files are the same.
- Four reviews: [answers](reviews/2026-12-31-record-shabad-review.md). The [promise check](testing/promise-check-2026-12-31.md).
- Not checked by hand: real headphones in and out, a live kirtan in a hall, and recording with the phone locked. Nikhil's word: don't wait for those.
