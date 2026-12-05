# Follow and the Find by listening row: review (Dec 5, #712, #711)

An independent review of commits a2d7710 (Follow off stops the highlight; the Home row) and 8c045cc (the Help wording). The reviewer built the app, ran the 74 Swift tests, and took screenshots on its own Simulators: Follow off on Japji Sahib and Ang 618, the Home row in three themes, Punjabi at the largest text size and Hindi on iPad. It read the rest of the code. It couldn't tap in the Simulator.

**Result:** 1 must-fix, 1 should-fix, 6 nits. Fixed in the follow-up commit: findings 1, 2, 3, 6 and 8. Findings 4, 5 and 7 are answered below.

**Checked and fine:** the line, word, margin bar, now-playing mark and VoiceOver's selected mark all follow Follow. Continue, "Playing: Ang N" and the lock screen draw no highlight. The String Catalog is valid, with no stale keys, and every key has Punjabi and Hindi. The Home row's whole width is the tap target and its icon is hidden from VoiceOver.

## Must fix

1. **In a set, turning Follow back on stayed on the old bani.** With Follow off, the set moving on by itself doesn't move the screen. Nothing reacted when Follow came back on.
   Fixed: the set's player moves to the bani being recited when Follow is turned on.

## Should fix

2. **On a book page, Follow on before the recording's first line did nothing.** Fixed: it uses the recording's first line then, as the existing page-turn code does.

## Nits

3. **Follow on just after playing from a page whose first line is dark turned back a page.** Fixed: while the recitation is starting a line early, Follow on doesn't turn back.
4. **With Follow off, Previous and Next show nothing on screen.** Answered: that's what Follow off now means (Nikhil, Dec 5). Turning Follow on shows the line.
5. **With Follow off, opening a playing bani scrolls to where the paath is, with nothing lit.** Answered, not changed: opening a bani shows where it's at, which is also the saved place.
6. **The Home row had no pressed highlight.** Fixed: it uses the list's own button style, so it presses like the rows around it. Its colors are unchanged.
7. **On a 6.3-inch iPhone with Continue showing, All banis starts under the search bar.** Answered: the cost Nikhil accepted for the row (a short scroll on smaller iPhones).
8. **The Punjabi "ਆਪਣੇ ਆਪ" and Hindi "अपने आप" in the Follow Help text can read as "automatically".** Fixed: "ਖ਼ੁਦ" and "ख़ुद", meaning "yourself".

## Not checked

Taps (the Follow toggle, the row opening the sheet, the search microphone), VoiceOver speech, and the parchment theme in the reviewer's run (checked here afterwards: the row in parchment and dusk).
