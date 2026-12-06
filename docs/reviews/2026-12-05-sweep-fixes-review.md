# Sweep fixes review (Dec 5, #714)

An independent review of the fixes the sweeps found, and of the sweep and audit test code (SweepTests, AuditRules, the Follow walk-through's local audio). The reviewer built the app, ran the 74 logic tests, and checked the app changes on three Simulators of its own (iPhone 17 on iOS 27.2, iPhone SE on 26.3, iPad Air 11 on 27.2) with screenshots and a port of the pixel check. It edited nothing.

**Result:** no must-fix in the app. 4 should-fix, all in the test code, each a way a real problem could pass. 5 nits. All fixed or answered below.

## Should fix

1. **The check-by-eye routing switched off the cut-off-text check for most of the sweep.** Any flag with one Gurmukhi or Devanagari letter in it, or with no element, went to a list instead of failing.
   Fixed: SweepReviewed.swift lists the exact flags a person has looked at (language, size, screen and label). Anything else fails. Building the list meant cropping and looking at all 75 flagged elements. That found two real cut-offs: the Family voices title in Punjabi (even at the default size) and Hindi (at the larger sizes). The cause was the system's top-bar title, which cuts off with "..." in the 125 points between the back, home, heart and gear buttons. Every screen now uses `screenTitle` (AppToolbar.swift), which shrinks a long title to fit, up to the largest standard size, as the system's title does. That also fixes long names in English, such as "Sri Guru Granth Sahib Ji". A first version showed fixed titles untranslated, because Swift picked the overload meant for names; `@_disfavoredOverload` fixed it. It was checked by screenshot in Punjabi, Hindi and English.
2. **`isUnderABar` could skip a panel's lower rows.** The page's player behind an open panel still counted as a bar.
   Fixed: only a bar that can be tapped counts. At the top, only text that reaches up under the bar is skipped; the 16-point margin, which skipped Downloads' first heading, now applies only above the player and the search field, where iOS fades the page out.
3. **The pixel check could pass a real failure.** It took the best contrast of any color in the frame, so a row's black title could pass its gray detail line.
   Fixed: it measures only text. For a button or row, it measures each text inside and takes the faintest. The scale comes from the screenshot itself, not the window. (How the text's color is found changed again after the second review; see below.)
4. **The local audio could point nowhere.** data/raw isn't in git, and a clone without it would fail after 30 seconds with no reason given.
   Fixed: if the recording isn't there, the test streams as before. The folder is removed when the test ends.

## Nits

- **NOW.md said "section headings" in Family voices.** Fixed: it's the note under the list, and the Downloads note is named too.
- **Settings' Translation choice at AX-XL on an iPhone SE:** words wrap with no room around them. Fixed: the 8 points of padding are back, with the 44-point minimum.
- **About:** the 44-point link rows widen the gaps around BaniDB and "Write to us". Answered: kept, since a bigger tap area matters more than the extra space.
- **testThemes didn't pin the text size or language.** Fixed: default size, English.
- **A lead on "Add a family voice" being flagged as cut off on iPhone:** the medium-height panel draws at about 96%. Answered: noted in SweepReviewed.swift as unproven. The text is whole at every size, and its English flags (iPhone, default and XXXL) are on the reviewed list. Three tries didn't find the cause: with the panel solid, with the plus as a Label and not, and with the pause marks off (that launch argument didn't take).

## Checked and fine (reviewer)

- Follow's word shows at the default size on all three devices, in three languages. At the larger sizes it falls back to the icon where there's no room.
- The Options panel's headings measure 6.9 to 7.7:1, and "Add a family voice" 9.9 to 14:1.
- Tap areas are 44 points.
- All the Punjabi and Hindi keys resolve, and there are no new strings.
- The WCAG reasoning holds.
- The local-audio layout matches the server's, and a device run streams.

## Second review (the fixes above, plus screenTitle and the Home search fix)

The same reviewer checked the answers above against the code, and two new changes: `screenTitle`, and the fix for a bug the ShirdiVani session found in its copy of Home. That bug: with search open, opening anything but a result and then tapping the house turned search back on, with the keyboard up. Here a new UI test, `testSearchClosesWhenLeavingHome`, failed before the fix and passes after. The fix: `ContentView.navigate` puts the keyboard away before every push. Home's rows became buttons through a `homeRow` helper, and help, heart and gear go through `navigate`.

1. **Must fix: the new pixel check misread glass.** The background spans two neighboring color groups, so "the two largest groups" were both background. Readable text measured 1.0 to 1.4:1.
   Fixed, in two steps.
   - The reviewer's suggestion (the text as the largest group at least 1.5:1 from the background) passed the narrow frames, but the next run still failed two things. Wide headings failed because the text was too small a share of the frame, and a gray line won. Buttons whose label is a single text failed because they have no text inside to measure.
   - Now the background is the largest group of colors. The text's contrast is what the most different 0.5% of the frame's pixels reach (at least 20 pixels). A button with no text inside is measured as itself.
   - Checked on the last run's real frames: the Options panel measures 4.9 to 14.4:1 on iPhone and iPad, in all four themes. The headings from before the fix measure 3.0 to 3.2:1 in the light themes, so a real failure still fails.
2. **Should fix: the capped title would fail the dynamic-type audit.** It did: all three audited screens, in four themes. Fixed with item 3.
3. **Should fix: VoiceOver had the title twice.** It confirmed two "Family voices" headings: the system's, still in place, and the drawn one.
   Fixed: the drawn title is hidden from VoiceOver. VoiceOver reads the system's title, which always has the whole name, and the back button still reads "AmritBani".
   - The audit then measured the system's title, which isn't drawn, as not growing with the text size, and in Hindi as cut off. Those flags are expected through one narrow rule, AuditRules.isSystemTitle: text in a top bar whose label is that bar's own title. It checks every top bar, since a panel has its own over the page's.
   - Tried first: iOS 18's `toolbar(removing: .title)`. It took the drawn title out of the bar too, leaving no title at all.
4. **Should fix: the English "Add a family voice" flag wasn't on the reviewed list.** True: the run failed on it. Added.

Nits, all fixed:
- `labelRow`'s comment had moved onto `homeRow`. It's back.
- The reviewed keys now include the device.
- The Home test skips, with a reason, when today's Hukamnama hasn't loaded. One door is tested; help, heart and gear take the same `navigate` path.
- The test plan's device-run line now says it came before the sixth test.

Also from that run: the Options panel's "cut off" flags that name no element change from run to run. They're rows the panel cuts off at its lower edge. They go to the looked-at list on that screen only.

## From ShirdiVani's review of its copy of these tests

ShirdiVani's own reviewer, reading our AuditRules, found a hole in `isUnderABar`. On iPad, Home's search field sits in the top bar. Counted as a bottom bar, it put almost the whole screen in the "fade above it" band, so contrast flags on iPad Home would have been skipped. The same review raised two traps in its copy:
- a fixed margin skipped a row fully drawn just above the search field;
- a tall text that touched any edge was never checked.

Fixed: only bars in the lower half of the screen count as bottom bars. An element is skipped only when most of its visible part lies under the top bar, or under a bottom bar and the 16 points above it. The contrast audits pass on iPhone and iPad with the stricter rule.

Its last point, a known-failure sample that stops failing once the app is fixed, doesn't apply here. The method was checked once, by hand, on saved screenshots of the old faint headings. The tests don't carry a fixed sample.

## From ShirdiVani's accessibility round

ShirdiVani's session listed eight things its round found, for us to check in our copy of the shell. Checked in our code:

1. **Onboarding's Skip** was small text in the system gray. Fixed: a 44-point tap area at 70% of the text color.
2. **About's name** was a fixed 24 points. Fixed: the icon, the name and the Gurmukhi name grow with the text size (`@ScaledMetric`).
3. **Downloads at the largest sizes** broke words mid-word: "Down-load", "Re-move", the reciter's name hyphenated and cut short, in English and Punjabi. Apple's audit didn't flag it, and our screenshots showed it. Fixed: from XXXL up, the buttons go under the words. XXXL broke too ("Rajinder-pal"), so the switch isn't only at the accessibility sizes.
4. **The player's times flagged for dynamic type.** Doesn't apply: ours sit inside the player, which caps its text size and is on the expected list.
5. **iPad losing the element on contrast flags in a full audit.** Doesn't apply to the sweep's contrast pass, which runs on its own. WalkThroughTests' audit runs in full on iPhone, where an unnamed flag fails the test, so nothing is hidden.
6. **The pixel check.** Our buttons with one text are measured as themselves already. Counting the 0.5% against non-background pixels isn't needed: wide headings and rows measure right with the background as the largest group. Answered, not changed.
7. **VoiceOver focus moving to the first result.** Doesn't apply: ours doesn't move focus.
8. **The share card's app name** was the accent at 70%. Fixed: the full accent. The audit can't see inside the card's image.

Looking at every largest-size screenshot after that, and adding Onboarding, Favorites and Hukamnama to the sweep, found nothing else broken. Favorites' Roman letters line is two lines at most on purpose, so it's marked as a preview like Home's. The sweep now also looks after one swipe up at AX-XL. It waits for the page to stop moving, and saves each flagged element's own picture at the moment of the audit. Crops of a screenshot taken before the audit showed the wrong spot after scrolling, since the audit can move the page. All 113 flagged elements in the last run (iPhone and iPad) were looked at in those pictures and are whole. One case is worth a word: the Hukamnama's Hindi line is drawn wider than its accessibility frame. iOS draws Devanagari in a fallback font, and the frame comes out narrower. The line itself shows whole and in place on screen.

## Review of fcc43f1 and eb4eed9

An independent review of the last two commits ran testSweep on a brand-new Simulator. It found 1 must-fix, 3 should-fix and 4 nits; all are fixed or answered.

1. **Must fix: the Hukamnama flags on the reviewed list were tied to Dec 6's Hukamnama.** Its Hindi lines are flagged every day, under each day's words. Fixed: a debug launch argument, `-ABHukamnama 2026-12-06:30905-30925`, shows that day's and never fetches. The sweep passes it on every launch, so the screen is the same every day.
2. **Should fix: a fresh Simulator raised 9 flags a used one doesn't.** Japji Sahib opens at its title with no saved place, and Learn's button reads "सीखें" instead of "सीखना जारी". Learn shows its download note with no model downloaded. I looked at each in the reviewer's run, and all are whole. Added for iPhone, and the test plan says what state changes the screens.
3. **Should fix: on Options, the swipe made the panel taller instead of scrolling.** Fixed: Options gets a second swipe.
4. **Should fix: the unnamed-flag rule on the readers was too broad.** Fixed: on Japji Sahib and Ang 618 it applies only to the scrolled look. The list's header comment is corrected.

Nits:
- **Onboarding's last page:** the 48-point spacer matched Skip only up to AX-XL. Fixed: the last page keeps Skip in place, hidden, switched off and hidden from VoiceOver, so the button above never moves.
- **The preview rule:** fixed. It names the two previews exactly.
- **Item 5 above:** reworded.
- **`-ABFavorites` saves favorites for good.** Answered: no test depends on it. The test plan notes it.
