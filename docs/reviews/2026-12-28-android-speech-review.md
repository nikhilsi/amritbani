# Review: Android speech features (Dec 28, 2026)

Read only. Line numbers are of the working tree on the evening of Dec 28 (LearnLesson.kt with its new debug line). Files are under android/AmritBani/app/src/main/java/com/omspark/amritbani.

How things were checked: the code paths by reading; the coroutine findings with two small programs run on coroutines 1.11.0 on the Mac; LiteRT 2.5.0 from its AAR's bytecode and the v2.5.0 source; Media3 1.11.1 and Android (16 and 8) from source. Nothing was run on a phone or an emulator, so no finding here was reproduced in the app itself.

## Must

### 1. A recording in progress is lost when Android closes the app or remakes its screen
speech/FamilyRecorder.kt 45 and 50; ui/reader/AddFamilyVoiceSheet.kt 187 to 188

Steps: record 40 minutes. A call comes, and the recording pauses. During the call Android closes the app to free memory, which it may, since no service of the app is running. The recording is gone, with no word about it. MediaRecorder writes an m4a's index only in stop() (MPEG4Writer::reset), so what's left in the cache can't be opened, and nothing looks for it at the next launch anyway.

The same loss without the app being closed: onDispose calls recorder.cancel(), which deletes the file. That runs whenever the screen goes away without Close: swiped away from Recents, or the activity remade for a change the manifest doesn't list (bold text, new wallpaper colors on Android 12 and later). Rotation, language, dark mode and text size are listed, so those are fine.

The iPhone also loses an m4a if iOS closes the app mid recording. It matters more here, since on Android leaving always pauses with nothing keeping the app alive.

Smallest fix: record as MediaRecorder.OutputFormat.AAC_ADTS (each piece stands alone, so a cut-off file still plays; AACWriter supports pause and resume) into filesDir/Voices, with the name and bani in a small file beside it. Finish turns it into the m4a. At launch, a leftover one is saved the same way as a pending recording. In onDispose, leave the file for that instead of deleting it. Only Delete deletes. A rescued recording shouldn't replace an older one without asking.

### 2. A finished recording is dropped when any step of saving fails
speech/FamilyRecorder.kt 45, 56, 104 to 108; ui/reader/AddFamilyVoiceSheet.kt 139 to 151; speech/FamilyVoices.kt 90 to 98

After any failure here the screen says "This couldn't start. Try again." with only Close, and the recording can't be reached again. The ways in:

