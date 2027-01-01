# Native or React Native for AmritBani

**Date:** November 28, 2026  
**Status:** Decided (Nikhil, Nov 28): native "for now". Looked at again on December 28 for Android: native there too ([android-spec.md](../android-spec.md), section 2)  
**Question:** a friend suggested React Native, saying it has come a long way and now feels almost like native. Should AmritBani be built with React Native (with Expo) for both platforms, instead of SwiftUI now and Kotlin later?

## How it was researched

Two researchers worked independently, one on Claude Fable 5.2 and one on Claude Opus 5.5. They had the same brief, built on the spec's ten real needs, and neither saw the other's work or the author's lean. Both read current docs, release notes, library source code and open issues, plus GitaVani's code. The author then checked the weightiest claims at the source:

- npm: react-native 0.88.1, expo 58.1.0, expo-audio 58.0.12, expo-file-system 58.0.15, expo-speech-recognition 58.0.1. react-native-track-player 4.1.2 (Apache-2.0, last changed March 2026). @rntp/player 5.13.0 under its own license.
- The @rntp/player license text: free only for a private individual's personal, non-professional use, or for education. Other use needs a paid license.
- Expo's file-system docs: "the JavaScript DownloadTask instance is not restored if the app is terminated or relaunched", and Android ignores the background option.

## Result

Both researchers came to the same verdict on their own: **native, at about 85% confidence each.**

| Need | Fable 5.2 | Opus 5.5 |
|---|---|---|
| Background audio and lock screen | Native; RN workable but in flux | Native, narrowly; expo-audio close on iOS |
| Queue of up to 1,430 tracks | Native | Native |
| Speed with pitch kept | Tie on one player; native with a queue | Native |
| Highlight following the voice | Slight native edge | Native, modest |
| Multi-gigabyte background downloads | Native | Native |
| On-device speech for Learn | Native, clearly | Native |
| 185 MB of bundled text | Native | Native |
| Gurmukhi, accessibility | No proven winner | Tie |
| App Store, Play, F-Droid | Native | Native |
| Upkeep for one owner and an AI agent | Native | Native, clearly |

## Why native wins for this app

- **The hard parts stay native either way.** expo-audio's playlist loads every track up front and sets no pitch on queued items, which is the design the spec rejected. Background downloads don't survive the app being closed, and the Android side has no background option. No React Native library wraps Apple's SpeechAnalyzer for our locales. So React Native would still need Swift and Kotlin modules for the player, the downloads and Learn, plus a bridge.
- **What React Native would save is the UI,** and GitaVani already has that UI in Swift and Kotlin to copy.
- **Upkeep.** React Native ships a minor release about every two months and supports only the latest three. Expo shipped three SDKs in 2026, each with breaking changes. Native means one OS release a year per platform and no packages.
- **Distribution.** F-Droid takes React Native apps, but the build recipe gets harder. GitaVani already ships on F-Droid with a plain Gradle build.
- **Switching later is cheaper from native.** Native to React Native: the screens get rewritten, while the player, downloader and listener become modules. React Native to native: everything gets rewritten twice.

## Where the friend is right

React Native has improved a lot. expo-audio now handles lock-screen controls, skip intervals, interruptions and pitch-kept speed on a single player, all things that needed third-party libraries a couple of years ago. For a typical app without heavy audio, downloads and speech work, it would be a reasonable choice.

## What would change the answer

- Android has to ship at the same time as iPhone, and Learn is dropped or deferred.
- A web version becomes a goal.
- expo-audio gains a windowed playlist with pitch on every item, and it stays stable for two SDK releases.
- F-Droid is dropped from the plan.

The Android step (after the iPhone beta) is the natural point to look again, with the iPhone work intact either way.

## Open on both paths

- Whether Apple's recognizer supports pa-IN on the iPhone. On Nov 28, macOS 27.2.1 listed pa-IN in `SpeechTranscriber.supportedLocales` (Learn's trial step checks the phone).
- Whether Sant Lipi's rare marks render correctly (spec step 2's character test).
- Whether follow-scrolling over a few hundred variable-height rows behaves well (a trial in step 5).
