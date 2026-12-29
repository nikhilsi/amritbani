# Review of docs/android-spec.md, version 1 (commit a5632e2)

December 28, 2026. Independent and read only: nothing in the repo was changed, built or run.

**Read:** the spec, both inventories, the reuse map, release-1.1.md, the model trial, the iPhone code on main (the player, downloads, readers, model store, family voices, search and shell; the rest through the inventories), all 386 texts in the String Catalog, and GitaVani's player code. Android facts were checked in Google's docs, in Android's own source (the download service and job limits, Android 10 to 16) and in Media3 1.11.1's source.

**Step 1 landed while this was being written** (b71fe87). It already settles several points I had: the backup rules, the first language, plurals, the shared search keys, and bytes for the big lists. Those are left out or are nits about the spec's words.

**In short:** the shape is right, the picks are simple, and I found no iPhone feature missing outright. Two things won't work as written: downloads would vanish after a week, and the player would stop answering after a long pause.

## Must

### M1. Android deletes finished downloads after a week (7.1, 7.3, 6.1)

**Why.** Files that Android's download service puts in the app's own folder count as "non-visible". Google's page for DownloadManager.Request says: "All non-visible downloads that are not modified in the last 7 days will be deleted during idle runs." Android's source agrees, from Android 10 on: a cleanup job runs while the phone is charging and idle, and removes the record and its file. A family that downloads a 3 GB book on Sunday would find it gone the week after, with no message. The speech model would go the same way. Tests that take less than a week won't show it.

**Change 7.3 to:** "Each file downloads to a waiting folder (Audio/incoming). When it finishes, the receiver checks its size, renames it to its place in Audio, and then removes Android's record of it. Android deletes finished downloads it still has a record of after 7 days." Removing the record deletes only the old path, which is empty by then.

The same step fixes two smaller things. A half finished file never sits at the final path. And Android won't save a second copy as "4002-1.m4a" when the player's own download got there first.

For the model: check the SHA-256, move it to Models, then remove the record.

**Test to add to step 5:** download one voice, move the emulator's clock 8 days ahead, let the idle job run, and see that the files are still there.

### M2. The service can't own the playlist and the clock (4.1, 4.3)

