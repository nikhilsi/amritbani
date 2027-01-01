# Releasing the iPhone app

App Store Connect app 6840794868, "AmritBani - Gurbani Paath". Free, in every country but China mainland, released automatically on approval. The API key and its IDs are in ~/.secrets/apple, not here. asc.py talks to Apple with it: `python3 -I scripts/appstore/asc.py GET "/v1/..."`.

A `<folder>` is always a full path, outside the repo.

## Before

1. **The version.** MARKETING_VERSION and CURRENT_PROJECT_VERSION in the Xcode project (two places each), VERSION and BUILD in submit_version.py.
2. **The words**, in appstore/metadata: whats_new_<version>.txt, description.txt, review_notes.txt (say what's new, where it is, and every use of the microphone). testflight_what_to_test.txt is for a build that goes to testers: paste it in App Store Connect, TestFlight. No script sends it. Each at most 4,000 characters. docs/release-<version>.md holds the full list they're written from.
3. **Every text in three languages.** `xcodebuild -exportLocalizations -project AmritBani.xcodeproj -localizationPath <folder> -exportLanguage pa -exportLanguage hi` in ios/AmritBani. Look for trans-units without a target. It also changes AmritBani-InfoPlist.xcstrings, and the catalog when a key was missing: put back what you didn't mean to change.
4. **The pictures**, when a screen in them changed: `tools/store-screenshots/take.sh <Simulator> <folder>` on AB iPhone 17 (1206x2622, folder iphone-6.3) and AB iPad 13 (folder ipad-13). Its first lines say what it needs. For the iPad, build with INFOPLIST_KEY_CFBundleDisplayName=AmritBani, or the top bar says "(test)". Clear test leftovers first: launch once with `-ABFavorites ""`, and delete the app's Application Support/Voices folder, since take.sh opens the first recording by its number. If the microphone sign shows at the top of Find by listening, take that one again. Look at every picture. iphone-6.9 is kept from 1.0 and isn't used.
5. **The privacy page** on the website, if what the app keeps or hears has changed. It promises that changes show there first.
6. **Every check** in docs/testing/test-plan.md, a promise check, and an independent review. An update over the last version, with a family voice on it.
7. **The Release build, opened.** Every test uses the Debug build. Build with `-configuration Release -destination 'generic/platform=iOS Simulator'`, install it on AB iPhone 17, open it, and take it off again.

## Sending it

1. `scripts/appstore/upload.sh <folder>` archives the Release build and uploads it. Write the commit in docs/release-<version>.md. Apple then works on it for some minutes: wait until `GET /v1/builds?filter[app]=6840794868&filter[version]=<build>` says VALID.
2. `python3 -I scripts/appstore/submit_version.py` makes the version, puts in the words, attaches the build. The last version's pictures come along.
3. `python3 -I scripts/appstore/screenshots.py <file name> ...` replaces or adds pictures in both sizes, in the order of their names. Both sizes are full, with ten each. To add one, delete one in App Store Connect first: the script only replaces a picture of the same name.
4. Look at the page in App Store Connect.
5. `git diff <the uploaded commit> -- ios/AmritBani/AmritBani data/timings` has to show nothing that matters, and the tests have to have run on that code.
6. With Nikhil's go: `python3 -I scripts/appstore/submit_version.py --submit`.

**After a rejection:** not done yet, so go slowly. submit_version.py always opens a new review submission, and Apple may not take one while the rejected one is open. Use App Store Connect's own page.

1.1 was approved in about six hours. What to change once it's live: the list in NOW.md.
