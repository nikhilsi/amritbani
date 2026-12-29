# Review of the Android app: reading, player and downloads

December 28, 2026. Independent and read only, at commit 24e388f. Nothing was built, run or changed. Every finding was followed through the code. Where one rests on a library, the source of the version the app uses was read (Media3 1.11.1, Compose Foundation 1.13.1, Material 3 1.5.0, Navigation 2.10.2), or Android's own source or docs. Not covered: speech, the lesson, family voices, Find by listening.

Paths are under android/AmritBani/app/src/main/java/com/omspark/amritbani.

## Must

### M1. A reader loses its place on the way back from another screen
**Where:** ui/reader/BaniReaderScreen.kt:187, ui/reader/PageReaderScreen.kt:332

**Steps:** Open Sukhmani Sahib and scroll halfway, with nothing playing. Tap the heart, or the gear and All settings. Go back. The page is at the top. The same on an ang, and in both readers when Android closes the app in the background and brings the screen back.

**Why:** On the way back the lines are read again, so for the first frame the list holds only its two fixed rows (heading and note, or heading and page buttons). Compose moves a list whose saved row is past its end to the last row it has, and saves that (LazyListMeasure.kt:142, LazyListScrollPosition.updateFromMeasureResult). When the lines arrive, `openedAt` and `shownPage` say the page was already opened, so nothing scrolls back. With the paath playing and Follow on, it recovers. HukamnamaScreen.kt already avoids this, and its comment says why.

**Fix:** Do what HukamnamaScreen does: show the Spinner in place of the LazyColumn until `read` (bani) or `page` (ang) is in. The list state keeps its row until the list is first drawn with rows. Add a walk-through test: scroll, Favorites, Back, same line on screen.

### M2. The "Playing" strip sits under Android's navigation bar on 95 of the 104 banis
**Where:** ui/reader/BaniReaderScreen.kt:163 to 183, ui/reader/PlayerBar.kt:316

**Steps:** Play Japji Sahib. Open any bani with no recording from All banis. The strip "Playing: Japji Sahib, Pause" is drawn at the very bottom of the screen, behind the three Android buttons or the gesture line. With three buttons (48 dp, as tall as the strip) Pause can't be tapped. It's the only way to stop the paath from that screen.

**Why:** The strip pads only its sides. The bottom space comes from the player bar or the "No recording at this length" text under it, and a bani with no recording at all has neither. Scaffold puts the bottom bar at the very bottom with no space of its own. Only 9 banis have recordings.

**Fix:** In the bottom bar's Column, add a last branch for when there's nothing under the strip: `else Spacer(Modifier.windowInsetsBottomHeight(WindowInsets.navigationBars))`, in the card's color. That also keeps the text of those banis clear of the bar.

### M3. Play from headphones or an old notification crashes the app on older phones
**Where:** player/PlaybackService.kt, `onGetSession`

**Steps, Android 8 to 11:** Play, pause, and leave the phone. Android closes the app to free memory. Press Play on the headphones, or connect to a car that sends Play. Or, on Android 8 to 10, tap Play on the media notification, which stays behind after a pause of more than 10 minutes. Nothing plays, and some seconds later Android says AmritBani has stopped.

**Why:** Below Android 12, Media3 gives Android a "start as a foreground service" intent for the headphone button (MediaSessionLegacyStub.java, constructor), and the notification's Play is the same kind on every version (PlaybackPendingIntentBuilder.build). The service starts in a new process with an empty Playback. `play()` returns at once because `now` is null, the notification manager sees an empty playlist, and `startForeground` is never called. Android ends an app that does that. Media3 has a safe way out (`stopSelfSafely`), but only when `onGetSession` returns null.

**Fix:** `override fun onGetSession(controllerInfo) = session.takeIf { AmritBaniApp.of(this).playback.now != null }`. `connect()` is only called with something loaded, so normal play is unchanged. Going on from the last place would be nicer, and can come later.

**Test:** on the Android 8 emulator, pause, `adb shell am kill` with the app in the background, then `adb shell input keyevent 126`.

## Should

### S1. A few seconds without signal stops the paath for good
**Where:** player/Playback.kt:105 (the ExoPlayer builder), 504 (`streamFailed`)

**Steps:** Stream a long bani with the phone locked, on mobile data. Go through a dead spot longer than what's buffered (up to about 50 seconds). As soon as the buffer runs out the player gives up, and the paath stays stopped after the signal returns, until someone unlocks and taps Play. A Play tapped with no signal gives up after about 3 seconds.