- save() works out AudioFiles.duration(audio) before addPending. That opens a decoder. If it throws, nothing is saved. The iPhone moves the file first and uses 0 when the length can't be read.
- The recording sits in cacheDir. Android's own documentation says it deletes files there when space is needed elsewhere. The recorder keeps writing to the deleted file, stop() succeeds, and there's nothing to save.
- With the phone full, addPending moves the audio into Voices and then writing voices.json fails. The audio is there but in no list. The next try for the same name and bani gets the same number, and line 90 deletes it as a stray.
- finish() deletes the file whenever stop() throws. On newer Androids stop() also throws for a track it calls malformed after writing a file that plays (MPEG4Writer::reset goes on to write the index for ERROR_MALFORMED).
- On newer Androids a full phone ends the file and reports an error. The listener only calls pause(), so the screen offers Resume. Resume succeeds, the clock runs, and nothing more is recorded. Finish then saves the first part as if it were all of it, over the old recording if there was one. (Read in Android 16's MPEG4Writer and StagefrightRecorder.)

Smallest fix: record in filesDir/Voices, not the cache. In save(), use the recorder's elapsed time when the length can't be read. Keep the file and offer Try again when saving fails. In finish(), delete only when nothing was recorded (elapsed near 0). After a recorder error, offer only Finish.

For a chosen recording, keep today's order: a bad import must not replace a good old one, and the original is still there.

### 3. Closing while the model opens leaks about 400 MB each time
speech/KirtanListener.kt 65; speech/LearnLesson.kt 71 to 72

Steps: open Find by listening or Learn, and close it, or leave the app, within the first second or few (longest the first time, when the checksum is checked and the weights are arranged). withContext throws away its result when the job was cancelled meanwhile, so the opened model is never handed over and never closed. In LearnLesson the "if (closed)" line can't run, because close() cancels the scope too. LiteRT's JniHandle has no finalizer or cleaner, so the memory stays until the app is closed. Doing it twice can get the app killed on a small phone.

Checked: a copy of this pattern on coroutines 1.11.0 gives opened = true, handed over = false, closed = false. Adding NonCancellable doesn't help, since the dispatcher still changes.

Smallest fix: keep it inside the block and close it in finally:
  var model: KirtanModel? = null
  try { withContext(Dispatchers.Default) { model = app.model.open() } ... } finally { model?.close() }
FamilyTiming is fine: it opens and uses the model in one block.

### 4. Two models can be open at once, sharing one weights file
speech/KirtanModelStore.kt 70 to 77; ui/AppRoot.kt 94

Steps, either one: (a) a recording is waiting to be timed; open the app and tap Learn or Find by listening while timePending runs (minutes for a long recording). (b) Close Find by listening while the model opens and open it again at once.

Two copies take about 800 MB, enough for Android to close the app on a 3 GB phone. If the weights file isn't built yet, it's worse. The second open finds an unfinished file and starts it over with O_TRUNC (weight_cache.cc, LoadOrStartBuild and StartBuild) while the first has it mapped into memory. The first can crash the app, or both write into one file, which can then pass the header check and give wrong words until the model is removed.

Smallest fix: one shared model in KirtanModelStore with a count of its users, behind a Mutex: open() gives the one that's open, the last close() frees it. KirtanModel.words already takes one look at a time.

### 5. The microphone stays on for seconds after Stop, Close, leaving the app or a call
speech/KirtanListener.kt 61, 84 to 88, 98

stop() only cancels the job. The microphone is stopped in finally, which waits for the look under way, since a look can't be cancelled. A look took 2.2 to 3.6 seconds on the Pixel 8a, and will take longer on a cheaper phone. From 10 seconds on, about a third or more of the time is spent in a look, so this is common. The Stop button also seems to do nothing meanwhile. The iPhone turns the microphone off and shows the end at once.

Checked: with a 2.5 second look, finally ran 2.3 seconds after stop().

Smallest fix: keep the Microphone and SoundFocus as fields, and in stop() call microphone.stop() and focus.giveBack() before job.cancel(). If the phase is also set to FINISHED there, start() must check that the old job has completed, not only that it isn't active, or the old one's ending overwrites the new one's phase.

### 6. Allowing the microphone in Settings leaves Find by listening on a spinner
ui/library/FindByListeningSheet.kt 77 to 82, 112

Steps: open Find by listening and refuse the microphone. The sheet says to tap Open Settings and allow it. Do that and come back. checkAgain clears refused, the listener is still IDLE, and IDLE draws a spinner. Nothing starts it: started is already true and the effect is keyed on ready only. It spins until the sheet is closed. (An iPhone restarts the app when this permission changes, so it never meets this. Lesson and Add a family voice handle it.)

Smallest fix: key the effect on microphone.refused too, and start when ready, not refused and the phase is IDLE.

## Should

### 7. A lesson can start talking after the app is left, or during a call
speech/LearnLesson.kt 106 to 115, 242; ui/reader/Lesson.kt 146 to 151

Steps: tap Learn, then lock the phone or go to another app before the first line plays (a few seconds, or a minute when the voice's recording downloads first). interrupted() does nothing while PREPARING, so the lesson carries on and the voice recites the line aloud. The same goes for a call that comes in then. Android 17 may mute it for an app in the background; earlier ones don't. The iPhone checks that the app is in front before hear().

Also, when the recording finishes downloading with the app left, microphone.ask runs in the background. From Android 10 the question can be blocked from there, and the blocked question comes back as a No, so the learner returns to "AmritBani needs the microphone" without having been asked.

Smallest fix: in Lesson.kt wrap the ask in lifecycle.withResumed { }. In LearnLesson, call hear() at the end of arrive() only when the app is in front and the sound hasn't been lost since.

### 8. The model waits behind a whole book's downloads
speech/KirtanModelStore.kt 45 to 48; downloads/Downloads.kt 209 to 233

Steps: start a whole book in Downloads (1,430 files), then tap Download in Find by listening. downloadAll adds the model to the end of the list and only 6 files go at a time, so it shows "Downloading, 0%" for hours. The iPhone's model has its own download session.

Smallest fix: put the model at the front of the list.

### 9. A new model reads the old model's weights file
speech/KirtanModelStore.kt 73 to 76

The weights file is matched by the place of each piece in the model, not by what's in it (weight_cache.cc, BuildPackIdentifier). With another model file and an old kirtan-weights.bin, the pieces that match by place are the old model's, so it hears wrong words, and nothing says so. This matters now: any phone or emulator that ran an earlier trial file under this app has one, and every later model version would meet it.

Smallest fix: weights.delete() inside the "CHECKED != SHA256" branch.

### 10. A damaged voices.json loses every family voice
speech/FamilyVoices.kt 51 to 55, 90, 130 to 134

If the list can't be read, the app starts an empty one at 900001, and the next recording writes over the old list. Line 90 can then delete an old recording that has the same name, bani and number. Ways it can fail to read: the file is renamed without being flushed to disk, so a phone that dies at that moment can leave it empty; and Json here is the strict one, so a later version that drops a field can't read an older list.

Smallest fix: android.util.AtomicFile (it flushes before renaming), Json { ignoreUnknownKeys = true } as DataService has, and when the list can't be read, keep it under another name and number from after the highest number among the files in Voices.

### 11. Removing a recording on a full phone crashes the app
speech/FamilyVoices.kt 112 to 116; ui/settings/FamilyVoicesScreen.kt 76

remove() writes the list first. With no space that throws in a button's click, which nothing catches. Someone removing a recording to make room meets exactly this. The iPhone uses try?.

Smallest fix: catch the failed write in remove(), and still delete the files. A recording without its file is already left out of the list at launch.

## Nits

12. speech/LearnLesson.kt 150: if the player fails (IDLE, playWhenReady still true), this loop never ends and the lesson stays in PLAYING, with Hear again off. Stop on STATE_IDLE too.
13. speech/LearnLesson.kt 139: hear() doesn't take the sound back. After another app took it for good, Hear again plays over that app. Call focus.take() as startTake does.
14. speech/LearnLesson.kt 27 to 31: the comment says unplugged headphones end a take. They only pause the voice. The take goes on with the phone's own microphone.
15. speech/LearnLesson.kt 121 to 130: tapping Next line before the look ahead is done runs the same look twice.
16. speech/Microphone.kt 83: when read() fails (Android's audio service restarted), the listen goes on with the same frozen 30 seconds. End it instead.
17. ui/reader/AddFamilyVoiceSheet.kt 145: AudioFiles.duration opens a decoder on the main thread. The length is in the file's format; no decoder is needed.
18. speech/FamilyTiming.kt 28: while another recording is being timed, a new one's bar shows the other's progress, then starts again. Replacing a recording that's being timed waits for the old timing to end.
19. speech/KirtanModelStore.kt 78: any failure to open, a full phone included, deletes the 140 MB download. The iPhone does the same after a failed open.
20. speech/KirtanModel.kt 18 to 22: if making the buffers fails, the model just made isn't closed.
21. speech/AudioFiles.kt 29, 59, 201: a file that fails while opening leaves its extractor or decoder to the garbage collector.
22. Android 8 to 11: family voices aren't in the phone-to-phone copy, but the voice choices are. After a restore, a new family voice gets number 900001 again, which an old choice may point at. Harmless in practice.

## Looked at and found right

- Paath and recording: the paath is paused first, and one started from the lock screen or headphones is paused again. ExoPlayer (Media3 1.11.1) keeps its focus while paused, gets a passing loss, and doesn't start by itself when the sound comes back.
- Closing a lesson during a look: close() waits for the look, off the main thread, and a look after closing is refused.
- WhenLeft: runs on leaving, not on closing the sheet or a permission question.
- Rotation, dark mode, language and text size don't remake the screen.
- Replacing an old recording: the list is written before the old file is deleted, and a chosen file that can't be read never replaces anything.
- Timing closed halfway: the model is closed, the recording stays and is timed at the next launch.
- File reading: stereo, 8 and 48 kHz, Opus, a format that changes after decoding starts, a file without a length, video files with sound. Times come from counted samples of the saved m4a, so an imported file's timing and its playing agree. Each pause while recording adds about 30 ms, which isn't noticeable.
- Permission refused for good: straight to Open Settings.
- The checksum: checked once, again after a removal, and again when it changes.
- Send to Nikhil is left out on purpose (docs/android-spec.md P8).

## Answers (Dec 28, 2026)

- 1 and 2: fixed. A recording is made in its permanent folder as plain AAC, with who and which bani written down first. Finish makes the m4a. Anything left over (Android closed the app, a full phone, this screen gone) is saved at the next launch, beside an older recording rather than over it. Only Delete deletes. Tried for real on the emulator: the app was killed six seconds into a recording, and all six seconds were there on reopening. Tests: `theRecorderPausesAndItsRecordingIsSaved`, `aRecordingInProgressIsntLostToATap`.
- 3 and 4: fixed. One model, lent and counted (`KirtanModelStore.use`), closed when the last user is done or canceled.
- 5: fixed. The microphone is off when `stop()` returns.
- 6: fixed. 7: fixed, with the question held until the app is in front.
- 8: fixed. The model is handed over at once, beside a book's files.
- 9: fixed. 10 and 11: fixed. Test: `anUnreadableListIsKeptAside`.
- Nits 12, 13, 14, 15, 16, 17, 20, 21: fixed. 18: the bar no longer shows another recording's progress. 19: a model that won't open is tried once more without its weights file, and only a wrong checksum removes the download. 22: left, harmless.
- The iPhone: the same loss can happen there if iOS closes the app in the middle of a recording. It's much rarer, since iOS keeps recording with the phone locked. Nikhil, Dec 30: an edge case, left as it is.
