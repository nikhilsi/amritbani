# AmritBani on Google Play: release notes for ourselves

**Status:** drafts, December 28, 2026. Nothing here has been sent to Google. Every step in Play Console waits for Nikhil.  
**Task:** CenterEye #675. The order of the steps is in the CenterEye card android-build; GitaVani's release (its docs/play_store_prep.md) went the same way.

## What only Nikhil can do or decide

1. The picks in docs/android-spec.md section 2, and the draft words in section 8 (android/AmritBani/strings-android.json).
2. The upload key: Claude makes it with a password Nikhil keeps. Google holds the key the app is signed with; ours only uploads.
3. The new app in the OmSpark account in Play Console, and every form below.
4. The privacy page's changes, the store text, the banner and the screenshots.
5. The go for the release itself.

## The forms

| Form | Answer |
|---|---|
| Name | AmritBani |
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

## Store text, drafts

**Short description** (80 characters at most):
Read and hear Gurbani. The line being recited lights up. Free, with no ads.

**Full description:** the App Store text (appstore/metadata/description.txt) with one change: "It also follows your iPhone's text size" becomes "It also follows your phone's text size".

**Release notes:** The first release for Android.

## The privacy page, what would change

It's one page for both apps. Drafts for Nikhil's OK:
1. "Your settings and favorites stay on your iPhone." becomes "...on your phone."
2. "If you use iCloud backup, they are in it too." becomes "On an iPhone with iCloud backup, they are in it too. On Android, Google's backup keeps your settings, favorites and places, not recordings."
3. "the app downloads one file of 128 MB" gets Android's size beside it.
4. "Your iPhone asks you first." becomes "Your phone asks you first."
5. "iOS asks before AmritBani saves a picture to your Photos." becomes "On an iPhone, iOS asks before...".

## Pictures

- Icon, 512 by 512: from design/icon/AppIcon-1024.png.
- Banner, 1024 by 500: new art, so it needs Nikhil's OK.
- Screenshots: phone and tablet, in the same order as the App Store's, taken by the sweep once the words are approved.

## Building it

1. versionCode and versionName in android/AmritBani/app/build.gradle.kts.
2. data/app must be there (scripts/fetch_banidb.py, scripts/build_app_data.py).
3. All checks: docs/testing/test-plan.md, Android.
4. `cd android/AmritBani && ./gradlew bundleRelease` with keystore.properties in place gives app/build/outputs/bundle/release/app-release.aab, about 67 MB.