**Why:** ExoPlayer raises the error once it has failed more than 3 times (DefaultLoadErrorHandlingPolicy, Loader.maybeThrowError). With no network the fourth failure comes about 3 seconds after the first, well before the buffer is empty. So the app's own "Waiting for the internet." note, which needs 15 seconds of waiting, can hardly ever show when the phone is offline. The iPhone's player waits, which is what that note was written for.

**Fix:** one line on the builder: `.setMediaSourceFactory(DefaultMediaSourceFactory(app).setLoadErrorHandlingPolicy(DefaultLoadErrorHandlingPolicy(15)))`. It then keeps trying for about a minute and carries on by itself. The test withoutTheInternetItSaysSoAndPlayTriesAgain then needs a longer wait.

### S2. Cancel on Android's download notification starts the downloads again
**Where:** downloads/Downloads.kt:264

**Steps:** Start a whole book on Wi-Fi. Pull down the notification and tap Cancel. Android removes the files under way, and six downloads start again at once. It never stops from there.

**Why:** Android's Cancel removes every active record of the app's and sends the "finished" message for each (DownloadReceiver and DownloadProvider.delete in Android's source). `check()` finds the IDs gone, takes it as "Android let it go", clears the ID and hands the files over again. The spec review (S1) asked for Cancel to count as Stop.

**Fix:** In `check()`, when a handed over ID is gone and its file isn't already in place, treat it as Stop: drop everything still wanted (`update(emptyList())`) and return. Keep the "already in place" check, for the app being closed between moving a file and saving the list.

### S3. A set's screen doesn't catch up after another screen
**Where:** ui/reader/SetPlayerScreen.kt:42 to 48

**Steps:** Play Morning with Follow on. While Japji Sahib plays, tap the heart. Japji ends and Jaap Sahib starts. Go back. The screen still shows Japji with "Playing: Jaap Sahib" over it, and Play there would start Japji again. It stays so until the next bani. Next pressed on the headphones meanwhile is missed the same way.

**Why:** The screen leaves the composition while another is open, so its watchers stop. On the way back `shown` is restored to the old bani, and `drop(1)` throws away the first value, which is the change. The iPhone's screen stays alive underneath and follows. PageReaderScreen handles this for books.

**Fix:** Keep the bani last seen playing in a `rememberSaveable`. When the effect starts and it differs from `playback.now?.baniId`, call `showPlaying()` if Follow is on.

### S4. Taps do nothing for 0.7 seconds after every screen opens
**Where:** ui/AppRoot.kt:64 (`settled`), 99 (NavHost)

**Steps:** Tap Morning, then quickly tap a bani, the heart or the Back arrow. Nothing happens. Tap again and it works.

**Why:** `settled()` waits for the screen to be RESUMED, which Navigation allows only when the transition is over (NavControllerImpl.kt:813), and the default fade is 700 ms (DefaultNavTransitions.android.kt). It was meant only to stop a double tap.

**Fix:** Give NavHost a short fade: `enterTransition = { fadeIn(tween(200)) }, exitTransition = { fadeOut(tween(200)) }`. The screens also feel quicker.

## Nits

1. **Lock screen title in a book** (player/Playback.kt:512, `movedOn`). When one recording ends and the next begins on the same page, the title falls back to the book's name until the next page. The queued item was made with the book's name, and `moveClock` refreshes the title only when the page changes. It happens at 50 of 55 joins in Master Darshan Singh Ji's Granth and 266 of 273 in the Dasam Granth. Fix: call `refreshMetadata()` at the end of `movedOn()` for a book.
2. **Swiping ahead after coming back** (ui/reader/PageReaderScreen.kt:243). With the paath playing and Follow on, after a visit to another screen, a swipe to the next ang flips straight back. On first opening, and on the iPhone, the page stays until the next line starts. `opening` is fixed for as long as the screen lives. Fix: let the "just came back" case count once, not at every page.
3. **Same screen, paused elsewhere.** If the paath moved on two angs while another screen was open and was then paused from the lock screen, the page comes back on the old ang. Play turns it to the right one. The iPhone's has already turned.
4. **"Downloading" with no network** (downloads/Downloads.kt:67). `onWiFi` starts true, and Android's callback says nothing when there's no network at all. Opened in airplane mode, a queued row says Downloading, not Waiting for Wi-Fi. Fix: start from `getNetworkCapabilities(activeNetwork)`.
5. **Three tries with no pause** (downloads/Downloads.kt:293). The iPhone waits 5 and then 30 seconds between tries. Here a wrong answer from the server is asked for again at once, so a short server hiccup can use up all three.
6. **Phone language changed while the app is open** (AmritBaniApp.kt:59). With no language chosen in the app, it stays in the old one until Android closes the app, since `locale` is handled in place and the texts are read once. The iPhone restarts the app. Fix: reload in `onConfigurationChanged` when `appLanguage` isn't set.
7. **The wanted list is written on the main thread** (downloads/Downloads.kt:375). For the 1,430 file book that's about 180 KB written twice for every file that lands, and the list is read again when Android wakes the app. On a slow phone the lit line may stutter while a book downloads. Fix: write it on a background thread, one write at a time.
8. **Screen reader, the position slider** (ui/reader/PlayerBar.kt:285). Its spoken value changes every second while the paath plays, and Compose sends a change event each time. With the slider in focus TalkBack may read the time over the paath without stopping. Check on a phone. Also, a swipe up or down moves by a share of the whole recording, 3 minutes in an hour. The iPhone moves 15 seconds.
9. **Screen reader, a line with nothing to play** (ui/reader/GurbaniLine.kt:115). Lines of the Hukamnama and of banis with no recording are still offered as "double tap to activate", which does nothing.
10. **Longest titles at the largest text** (ui/Common.kt, AppScreen's title). At 200 percent a name such as "Raag Ramkali (Sadd, Var and Bhagat Bani)" needs a third line at the smallest size and is cut. The page repeats it in full. The iPhone keeps these two lines at the standard size.

## Not proven, worth one test

**Android 17 and a long pause.** Android 17 refuses sound focus to an app with no visible screen and no foreground service. After a pause of more than 10 minutes the service is no longer in the foreground, and `play()` asks for focus a moment before Media3 brings it back. Google says apps on Media3's service aren't likely to be affected, and this app follows the same order as Media3's own. Test: on the Android 17 emulator run `adb shell cmd audio set-enable-hardening enable`, play, lock, pause for 11 minutes, then Play from the lock screen.

## Checked, and fine

- Places: rows, the 5 second save, pause, calls, headphones out, going to the background, a finished bani or set, the Sehaj Paath's own place, another voice or length. Same as the Swift.
- Two items in the player: moving on, a file that landed meanwhile, the clock never reading the other item, retry after an error. A failed load of the next bani is tried again by ExoPlayer on its own.
- Calls and other sounds: in Media3 1.11 the answer about focus comes later, on its own thread, and `followPlayer` handles a refusal. Play while another app holds the sound asks again.
- After an error or a pause the notification stays, and its Play goes through Playback's rules.
- Swiping the app away saves the place, and lets the controller and the service go.
- Old values in effects and gestures: what the long-lived ones read is state, not a copy. A new language can only be chosen with the readers closed.
- Downloads: moved out of Android's hands at once, so the 7 day clean-up can't take them. The receiver works with the app closed. Stop, Remove, and what's played ahead of a whole download don't fight.
- Line IDs are unique on all 2,858 pages, so list keys can't clash.
- Backup rules leave out recordings and the model. Family voices move only phone to phone.
- Shrinking: the rules cover the saved classes and the typed routes. Not run here: walk through the release build once.
- Follow cut off on 360 dp phones was found here too, and commit 24e388f fixes it.

## Answers (Dec 28, 2026)

- M1: fixed. Two causes, not one: the list was drawn before its lines were read, and the page was measured before the player bar under it. The reader's screen is now made anew once both are read. Test: `aPageStaysWhereItWasBehindAnotherScreen`, to the pixel, at the end of an ang.
- M2: fixed. The strip keeps clear of Android's buttons when no player sits under it.
- M3: fixed as suggested. Not tried on an Android 8 emulator with a leftover notification yet.
- S1: fixed as suggested. Without the internet it says it's waiting after 15 seconds and gives up after about a minute. Test: `withoutTheInternetItSaysSoAndPlayTriesAgain`.
- S2: fixed. Cancel in Android's notification stops every waiting download. Test: `cancelInTheNotificationIsStop`.
- S3: fixed. Test: `aSetsScreenCatchesUpAfterAnotherScreen`.
- S4: fixed, 200 ms.
- Nits 1, 2, 3, 4, 6, 7, 8, 9 and 10: fixed. Nit 5 left: Android's download service already waits and retries by itself after a server error.
- The Android 17 test after a long pause: done, with the stricter rule turned on. After 11 minutes paused and locked, Play through the media session went on from the same second. Android muted it for 23 milliseconds, until the service was back.
- M3 tried on Android 8: the app closed in the background, then Play on headphones. No crash.
