# AmritBani iPhone inventory, half B: playback, downloads and the speech features

> A snapshot of the iPhone app at b61a344. Most of the bugs it lists were fixed the same evening for 1.1, and a few behaviors changed (docs/release-1.1.md). Where they differ, the code wins: Android matches the app as it is on main.

Taken December 28, 2026 from the repo at main, commit b61a344 (1.0 plus the unreleased 1.1 fixes). From reading the code, the docs and the data. The app was not run.

**How to read the citations.** `PlaybackService:341` means line 341 of that Swift file. Services are in `ios/AmritBani/AmritBani/Services/`, views under `ios/AmritBani/AmritBani/Views/`, `AppData` is `Models/AppData.swift`, `AppSettings` is `State/AppSettings.swift`, and `AmritBaniApp` and `ContentView` are at the app's root. Where the code and a doc differ, the code is what's described, and the difference is noted.

**Contents**

- A. Playback: the player, the playlist, places, speed, the lock screen, interruptions
- B. The player bar and what a tap does
- C. Sets, whole books and the Sehaj Paath
- D. Downloads of recordings
- E. The kirtan model: download, install, input, output, decoding
- F. Find by listening
- G. Learn
- H. Family voices
- I. What is stored, under which key
- J. Every number in one table (speech features)
- 1. iOS-only pieces
- 2. What could be shared with Kotlin tests
- 3. Possible bugs in the iPhone app
- 4. Not determined

***

## A. Playback

### A1. The data it plays from

