# Search choices box review (Dec 5, #660)

An independent review of commit 56b57d5, which puts the search choices (First letters, Roman, English, the Find by listening microphone and the example line) in one rounded box in the search field's glass. The reviewer built the app and ran it on its own iOS 26.3 iPhone 17 and iPad Pro 11 simulators: all four themes, landscape, XXL and the largest accessibility text size, Reduce Transparency, Increase Contrast and the accessibility tree. It measured contrast and alignment from screenshots. It edited nothing.

**Result:** no must-fix. 3 should-fix and 4 nits. Fixed in the follow-up commit, except finding 4 (answered) and the part of finding 6 that was tried and didn't work.

**Passed:** the example line on the glass is 5.2 to 5.7:1 in every theme, the segments at least 5.2:1, the microphone 3.3 to 7.1:1. Reduce Transparency and Increase Contrast turn the glass opaque and readable. VoiceOver order: segments, "Find by listening", example, field, close. Closing search leaves nothing behind.

## Should fix

1. **An iPhone turned sideways with the keyboard up shows no results.** The keyboard, field and box fill the screen. This was so before the box, which made it about 16 points worse.
   Fixed: when the screen is short (compact vertical size class), the example line goes and the box's padding tightens. Not rechecked in landscape: the Simulator can't be turned from the command line here. The size class is iOS's standard signal for it.

2. **At the largest text size the example wraps to four lines and the microphone gets huge.** The box was about 300 points tall.
   Fixed: the example line and the microphone stop growing at the first accessibility size. Checked at the largest size: the Roman example takes two lines and the box leaves room for results.

3. **The results jump when the way to search changes.** At XXL text the Roman example wraps and the English one doesn't, so the box changed height.
   Fixed: all three examples take their place and only the chosen one shows (the others are hidden from VoiceOver). Checked at XXL: the box is the same height for First letters and Roman.

## Nits

4. **The box is 4 points wider than the field on each side.** Answered, not changed. On iOS 27.2 (the runtime Nikhil's phone is on) the box and the field both start 7.7 points from the edge, measured from pixels. On iOS 26.3 iOS insets its field to 12 points. The app can't read the field's inset, so the box follows iOS 27.

5. **On iPad the box is a full-width slab under the small search field at the top right.** Fixed: on iPad the box is at most 460 points wide and sits at the right, under the field. Checked on an iPad Pro 11 Simulator (iOS 27.2).

6. **Glass on a solid band reads as a plain card; the list is cut by a hard line above the box.** Tried iOS 26's `safeAreaBar` in place of the band, for its soft fade. Results then showed through the gap between the box and the field in every theme, the look the band was added to stop. The band stays. The hard line was there before the box too. In Sattva the box is white on white like the search field itself; its edge and shadow set it apart, as they do for the field.

7. **iOS 17 and 18: material over a flat color is only a fill.** Fixed: the card color with a hairline edge. Not run: no iOS 17 or 18 runtime on this Mac.

## Not checked

An iOS 17 or 18 runtime, VoiceOver speech, the open and close animation, other iPhone sizes, and landscape after the fix.
