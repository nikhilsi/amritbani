#!/usr/bin/env python3
"""
Check the contrast of AmritBani's theme colors (spec 3.2), using the WCAG 2.x formula.

Reads ios/AmritBani/AmritBani/Theme/AppTheme.swift and prints, for each theme:
  - primary text on the background, and secondary text on the background,
  - primary text on the highlight (the line being recited),
  - the margin bar against the highlight (a non-text mark: WCAG asks 3:1),
  - the word being recited: the background color on the bar color (#673).
Exits 1 when any text pair falls below 4.5:1, or the bar or a pause-mark color below 3:1. It also checks that the
Android app (theme/AppTheme.kt, and the window backgrounds in res/values/themes.xml) has the same colors.

Usage:
    python3 scripts/check_theme_contrast.py
"""

import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SWIFT = os.path.join(ROOT, "ios", "AmritBani", "AmritBani", "Theme", "AppTheme.swift")

ANDROID = os.path.join(ROOT, "android", "AmritBani", "app", "src", "main")


def android_differs(name, col):
    """What Android has that isn't the iPhone's color, for one theme."""
    kotlin = open(os.path.join(ANDROID, "java", "com", "omspark", "amritbani", "theme", "AppTheme.kt"), encoding="utf-8").read()
    body = re.search(r"val %s = AppTheme\((.*?)\n        \)" % name.capitalize(), kotlin, re.S).group(1)
    theirs = {k: tuple(float(x) for x in v) for k, *v in re.findall(r"(\w+) = Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f\)", body)}
    wrong = [k for k in col if theirs.get(k) != col[k]]
    window = "#" + "".join("%02X" % round(c * 255) for c in col["backgroundColor"])
    for folder in ("values", "values-v31"):
        xml = open(os.path.join(ANDROID, "res", folder, "themes.xml"), encoding="utf-8").read()
        style = re.search(r'name="Theme.AmritBani.%s".*?</style>' % name.capitalize(), xml, re.S).group(0)
        if set(re.findall(r"#[0-9A-F]{6}", style)) != {window}:
            wrong.append(folder + "/themes.xml")
    return wrong


def lum(rgb):
    def ch(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def mix(top, under, alpha):
    """A color drawn at this opacity over another."""
    return tuple(alpha * t + (1 - alpha) * u for t, u in zip(top, under))


def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def main():
    src = open(SWIFT, encoding="utf-8").read()
    themes = re.findall(r"static let (\w+) = AppTheme\((.*?)\n    \)", src, re.S)
    failed = False
    for name, body in themes:
        col = {k: tuple(float(x) for x in v) for k, *v in re.findall(
            r"(\w+): Color\(red: ([\d.]+), green: ([\d.]+), blue: ([\d.]+)\)", body)}
        for wrong in android_differs(name, col):
            print(f"{name}: Android has another {wrong}")
            failed = True
        checks = [
            ("primary on background", ratio(col["primaryTextColor"], col["backgroundColor"]), 4.5),
            ("secondary on background", ratio(col["secondaryTextColor"], col["backgroundColor"]), 4.5),
            # Text sits on cards too (Home's rows, Find by listening's results), and the accent colors text
            # and icons (Continue, Follow, the speed, the voice): Apple's accessibility audit found the accent
            # below 4.5:1 in Sattva, Parchment and Lotus on Dec 5 (#714).
            ("primary on card", ratio(col["primaryTextColor"], col["cardBackgroundColor"]), 4.5),
            ("secondary on card", ratio(col["secondaryTextColor"], col["cardBackgroundColor"]), 4.5),
            ("accent on background", ratio(col["accentColor"], col["backgroundColor"]), 4.5),
            ("accent on card", ratio(col["accentColor"], col["cardBackgroundColor"]), 4.5),
            # Filled buttons: black or white on the accent, whichever has more contrast (onAccentColor).
            ("on-accent on accent", max(ratio((0, 0, 0), col["accentColor"]), ratio((1, 1, 1), col["accentColor"])), 4.5),
            # Outlined buttons (.bordered) fill with the accent at about 18% (25% in Dusk) over the page or a
            # card, and their label is the primary text color (borderedLabel, #714 review).
            ("primary on outlined button", min(ratio(col["primaryTextColor"], mix(col["accentColor"], col[bg], 0.25)) for bg in ("backgroundColor", "cardBackgroundColor")), 4.5),
            ("primary on highlight", ratio(col["primaryTextColor"], col["highlightColor"]), 4.5),
            # Learn's Slipped words sit on the page and on a card.
            ("slipped on background", ratio(col["slippedColor"], col["backgroundColor"]), 4.5),
            ("slipped on card", ratio(col["slippedColor"], col["cardBackgroundColor"]), 4.5),
            ("bar on highlight", ratio(col["highlightBarColor"], col["highlightColor"]), 3.0),
            # Pause marks color Gurbani words, which are large text (20 points and up): 3:1. Light pauses use
            # the secondary text color, checked above.
            ("main pause on background", ratio(col["highlightBarColor"], col["backgroundColor"]), 3.0),
            # The word being recited (#673): the page's color on the bar's color, in the Gurmukhi and in the
            # smaller Roman and Hindi letters, so 4.5:1. Its fill against the line's highlight around it is
            # the bar on the highlight, checked above. On the lit line the Roman and Hindi letters and the
            # word meanings take the primary color (primary on highlight, above): the secondary color on the
            # highlight is under 4.5:1 in Parchment, Dusk and Lotus (word highlight review, finding 5).
            ("lit word", ratio(col["backgroundColor"], col["highlightBarColor"]), 4.5),
        ]
        line = ", ".join("%s %.1f:1%s" % (label, r, "" if r >= need else " (BELOW %.1f)" % need) for label, r, need in checks)
        print("%-9s %s" % (name, line))
        failed |= any(r < need for _, r, need in checks)
    if failed:
        print("CONTRAST CHECK FAILED")
        sys.exit(1)
    print("contrast check passed")


if __name__ == "__main__":
    main()
