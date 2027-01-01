# AmritBani on Google Play: release notes for ourselves

**Status:** December 30, 2026. Live on Google Play: https://play.google.com/store/apps/details?id=com.omspark.amritbani. Version 1.1.0 (1) was sent for review at 1:07 PM PT and was public by 1:37 PM (app ID 4976039849322246409, OmSpark account).  
**Task:** CenterEye #675. The order of the steps is in the CenterEye card android-build; GitaVani's release (its docs/play_store_prep.md) went the same way.

## 1.2.0 (2), December 31, 2026

Recording a shabad (#804), and the microphone let go at once when the app is left. Checked: [the review](reviews/2026-12-31-android-record-shabad-review.md), [the promise check](testing/promise-check-android-2026-12-31.md), 155 logic tests, every walk-through on Android 17 and 8, three tests on a Pixel 8a, a look at the sweeps (Hindi at text size 2.0, English, a tablet in Punjabi), and the shrunk release build used by hand on the emulator. No new permission and no new form: recording still pauses when the app is left.

Sent to Google for review on December 31, 2026, at 10:15 PM PT: the release, the new line in the description and all the pictures, together. It goes live by itself when approved. Nikhil uploaded the bundle, since Claude's browser can't send more than 10 MB. The store listing counts only after Save on its review step: check that Publishing overview lists every change before sending.

## What only Nikhil can do or decide

1. Done December 30, 2026: the picks in docs/android-spec.md section 2, and the words in section 8.
2. Done December 30, 2026: the upload key, kept outside the repo. Google holds the key the app is signed with; ours only uploads. Its SHA-256 starts 20:8A:99:C8.
3. Done December 30, 2026: the app and the forms below, on his go. Google shows the foreground service form only after the release is saved.
4. Done December 30, 2026: the privacy page, the store text, the banner and the pictures.
5. Done December 30, 2026: he accepted the rating body's terms and uploaded the bundle, and the release was sent on his go.

## The forms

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

Permissions in the app: internet, network state, microphone, foreground service for media playback, wake lock.

## Store text

Approved by Nikhil on December 30, 2026. It's in playstore/metadata, and every claim was checked (docs/testing/promise-check-android-2026-12-30.md).

## The privacy page

Done December 30, 2026, with Nikhil's OK: amritbani.app/privacy covers both apps (OmSpark LLC, iCloud and Google backup, the model's two sizes, the microphone). The home page links both stores.

## Pictures

Approved by Nikhil on December 30, 2026. The icon, the banner (design/playstore/feature-graphic.svg) and eight pictures each for the phone, a 7-inch and a 10-inch tablet are in playstore/. scripts/android-store-screens.sh takes them again.

## Building it

1. versionCode and versionName in android/AmritBani/app/build.gradle.kts.
2. data/app must be there (scripts/fetch_banidb.py, scripts/build_app_data.py).
3. All checks: docs/testing/test-plan.md, Android.
4. `cd android/AmritBani && ./gradlew bundleRelease` with keystore.properties in place gives app/build/outputs/bundle/release/app-release.aab, about 67 MB.
