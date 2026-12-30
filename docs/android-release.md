# AmritBani on Google Play: release notes for ourselves

**Status:** December 30, 2026. Nothing here has been sent to Google. Every step in Play Console waits for Nikhil.  
**Task:** CenterEye #675. The order of the steps is in the CenterEye card android-build; GitaVani's release (its docs/play_store_prep.md) went the same way.

## What only Nikhil can do or decide

1. Done December 30, 2026: the picks in docs/android-spec.md section 2, and the words in section 8.
2. The upload key, made with a password Nikhil keeps. Google holds the key the app is signed with; ours only uploads.
3. The new app in the OmSpark account in Play Console, and every form below.
4. Done December 30, 2026: the privacy page, the store text, the banner and the pictures.
5. The go for the release itself.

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
| Content rating | Reference, nothing objectionable |
| Target audience | 18 and over, as GitaVani (it avoids the children's rules; anyone can still use it) |
| Data safety | Nothing collected, nothing shared. The microphone's sound is used on the phone only and never sent. The app asks for files (recordings, the speech model, today's Hukamnama), and sends nothing about the person. |
| Foreground service | Media playback: the paath plays on with the phone locked. It needs a short video: a bani plays, the app goes to the background, the player shows in the notification shade. |
| Government, financial, health | No |

Permissions in the app: internet, network state, microphone, foreground service for media playback, wake lock.

## Store text

Approved by Nikhil on December 30, 2026. It's in playstore/metadata, and every claim was checked (docs/testing/promise-check-android-2026-12-30.md).

## The privacy page

Done December 30, 2026, with Nikhil's OK: amritbani.app/privacy covers both apps (OmSpark LLC, iCloud and Google backup, the model's two sizes, the microphone). The home page now links the live iPhone app and says an Android version is coming. Once Android is live, it gets the Google Play link (his OK first).

## Pictures

Approved by Nikhil on December 30, 2026. The icon, the banner (design/playstore/feature-graphic.svg) and eight pictures each for the phone, a 7-inch and a 10-inch tablet are in playstore/. scripts/android-store-screens.sh takes them again.

## Building it

1. versionCode and versionName in android/AmritBani/app/build.gradle.kts.
2. data/app must be there (scripts/fetch_banidb.py, scripts/build_app_data.py).
3. All checks: docs/testing/test-plan.md, Android.
4. `cd android/AmritBani && ./gradlew bundleRelease` with keystore.properties in place gives app/build/outputs/bundle/release/app-release.aab, about 67 MB.
