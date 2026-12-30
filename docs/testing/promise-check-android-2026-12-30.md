# Promise check: Google Play's text against the Android app

**December 30, 2026.** Every claim in playstore/metadata (the App Store text with one word changed), checked against the build on main. "Test" names a walk-through or unit test; "seen" means looked at on the emulator.

| Claim | True on Android? |
|---|---|
| The line being recited lights up, word by word | Yes. Test aTappedLinePlaysAndLights, seen |
| Read Sri Guru Granth Sahib Ji over weeks, a little each day | Yes. The Sehaj Paath keeps its own place. Test aLineLookedUpLeavesTheSehajPaathsPlaceAlone |
| Hold up your phone to find the shabad being sung | Yes, on phones with 3 GB of memory or more. Test aKnownKirtanIsFound. By a real microphone: Nikhil's Pixel 8a |
| Japji Sahib in their grandmother's voice | Yes. Tests aFamilyVoiceIsTimedAndLights, theRecorderPausesAndItsRecordingIsSaved |
| Free, no ads, no sign-in | Yes. No ad or account code, no analytics |
| The whole app in English, Punjabi or Hindi, menus included | Yes. A unit test fails when any text lacks one of the three |
| The two books and over a hundred banis, all on the phone; reading works without the internet | Yes. 104 banis, 1,430 angs and 1,428 pages are inside the app |
| Browse by raag or ang, and by composition | Yes. Test everyScreenOpensFromHome, seen |
| Roman or Hindi letters, a translation, several translators, Punjabi word meanings | Yes. Seen in Options |
| Pause marks shown lightly | Yes. Seen |
| Text as big as you like; it follows the phone's text size | Yes. Seen at double size in English and Hindi |
| Four color themes, light and dark | Yes. Three light, one dark |
| Play a shabad, a bani, the whole morning Nitnem or a whole book | Yes. Tests aSetGoesOnToItsNextBani, aBookPlaysFromItsPage |
| Choose your reciter; most daily banis have several, the Granth has two | Yes. Counted in the data |
| Your tradition's length for four banis | Yes. Test theLengthChangesTheText |
| It plays on with the phone locked, beside other apps and in the car | Yes for locked and other apps (test theLockScreenPlays..., an 11 minute pause). In a car it plays over Bluetooth like any player; not tried in one |
| It remembers where you stopped, down to the line | Yes. Test playGoesOnFromTheSavedPlace |
| Slow it down or speed it up | Yes. 0.25x to 2x |
| Download any reciter or a whole book | Yes. DownloadsTest |
| Search by first letters, Roman letters or English | Yes. ReadingTest, and all three compared with the iPhone's rules |
| Learn a line at a time and see which words were right | Yes. Test aLineRecitedRightIsLearned |
| Save favorite lines, share them as pictures | Yes. Test aLineIsKeptInFavorites; the share picture was looked at in all three languages |
| Today's Hukamnama, every day | Yes. Seen, from BaniDB |
| Sources | The same recordings and text as the iPhone app |

The text fits Google's limits: name 25 of 30 characters, short description 75 of 80, full description 2,296 of 4,000. It names no Apple product.
