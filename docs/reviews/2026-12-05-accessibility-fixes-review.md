# Accessibility fixes review (Dec 5, #714)

An independent review of commit caab777, the fixes for what Apple's accessibility audit found when the UI tests first ran. The reviewer ran it on iOS 26.3 and 27.2 Simulators of its own: builds, screenshots, a pixel sampler, the audit in all four themes, and the 74 logic tests. It edited nothing.

**Result:** 2 must-fix, 2 should-fix, 4 nits. All fixed or answered in the follow-up commit. The audit now runs in all four themes, and the five UI tests pass.

## Must fix

1. **Filled buttons lost their disabled look.** The explicit label color overrode the system's gray, so "Record now" showed white on light gray before a name was typed (about 1.2:1), and Learn's Next line looked tappable while recording.
   Fixed: `ButtonLabel` (Theme/ButtonLabels.swift) applies the color only while the button is enabled. `filledLabel` for filled buttons, `borderedLabel` for outlined ones, and Next line switches between them.
2. **Outlined buttons still failed.** The accent on its own 18% tint measured about 3.9:1 in Sattva, Parchment and Lotus ("Not now" was flagged on a fresh Simulator).
   Fixed: outlined buttons take the primary text color (7.0:1 or more in every theme). check_theme_contrast.py checks that pair, and black or white on the accent.

## Should fix

3. **The audit only ran in the Simulator's saved theme.** Fixed: it runs every screen in Sattva, Parchment, Dusk and Lotus (`-selectedTheme`), 16 audits in all.
4. **The expected rules were too broad.** Fixed: the rule skipping anything that couldn't be tapped is gone. Contrast is now skipped only for page content outside the clear reading area, between the top bar and the player or search field, with 16 points for iOS's scroll-edge fade. Anything inside a bar's accessibility tree is always checked, so the player's own buttons and labels are measured. Text clipping is skipped only for Home's previews. Dynamic type is skipped only for the theme samples and names, the slider's end letters, the Gurbani lines and the capped player.

## Nits

5. **The accent on the highlight is under 4.5:1 in three themes.** Answered: nothing draws the accent on the highlight; the lit line's text uses the primary color and the lit word uses the bar color.
6. **Side effects of the deeper accent.** onAccentColor flipped to white in Parchment and Lotus (it passes, 5.3 to 5.6:1); its comment and ReaderComponents' "darker accent" comment are corrected. The AccentColor asset now matches Parchment's new accent.
7. **The player.** Answered: the bar is the same height at default and XXXL, shorter at the largest size; the size cap conflicts with nothing inside it. The speed's fixed size could overflow at 320 points wide (iPad Slide Over) at the largest size; left as it is, since the player stops growing at the first accessibility size.
8. **"Microphone" for the search button.** LibraryView's comments and docs/listen-spec.md now say the sound-wave button. docs/phone-tests/round-11.json is the record of that round's instructions and stays as written.

## Not checked

iOS 17 and 18 (no runtimes installed), VoiceOver by hand, and the Learn screen live.