- `data/app/audio.json`: `base_url` ("https://audio.amritbani.app/"), 28 `tracks` (daily banis) and 3 `books` (AppData:199-206).
- A track: `track`, `bani`, `voice`, `voice_id`, `lengths`, `file`, `duration` (may be absent), `bytes`, `source`, `pass_rate`, `timed` (absent means true) (AppData:249-267). The URL is `base_url + file`, plain joining (AppData:266).
- One track is untimed: 5036, Dukh Bhanjani Sahib, `"timed": false`, with no timing file.
- `data/app/books/<key>.json`: `recordings` and `page_starts` (AppData:224-247). `page_starts[page] = [track, seconds, early]`. `early` is 1 when the page's first line is dark and the start is the lit line before it. In today's data the flags are only 0 and 1. The code and tests also allow 2 (a page that borrows the next page's start).
- `data/app/timings/<track>.json`: 1,787 files. Each row is `[line ID, start, end, flag, row, word 2 start, word 3 start, ...]` (AppData:278-297).
  - flag 0 is lit ("passed"), anything else is dark.
  - `row` is the line's place in the bani's full list of lines (all lengths), or in the book's line order. A bani can hold the same line twice, so rows and not line IDs drive lighting in a bani.
  - The word list the app uses is `[start] + row[5...]`, and it is empty when the row has only 5 values.
  - A row with fewer than 5 values is dropped.
- Facts in the data: 198,347 rows, 193,936 lit, 175,183 with word times. Starts rise strictly in every file. 1,542 of the 1,787 files start after 0:00, so there is often no entry at 0 seconds.

| Recordings | Count | Bytes in all | Largest file | Longest |
|-|-|-|-|-|
| Daily banis, all voices | 28 | 432.8 MB | 84.7 MB (Sukhmani Sahib) | 87 min |
| sggs-dgs, Master Darshan Singh Ji, voice 101 | 56 | 3.24 GB | 59.4 MB | 61 min |
| dasam-dgs, Master Darshan Singh Ji, voice 101 | 274 | 3.20 GB | 32.4 MB | 33 min |
| sggs-sethi, Prof Satnam Singh Sethi, voice 102 | 1,430 (one per ang) | 781 MB | 1.7 MB | 9 min |

Daily voices: Bhai Jarnail Singh (4), 7 banis, 80.4 MB. Bibi Indermohan Kaur (8), 7, 82.6 MB. Giani Gurdev Singh (9), 5, 68.0 MB. Bhai Rajinderpal Singh (10), 8, 188.3 MB. Bhai Manjit Singh Bedi (103), 1, 13.5 MB.

### A2. The player's state

- One `PlaybackService` for the app. It holds the playlist (`items`), the `index`, and an optional `setKey` and `setName` (PlaybackService:31-43).
- An item is a track, a bani ID (0 for a book's recording), a title and its timing entries (PlaybackService:23-29).
- `setKey` is nil for a single bani, the set's key ("morning") for a set, and "book.G" or "book.D" for a book. `isBook` means the key starts with "book." (PlaybackService:96).
- `hasNextBani` and `hasPreviousBani` are true only when `setKey` is set, books included (PlaybackService:42-43).
- Published for the screen: `isPlaying`, `isWaiting` (buffering), `stalled`, `time`, `duration`, `litRow`, `litLineId`, `litWord`, `playingRow`, `playingLineId`, `problem`, `jumps`, `isSehaj`, `lastBani`, `lastSet`.
- `isPlaying` is the app's own intention, not the engine's state. It stays true while buffering.
- `finished` is true after the last recording ends. While it's true, clock ticks are ignored and nothing is saved, until Play (PlaybackService:129, 417, 520).

### A3. The engine

- An `AVQueuePlayer` holding only the current recording and the next one (PlaybackService:123-125, 232-236).
- Each item uses the `.timeDomain` pitch method, so the voice keeps its pitch at every speed (PlaybackService:228).
- `automaticallyWaitsToMinimizeStalling` is on (147).
- Audio session: category playback, mode spokenAudio, set once at launch with no mixing option (150). It is made active on each Play (346). The player never makes it inactive on Pause.
- Where a recording comes from (214-230):
  1. a family recording: its file on the phone, never the network. No file means no item.
  2. a whole downloaded file on the phone.
  3. the stream.
- No item gives the message "This recording is missing from the app." (191-194).
- Seeks are exact: zero tolerance both ways (208, 400).

### A4. Loading

`load(items, at, setKey, setName, baseURL, startAt, autoplay, timing loader, sehaj)` (PlaybackService:166-184), in this order:

1. Save the place of what was loaded before, with its own Sehaj Paath state.
2. Take the new values. The index is clamped into range.
3. Restart the 15-second stall timer.
4. Build player items: fill the timings if they come from the loader; pause the engine if the app isn't playing; empty the queue; insert the current item; queue the next; set `duration` from the catalog (0 if absent); set the time; seek only when the time is over 0 (189-211).
5. Start downloads ahead (D2), even when autoplay is false.
6. Update the lock screen. Play if asked.

A book's items come with no timings and get them one at a time from the loader as each comes up (239-242).

### A5. Play, pause, seek

- **Play** (340-351): nothing if nothing is loaded. If there is a problem message, the engine's item has failed, or the queue is empty, it builds fresh items at the current `time` first. That is the whole retry path. Then it clears `finished`, makes the session active, sets the default rate to the chosen speed, plays.
- **Pause** (353-358): pauses, saves the place, updates the lock screen.
- **Seek** (398-403): clamped to 0 and to the duration when it's known. The screen's time and lit line change at once, before the engine arrives. The place is not saved by a seek alone.
- **Skip**: seek to `time + seconds` (364-366).

### A6. The clock and what lights

- The engine reports every 0.1 s (461). A tick counts only when the engine's current item is our current item, something is loaded, and it isn't finished (517-523). That guards the moment between the engine moving on and the end notice.
- The entry playing is the last one whose start is at or before the time. The entry's end is ignored, so a short silence keeps the line before lit (PlaybackLogic:49-61). Before the first entry there is none.
- `litRow` and `litLineId` are set only when that entry passed. `playingRow` and `playingLineId` are set whether it passed or not (PlaybackService:435-448).
- The word: the last word start at or before the time, floor 0. None when the entry is dark or has no word times (PlaybackLogic:79-92). It carries its index and the entry's word count.
- The line view lights a word only when all hold (Reader/ReaderComponents:124-129): the line is lit, "Highlight each word" is on, the entry's word count equals the line's spoken Gurmukhi words, and that script's spoken words match the count too. Otherwise the line lights whole.
- A lit line has a filled highlight and a 4 pt bar in the margin. A dark line being recited ("marked") has only a 2 pt muted bar (ReaderComponents:61-69).

### A7. Buffering and stalls

- `isWaiting` follows the engine's "waiting to play at the requested rate" (464-471).
- After 15 seconds of waiting without a break, `stalled` turns true and the bar says "Waiting for the internet." (65-80; PlayerBar:50-54). It clears as soon as waiting stops.
- Loading or jumping to another recording starts the 15 seconds again, even if the engine was already waiting (54-63).
- While waiting, a spinner shows on the Play button (PlayerBar:90-92) and the lock screen's rate is 0 (653).

### A8. A failed stream

- Failure to load, or a drop in mid-play, both lead to `streamFailed` (503-515): pause the engine, empty the whole queue (else it would play the next bani behind the message), `isPlaying` false, save the place, and show "The recording couldn't play. Check your internet connection. Then tap Play to try again."
- Play then rebuilds the items at the same time.
- A failure of the *queued* next item does nothing until its turn. At the change-over it gets a fresh item, and only if that fails is the message shown (526-552).

### A9. The end of a recording

`itemEnded` (526-552):

1. A bani (not a book) that ended has its saved place cleared, so it starts from the top next time.
2. If there is no next item, `reachedEnd`.
3. Otherwise the index moves on. The queued item gets a fresh replacement if it has failed, or if it was a stream and its file has since landed on the phone. Else it is taken as it is.
4. The time goes to 0, the new place is saved, downloads ahead are ordered again, the lock screen is updated.

`reachedEnd` (554-568): pause the engine (it would otherwise keep its rate and start the next thing inserted), `isPlaying` false, `finished` true, the set's or book's saved place is cleared, and the Sehaj Paath's too when it was the Sehaj Paath. `lastBani` and `lastSet` are read again, so Home's Continue goes away if its place is gone. The time shows 0:00 and the last recording stays loaded, so Play starts that last recording from its top (see bug 14).

### A10. Previous and Next, inside the app

- **Next line** (369-375): the start of the next lit entry after the one playing whose start is also after the current time (PlaybackLogic:113-116). At the last lit line: in a set or book, the next recording from its top; in a single bani, nothing.
- **Previous line** (378-393): when the entry playing is lit and more than 2 seconds in, back to its start. Otherwise the start of the lit entry before it (PlaybackLogic:121-125). With none before it:
  - in a set, the bani before, from its top;
  - in a book, the recording before, at its last lit line (or 0);
  - in a single bani, 0:00.
- A jump to another recording (325-338) saves the old place, adds 1 to `jumps` (screens follow a jump even with Follow off), restarts the stall timer, keeps playing if it was playing, and if it was paused saves the new place at once.

### A11. Which recording plays (the voice rule)

`PlaybackLogic.track` (146-153):

1. Candidates recite this bani at this tradition length, sorted by voice number.
2. The chosen voice if it is among them.
3. Else voice 10 (Bhai Rajinderpal Singh) if it is among them. Else the lowest voice number.
4. `fellBack` is true when the voice picked isn't the one wanted (the chosen one, or voice 10 when none was chosen) and the wanted one does recite this bani at some other length. Then the bar says, for example, "Bhai Jarnail Singh at Taksal length" (BaniReaderView:119-122).
5. No candidates: no player. If the bani has a recording at another length, the screen says "No recording at this length" (BaniReaderView:216-223). The spec's button to hear the nearest length was never built (breaker pass, finding 5).

Family voices are numbered from 900,001, so they are never picked over a catalog voice by default. But where no catalog voice recites the length, or the bani has no recording at all, the lowest family voice plays without being chosen.

Books: the chosen voice if its index file can be read, else the first readable one, with voice 101 first (DataService:195-206). A book index that couldn't be read is not tried again that run (212-215).

### A12. Changing the voice or the length while something is loaded

Handled centrally in ContentView, from any screen (ContentView:106-107, 192-224):

- **A single bani:** if the right recording is now a different one, save the place, load the new recording at the same row (A13), playing if it was playing, paused if it was paused. If no voice has the new length, `stop()`.
- **A set:** the playlist is rebuilt with the new choices (`replacePlaylist`, PlaybackService:258-289):
  - no change to the list: nothing happens.
  - the bani playing has no recording now: `stop()`.
  - its recording is the same: it plays on. The queued next item is replaced only when the next recording changed and our item is still in the engine.
  - its recording changed: rebuilt at the same row, playing only if it was playing.
  - downloads ahead only when it was playing.
- **A book:** handled by the page reader (PageReaderView:220-229): save, then if it was playing carry on in the new voice from the same line. If it was paused, or the line can't be placed, `stop()`.
- `stop()` (302-322) pauses (which saves the place), empties everything, and clears the lock screen. The place is kept for Continue.

### A13. Places (Continue)

A place is `{track, seconds, lineId?, row?}` (PlaybackLogic:222-227). A set's place is `{index, baniId, place}` (PlaybackService:662-666).

**When it's saved** (`saveNow`, 416-433): every 5 seconds or more while playing (522), on pause, on an interruption, when the app stops being active for any reason (AmritBaniApp:51), before loading anything else, on a jump, at the change to the next recording, and when a stream fails. Never while `finished`.

**What's saved:**
- The line and row of the entry playing. In a book, before the first entry, the recording's first entry, so the place always has a line (418-420).
- A single bani or a bani in a set: `place.bani.<id>` and `place.lastBani`.
- A set or a book: also `place.set.<key>`. A book does not write a bani place.
- The Sehaj Paath: also `place.set.sehaj.G` or `.sehaj.D`.
- `place.lastSet` is set to the key, or removed when a single bani plays.

**Resuming** (PlaybackLogic:203-217):
- The same recording: by time.
- Another recording (voice or length changed): at the saved row, or the next row it times. `startTime(fromRow:)` takes the smallest lit row at or after it, and that row's earliest start. If nothing lit is left, the row's own dark entry. Else 0 (97-107).
- A book in another voice: the recording whose lines hold the row, or the first one after it, then the same rule.

**Home's Continue** (Library/LibraryView:48-99): a book wins when the last thing played was a book with a line it can locate. Else the last bani that still has a place. It is titled "Continue <set>" when the last thing was in a set, and opens the set's player. It shows the line, or the time as m:ss for a place with no line and at least 1 second. Tapping only opens the screen; nothing plays.

### A14. Speed

- 0.25, 0.5, 0.75, 1, 1.25, 1.5 and 2 (PlaybackLogic:40). Default 1, also when the saved value isn't in the list (PlaybackService:144-145). Kept in `playbackSpeed`.
- Applied at once while playing. While paused it only sets the default rate, so it doesn't start playback (109-116).
- Play, from the lock screen too, starts at the chosen speed.
- Labels: "0.25x", "1x", "1.25x" (no trailing zeros) (PlayerBar:238-240).

### A15. Lock screen, headphones, calls

- **Commands** (604-625): play, pause, toggle, back 15 s, forward 15 s, scrub to a position.
- Next track and previous track step between banis. They are on only in a set that has a next or previous bani, and never in a book, since a headphone double press would skip up to an hour (627-632).
- **What it shows** (642-658): title is the bani's name, or in a book the page of the line playing ("Ang 123", "Dasam Granth, page 45"); before a book recording's first line, its first line's page. Artist is the voice in the app's language. Album is the set's or book's name, else "AmritBani". Duration, elapsed time, rate, default rate, and the app's art.
- The rate shown is the speed while really playing, and 0 while paused or buffering, so the clock doesn't run ahead (653).
- It is updated on every change of state, speed, buffering, seek or page, not every tick.
- **A call or Siri** (572-593): when it begins, remember whether it was playing, set `isPlaying` false, save. When it ends, play only if iOS says "should resume" and it was playing when the interruption began.
- **Headphones or AirPods disconnected** (594-599): pause. It never resumes by itself.
- Playback goes on with the phone locked (background audio mode, `ios/AmritBani/AmritBani-Info.plist`).
- **The screen stays on** while the reader shown is the one playing, and only then (BaniReaderView:129, 229-231; PageReaderView:76, 239-241). Each screen holds its own token, so the order screens come and go doesn't matter (Common/ScreenAwake:6-13).

### A16. Offline

- Downloaded and family recordings play. A stream fails with A8's message, or waits and says "Waiting for the internet." after 15 seconds.
- In a set, a later bani already on the phone does not play over a failed one; the message shows and it stops there.

***

## B. The player bar and what a tap does

### B1. The bar (Reader/PlayerBar)

From top to bottom (43-143):

1. The problem message, or "Waiting for the internet."
2. If this recording is the one loaded: the position slider, elapsed time, and time left with a minus sign. Times are m:ss, or h:mm:ss from an hour up, rounded down (242-245).
3. If it isn't loaded and there is a saved place: "Continue from: <line>", three lines at most, and Start over. On a book page the button says "Top of the ang" or "Top of the page".
4. Speed, Previous, Play or Pause, Next, Follow.
5. In a set, "<set> · 2 of 5". In a book, only the book's name.
6. The voice button, and Learn beside it.
7. The fallback note.

Rules:

- The slider has its own value and follows the clock only while not being dragged. The seek happens on letting go (37-41, 189-219). This fixed a real bug: a binding rebuilt ten times a second lost the drag.
- The voice button is its own view, redrawn only when the voice or choices change, for the same reason (248-262).
- Previous and Next are off until this recording is loaded (82, 103).
- **An untimed recording:** Previous and Next become back and forward 15 seconds with their own icons, and Follow is invisible but keeps its space (77-83, 98-104, 120-122).
- The voice button is a menu when there is more than one voice, or when a family voice can be added (always, on a bani). Otherwise plain text (265-295). On a book with one voice it is plain text.
- The menu's check goes by voice number, not name (309).
- "Continue from" uses the line's Roman letters in English, Hindi letters in Hindi, Gurmukhi in Punjabi (AppLanguage:15-25). With no line it shows the time, only for the same recording, and only when over 0 seconds (BaniReaderView:318-329).

### B2. A tap on a line

- **In a bani** (BaniReaderView:363-370): plays from that row, or the next lit row. Loaded: seek, and play if paused. Not loaded: load at that row and play. Does nothing on an untimed recording. In a set's player it loads the whole set at this bani (343-351).
- **On a book page** (PageReaderView:342-352): if the loaded recording has the line, seek there. Else load the book at that line. If no recording has it: "This line has no recording." for 4 seconds, read out by VoiceOver (329-339).
- Playback always runs on from the line. There is no mode that stops at the end of a line or shabad.

### B3. Touch and hold (Reader/LineActions:18-39)

In order: Play from this line (only with a timed recording), Learn from here (only when the bani has a lesson), Add to or Remove from Favorites, Share. Learn is not offered on book pages. VoiceOver gets Play from this line and Learn from here as actions on the line (BaniReaderView:162-169; PageReaderView:122-126).

### B4. Follow

- One switch for the whole app, `followAlong`, on by default (BaniReaderView:25).
- **On:** the line and word light, and the page keeps the playing line in the middle, moving over 0.35 s, or jumping with Reduce Motion (177-182). A dark line is followed too.
- **Off:** nothing lights, no muted bar, the page stays still (149-154).
- **Turned back on:** goes straight to the line being recited (183-187), to the bani being recited in a set (Library/BrowseViews:141-144), or to its page in a book (PageReaderView:149-163).
- Opening a bani scrolls to the lit line if it's playing, else to the saved row (BaniReaderView:188-192).

### B5. When something else is playing

A strip above the bar: "Playing: <title>" and Pause (ReaderComponents:179-202). It shows only while the other thing is playing, not when it's paused.

### B6. Accessibility

- Every button is at least 44 by 44 pt. The Play button is 48 pt and grows with text to 64 (PlayerBar:8, 89).
- The bar's text stops growing at the first accessibility size, so the page keeps room (139).
- Labels: Previous line, Next line, Back 15 seconds, Forward 15 seconds, Play, Pause, Speed with its value, Voice with its value, Position with the time as its value, "Follow along" with On or Off (83-121, 199-200, 234-235, 288-289).
- The slider's VoiceOver adjust moves 15 seconds (201-208).
- A lit or marked line has the Selected trait (ReaderComponents:74).
- Follow shows its word where it fits, else only its icon (PlayerBar:108-113).
- Voice and Learn go side by side, or stacked when they don't fit (158-161).

***

## C. Sets, whole books and the Sehaj Paath

### C1. Sets

- Morning (banis 2, 4, 6, 9, 10), Evening (21), Night (23), For hard times (36), For peace (31), from library.json.
- The playlist is each bani's recording by the voice rule at the chosen length. A bani with none is left out (PlaybackLogic:131-133). Family voices take part.
- **The set's screen** (BrowseViews:23-73): "Playing: <bani>" while this set plays. Else, with a place: "Continue: <bani>" and "Start over". Else "Play all". With no recording at this length: "No recording at this length".
- **Continue** (PlaybackLogic:158-163): the saved bani, inside its place. If that bani has no recording at this length, the next bani in the set that does, from its top. If none after it does, there is no Continue.
- Start over clears the set's place and plays from the first bani (BrowseViews:86-88).
- **The set's player** shows one bani at a time. It opens on the bani tapped, else the one playing, else the saved one or the one Continue would play, else the first (118-126). It moves with the audio when Follow is on. With Follow off it moves only on a jump (Next, Previous, headphones) (135-150). The share sheet and the Options panel stay open across the change.

### C2. Whole books

- Any play in a book loads the whole book as the playlist, at a recording and a time.
- **Play on a page** (PageReaderView:213, 281-314): from the saved line when it is on this page and the book isn't loaded, else from the page's start in `page_starts`.
- **A tapped line** (318-327): the first recording covering the page that has the line, at that line or the next lit row.
- **The page turns with the recitation** when Follow is on (164-185).
- **Starting a line early:** Play from a page whose first line is dark starts on the page before. The page doesn't turn back. It waits until the recitation reaches this page, and stops waiting if playback moves back past where it started (30-35, 168-178).
- **A page opened at a line** (search, favorites, Hukamnama, Find by listening) shows that line with the muted bar and does not follow what's playing, until you play, tap a line or turn Follow back on (26-28, 113, 153, 309).
- On a jump to another recording the page follows even with Follow off, using the recording's first line when no line is playing yet (230-237).

### C3. The Sehaj Paath

- A second place per book, `sehaj.G` and `sehaj.D`, apart from the book's own place (PlaybackLogic:173-176).
- Only Play all, Continue Sehaj Paath and Play from Ang 1 on the book's screen start it (BrowseViews:533-542, `sehaj: true`). While it plays, both places move together.
- Tapping a line, or Play on a page, leaves it: its place stays put (PageReaderView:344-351; PlaybackService:293-297). A tap on a line with no recording changes nothing.
- Play on a page's saved line carries the Sehaj Paath on when the two places are in the same recording and less than 10 seconds apart (PageReaderView:302-308).
- **The book's screen** (BrowseViews:489-530): "Playing: Ang n" while playing. Else "Continue Sehaj Paath: Ang n" and "Play from Ang 1". Else "Play all". Play from Ang 1 asks first when the place is past page 1: "Start again from Ang 1?" with "Your Sehaj Paath is at Ang n. This moves it to Ang 1."
- Finishing the book clears both places when it was the Sehaj Paath.

***

## D. Downloads of recordings

There are two downloaders in `DownloadStore`: the play-ahead one and the whole-voice one. A third is the kirtan model's (section E).

### D1. Files

- In Application Support, folder `Audio`, at the server path (`daily/4002.m4a`, `books/sggs-sethi/70001.m4a`) (DownloadStore:36-37, 71-73). Left out of iCloud backup.
- A file counts only when its size equals the catalog's `bytes` exactly (76-82). There is no checksum for recordings.
- Whether each file is whole is checked on disk once per run and then remembered (31, 78-81).

### D2. Play-ahead (keeping what plays)

- Every load, jump and change-over orders downloads (PlaybackService:248-252): a single bani or set gets the one playing, then the ones after it, then the ones before it. A book gets only the one playing and the next. Family recordings are skipped.
- One file at a time (DownloadStore:15-18, 106-147).
- Each new order replaces the waiting list. Files on the phone, or already queued by the whole-voice downloader, are skipped. The download running carries on only if it is still first; otherwise it is cancelled, and goes back in line if still wanted (88-98).
- It is kept only when the answer is HTTP 200, there's no error, and the size matches (113-131). A failure is silent and is not tried again until the next order; the next file starts at once (133-143).
- It uses the ordinary session on **any network, cellular included**. That is Nikhil's decision (breaker pass, finding 2), not an oversight.
- It does not check free space and does not survive the app being closed.
- The stream and the download are separate transfers of the same file.

### D3. The Downloads screen (Settings/DownloadsView)

- **Daily banis:** one row per voice, voice 10 first, then by number, with "n banis" and the size (38-47). **Whole books:** one row per book and voice, in the catalog's order (50-56). **Find by listening:** the model (192-237). Family voices are not here.
- A row shows (143-189):
  - queued, no Wi-Fi: "Waiting for Wi-Fi: x of y"
  - queued: "Downloading: x of y"
  - all on the phone: "On this iPhone"
  - some: "x of y on this iPhone"
  - none: only the size
- x counts whole files only (bug 1).
- Buttons: Stop while anything in the row is queued. Otherwise Download if anything is missing, and Remove if anything is there.
- A recording that was kept by playing counts toward its row.
- Remove asks first: "Remove <title> (<detail>) from this iPhone?" and "It will play from the internet again. You can download it here again." It deletes every file in the row, also the ones kept by playing (91-99; DownloadStore:197-204).
- Footer: "Downloads wait for Wi-Fi. They keep going when the iPhone is locked. Free space on this iPhone: x." Free space is read when the screen opens, then at most every 5 seconds as files land (135-140).
- Sizes use iOS's file formatter in decimal units (271-273).

### D4. Downloading a whole voice

- **The space check** (260-269): needed is the row's total less what's stored. Room is free space, less everything already queued, less 300,000,000 bytes. If room is short: "Not enough space" with the numbers.
- Every missing file becomes a task in one background session, `app.amritbani.downloads`, and **all are resumed at once** (DownloadStore:154-177). Making 1,430 tasks takes about 2 seconds, so it's done off the main thread, and the row shows them as queued meanwhile.
- A task carries "track bytes file" in its description, so a download started before the app closed can still be put in place (298-304).
- Wi-Fi only (`allowsExpensiveNetworkAccess = false`), not left to iOS's timing, and wakes the app when done (39-44). iOS counts 5G as fine when the phone's own setting allows more data on 5G; Nikhil kept that.
- Low Data Mode does not stop recordings (the setting isn't used here). It does stop the model's download (KirtanModelStore:82).
- "On Wi-Fi" for the words on screen: a working network that isn't marked expensive (DownloadsView:105-111).
- A landed file is kept when the answer is 200 and the size matches (243-264). A task that fails for any reason just leaves the queue, with no message and no retry (266-269, 312-314). The row goes back to Download.
- The queue is kept by task, not by track, so a late report from a stopped task can't clear a newer one (23-29). It is rebuilt from the session at launch and whenever the Downloads screen opens, counting only tasks still running or waiting (45, 51-63).
- **Stop** (180-194) cancels the row's tasks. Finished files stay. Files in progress are thrown away whole; nothing resumes from the middle. A file that lands afterward is dropped.
- Downloads go on with the phone locked and across an ordinary close by iOS. Swiping the app away stops them (an iOS rule, noted in the downloads review, finding 7).

### D5. The clean-up at launch

- At launch, files in `Audio` that this build no longer lists are deleted, and their background tasks cancelled (AmritBaniApp:42; DownloadStore:210-233).
- The list is every file in audio.json and in every book index. If audio.json can't be read, or has no tracks, or no books, or any book index can't be read, **nothing is deleted** (PlaybackLogic:11-20).
- Only regular files; links are resolved on both sides so a mismatch can only keep a file (25-36).
- The model (`Models`) and family voices (`Voices`) are in other folders so this never reaches them.

### D6. The two sibling bugs

ShirdiVani's session sent these to AmritBani on Dec 6 as CenterEye message M36. AmritBani's `DownloadStore` is the original its copy came from.

| Bug | In AmritBani? | Evidence |
|-|-|-|
| 1. The progress line counts only finished files | **Yes, confirmed from the code** | The row's figure is `downloads.bytesStored(g.tracks)` (DownloadsView:145, 156, 160), which adds only files whose size on disk is whole (DownloadStore:278-280). The background delegate has no `didWriteData` method at all (DownloadStore:286-324), so partial bytes are never known. The kirtan model's store does count them (KirtanModelStore:284-288, 424-427), so its row moves. |
| 2. "Download all" resumes every task at once | **Yes, confirmed from the code** | `downloadAll` makes and resumes a task for every missing file in one loop (DownloadStore:161-167). |

What follows from 2:

- **Nothing lands for a long time.** The files share the connection, so few finish until near the end. ShirdiVani saw no file land in the first 75 seconds of a 746 MB voice. For sggs-dgs (56 files of about 58 MB) the line can read zero for a long time.
- **Stop throws away nearly everything** fetched so far, since only whole files are kept.
- **A race with Stop** (confirmed from the code). Tasks are made off the main thread and recorded afterward (161-175). Stop forgets the ones being made and cancels what the session lists at that moment (186-193). Tasks made after that listing aren't cancelled, are recorded as running (172), download in full and are put in place. It takes a quick tap where Download turns into Stop.
- **A timeout on queued tasks:** not found in AmritBani's code, which sets no timeouts. By Apple's documentation, tasks in a background session are retried by iOS after a request timeout, and only the 7-day limit ends them. So a waiting task shouldn't fail after 60 seconds on the iPhone. That is from Apple's rules, not a test. If any task did fail, it would vanish silently (above). An Android HTTP client has no such retry of its own, so queue a few files at a time there and retry failures.

ShirdiVani's fix, worth copying to Android from the start: count bytes received per running task, publish at most 4 times a second, count each file once (from disk, else from its task, capped at its size), never let the line go back, and number each "download all" so tasks recorded after a Stop are cancelled. Its rules and tests are in `shirdivani/docs/reviews/2026-12-06-download-progress-review.md`. It still resumes all tasks at once.

***

## E. The kirtan model

One model serves Find by listening, Learn and family voices.

### E1. The download (KirtanModelStore)

- States: absent, downloading (share 0 to 1, and whether it waits for Wi-Fi), compiling, ready, failed (18-25).
- Files, held in the app with sizes and SHA-256 (36-45), from `<base>models/kirtan-v2/`: `edge-vocab.json` (2,658 bytes) and the three files of a Core ML package (128,973,996 bytes). In all 128,976,654 bytes. The vocabulary can serve Android as it is. The package can't.
- **It never starts by itself.** The person taps Download on Find by listening, Learn, Add a family voice or the Downloads screen.
- The space check: free space less 300,000,000 must hold the whole download, else "Not enough space" with "Find by listening needs ... There's room for ..., leaving 300 MB free for the iPhone." (104-109).
- Its own background session, `app.amritbani.model`: Wi-Fi only, and not in Low Data Mode either (80-86).
- Files gather in `Models/kirtan-v2-download`, left out of backup. A file already there with the right size isn't fetched again (150-167, 203-206).
- "Waiting for Wi-Fi" shows whenever the network isn't connected, or is expensive, or constrained (261-274).
- A wrong status or size, or any error, fails the download and deletes everything fetched (292-311, 191-194). A cancel by iOS (a force-quit) clears it quietly back to absent (313-328).
- **Finishing** (339-383): check every file's SHA-256, compile, open the model once as a test, then move it into place. Only then is it ready. A checksum mismatch starts over. A compile failure keeps the files, so the next Download only compiles again.
- Stop, at any point including compiling, clears all of it (136-139). Remove deletes the model and vocabulary (141-146), after asking, with no second line of text (DownloadsView:131-134).
- **At launch** (77-100, 219-255): files from other versions are deleted; half an install is deleted; a running download is picked up; one that finished meanwhile is compiled.
- A model that fails to open when a feature starts is deleted, so the next try downloads it again (KirtanListener:85-91; LearnLesson:101-106).
- The failed state shows "This couldn't start. Try again." only in Find by listening (FindByListeningView:92-96). In Learn, Add a family voice and Downloads the Download button just comes back.

### E2. Input and output

Read from the package's own description and KirtanModel:

| | Name | Shape | Type |
|-|-|-|-|
| Input | `audio` | [1, 480000] | 32-bit float, 30 s at 16 kHz mono, about -1 to 1 |
| Input | `audio_len` | [1] | 32-bit integer, the true number of samples |
| Output | `log_probs` | [1, 751, 257] | 32-bit float: 751 frames, 256 pieces plus the blank |
| Output | `out_len` | [1] | 32-bit integer, how many frames count |

- The audio preparation (features) is inside the model. The app gives raw samples, with no gain, filtering or normalizing.
- Longer audio: the **last** 30 seconds are used. Shorter: zeros after it, with the true length passed (KirtanModel:32-42).
- Frames used: the smaller of `out_len` and 751 (50).
- It runs on the processor only: 66 MB and 0.4 to 0.5 s a window on a Mac, where letting Core ML choose took about 0.9 GB (22-26).
- One prediction at a time, behind a lock (17-18, 43-44).
- 8-bit weights, 32-bit math. A 16-bit-math version gave all zeros on processor-only Core ML in the Simulator (KirtanModelStore:29-31). Worth checking for on Android too.
- Source: karansea/indicconformer-stt-pa-ctc-shabad-preview (MIT), revision 5fd2e89e. On this Mac, not in git, in `data/raw/tools/kirtan-model/`: `model.int8.onnx` (184,311,219 bytes) and `model.onnx` (479,742,667). They have the same input and output names, but `audio_len` is a 64-bit integer. The Python runs the ONNX file on audio of any length, unpadded (`scripts/trials/2026-12-01-kirtan/kirtan_model.py`).

### E3. Decoding (KirtanDecoder:16-37)

- The best piece per frame; on a tie the first (lowest) index (KirtanModel:58-70).
- Drop a piece equal to the frame before. Drop the blank (index 256, the last). A blank between two equal pieces keeps both.
- A piece starting with "▁" (U+2581) starts a new word, without that mark. Others join on.
- A word's start is its first piece's frame; its end is the next word's first frame, or the end of the audio.
- One frame lasts audio length divided by frames used (about 0.04 s). With no frames, 0.04.
- A piece number past the vocabulary is skipped. Piece 0 is `<unk>` and is not special-cased.

### E4. Sound keys (SoundKey)

Heard words and text are compared by a spelling-blind key, a to z only:

1. Gurmukhi to Hindi letters, code point by code point; ੴ becomes ओं; the addak is dropped (22-36).
2. Hindi letters to Roman with marks (57-95).
3. Lowercase; fold the marked letters in a fixed order (97-100, 112); break up accents and drop them (113-115); keep a to z (116).
4. Fold sounds in a fixed order: x to ks, ksh to ks, sh to s, th to t, dh to d, bh to b, ph to p, kh to k, gh to g, jh to j, ch to c, f to p, w to v, ee to i, oo to u, ri to r, ru to r (101-105).
5. Squeeze repeated letters (118-123).

The order of the folds matters. The replacing must be literal, not by Unicode equivalence (111). A word already in Roman letters skips steps 1 and 2.

***

## F. Find by listening

### F1. What the person sees (Library/FindByListeningView)

- Opened from a row on Home ("Find by listening", "Hold your phone near kirtan") or the sound-wave button beside the search choices (LibraryView:129-150, 271-279). A sheet with an X.
- **Without the model:** what it needs, Download and Not now; then progress; then a spinner while compiling (76-113).
- **With it:** listening starts by itself, once per opening of the sheet, and only while the app is in front (45-52).
- Listening: a moving wave and "Listening. Hold your iPhone near the kirtan.", the results as they come, and Stop.
- Results: "Tap the shabad being sung" and up to three rows. Each has the Gurmukhi of the line being sung, Roman letters (Hindi letters in Hindi, none in Punjabi), and its ang or page. The likely one has a "Likely" label and an outline (182-225).
- After it stops: the results stay and can still be tapped, with Try again. "No shabad stood out. ..." shows only when no look in the whole listen had a likely one and at least 10 seconds were heard (163-171).
- A tap stops listening, closes the sheet, and opens the page at that line, marked (182-190). Nothing plays. The app never opens a shabad by itself (decision S1).
- Leaving the app during the download closes the sheet, so the microphone can't come on later; the download goes on (54-58).
- Microphone refused: a message and Open Settings (120-128). Failure: "This couldn't start. Try again." and Try again.

### F2. The listen (KirtanListener)

Phases: idle, preparing, listening, finished, denied, failed (14-23).

**Start** (62-114), in order: ask for the microphone; load the model; load the search; if the app is now in the background, stop; pause the paath; turn the microphone on; begin the loop. After each wait it checks that it hasn't been stopped or started again. The model and search are loaded for each listen and let go after, for memory (82; DataService:182-190).

**The loop** (142-173):
- Sleep 5 seconds. Note the seconds heard. Under 10, go round again.
- Take the last 30 seconds from the ring, run the model, make the keys, search.
- If anything was found, replace the results. **A look that finds nothing keeps the last results.**
- At 120 seconds or more, stop, after that look.
- The 5 seconds are counted after a look ends, so looks come every 5 seconds plus the time a look takes.

**It stops on:** Stop, closing the sheet, 2 minutes, any interruption, the audio route changing under the engine (plugging in headphones), going to the background, and the paath starting from the lock screen or headphones (199-208, 128-138).

**The paath** is paused when listening starts and is **not** started again after. The person taps Play. (docs/testing/test-plan.md says it "plays again after"; phone round 11's card T49 has the person tap Play.)

**On stopping** it undoes only what it did: puts back the player's audio setting, and turns the session off, telling other apps, only when nothing is playing (259-275).

### F3. Audio

- The session is record, mode measurement: no voice processing, so the instruments and singing come through as they are (180-182).
- 4,096-frame buffers at the microphone's own rate, converted to 16 kHz mono floats, into a ring of 480,000 samples (183-195, 280-321).

### F4. The search (KirtanSearch)

Data: `data/app/kirtan.json` (6.0 MB): 128,497 lines in book order with `ids`, `s` (shabad) and `w` (keys split by spaces). 10,964 shabads; 300 have over 48 lines, the longest 426.

1. **Heard keys** (114-123): each heard word's key; empty ones dropped; the same key at most twice in a row.
2. Join all letters (no gaps between words). Fewer than 3: no results.
3. Letter triples. Weight is ln(lines / lines with the triple). Triples in more than 4% of the lines are ignored (62-68, 82-85). Each distinct triple counts once.
4. Rank lines by the sum, rounded to 9 decimals with halves to even, then by book order. The best 300 lines, then their shabads in that order, at most 80 (86-95).
5. Align what was heard with each shabad's text. For a shabad of more than 48 lines, only the lines within 8 of a candidate line (98-106).
6. Score: best alignment divided by the larger of 10 and the heard letters' own score (96, 106). Sort by score; on a tie the higher shabad number first. Top 3.
7. The line shown is where the best alignment ends: the line being sung now (105-106, 174).

Alignment scores (133-208): same consonant 1.0, same vowel 0.5; vowel against consonant -0.55; vowel against vowel -0.25; consonant against consonant -0.55; the look-alike pairs b/p, k/g, c/j, t/d, b/v, r/d, y/j, n/m score 0.4, and e/i, o/u 0.15; a gap costs 0.25 for a vowel, 0.6 for a consonant; jumping back costs 0.8 to a line's start and 2.0 to a word's start.

**Likely:** the first leads the second by more than 0.10 (36, 126-129; KirtanListener:37). With one result, its lead is its own score.

Cost on a Mac: 0.37 s to build, 13 ms or less a search, 138 MB at the peak.

### F5. Offline and accessibility

- Once the model is on the phone, all of it works offline. No sound leaves the phone.
- The Gurmukhi grows with the text size. Rows slide when the order changes, so a tap isn't misplaced (156).
- "Likely" is read as part of the row. New results aren't announced to VoiceOver.

***

## G. Learn

### G1. Where it's offered

- A Learn button beside the voice, and Learn from here on a line, on any bani with at least one teachable line in the voice now chosen, family voices included. Not on book pages (BaniReaderView:66-82, 214-215).
- **A teachable line:** shown at the current length; lit in this recording (its first lit entry when it repeats); 28 seconds or shorter; at least one Roman word with a letter in it. Headings count too (68-82). Seven lit lines in the daily recordings are longer than 28 s.
- The button says Learn, Learning (a line has been recited) or Learned (every teachable line here is learned) (85-91; LearnProgress:27-30).
- **Learn** opens at the last line recited if it isn't learned yet, else the line after it. If that row isn't here in this voice or length, the next one that is. After the last line, the first one not learned. Else the first (LearnProgress:35-40).
- **Learn from here** opens at that line or the next teachable one (BaniReaderView:94-103).

### G2. Before the lesson (Learn/LessonView:32-106)

1. Without the model: the 128 MB message and Download.
2. A catalog recording that isn't on the phone is downloaded first, with its progress, by the play-ahead downloader (any network). It looks every 0.4 s. If the whole-voice downloader has the file, it says "Waiting for Wi-Fi" (bug 8). If the download ends without the file: "This couldn't start. Try again.", with only the X.
3. The lesson opens: ask for the microphone, pause the paath, set the audio session to play and record (speaker by default, Bluetooth allowed for output), load the model, load the recording (LearnLesson:88-129).

### G3. The phases (LearnLesson:29-40)

preparing, ready, playing, recording, scoring, scored, finished, denied, failed.

- **Arriving at a line** (172-188): preparing. The model hears the voice's own line from the file, which decides the words that are Not checked (kept for the lesson). Then ready, and the voice recites the line by itself, unless the app is in the background.
- **Hear again** (203-216): from ready or scored. Plays from the line's start for its length plus 0.15 s, then pauses and goes back to the phase before. Always at normal speed, whatever the player's speed.
- **The microphone** (219-254): from ready, scored or playing, starts a take (stopping the voice). Tapped again, ends it. The place is saved when the take starts. It ends by itself after twice the line's length plus 3 seconds, 29 at most. If the microphone won't start, the line stays ready with "This couldn't start. Try again." (248-253).
- **Scoring** (256-284): the take, up to 30 seconds, goes through the model and the scorer. In a from-memory take, "all right" marks the line learned.
- **Try again** (286-292): clears the marks and waits. In memory it stays in memory.
- **From memory** (294-301): offered after a scored take that wasn't from memory. Only the first letter of each Gurmukhi word shows, and no Roman words, until the take is marked (LessonView:189-194). There is no way back to the full line except Next line, though Hear again works.
- **Next line** (303-317): any time except while preparing, recording or scoring. It doesn't need a take. After the last line: "That's the end of <bani>." and Close.

### G4. The scoring (LearnScorer)

- Expected: the line's spoken Roman words as keys. Heard: the model's words as keys, empty ones dropped.
- **Strict alignment** (34-81). One heard word can never stand for two expected words. Moves: one to one (the cost); one expected heard as two (the cost plus 0.1); an expected word skipped (0.9); a heard word ignored (0.7). On a tie the earlier move in that list wins.
- **The word cost** (PaathTiming:58-79): a weighted edit distance over the longer length, at most 1. Adding or dropping a, h, m or y costs 0.3, others 1. Swapping two vowels costs 0.5, others 1. An empty key costs 1.
- **Marks:** Right at 0.45 or less. Slipped above that. Skipped when nothing matched. Not checked when the voice's own line had the word above 0.45 or unmatched (92-95, 103-107). On screen, skipped looks and reads as Slipped.
- **One tip, the first that applies** (100-118):
  1. nothing heard: "AmritBani didn't hear that. ..."
  2. no word can be checked: "Not checked: ..."
  3. a skipped word before the tail: "You skipped <word>."
  4. a slipped word: "Listen again to <word>."
  5. the tail (the run of skipped checked words at the end) is 2 or more, but not all: "That take didn't finish. Try the whole line."
  6. a skipped word in the tail: "You skipped <word>."
  7. all right: "All words right. ..." or, from memory, "Learned. ..."
- The tip names the word in Gurmukhi when the Gurmukhi and Roman word counts match, else in Roman (LearnLesson:20-26).
- Under the words: "n of m words checked". The Not checked explanation shows with the first take that has one, and never again once it has been on screen (`hasSeenNotChecked`) (LessonView:223-234).

### G5. Interruptions and the player

- A call, Siri, leaving the app, the audio route changing, or headphones taken out: the voice stops, a take is thrown away, and the line waits (LearnLesson:109-123, 320-330). A take already being scored is finished.
- The paath starting from the lock screen or headphones: it's paused again and any take thrown away (133-147).
- The screen stays on (110).
- Closing stops everything and puts the player's audio setting back (149-166). The paath doesn't start again.
- In a set, a headphone press that moves to the next bani closes the lesson (Learn review, finding 3).

### G6. Accessibility and layout

- Each word reads as the word, then Right, Slipped or Not checked. The symbols are hidden from VoiceOver (LessonView:213-220). Marks have a symbol and a color.
- The microphone's label is the step's instruction (301-303). "1 / 12" is hidden (187).
- Words and buttons wrap at any text size. The microphone is 72 pt and grows.
- Tips and marks aren't announced when they appear.
- Next line becomes the filled button when the tip is "all right" (322-325).

***

## H. Family voices

### H1. Adding one (Reader/AddFamilyVoiceView)

From the voice menu's "Add a family voice" on any bani, or the Options panel, even when the bani has no recording. (Without a recording there's no player bar, so only the panel offers it.)

1. **Who is reciting:** a name, or a tap on one already used. The buttons are off while the name is blank. Names match without regard to capitals, so "mataji" joins Mataji under the first spelling (FamilyVoiceStore:109-114).
2. If that voice already has this bani: "<name> already has a recording of <bani>. Replace it?" before going on (167-173).
3. **Record now** or **Choose a recording** (any audio file).
4. The recording is **saved before its timing** (278-292).
5. Without the model: the 128 MB message and Download. When it arrives, the timing starts by itself (92-95).
6. Timing, with progress. The screen stays on (351-381).
7. Ready: "Ready. n of m lines will light up as <name> recites." when at least half light, else "AmritBani could follow n of m lines. ..." Done makes it the bani's chosen voice (385-405, BaniReaderView:245-248). It doesn't start playing.

- The X asks "Delete this recording?" only while recording or paused. After that, closing keeps the recording, and cancels the timing (429-434).
- Swiping the sheet away works only on the first step (86).
- A file that can't be opened: "AmritBani can't open this recording. Try one from Voice Memos." and Close. A timing that fails: "This couldn't start. Try again." with Try again and Close.

### H2. Recording (FamilyRecorder)

- AAC in m4a, mono, 44.1 kHz, 64 kbps, about 30 MB an hour (FamilyVoiceStore:256-258). No length limit.
- Start asks for the microphone, pauses the paath, and records with the ordinary microphone mode (34-69).
- The bani's text at the current length is on screen to read from, without translations.
- Pause, Resume, Finish. The clock updates every 0.25 s and goes gray while paused.
- **A call or Siri pauses it. It never resumes by itself** (54-57). If Resume fails, what was recorded is kept as finished (78-87).
- It goes on if the phone locks or the app is left. The screen is kept on.
- The audio session is put back only if the recorder changed it (122-128).

### H3. Choosing a file (FamilyVoiceStore:210-253)

Anything iOS's audio engine opens: m4a, mp3, wav, aac, caf. Ogg Opus (WhatsApp voice notes) can't be opened on iOS. It is turned into the same AAC, mono from both channels, off the main thread. An empty file is refused.

### H4. Keeping it

- In Application Support, folder `Voices`: the audio, `<track>.json` for its timing, and `voices.json`, the list with the next numbers. **In iCloud backup** (F4), unlike everything else downloaded.
- Track and voice numbers start at 900,001 and are never used again, even after Remove (43, 137-140).
- The file is named "<name>, <bani's English name> <track>.m4a", with / : \ turned into "-" (127, 202-204), so it reads well when shared.
- A second recording by the same voice of the same bani replaces the first: the list is written first, then the old files are deleted (135-141). The player is stopped first if it has the old one (AddFamilyVoiceView:280-284).
- A recording whose file is gone isn't listed at the next launch (71).
- `pending` is true until timed. A recording plays with lines lit when it isn't pending and at least one line lit (32-34). Until then it plays as an untimed voice.
- It is offered at every tradition length (45).
- **At launch**, if the model is ready, pending recordings are timed one after another, silently (AmritBaniApp:43-44; 177-180).

### H5. The timing

**Hearing** (FamilyVoiceTimer:63-130):
- The whole file to 16 kHz mono, both channels mixed. 30-second windows, one every 25 seconds.
- A word is kept when its start in the window is at least 2.5 s (0 in the first window) and before 27.5 s (30 in the last window).
- The last window is the one after which none would start before the recording's end. Shorter windows pass their true length.
- Words become keys; empty ones are dropped; sorted by start, keeping order on ties.

**Placing the lines** (PaathTiming.familyRows, 459-476), against every line of the bani at every length:
1. The windowed aligner on every line.
2. The whole-recording aligner on the lines up to the last one the first try lit.
3. The whole-recording aligner on every line.
- The try that lights the most lines wins; on a tie, the earlier.
- Tries 2 and 3 are skipped when the grid is over 11,000,000 cells: words times (2 x band + 1), with band the larger of 250 and 15% of the longer word count. By that rule Sukhmani Sahib (10,366 words) always skips try 3. The other eight banis with catalog recordings fit, unless far more words are heard than are in the text.

**A line passes** (207-216) when at least half its words matched, the words heard between its start and end (0.25 s either side, by the word's middle) match it at 0.45 or less, and no neighbor line matches them better. A neighbor with the same text doesn't count.

If the words heard number less than a quarter of those expected up to the last passing line, nothing lights (383-385). Then only the longest run of rising starts is kept (390-415).

**The rows** (421-451): lit lines at their starts. Dark lines between two lit ones share the time by word count, and the lines before the first lit one share it from 0:00. Lines after the last lit one get no row. Starts must rise. A row ends at the next start, 120 seconds on at most. Times are rounded to 0.01 s.

**The whole-recording aligner** (85-197): moves and costs: one to one; one expected to two heard, plus 0.1; two expected to one heard, plus 0.1; skip an expected word 0.9; skip a heard word 0.7. A match counts at 0.45 or less. Lines with no match are spaced evenly between their neighbors and marked guessed (3 s each when nothing follows).

**The windowed aligner** (222-364): 600-second windows overlapping by 60; band 300; the pace starts at 1 and is updated by half after a window with 20 or more good matches, kept between 0.3 and 3; each window starts 3 lines back; its footing is found from the first 40 heard words, trying every 3rd place, with the exact cost on the best 8; 80 expected words may be skipped free at the start.

**Words** (489-559): only on a lit line with 2 or more spoken Roman words and the same number of spoken Gurmukhi words. A heard word counts when it's in order, at least 0.05 s after the one before and before the line's end. The others are placed between by letter count. The line gets word times when at least half of words 2 on were heard. Each word stays lit at least 0.15 s; a line too short for that lights whole.

**Progress:** hearing is 0 to 0.9, the rest goes to 1. Cancelling is checked before each window and twice after.

**The count shown** (161-172): lit lines among the rows shown at the current length. When timed at launch there is no screen, so it's counted over every row of the bani.

**Measured:** 76 s for a 16-minute Japji Sahib in a Simulator; 1.7 s for 36 seconds on an iPhone 15 Pro. Lit 336 of 385 lines, median error 0.20 s, 93% within 1 s (docs/family-voice-spec.md).

### H6. Settings, Family voices (Settings/FamilyVoicesView)

- The row is in Settings only when there is at least one recording (SettingsView:62-65).
- Sorted by name, then date. Each shows the name, the bani and the length ("5m 7s").
- **Share** sends the audio file. **Send to Nikhil** shows only in TestFlight and test builds and adds a note in English (57-59, 80-96). **Remove** asks first, stops the player if it's playing or queued, then deletes (98-103).
- The menu's VoiceOver label is the name and the bani, so two recordings by one person differ (68).

### H7. Playback

One more track in the one list (DataService:123). The differences: the file is only ever on the phone, timings come from `Voices`, downloads skip it. Learn uses it.

***

## I. What is stored, under which key

**UserDefaults:**

| Key | What | Written |
|-|-|-|
| `playbackSpeed` | float, one of the seven | on change |
| `place.bani.<id>` | JSON place | A13; removed when the bani ends or on Start over |
| `place.lastBani` | bani ID | with each bani place; stays after the place is cleared |
| `place.set.<key>` | JSON set place; keys: set keys, `book.G`, `book.D`, `sehaj.G`, `sehaj.D` | A13; removed at the end |
| `place.lastSet` | key, absent after a single bani | every save |
| `followAlong` | on or off, default on | on change |
| `preferredVoices` | map: bani ID as text, `book.G` or `book.D`, to voice number | on choosing (also by Done in Add a family voice) |
| `highlightWords` | default on | on change |
| `traditionLength` | sgpc, medium, taksal, buddhaDal; default sgpc | on change |
| `learnProgress` | JSON map: bani ID as text to `{last, learned}` (rows) | when a take starts; when a line is learned |
| `hasSeenNotChecked` | true once shown | when that text leaves the screen |

Learn's rows are places in the bani, not tied to a voice, so progress carries across voices.

**Files** (Application Support): `Audio/` (not backed up), `Models/` (not backed up), `Voices/` (backed up). Background tasks live in iOS's own store, with their details in each task's description. Not kept: the model's download progress, Find by listening's results, Not checked words.

***

## J. Every number (speech features)

| What | Value | Where |
|-|-|-|
| Sample rate, channels | 16,000 Hz, mono, 32-bit float | KirtanModel:12 |
| Model window | 30 s, 480,000 samples | KirtanModel:13 |
| Frames, pieces | 751, 256 plus the blank (last) | the package; KirtanModel:53 |
| Microphone buffer | 4,096 frames | KirtanListener:193; LearnLesson:342 |
| Listening: step, first look, longest | 5 s, 10 s, 120 s | KirtanListener:25-27 |
| Likely: lead over the second | more than 0.10 | KirtanSearch:36 |
| Search: lines, shabads, long shabad, neighborhood | 300, 80, 48, 8 | KirtanSearch:32 |
| Search: common triple | over 4% of lines | KirtanSearch:33 |
| Search: jump to a line, to a word, smallest divisor | 0.8, 2.0, 10 | KirtanSearch:34 |
| Search: fewest letters | 3 | KirtanSearch:80 |
| Heard word repeated in a row | 2 at most | KirtanSearch:119 |
| Learn: Right | 0.45 or less | LearnScorer:30 |
| Learn: longest line taught | 28 s | BaniReaderView:74 |
| Learn: longest take | smaller of 29 s and 2 x line + 3 s | LearnLesson:241 |
| Learn: voice stops | line length + 0.15 s | LearnLesson:211 |
| Learn: skip expected, ignore heard, split word | 0.9, 0.7, 0.1 | LearnScorer:50-58 |
| Family: window, hop | 30 s, 25 s | FamilyVoiceTimer:25-26 |
| Family: words kept from a window | 2.5 to 27.5 s | FamilyVoiceTimer:85-88 |
| Family: good word, line bar | 0.45, 0.45 | PaathTiming:27-28 |
| Family: words matched in a line | at least half | PaathTiming:208 |
| Family: pad round a line | 0.25 s | PaathTiming:30 |
| Family: least heard | 25% of expected | PaathTiming:368 |
| Family: largest grid | 11,000,000 cells | PaathTiming:371 |
| Family: word share, gap, shortest word | 0.5, 0.05 s, 0.15 s | PaathTiming:31-33 |
| Family: longest row | 120 s | PaathTiming:449 |
| Family: "Ready" wording | at least half of the lines lit | AddFamilyVoiceView:388 |
| Recording format | AAC, 44.1 kHz, mono, 64 kbps | FamilyVoiceStore:257 |
| Space kept free | 300,000,000 bytes | KirtanModelStore:51; DownloadsView:263 |

***

## 1. iOS-only pieces

| iOS piece | Used for | Behavior to keep on Android |
|-|-|-|
| AVQueuePlayer with two items | Next recording buffered before this one ends | No gap between banis. A failed item must stop there and not skip on. A book is up to 1,430 items, with timings loaded one recording at a time. |
| `.timeDomain`, `defaultRate` | Pitch and speed | Natural pitch from 0.25x to 2x; the speed survives a pause and the lock screen's Play. Check 0.25x by ear. |
| Periodic observer, 0.1 s | Lighting | Read the position about ten times a second while the screen shows it, and still save the place every 5 seconds with the screen off. |
| Session mode spokenAudio | A navigation prompt pauses the paath instead of lowering it | Pause, not duck, on a short focus loss, and resume only if it was playing. |
| `.shouldResume` | After a call | The temporary kind of focus loss resumes. A lasting one doesn't. |
| Route change, old device gone | Headphones out | Pause on "becoming noisy". |
| Now Playing and remote commands | Lock screen | A media session with 15-second skips and scrubbing; next and previous only in sets; the clock stopped while buffering; the title changing with the ang. |
| Background audio mode | Phone locked | A media playback foreground service. |
| Background URLSession | Whole voices, the model | Goes on when locked, survives the app being closed, Wi-Fi only, wakes to finish. iOS retries timeouts by itself; Android code must. |
| `allowsExpensiveNetworkAccess` | Wi-Fi only | An unmetered network. A hotspot counts as metered. The model also refuses Low Data Mode (Data Saver). |
| `volumeAvailableCapacityForImportantUsage` | Free space | It counts space iOS could clear. Android's allocatable bytes is the nearest. |
| Excluded from backup | Audio, Models | Leave both out of Auto Backup and of phone-to-phone transfer rules as wanted. |
| iCloud backup of `Voices` | Family recordings can't be lost | **No direct twin.** Android's Auto Backup holds 25 MB per app, about 52 minutes at 64 kbps, and past that it stops backing up. The approved words promise a backup, so this needs a decision and new words. |
| Core ML | The model | A new runtime and a new file with new checksums. "Compiling" may not exist. Check for all-zero output with low-precision math. |
| AVAudioEngine tap, measurement mode | Kirtan from the microphone | The unprocessed microphone source, or voice recognition where there isn't one. No echo or noise processing. |
| Play and record session | Learn | The voice from the speaker, then the microphone, without the voice in the take. |
| Session switched and put back | Listening, recording, Learn | Pause the paath first, give focus back only if nothing plays, never record while it plays. |
| Microphone in the background | Recording goes on when locked | Android needs a microphone foreground service for recording. Listening must stop in the background, so it needs none. |
| Permission changes restart an iPhone app | The refused screen has no retry | On Android the person can come back from Settings with it granted and the app still running: check again on return. |
| AVAudioRecorder | Record, pause, resume, finish | Pausing on a call must be done by the app. A crash in mid-recording loses it, as on iOS (saved only at Finish). |
| `fileImporter`, security-scoped access | Choosing a file | The system file picker for audio. Android can also open Ogg Opus, which iOS can't. |
| AVAudioFile and AVAudioConverter | Reading a stretch, 16 kHz mono, AAC writing | Mix both channels. Take care with the decoder's start delay, since it moves every time. |
| `sandboxReceipt` | Send to Nikhil in TestFlight only | No runtime sign of a testing track. Use a build flag or leave it out. |
| ShareLink | Share a recording | A content link through a file provider, keeping the readable file name. |
| `isIdleTimerDisabled` | Screen on | Keep-screen-on while the shown reader plays, a take or recording runs, or timing works. |
| Combined VoiceOver elements and actions | Lines, marks | Merged semantics, custom actions, state descriptions. |
| UserDefaults seen at once by every screen | Follow, voices | One shared store, so changing the voice in a sheet moves the player. |

**Words that name Apple things** and need Nikhil's OK in new form (from the String Catalog; all 385 keys have Punjabi and Hindi):

- "Listening. Hold your iPhone near the kirtan."
- "No shabad stood out. Try holding your iPhone closer to the sound, then listen again."
- "AmritBani can't open this recording. Try one from Voice Memos."
- "Family voices stay on this %@ and in its iCloud backup."
- "Record someone in your family reciting ... The recording stays on this %@ and in its iCloud backup."
- "AmritBani needs the microphone to listen. Turn it on in Settings, AmritBani, Microphone."
- The language row's two texts about iOS Settings.
- Every text with "this iPhone" filled in from the device ("On this %@", "Remove ... from this %@?", "Free space on this %@").
- The Send to Nikhil note ends "iOS <version>".
- The 128 MB in three messages, if Android's model has another size.

***

## 2. What could be shared with Kotlin tests

**Fixtures in git** (`ios/AmritBaniTests/Fixtures/`, plain JSON):

| File | Holds | The Swift test's tolerance |
|-|-|-|
| `kirtan-search.json` | 40 cases: `clip`, `words` heard, `keys`, `top` three `[shabad, score]` | keys exact; shabads exact and in order; scores 1e-6. Needs `data/app/kirtan.json` |
| `kirtan-model-words.json` | 3 clips: `clip`, `words` | at least 90% of words the same, by position. Needs the model and the WAV clips |
| `learn-scoring.json` | 40 cases: `words`, `heard` (already keys), `costs` (null for unmatched), `planted`, `ref` and `take` times | costs 1e-9 |
| `paath-timing.json` | 120 lines of Japji Sahib and 619 heard words: `romans`, `keys`, `heard` `[word, start, end, key]`, `places`, `windowed` (120 s windows, 20 s overlap), `passes`, `wordStarts`; and the whole recipe on 140 lines, 20 never said: `familyRomans`, `familyRows`, `familyWords`, `duration` | aligners 1e-9; family rows and words 0.011 s |

**Tests written in Swift with their data inside,** easy to carry over: `PlaybackLogicTests`, `BookLogicTests` (page starts, resuming in another voice, the clean-up list), `LearnScorerTests` (tips in order, first letters), `PaathTimingTests.testRisingRunAndEntries`, the decoder test in `KirtanSearchTests`, all in `ios/AmritBaniTests/Tests/AmritBaniCoreTests/`.

**The built data itself** (`data/app`, not in git, made by `scripts/build_app_data.py`): `DataDecodeTests` checks every file, that each timing row points at its own line, that starts rise, that word counts match the text in both scripts, and that each word lasts at least 0.099 s. The same checks in Kotlin would prove the reading and the word splitting.

**On this Mac only, not in git** (`data/raw/`): the ONNX models; `kirtan-trial/clips` (WAV, 16 kHz mono 16-bit); `audio/khalis` (the daily recordings, for the whole Learn chain); `kirtan-bench` and `kirtan-youtube`.

**Accuracy to match with a new runtime** (`scripts/trials/2026-12-01-kirtan/`): `bench-coreml.json` (right shabad first in 537 of 662 checks), `sure.json`, `youtube.json`, `paath_timing.json`. In `2026-12-01-learn/`, `learn_trial-strict.json`.

**Not covered by any test:** PlaybackService, DownloadStore, KirtanModelStore, KirtanListener's loop, LearnLesson's phases, LearnProgress, FamilyVoiceStore and FamilyRecorder. Their rules exist only in the code and here.

**Traps when porting the plain logic:**

- Swift's `split(separator: " ")` drops empty pieces. Kotlin's `split(" ")` keeps them.
- `PaathTiming.round2` rounds halves away from zero. Kotlin's `round()` rounds halves to even. The search's ranking is the other way round: halves to even (KirtanSearch:88).
- `Int(...)` cuts toward zero (the band and pace sums).
- Break accents with NFKD and drop marks with a combining class above 0. Don't use a locale for lowercase.
- Map order: Swift sorts wherever order could matter. Keep those sorts, with their tie rules.
- The aligners' ties go to the first move tried, by a strict "less than". Keep the order of the moves.
- Use 64-bit floats in the search and aligners.
- JSON keys are snake_case in audio.json and the books; a timing row mixes whole numbers and decimals.

***

## 3. Possible bugs in the iPhone app

"Confirmed" means the code plainly does it. None was run.

**Downloads**

1. **Confirmed. The Downloads line counts only finished files.** See D6. It can sit at zero for minutes on a whole book, then jump.
2. **Confirmed. Every file of a voice or book is started at once,** so few land until late, and Stop keeps almost nothing (DownloadStore:161-167). See D6.
3. **Confirmed. A quick Stop can miss downloads.** Tasks still being made when Stop is tapped download in full, and the row shows Downloading again (DownloadStore:161-193). Rare.
4. **Confirmed. A failed file is dropped without a word or a retry** (266-269, 312-314). A book can end a few recordings short; the row just says "x of y" and Download.
5. **Confirmed. A whole-voice download can end one recording short.** It leaves out the file the play-ahead downloader is fetching (155). If the person then plays something else, that fetch is cancelled (92-94), and nothing fetches the file. The row goes back to Download.
6. **Confirmed. Remove doesn't stop the play-ahead downloader** (197-204). If the voice being removed is playing in a set, its files come back one by one.
7. **Confirmed in the code, needs very quick timing. A download started as the screen opens can vanish from the queue.** The listing asked for on opening replaces the whole list when it comes back (58-59; DownloadsView:104). The files still download, but the row offers Download, and a second tap fetches them twice. ShirdiVani hit this in the Simulator.
8. **Confirmed. Learn says "Waiting for Wi-Fi" while on Wi-Fi,** when the voice's recording is one that Downloads is fetching. It treats "queued" as "waiting" (LessonView:101).
9. **Confirmed. Changing the voice or length of a paused bani starts a download** of the new recording, on any network. `load` always orders downloads (PlaybackService:180; ContentView:217). The sets review says paused changes no longer do this; that's true only for sets.

**Family voices**

10. **Confirmed. A family recording that is timed while it's loaded in the player stays dark.** At launch, pending recordings are timed in the background. If the person is playing that one, the bar changes to line buttons when the timing is done, but the player still has no timings: nothing lights, a tap on a line does nothing, Next does nothing, and **Previous jumps to 0:00** (PlaybackService:370-393, 408-413; nothing refreshes the loaded item). Loading something else and coming back fixes it.
11. **Suspected. The timing retry at launch may be skipped.** It needs the line index, which loads at the same time, and it doesn't wait (AmritBaniApp:42-44; DataService:96, 134; FamilyVoiceStore:152, 179). If the index isn't in yet, the retry fails silently until the next launch. The test aid beside it does wait, "the text index loads after launch" (FamilyVoiceDebug:15).
12. **Confirmed in the code, effect suspected. Nothing stops the paath from starting during a family recording.** Find by listening and Learn watch the player. The recorder doesn't (FamilyRecorder). Play from the lock screen or AirPods would leave the paath "playing" under the microphone, perhaps silent, then audible when the recording ends.
13. **Confirmed that nothing cancels it, result suspected. Closing the sheet while a chosen file is being brought in still saves it** (AddFamilyVoiceView:295-306, 429-434). After agreeing to Replace, the old recording is replaced although the person closed the sheet.

**Playback and Learn**

14. **Confirmed, may be intended. After a set or book ends, Play starts its last recording again,** not the set (PlaybackService:554-568, 340-344).
15. **Confirmed. "Learn from here" on a line after the last teachable one opens the lesson at the first line** (BaniReaderView:98, `?? 0`).
16. **Suspected, a narrow race. An old item's failure could stop a new recording.** The failure is handed on a moment later without checking that the item is still the current one (PlaybackService:476-488).

**Small**

17. **Confirmed.** Stopping during Find by listening's first look can say "No shabad stood out" before any answer came, since the seconds are counted before the look ends (KirtanListener:148-160; FindByListeningView:166).
18. **Suspected (by arithmetic).** The model is 128,976,654 bytes, which iOS's formatter should show as "129 MB" in Downloads, beside texts that say 128 MB.
19. **Suspected, needs very quick hands.** If the bani's lines haven't loaded when a recording is timed, the count is 0 of 0, and since "timed" needs at least one lit line, that voice plays dark for good (AddFamilyVoiceView:360; FamilyVoiceStore:34, 162).
20. **Suspected, very quick double tap.** Start tapped twice could begin two recorders (FamilyRecorder:34-50; AddFamilyVoiceView:264).

**Docs that don't match the code:** the test plan says the paath "plays again after" Find by listening; it doesn't. Spec 3.6's button to hear the nearest length isn't built.

***

## 4. Not determined

- **What iOS really does with 1,430 tasks at once**, and whether any fail by timeout. Reading can't settle it.
- **Whether bug 11's race is ever lost** on a real phone.
- **What the lock screen shows** when both 15-second skips and next and previous are on in a set. The code expects the skips to show and the others to serve headphones and cars (PlaybackService:619-621). No written result was found.
- **The model's speed and memory on an iPhone** for a 30-second window. Only the 36-second timing (1.7 s) is written down.
- **How far the ONNX file and the Core ML package differ on recited paath.** The kirtan benchmark is close (542 against 537 of 662). The paath timing trial ran on the ONNX file; the app ships the Core ML one.
- **How the Learn bar (0.45) does on a real learner.** One take was logged. It was set on trained reciters.
