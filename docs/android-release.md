# Releasing the Android app

Google Play only, from the OmSpark account: app 4976039849322246409, com.omspark.amritbani, https://play.google.com/store/apps/details?id=com.omspark.amritbani. Free, in all 178 countries. Managed publishing is off, so what Google approves goes live by itself. The Play Console's own ways are in the CenterEye card android-build.

## Releases

| Version | Sent | Live | What's in it |
|---|---|---|---|
| 1.2.0 (2) | December 31, 2026, 10:15 PM PT | in review | Recording a shabad (#804), My recordings beside Favorites, and the microphone let go at once when the app is left. Two small changes that waited on main: a long search says it stops at 200 lines, and every text names a tablet on a tablet |
| 1.1.0 (1), code as of commit a3c3091 | December 30, 2026, 1:07 PM PT | December 30, 2026, 1:37 PM PT | The first release, with everything iPhone 1.1 has |

1.2.0's bundle was built from commit 744ea38. How it was checked: [the review](reviews/2026-12-31-android-record-shabad-review.md), [the promise check](testing/promise-check-android-2026-12-31.md), 155 logic tests, every walk-through on Android 17 and 8, three tests on a Pixel 8a, sweeps in Hindi at text size 2.0, in English and in Punjabi on a tablet, and the shrunk release build used by hand. No new permission and no new form.

## Before

1. **The version.** versionCode and versionName in android/AmritBani/app/build.gradle.kts. Each upload needs a new versionCode. Write the commit the bundle is built from under Releases above.
2. **The words**, in playstore/metadata: description.txt (4,000 characters), release_notes.txt (500).
3. **The pictures**, all three sets, when a screen in them changed: `scripts/android-store-screens.sh <phone|tablet-10inch|tablet-7inch>`, the phone set on the ab-api37-pixel8a emulator, the tablets on ab-api37-tablet. It uses whichever one is running. Google takes eight of each. Look at every one.
4. **Every check** in docs/testing/test-plan.md under Android, a promise check, and an independent review. An update over the last version, with a family voice on it: the last version's debug build first (from its commit, in a git worktree with data/app linked in), then the new one over it. For 1.2.0 over 1.1.0 this was done on December 31, after it was sent: the recording was the same to the byte, was listed, played and lit. (A build made here can't go over the copy from Google Play, which Google signs with its own key. Ours only uploads.)
5. **The bundle.** data/app has to be there. `cd android/AmritBani && JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew bundleRelease lintRelease`, with keystore.properties in place (the upload key: CenterEye's pat-registry). It gives app/build/outputs/bundle/release/app-release.aab, about 67 MB. `/opt/homebrew/opt/openjdk@17/bin/keytool -printcert -jarfile app/build/outputs/bundle/release/app-release.aab`: the SHA256 line has to start with 20:8A:99:C8.
6. **The release build, used by hand.** `JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew assembleRelease`, then `~/Library/Android/sdk/platform-tools/adb -s emulator-5576 install -r app/build/outputs/apk/release/app-release.apk`, both in android/AmritBani. Go through what's new. It ignores the test switches, and shrinking can break what debug builds hide.

## Sending it

1. **Store listing:** Grow users, Store listings, the default one. Put in the text. For each picture set: take the old ones out, open the asset library, and upload one file at a time in order, waiting about ten seconds after each. Several at once get scrambled, and one sent too soon is skipped. Next, and then **Save on the review step**: until then it's only a draft.
2. **The release:** Test and release, Production, Create new release. The name, and the notes between the <en-US> tags.
3. **Nikhil uploads the bundle.** Claude's browser stops at 10 MB. Put it in ~/Downloads under a clear name and leave the page open, so all he does is drag it in.
4. Next. The warning about debug symbols can stay. "No longer supported" devices should be 0. Save.
5. **Publishing overview** has to list the release and every change to the listing. If one is missing, it wasn't saved. Then, with Nikhil's go, send them together.

What to change once it's live: the list in NOW.md.

## The forms

Filled in for 1.1.0. They hold until what the app does with sound, files or the internet changes.

| Form | Answer |
|---|---|
| Name | AmritBani - Gurbani Paath |
| Package | com.omspark.amritbani |
| Type, price | App, free, no ads |
| Category | Books & Reference |
| Privacy policy | https://amritbani.app/privacy |
| Contact | support@amritbani.app, https://amritbani.app |
| App access | Everything works without signing in |
| Content rating | Everyone, all ages. Scripture, nothing objectionable (Nikhil). Online content: yes, the recitations |
| Target audience | 18 and over, as GitaVani (it avoids the children's rules; anyone can still use it) |
| Data safety | Nothing collected, nothing shared. The microphone's sound is used on the phone only and never sent. The app asks for files (recordings, the speech model, today's Hukamnama), and sends nothing about the person. |
| Foreground service | Media playback: the paath plays on with the phone locked. Video, 28 seconds, unlisted: https://www.youtube.com/watch?v=kBE75fBdCWY |
| Government, financial, health, advertising ID | No |
| Trader status | Yes, as the account; no terms of service page |
| Countries | All 178 |
| Automatic protection | On, as ClearNews |
| AI label | The icon and the banner |

Permissions in the app: internet, network state, microphone, foreground service for media playback, wake lock. Google shows the foreground service form only after a release is saved. It also requires the Privacy policy link in the app's About screen.
