# Spec review: November 28, 2026

**Reviewer:** an independent agent (Claude Opus), given the spec, the trial scripts, GitaVani's code and read-only access to BaniDB and Khalis's audio lists. It was told not to raise licensing (Nikhil's call) or scale. It made 27 read-only requests and edited nothing.

**Result:** 25 findings: 3 blockers, 15 should-fix, 7 nits. All 25 accepted. The spec was revised the same day (`docs/spec.md`).

**Checked before accepting:** the three blockers and the line-count nit were re-checked against the live data by the author:

- Japji's first line is verse ID 12 in bani 2 and verse ID 1 on ang 1, with identical text.
- Ang 1430's last line is verse ID 60,403.
- Bhai Rajinderpal Singh's Rehras timing file has 307 entries whose positions run 1 to 540, jumping from 318 to 487. BaniDB's Rehras has 530 lines (309 at SGPC length).
- The spec's build order did have no step that produced audio or timings.

---

## Blockers

**1. Bani lines are not book lines.** Bani lines have their own IDs and no book source. Some lines exist only in banis (Ardas, titles, headings).  
*Answer:* Accepted. One line ID everywhere: the book verse ID. The build maps every bani line to its book line by page, text and order, trying Sri Guru Granth Sahib Ji and then the Dasam Granth. Bani-only lines are declared in `library.json` and get their own ID range. The validator rule now reads "resolves to a book line or a declared bani-only line".  
*Fixed in:* spec 2, 4.2.

**2. Khalis timing files don't key to BaniDB line numbers. Rehras is off by 33.** Khalis's `text` is a position in its own copy of the bani. The files also repeat lines and skip headings.  
*Answer:* Accepted. The import treats positions as positions and proves each of the 27 tracks by content with our alignment. Rehras's map comes from our alignment. Repeats are allowed in our format, and untimed lines must be headings. A track fails the import below the calibrated pass bar.  
*Fixed in:* spec 4.4, 4.2 (`import_timings.py`), 6 step 4.

**3. No step produces the audio or timings the milestones need.**  
*Answer:* Accepted. Two new steps. Step 4 covers the daily banis (Khalis fetch, calibration, import, R2 bucket and upload on Nikhil's go) and comes before the first milestone. Step 7 covers the whole books (download on Nikhil's go, convert, part and ang starts, timings, upload) and comes before book playback. The audio scripts are named in 4.2.  
*Fixed in:* spec 4.2, 6.

## Should fix

**4. Whole-book audio had stale text and no acceptance bar.**  
*Answer:* Accepted. 3.3 and 4.3 now match the decision: Master Darshan Singh Ji for both books, Prof Sethi as the alternate. Hosting is about 420 MB plus roughly 7 GB. Lines that fail the check don't light up, and the screen follows by shabad. Hour-long parts: the first minute's transcript finds the part's start, then 10-minute windows overlap by a minute. The alignment keeps one row at a time to fit an hour in memory.  
*Fixed in:* spec 3.3, 4.3, 4.4.

**5. Lengths and voices didn't line up, and there was no fallback rule.**  
*Answer:* Accepted. 4.3 maps Khalis's short, medium, long and xlong to SGPC, Medium, Taksal and Buddha Dal, with the length-by-voice table. 3.6 has the rule: play the first voice that has the length and say so; with no voice at that length, show the text with "No recording at this length" and offer the nearest length. 3.6 also states that Rehras and Sukhmani have one voice at SGPC length.  
*Fixed in:* spec 3.6, 4.3.

**6. Downloads in Caches, big downloads, first play.**  
*Answer:* Accepted. Downloads go to Application Support, excluded from backup. Whole-book downloads use a background session, after a free-space check. The first Play streams from R2 while downloading. Starting a set downloads the set. Offline with nothing downloaded, the app says so and the text stays readable.  
*Fixed in:* spec 3.6, 4.3, 5.

**7. AVQueuePlayer as the queue.**  
*Answer:* Accepted. `PlaybackService` holds the playlist in plain Swift. AVQueuePlayer holds only the current and next tracks.  
*Fixed in:* spec 5.

**8. Speed and remote-control details.**  
*Answer:* Accepted. `.timeDomain` on every item, `defaultRate`, the Now Playing rate updated on speed changes, resume only on `.shouldResume`. Skip is 15 seconds on the lock screen. In the app, Previous and Next move by line, and by bani in a set. 0.25x and 0.75x get checked by ear on the phone.  
*Fixed in:* spec 3.3, 3.5, 5.

**9. Seeking in hour-long MP3s.**  
*Answer:* Accepted. Every non-Khalis file is converted to AAC `.m4a` at a constant bitrate, and the timing tool runs on the converted file.  
*Fixed in:* spec 4.2.

**10. Section-sized JSON, and no design for Search.**  
*Answer:* Accepted. One file per ang and per Dasam page, a line index, and a search index (first letters, Roman letters, English words) built by the pipeline.  
*Fixed in:* spec 3.1, 4.2, 5.

**11. The Gurmukhi font isn't named.**  
*Answer:* Accepted. Sant Lipi (Shabad OS, SIL OFL), bundled as a resource. The validator lists every character in the data, and step 2's done condition includes a page that shows them all drawn correctly.  
*Fixed in:* spec 3.2, 5, 6 step 2.

**12. Library metadata has no source.**  
*Answer:* Accepted. A hand-made `scripts/data/library.json` holds Dasam Granth composition start pages, bani groups, the sets and the declared bani-only lines. It holds no Gurbani text, so the no-hand-edits rule stands. Page 1428's appended compositions show as their own section, "Further compositions", listed by shabad.  
*Fixed in:* spec 3.1, 4.2.

**13. No data versioning.**  
*Answer:* Accepted. Everything is keyed by line ID. The bundle carries a data version and fetch date. On a new fetch, the validator reports added, removed and changed lines and stops when a timed line changes.  
*Fixed in:* spec 4.1, 4.2.

**14. The per-line check can pass wrong timings.**  
*Answer:* Accepted as design inputs. The bar is calibrated against Khalis's own timings (4 Japji and 4 Jaap recordings). Lines with fewer than half their words matched fail. Short lines are checked in pairs, with the inner boundary judged by the calibrated start error. Our format allows repeats and marks guessed lines.  
*Fixed in:* spec 4.4.

**15. Learn's reuse doesn't carry over as described.**  
*Answer:* Accepted. 3.7 lists what Learn's own spec section must settle: one line as the practice unit, downloading the track first, scoring through BaniDB's Hindi letters with rules reviewed for Gurbani, parsing the Punjabi word meanings, stopping playback when Learn opens, and an iPhone trial. Learn is offered only on lines whose timing passed.  
*Fixed in:* spec 3.7.

**16. GitaVani reuse is thinner than section 1 said.**  
*Answer:* Accepted. Section 1 now says the player, the following reader and the timing pipeline are new code, and why. The share card is rebuilt. Each theme gains a highlight colour, checked for contrast.  
*Fixed in:* spec 1, 3.2, 3.8, 5.

**17. Recordings without timings.**  
*Answer:* Accepted. For untimed recordings, tap-to-play and Follow are hidden and Continue resumes by time.  
*Fixed in:* spec 3.3.

**18. Done conditions and tests.**  
*Answer:* Accepted. Steps 1 and 3 are done on an automated decode test plus a named reading list on Nikhil's phone. Section 7 adds the missing tests. The playlist, line lookup, length filter, voice fallback and place restore live in plain Swift so a test package can compile them.  
*Fixed in:* spec 6, 7.

## Nits

**19. Hukamnama failure isn't covered.**  
*Answer:* Accepted. The app fetches today's shabad IDs, shows the text from the bundle, keeps the last one with its date, and says which day it is for. *Fixed in:* spec 3.1.

**20. Line counts are low.**  
*Answer:* Accepted, after checking verse ID 60,403 on ang 1430. Updated to about 60,400 and 67,700 lines and about 185 MB installed. The decision to ship the books inside the app stands. *Fixed in:* spec 4.1.

**21. Duplicate translations.**  
*Answer:* Accepted. The build drops a translator key whose text is identical to another. *Fixed in:* spec 3.6, 4.2.

**22. Visraam has three schemes.**  
*Answer:* Accepted. We use `sttm`. *Fixed in:* spec 3.2, 4.1.

**23. Saved places.**  
*Answer:* Accepted. Restore by line after a voice or length change. Save on pause, interruption and going to the background. *Fixed in:* spec 3.4.

**24. Accessibility.**  
*Answer:* Accepted. A margin bar alongside the highlight colour, Reduce Motion respected, and VoiceOver labels from the Roman letters. *Fixed in:* spec 3.2.

**25. Stale docs.**  
*Answer:* Accepted. NOW.md and README updated in the same commit.

## Not checked by the reviewer

The R2 free-tier figures (the author checked Cloudflare's pricing page on Nov 28), Dukh Bhanjani's shabad list, the whole-book file formats (now converted to AAC regardless, finding 9), Aarti's lengths (not in our sets), and 22 of the 27 Khalis timing files (all 27 get the content check in step 4).
