# Breaker pass before TestFlight: November 29, 2026

**Breaker:** an independent agent (Claude Opus) told to find what breaks, not to confirm what works, on commit 0963137. It made its own simulators (iOS 27.2), built Debug and Release, ran the logic tests and the data validator, and edited nothing. It ran the app fresh, offline, with throttled and dead servers, hostile search input, planted files for the launch clean-up, and the largest text sizes.

**Result:** 13 findings: 1 blocker, 2 medium, 4 low-medium and 6 low. The blocker and most of the rest are fixed the same day. Nikhil decided 4 of them. A few are left for after TestFlight.

It confirmed:
- at launch, the app contacts only api.banidb.com;
- Release ignores the debug aids;
- Info.plist and the icon are right;
- a failed stream shows its message, and a set moves on past a missing file;
- search survives 27 hostile queries, up to 10,000 characters, with no crash and at most 156 ms;
- the launch clean-up removes only unlisted files inside Audio;
- all 1,787 timing files are in order and end inside their recording.

## Findings and answers

1. **Blocker: the privacy manifest didn't declare the disk-space API.** App Store Connect refuses uploads without it (ITMS-91053). *Fixed:* disk space with reasons E174.1 and 85F4.1, and file timestamps with C617.1 for the size check.
2. **Medium: playing a book downloads each part on any network and keeps it.** *Kept as is, Nikhil's call:* "all apps do this."
3. **Medium: one tap on Play from Ang 1 replaced a weeks-long Sehaj Paath place.** *Fixed with Nikhil's OK:* it asks first, "Start again from Ang 1?"
4. **Low-medium: Play on 85 pages turned back to the page before.** On those pages the first line is dark, so the start is a line early. *Fixed:* Follow waits until the recitation reaches the page.
5. **Low-medium: no nearest-length button; sets with no recording at a length showed nothing.** *Fixed:* a set says "No recording at this length", and the length note no longer shows at Buddha Dal. *Left for after TestFlight:* the nearest-length button from spec 3.6.
6. **Low-medium: a stalled stream said nothing.** *Fixed with Nikhil's OK:* after 15 seconds of waiting, the player says "Waiting for the internet."
7. **Low-medium: a length change on another screen left the old recording playing.** *Fixed:* single banis are handled centrally now, like sets, whether playing or paused.
8. **Low: accessibility at the largest text sizes.** *Fixed:* the welcome text scrolls, and the Play button grows with the text, up to 64 pt. The player bar's height at those sizes is left as is.
9. **Low: white text on the accent color failed contrast.** *Fixed:* each theme picks black or white text by contrast, and the welcome button uses dark text.
10. **Low: numbers over 999 showed a comma.** *Fixed* everywhere it showed.
11. **Low: tapping a line with no recording played the top of the page.** *Fixed with Nikhil's OK:* "This line has no recording."
12. **Low: app text that didn't match the build.**
    - Already fixed by the approved text: About's Learn sentence and the Help entries.
    - *Fixed:* the microphone and speech permission texts are gone, iPad says iPad, and the welcome screen says reading works without internet (Nikhil's OK).
    - *Left as P4:* the app language row (#657).
13. **Low: smaller gaps.** *Fixed:* VoiceOver skips the ❁ separator lines, a missing favorite no longer shows as an empty row, and the lock screen shows the app icon. *Left:* a hint about the Hukamnama on a first launch with no internet.

## Not tested by the breaker

- Real taps, swipes and the share sheet.
- The lock screen and Control Center UI, headphones, CarPlay, calls and Siri.
- iOS relaunching the app for background downloads.
- Landscape, VoiceOver in use, and iOS 17 and 18.
- An actual upload.

An independent review of these fixes ran next. The first TestFlight build is 1.0 (1).