**Why.** Media3 takes the service out of the foreground 10 minutes after a pause, and Android may then destroy it ("so it can be destroyed by the system", Google's background playback page). If a recording is loaded but never played, the service can go as soon as the app leaves the screen. The process and its `PlayerState` can live on. Someone who pauses, comes back 20 minutes later and taps Play would see their bani loaded, with a Play button that does nothing or crashes on a released player.

**Change 4.1 to:** "One `PlayerState`, held by the Application, owns the playlist, the index, the time, the clock and the rules. The Media3 service owns only ExoPlayer and the media session. When the service is gone, Play starts it again and loads the current recording at the saved time." The iPhone's `play()` already does the second half: with an empty player it makes new items at `time`.

**Add to 4.3:** "A Play tapped before the service is up waits for it."

**Test to add to step 4:** pause, stop the service, tap Play. It carries on from the same second.

## Should

### S1. Show Android's one download notification instead of hiding it (P4, 7.3, 9.2)

**Why.** The reason for hiding it isn't so. With the default setting (`VISIBILITY_VISIBLE`), Android puts all of an app's running downloads in one quiet notification and shows nothing when each file finishes. Hiding it costs more than it saves. Android's source gives a download with a notification a higher place in line and lets it run while the phone sleeps (Doze). A hidden one stops when an unplugged phone lies still for a while. It also needs an extra permission.

**Change:** P4 to "with Android's own single notification while they run". In 7.3, "no notification each" to "visible while running, titled with the voice or book". Drop "downloads without a notification" from 9.2, and from the manifest step 1 wrote.

**Add two rules to 7.3.** The receiver must be exported, since the download service is another app, and it checks that the ID is one of ours. Stop, and the notification's own Cancel, also send the "finished" message, so Stop empties the wanted list first, and a Cancel counts as Stop for that row.

### S2. Downloading a book on battery is slow, and the footer should say so (7.3, section 8)

**Why.** Google's Android 16 page says its job limits cover DownloadManager. Each file is one job. By the defaults in Android 16's source, an app that isn't on the screen gets about 20 minutes of downloading and 75 files an hour, and less if it's used rarely. There's no limit while the phone is charging or the app is open. Prof Sethi's 1,430 files would take most of a day on battery. Handing over 6 at a time is still right.

**Change:** add to section 8, the Downloads footer. iPhone: "They keep going when the iPhone is locked." Android draft: "Downloads wait for Wi-Fi. They keep going when the phone is locked, faster while it's charging."

**Add to step 5:** time the 1,430 file voice on the Pixel, locked, plugged in and not. Only if that's too slow, look at Android 14's user initiated transfer jobs, which have no such limit.

### S3. The model never downloads by itself (6.1)

**Why.** "It downloads once, on Wi-Fi, when first needed" reads as automatic. On the iPhone nothing starts until the person taps Download, in Find by listening, Learn, Add a family voice or Downloads (KirtanModelStore, "It never starts by itself" in IB E1). It's 130 to 170 MB.

**Change to:** "It downloads only when someone taps Download, on Wi-Fi, after the free space check." Add the free space check to 7.3 too: what's needed, less what's queued, leaving 300 MB.

### S4. Next and Previous need a wrapper around the player (4.6)

**Why.** ExoPlayer decides which buttons work from its own list. With only the current and next recordings in it, it would offer Next in a book, where one press skips up to an hour. It would offer no real Previous in a set.

**Add to 4.6:** "A wrapper, as GitaVani's `PreviousRule`, says which of the two are on: only in a set with a bani that way, never in a book, never while a lesson or recording is open. It sends them to `nextBani` and `previousBani`." Check on Android 8 and 17 that the two 15 second buttons still show in a set.

### S5. Leave calls to ExoPlayer (4.5)

**Why.** The iPhone code marks the player as paused when a call starts. Copied as is, a call longer than 10 minutes takes the service out of the foreground. From Android 17, sound started from the background without a proper foreground service is silenced with no error. ExoPlayer's own audio focus handling keeps the wish to play, so the service stays and the paath comes back.

**Add to 4.5:** "ExoPlayer handles audio focus. The iPhone's interruption code isn't ported. `isPlaying` on screen means playing and not held by a call."

### S6. "3 GB or more" would hide the features on most 3 GB phones (P3)

**Why.** Android reports the memory apps can reach, which on a phone sold as 3 GB is a little less than 3 GB.

**Change P3 to:** "phones that report at least 2.5 GB (a phone sold as 3 GB)". And say what else goes on a smaller phone: the three Help entries, the model's row in Downloads, the search box's sound wave button, and Learn from here.

### S7. Tell the reciter that leaving pauses the recording (P6, section 8)

**Why.** On the iPhone a recording goes on when the phone locks. Here it pauses. Someone who locks the phone and sets it down while Mataji recites would lose the rest without knowing. It's the one recording that can't be made again.

**Add to section 8,** under Start on the recording screen: "Keep AmritBani open while you record. Leaving it or locking the phone pauses the recording." Add to P6: "The recording, a lesson and the timing live outside the activity, so turning the phone doesn't end them."

### S8. Section 8 is missing three things

1. "Getting the lines ready. This takes about a minute, longer for a long bani." Not true here: the Pixel 8a needs about a minute and a half just to hear a 16 minute bani, and a cheaper phone will need several. Draft: "Getting the lines ready. This takes a few minutes, longer for a long bani."
2. The Downloads footer (S2) and the recording line (S7).
3. Punjabi and Hindi drafts for every row. The build's own test wants all three languages, and Nikhil approves them all. The words that fill the device's place also need them. The iPhone put the Latin word "iPhone" there; "phone" and "tablet" have to be ਫ਼ੋਨ and फ़ोन and so on, checked inside each sentence.

### S9. Four things come too late in the build order (section 10)

1. **The model.** The check on recited paath (6.5) and the work to shrink the file need only the Mac, not the app. Do them now, beside steps 2 to 5. If this copy times paath badly, step 6 is redone. Its final size is also in four approved texts.
2. **The character check screen** (5.4) isn't in any step. Make it the first thing in step 3, on Android 8 and 17, before the readers are built on `displayGurmukhi` and the joiners.
3. **`PlayerState`.** Home's Continue, the set and book rows, the readers and Options all read it. Create it in step 2 with a clock tests can set, so step 3 builds the screens on the real thing and step 4 only adds sound.
4. **The words.** Show Nikhil section 8 as soon as he's up, not in step 8. New words after step 7's screenshot sweep mean another sweep.

### S10. Google Play: privacy (9.4)

**Why.** Google asks every app for a privacy policy link in the Play Console and "a privacy policy link or text within the app itself". AmritBani's About has a Privacy paragraph but no link; GitaVani's has one. The website's page also says family voices are in the iCloud backup, which isn't so on Android.

**Change 9.4 to add:** "About gets a Privacy policy link, as GitaVani's. The page says iCloud only of the iPhone, and names today's Hukamnama, which the app asks BaniDB for."

### S11. Don't port KirtanSearch's lists line by line (6.4)

**Why.** Counted on the real file: 826,776 words and about 3 million entries in the letter triple lists. As ordinary Kotlin lists that's roughly 100 MB of small objects, built again for each listen, beside the model's 400 MB. As plain number arrays it's about 20 MB. The reuse map (section 4, Memory) says the same.

**Add to 6.4:** "The search keeps its keys and lists in plain number arrays. The scores and order must equal the fixtures'." Step 1's kirtan.bin is already the right start.

## Nits

1. **7.4, step 2.** Of DownloadProgress.swift, port only `bytes` and the tries. `running`, `asked` and `stops` fix races in iOS's task listing that a wanted list of our own doesn't have.
2. **7.3.** Keep the wanted list in `noBackupFilesDir`, or a restored phone starts with another phone's downloads. Put each file's size and path in it, so the receiver needn't read the catalog.
3. **P5.** By step 1's rules, family voices move phone to phone only from Android 12 on. Say so in P5. The words in section 8 are still true.
4. **P5.** Say that downloads and the model stay out of both kinds of copy too. Android backs up the app's outside folder unless told not to. Step 1 has it right.
5. **P7.** Add: "Until someone chooses, the app uses the phone's language, as on the iPhone." Step 1 does this.
6. **6.2.** The weights' cache file takes room on the phone too. Count it in the free space check, and delete it with Remove.
7. **6.3.** After a refusal, check the microphone again when the person comes back from Settings. On the iPhone the app restarts; on Android it doesn't.
8. **3.7.** Android may close the app in the background and later reopen it on the screen it was on. Show the spinner until the library is in, whatever the screen.
9. **Section 10.** Name the debug launch options in step 3 (the server address, a pinned Hukamnama, a sound file for the microphone). The tests in step 7 need them.
10. **Step 7.** Add the folding emulator from the reuse map (section 6).
11. **Step 8.** Play needs a 1024 by 500 banner. It's new art, so it needs Nikhil's OK.
12. **Section 9.2.** Add the foreground service permission itself. Step 1 has it.

## Checked, and fine as written

- Wi-Fi only as "unmetered" works the same from Android 8 to 17. A phone may count some 5G as unmetered, as the iPhone does.
- A cut off download can pick up where it stopped: audio.amritbani.app answered a request for part of a file with the tag Android needs.
- The "finished" message reaches a closed app on every version, since it's sent to the app by name.
- Reading an uncompressed file in place from the APK works, and app bundles keep it uncompressed.
- Choosing the language inside the app without AppCompat works, since the texts are the app's own.
- The 25 MB cloud limit is as P5 says: over it, nothing is backed up until it's under again.
- One foreground service type, with its video, is right. DownloadManager isn't on Google's list of things to declare.
- Media3 in one process with the screens calling the player directly works, on the main thread, once M2 is settled.
- LiteRT 2.5.0 runs from Android 7, has 32-bit phone files, and brings its own rules for shrinking the release build.
- Leaving the build without a GitHub check is sensible here.
