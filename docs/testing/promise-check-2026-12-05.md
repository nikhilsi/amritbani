# Promise check, December 5, 2026 (before build 6)

Every claim made about the app, checked against what's built in the repo today (commit 8c4c687 and later). Layer C in the [test plan](test-plan.md): run before every build goes to testers or the store.

**Sources checked:** Nikhil's texts with the friend (Nov 28 to Dec 5), the App Store description and review notes (appstore/metadata), the TestFlight notes, the website's privacy page (amritbani.app/privacy), and the app's Help and About screens.

## To the friend (texts)

| Promise | Built? | Evidence |
|---|---|---|
| Each word lights up as it's recited | Yes | Phone rounds 10 and 11; UI test Follow (the lit line carries the word) |
| Hold the phone near kirtan and it finds the shabad | Yes | UI test Find by listening (Ang 201 from a known recording); phone round 11 with a real kirtan |
| Record your mother; her voice plays; kids can learn from it | Yes | Phone round 11 (T50 to T52, T58) |
| Learn: hear a line, say it, see which words were right | Yes | Phone round 11 (T53 to T57) |
| Follow off turns off both the scrolling and the highlight | Yes | UI test Follow, on the Simulator and the iPhone |
| A sound-wave type icon for Find by listening | Yes | The Home row and the search box's button both use the sound wave (#713) |
| Accessibility, text size following iOS | Yes | Checked at the largest size; this round's fixes for the player and the theme choices at large sizes |
| Keeps playing like Spotify, CarPlay | Yes | Background audio; the friend: "Car play works great" |
| A new build with the fixes | Build 5 sent Dec 5; build 6 carries this round | NOW.md |

Still open with the friend: the translation his mother flagged (#676), waiting on a screenshot.

## App Store description

Every line checked against the app: the books and banis in the app and offline; browsing by raag, ang and composition; Roman or Hindi letters, translators in three languages and Punjabi word meanings; pause marks; text size following the iPhone; four themes; Play at every level; several reciters; tradition lengths for Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti; background play; places by line; speed; downloads of a reciter or a whole book; Find by listening; family voices for anyone, with Learn in them; Learn; favorites and the picture card; the Hukamnama; the whole app in English, Punjabi or Hindi; free, no ads, no sign-in. All true.

## Review notes for Apple

True. They name "Find by listening on the home screen" and Learn's microphone, both current.

## Website privacy page

**Was out of date:** "AmritBani listens only when you tap the microphone or Record." Find by listening has a sound-wave button since #713. Fixed the same day: it now says "AmritBani listens only when you ask it to", which stays true as buttons change (Nikhil's wording call; live on amritbani.app).

The rest is true: family voices stay on the phone and in iCloud backup, the one 128 MB download, nothing heard leaves the phone.

## The app's Help and About

Help's Following along and Find by listening entries match the app (Dec 5 wording). About's privacy paragraph names all three internet uses since #715.

## TestFlight notes

Build 4's note said "Tap the search bar, then the microphone." It went out with build 4 and stays as sent. Build 6's note (approved Dec 5) is in appstore/metadata/testflight_what_to_test.txt.
