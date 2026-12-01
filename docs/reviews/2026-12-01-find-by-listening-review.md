# Find by listening review (Dec 1, #689)

An independent review of Find by listening (commits 7e8d771, ee54a3d, 770479b). The reviewer read the code cold and ran the Swift tests (64 pass, and the model's words match Python on all three clips). They also built the search in a release build and timed it: the index builds in 0.37 s, each search takes 13 ms or less, and memory peaks at 138 MB. They measured the shipped model's memory and speed on the Mac with each choice of chips, and checked how the model's padded output is read. The audio session, background, download and screen findings come from reading the code. Each finding and what was done about it:

## Must fix

1. **Closing the sheet could switch the audio off under playing paath.** Stopping always turned the shared audio session off, even when Find by listening had never turned the microphone on. Close the download prompt or the microphone-denied screen while paath plays, and the paath went silent while the player still showed it playing. **Fixed:** the listener remembers whether it turned the microphone and session on, and stopping undoes only that. It puts back the player's setting, and turns the session off only when nothing is playing.
2. **A stop during start-up could leave the microphone on, and a second start could crash the app.** Start waits three times: for the microphone permission, the model and the search. It never checked again after any of them. Closing the sheet in that window let start carry on and turn the microphone on, with no sheet, for 2 minutes. Reopening it there put two taps on the microphone, which stops the app. **Fixed:** each start has a token, and it gives up after any wait if a stop or a newer start came meanwhile. Any old tap is removed before one is added.

## Should fix

3. **Memory: nearly 1 GB.** The model ran with Core ML choosing its chips: on the Mac that took 0.87 to 0.94 GB, and 4 to 6 s for the first window. The processor alone takes 66 MB and 0.4 to 0.5 s a window. The listener also kept the model, and the app kept the search (138 MB peak), for the app's whole life. With the paath able to play in the background, iOS would be likely to close the app to free memory. **Fixed:** the model runs on the processor only. The model and the search are loaded for each listen and let go when it ends. The Swift tests still match Python with the processor-only model. The phone round measures speed and memory on an iPhone.
4. **Three cases the listener didn't handle.**
   - **Leaving the app while listening:** the background audio mode kept the microphone on, with the orange dot, for up to 2 minutes. **Fixed:** listening stops when the app goes to the background.
   - **Plugging in wired EarPods while listening:** the engine stops, and the loop searched the same 30 frozen seconds until the 2 minutes were up. **Fixed:** an engine configuration change stops listening.
   - **Play pressed on the lock screen or AirPods while listening:** the player "played" silently under the microphone, and stopping then turned the session off under it. **Fixed:** listening watches the player and gives way when it starts, and stopping leaves the session on while something plays.
   - Also found while checking the fixes in the Simulator: when the download finished while the listener was in another app, the open sheet started listening in the background. **Fixed:** the sheet starts its one listen only with the app in front.
5. **The download.**
   - **It stopped when the app was left.** It used a foreground session, though the Downloads screen says downloads "keep going when the device is locked". **Fixed:** the model now downloads through its own background session, as whole books do. A launch picks up a download that was running when the app closed, or compiles one that finished meanwhile. Checked in the Simulator: the app was sent to the background at 5%. The download finished and the model was put in place while another app was in front.
   - **Files left behind.** The temporary folder survived an app kill, up to 128 MB, and an old version's model would stay forever. **Fixed:** the download folder is excluded from backup and keeps a copy of the manifest. A launch removes anything in the Models folder that isn't this version's model, vocabulary or download. Checked in the Simulator: a planted kirtan-v1 model was removed.
   - **A model that failed its test load was still marked ready on the next launch.** The files were moved into place before the test load. **Fixed:** the SHA-256 check, the compile and the test load all run on the compiled copy before anything is moved. If the model still won't open when listening starts, it's removed, so the screen offers the download again.
   - **Stop or Remove during the compile:** the compile couldn't be cancelled and marked the model ready anyway. **Fixed:** Stop and Remove bump a counter, and a compile begun before them puts nothing in place.
   - **No "Waiting for Wi-Fi" while fetching the manifest.** On mobile data it showed "Downloading, 0%". A background session doesn't report waiting at all. **Fixed:** while downloading, the store watches the network and shows "Waiting for Wi-Fi" whenever there's no Wi-Fi.
6. **Docs made wrong.**
   - The Listen spec's status line and its "microphone in the search bar". **Fixed.**
   - The spec says each result shows the shabad's first line. The screen shows the line being sung, where the match ends, which is also the line it opens at. **Decided by Nikhil:** keep the line being sung, the words the listener is hearing. The spec now says so.
   - spec.md said the network is used only for the Hukamnama and audio, and didn't link the Listen spec. **Fixed.**
   - The website's privacy page says the app uses the internet for two things and has no microphone section. **Left for build 4's release step**, so one change covers both Find by listening and recording a family member's paath (#667). It's drafted for Nikhil's OK then, before the site changes.
   - The trial's numbers were from the 16-bit-math model. **Fixed:** the benchmark and the sure rule were rerun with the shipping model and the README updated. The results are nearly the same: 81% first on the benchmark, 93.2% at the 0.10 bar on the 27 tracks (93.3% before).
   - The microphone permission line promises paath recording. That's right: #667 ships in the same build.

## Nits

7. **The screen.**
   - A look that heard nothing (silence, applause) emptied the list mid-listen. **Fixed:** it keeps the last results.
   - The list reorders every 5 seconds. **Fixed:** rows now move rather than jump, so the change is seen before a tap.
   - "No shabad stood out" looked only at the last look. **Fixed:** it shows only when no look in the whole listen had a likely shabad.
   - The Gurmukhi line had a fixed size. **Fixed:** it scales with Dynamic Type.
   - VoiceOver said "selected" on the Likely row. **Fixed:** the trait is gone. VoiceOver reads the "Likely" label itself.
   - The microphone button was 44 by 32 points. **Fixed:** 44 by 44.
   - Tapping a result didn't put the keyboard away first, the way search results do. **Fixed.**
   - A failed index load was remembered until the app restarted. **Fixed:** the index is no longer kept.
   - An unused property, and a warning that becomes an error in Swift 6. **Fixed.**
8. **The search port's tie order.** The final ranking breaks ties the same way in both: search.py sorts (score, shabad) pairs from the top, so the higher shabad number wins, as in Swift. Book order applies only to the candidate lines, and both use it there. **Changed:** at exact halves, Swift rounded away from zero where Python rounds to even. Swift now rounds to even too. The parity tests still pass.

## Second review, of the fixes

A second independent review read the fixes cold: the rewritten download, the listener and the sheet. It built the app and ran the Swift tests (64 pass). It confirmed the AppDelegate routing, every main-queue assumption, the start token, the single tap, the teardown, the generation counter and the relaunch recovery. Each finding and what was done:

1. **Must fix. Leaving the app while a listen was getting ready still let it start.** The background observer only existed once the microphone was on, so a listen that was still loading went on to pause the paath and turn the microphone on from the background. **Fixed:** after its last wait, a start gives up if the app is in the background. From there to the observers there's no wait, so leaving later is caught by them. A listen stopped before its first look now just offers Try again, without "No shabad stood out".
2. **The manifest came over a foreground connection,** so on mobile data with the phone locked nothing was queued until the app came back. **Fixed:** the app holds this version's file list, sizes and SHA-256 itself (copied from the upload script's manifest). The first tap queues every file in the background session. A changed file on the server also can't pass.
3. **Any failure while finishing deleted the downloaded files,** even when they had passed their checksums: running out of space while compiling would download 128 MB again on every try. **Fixed:** only a checksum mismatch starts over. A compile or install failure keeps the files, and the next Download compiles them again. There's now also a free-space check before downloading, like the recordings': the model must fit and still leave 300 MB free. It gives a new message, approved by Nikhil on Dec 1: "Find by listening needs 128 MB. There's room for 90 MB, leaving 300 MB free for the iPhone."
4. **A cancellation the app didn't make was taken for Stop,** which could leave the screen showing a progress bar with nothing running. A quick Stop then Download could also skip files whose old tasks were about to be cancelled. **Fixed:** the app records the tasks it stops itself. Any other cancellation (iOS's, after a force-quit) clears the download quietly. Download stops leftover tasks and queues the missing files in one step on the main queue, so the two can't cross.
5. **A compiled copy could be left in the temporary folder,** when the test load failed or the app was killed mid-compile. A half install could also be left with no Remove button. **Fixed:** a failed test load deletes its copy. A launch clears compiled copies from the temporary folder, and removes half an install.
6. **Tasks carried only a file path, the same in every version,** so after a version change an old download could keep running and be mistaken for the new one. **Fixed:** tasks carry the version too, and a launch cancels other versions' tasks.
7. **Partial downloads.** After a failure the staged files stayed indefinitely, with no way to remove them. **Fixed:** a failure clears everything, as Stop does. A force-quit's resume data isn't used, so a force-quit mid-download starts again from the beginning. That's about a minute on Wi-Fi, so it's left as is.
8. **A download left to finish in the background turned the microphone on whenever the app was next opened,** perhaps hours later. **Fixed:** leaving the app during the download closes the sheet, and the download carries on. Listening starts only when the microphone is tapped again.

Checked again in AmritBani's own Simulator after these fixes: a clean download, leaving the app at 5%, the model installed in the background within 15 seconds, the app back on its home screen with the microphone off, then the right shabad marked Likely about 25 seconds into a listen.
