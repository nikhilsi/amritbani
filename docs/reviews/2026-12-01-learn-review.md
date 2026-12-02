# Learn review (Dec 1, #645)

An independent review of Learn (commits 3605a0c, 3db8b0f). The reviewer read the code cold and ran the Swift tests (74 pass, the chain test giving 185 of 233 Right and 10 of 10 planted words caught). They compared the scorer's strict alignment with the trial's Python on 509 cases, among them empty words, empty takes, one word and random noisy takes. All 509 matched. The rest came from reading the code. Each finding and what was done about it:

## Must fix

1. **A line with no checkable word could be "learned" by saying nothing.** When every word was Not checked, any take, a silent one included, got "All words right", and a take from memory marked the line learned. **Fixed:** all right needs at least one word checked and right. A take with no words in it gets its own tip, and a line with nothing checkable says so instead of passing. New words, approved by Nikhil on Dec 1: "AmritBani didn't hear that. Try again, a little closer to your iPhone." For a line with nothing checkable, the approved Not checked note shows.

## Should fix

2. **Next line could overlap a line still getting ready.** A quick double tap could score line B with line A's Not checked words, play twice, and run two predictions on one model. **Fixed:** Next waits while a line gets ready. Each line's preparation can be cancelled, and it only applies to the line still showing. The model runs one prediction at a time whoever asks. The marks are read with a bounds check.
3. **Nothing watched the main player during a lesson.** An AirPods press could resume the paath under the microphone. **Fixed:** the paath is paused again and any take is thrown away, as Find by listening does. Not fixed: in a set's player, an AirPods double press that moves to the next bani closes the lesson. The lesson cleans up as it closes, and the set plays on.
4. **A catalog recording that couldn't download showed a bare spinner for five minutes.** **Fixed:** the download shows its progress ("Downloading, n%"), says "Waiting for Wi-Fi" when the background session holds it, and gives up at once when it ends without the file. Opening Learn still replaces the play-ahead downloads, as playing does. Playback queues them again.
5. **Closing during start-up didn't stop it,** and leaving the app while a line got ready still played it. **Fixed:** start-up checks after every wait. Closing cancels the line in preparation. A line doesn't play when the app is in the background.
6. **Progress counted a line as soon as it opened,** so each open and close skipped a line. **Fixed:** a line counts once it's recited. Learn reopens on the last line recited until it's learned, then moves on, and the button says Learning only after a take.
7. **Another voice or length restarted Learn at the top.** **Fixed:** it opens at the next row after the last one reached.
8. **The microphone permission line didn't mention Learn.** **Changed:** Nikhil asked for it shorter and without "The sound stays on your iPhone". Approved by him on Dec 1: "AmritBani uses the microphone to find a shabad from kirtan, record paath, and hear you recite in Learn." Punjabi and Hindi updated.
9. **Help said "beside Play",** but the button sits under Play, beside the voice. **Changed:** "Tap Learn near Play." (Nikhil's word, Dec 1.)

## Nits

10. **A damaged model failed every time.** **Fixed:** it's removed, so the next try downloads it again, as Find by listening does. A microphone that won't start for one take says so and lets the learner try again, rather than ending the lesson.
11. **Lines over 29 seconds couldn't pass** within the model's 30-second window. **Fixed:** lines over 28 seconds aren't offered in a lesson (7 lines across the banis).
12. **"Didn't finish" came before an earlier slip.** **Fixed:** GitaVani's order. A skipped or slipped word before the end is named first, and "That take didn't finish" shows only when nothing else is wrong. Tests cover it.
13. **Audio edges.** **Fixed:** an engine configuration change ends the take, taking out headphones pauses the voice and throws the take away, and the screen stays on during the lesson.
14. **VoiceOver and text size.** **Fixed:** the mark symbols are hidden from VoiceOver, so it reads only Right, Slipped or Not checked. The microphone's label follows the step, from memory too. The "1 / 12" counter is hidden from VoiceOver. "Learn from here" is a VoiceOver action beside "Play from this line". At large text sizes the Learn button goes under the voice instead of squeezing it.
15. **Text.** The approved words and their translations match. The lesson also reuses approved lines from Find by listening (the model download, "This couldn't start. Try again.", the microphone message, Close). The recording's download now shows the approved "Downloading" line. Tips name the word in Gurmukhi while the marks sit on the Roman words, as the approved example did.
16. **Stale docs.** **Fixed:** the Learn spec is no longer called a draft. Its decisions, its L4 and L7, its questions and what's since settled all say what's done. docs/spec.md 3.7 and step 10 say Learn uses the kirtan model, iOS 17 and one take from memory. listen-spec and family-voice-spec no longer speak of Learn in the future.
