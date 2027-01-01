# Now

**Last updated:** December 31, 2026, 10:26 PM PT. Both versions were still in review then.

What's active, and what governs the next step. How to work in this repo is in [CLAUDE.md](CLAUDE.md). What shipped is in [CHANGELOG.md](CHANGELOG.md).

## In the stores, and on the way

| | Live | In review |
|---|---|---|
| iPhone and iPad | 1.1 (7), since December 30 | **1.2 (8)**, sent December 31 at 6:45 PM PT. [What's in it](docs/release-1.2.md) |
| Android | 1.1.0 (1), since December 30 | **1.2.0 (2)**, sent December 31 at 10:15 PM PT. [What's in it](docs/android-release.md) |

Both carry recording a shabad, live kirtan included (#804), and the bug fixes found on real phones that night. Both go live by themselves when approved.

The fixes matter to people on the live versions:
- **iPhone 1.1:** Resume after a phone call starts a family voice over, and what came before the call is lost. A recording that can't be saved on a full phone is deleted.
- **Android 1.1.0:** after leaving the app, the microphone can stay on until it's opened again.

## To do next

1. **See whether they're live.**
   - iPhone: `python3 -I scripts/appstore/asc.py GET "/v1/apps/6840794868/appStoreVersions?filter[versionString]=1.2"`. READY_FOR_DISTRIBUTION means live. WAITING_FOR_REVIEW and IN_REVIEW mean wait. Anything with REJECTED: read the message in App Store Connect, fix it, tell Nikhil.
   - Android: Play Console, Publishing overview, in the OmSpark account (its address is in the CenterEye card app-store-accounts). "Last published on" shows the new date.
2. **When one is live,** the list below.
3. **Then #803:** hearing all of Sri Guru Granth Sahib Ji in a family member's voice, from a short recording. It starts with a short listening test, not with code. The idea to try first: turn Master Darshan Singh Ji's own recitation into another voice, so the words, the pace and the line times carry over. Nothing has been tried yet.

## The day a version goes live

- [ ] CHANGELOG.md: an entry on top, with the date and time it went live.
- [ ] docs/release-1.2.md (its first paragraph) or docs/android-release.md (the Live column).
- [ ] docs/record-shabad-spec.md: its status line.
- [ ] This file: the table and the fixes above. The other docs name no live version, on purpose.
- [ ] The website's home page (nikhilsi/websites, amritbani/public/index.html): a Record a shabad section after Find by listening. Draft the words for Nikhil's OK first. Publish by hand, as that repo's README says. The privacy page is done.
- [ ] CenterEye cards: app-store-accounts, product-status, amritbani-behavior.
- [ ] A look at the store page itself: the words, the pictures, the version.

When both are live: close #804, delete ~/Downloads/AmritBani-1.2.0-for-Google-Play.aab, and ask Nikhil whether the test copies can come off his two phones.

## Settled, so it isn't asked again

- Nikhil said on December 31 not to wait for what nobody has tested yet: headphones in and out while recording, a live kirtan in a hall, an iPhone locked while it records. The whole list is in [the test plan](docs/testing/test-plan.md).
- A recording the app can hardly follow lights a few lines at the wrong time. It stays that way (December 30).
- On Android, leaving the app pauses a recording. Recording in the background would need another Google form with its own video (docs/android-spec.md, P6).
- No button for the nearest tradition length: the length picker is on the same screen (December 30).
- The translations come from BaniDB under named translators, as they are (December 6).
- Testers get one complete build at a time, with one short note and no date (December 1).
- A newer kirtan speech model is a little better in noise. Switching means a new 128 MB download for everyone, so it waits for a reason ([the trial](scripts/trials/2026-12-31-kirtan-lines/README.md)).
