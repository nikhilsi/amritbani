# Promise check, December 31, 2026 (iPhone 1.2, build 8)

**What came of it:** all nine findings were fixed or answered the same evening, and the privacy page was published before the app was sent. The answers are S1 to S13 in [the review](../reviews/2026-12-31-record-shabad-review.md).

Layer C in the [test plan](test-plan.md). What changed since 1.1 is in [release-1.2.md](../release-1.2.md). Each sentence was read against the iPhone code on main. Nothing was run for this check: a test named here is the one that covers the line, and the two marked "phone" are in PhoneTests, run on an iPhone 18 Pro Max the same day.

"Sometimes" means the line is true only some of the time. What each one needs is under Findings.

## What's New and the TestFlight note (whats_new_1.2.txt, testflight_what_to_test.txt)

The two have the same lines.

| Line | True? | Proof |
|---|---|---|
| You can now record kirtan | Yes | testRecordingAKirtanThatWasFound, testKirtanInTheRoom (phone) |
| Find by listening has a Record button, next to the shabad being sung | Yes | On every result (FindByListeningView, `row`) |
| The recording starts with what your phone has already heard | **Sometimes** | Finding 1 |
| On any ang, touch and hold a line and tap Record this shabad | Yes | testRecordingFromAPageWaitsForStart. All 128,499 lines in both books belong to a shabad, counted in the data |
| You can also choose a recording you already have | Yes | Choose a recording, beside Start. Files that iOS can't open say so |
| The line being sung lights up when you play it back | **Sometimes** | Finding 2 |
| Your recordings are behind the heart at the top | Yes | The heart, then My recordings. testMyRecordings |
| You can rename them and share them | Yes | The "..." menu. testMyRecordings covers Rename |
| A phone call in the middle no longer loses the part before it | Yes | testAnInterruption and testAnInterruptionFromAPage (phone), with another app taking the sound. A real call wasn't tried |
| A recording is kept if the app closes in the middle | Yes | testARecordingSurvivesTheAppClosing, testFromAPageAndClosedInTheMiddle (phone). It's saved at the next launch |
| Share Beta Feedback, support@amritbani.app | Yes | TestFlight's own; the address is the one in About |

Not said anywhere: Family voices has left Settings (finding 3).

## App Store description

One line is new. The others are as they were on December 30, and nothing they speak of changed but where family voices are listed.

| Line | True? | Proof |
|---|---|---|
| Record live kirtan or a shabad recited at home | Yes | From Find by listening, and from any ang |
| Play it back and follow along, line by line | **Sometimes** | Finding 2 |
| The line being recited lights up, word by word | Yes | For the app's reciters |
| The whole app works in English, Punjabi or Hindi, menus included | Yes | Every text in the Swift files is in Localizable.xcstrings with both, and so is every name from the data |
| Over a hundred banis; two books; reading without the internet | Yes | 104 banis, all in the app |
| Most daily banis have several reciters; the Granth has two | Yes | Seven of nine have three or four |
| Several translators in three languages; Punjabi word meanings | Yes | Two, two and three |
| Four color themes, traditions' lengths, speed, downloads, places, Search, favorites, Hukamnama | Yes | Unchanged since 1.1 |
| It keeps playing with the phone locked, in other apps and in the car | Yes | Unchanged since 1.1 |
| Record anyone reciting a bani; children can learn from it | Yes | Learn uses the voice once its lines are timed |

## Review notes

| Line | True? | Proof |
|---|---|---|
| A recording goes on with another app open | Yes | testKirtanInTheRoom (phone) |
| ... or the phone locked, until they tap Finish | **Not proven** | Finding 4 |
| The microphone is used only when the user taps, for four things | Yes | Find by listening, a shabad, a family voice, Learn. No other code turns it on |
| One 128 MB Core ML speech model file | Nearly | Finding 9 |
| Record next to a result, or Record this shabad and Start; Finish, then Save | Yes, with a step left out | Finding 5 |
| On the device and in its iCloud backup | Yes | The Voices folder isn't kept out of the backup |
| Under My recordings, behind the heart | Yes | FavoritesView |
| Family voices, Learn, Photos | Yes | Unchanged. In Learn only the place reached is saved, no sound |

## Help, About and the microphone permission

| Line | True? | Proof |
|---|---|---|
| Help, My recordings: when Find by listening finds the shabad, tap Record | Yes | As above |
| Or touch and hold a line on any page | **Sometimes** | Finding 8 |
| Your recordings are behind the heart at the top | Yes | As above |
| Help, Family voices: AmritBani lights up each line as they recite | **Sometimes** | Finding 2 |
| Help, every other entry | Yes | Unchanged since 1.1. Sets, speeds, the SGPC length and the four themes were compared with the data and the code again |
| About, Privacy: your settings, places and recordings stay on your phone | **Sometimes** | Finding 6 |
| About, Privacy: three uses of the internet: recordings, the Hukamnama, the download | True, and easy to misread | Finding 6 |
| About, the rest | Yes | Unchanged since 1.1 |
| Microphone permission | Yes | Kirtan, paath and Learn are all there is. The project file and the three languages agree |

**iPad:** every new text that names the device says iPad there, in the three languages. **Punjabi and Hindi:** the new texts say what the English says, but for finding 6, where both say "only".

## Privacy page (websites, amritbani/public/privacy.html)

Edited, not published yet.

| Line | True? | Proof |
|---|---|---|
| Nothing collected; no accounts, ads or analytics | Yes | No such code; the privacy manifest says the same |
| Anything you record stays on your phone; deleting the app deletes it | Yes | Application Support/Voices |
| On an iPhone, what you record is in the backup too; downloads never are | Yes | Downloads and the model are kept out of it |
| Three uses of the internet | Yes | The only addresses in the code are audio.amritbani.app and BaniDB |
| One file, 128 MB on iPhone; your own recordings and Learn use it too | Nearly | Finding 9 |
| AmritBani listens only when you ask it to | Yes | As in the review notes |
| Nothing it hears leaves your phone; what you record stays unless you share it | **Sometimes** | Finding 7 |
| Photos | Yes | Unchanged |
| Any change will show on this page first | **Not yet** | Finding 7 |

The Android half wasn't checked here.

## release-1.2.md

| Line | True? | Proof |
|---|---|---|
| The recording starts with the 30 seconds already heard | **Sometimes** | Finding 1 |
| Each line and word lights as it's sung, repeats included | **Sometimes** | Finding 2 |
| My recordings: play, Rename, Share, Remove; on Home once there is one; family voices there and not in Settings | Yes | FavoritesView, LibraryView, SettingsView |
| A call; a save that fails; iOS closing the app | Yes | As above, and testASaveThatFailsKeepsTheRecording |
| Learn no longer risks closing the app when EarPods go in | By the code, not tried | A new audio engine for each take |
| 106 logic tests, 28 walk-throughs, five phone tests | Yes | Counted |
| Not checked by hand: headphones, a live kirtan | **Incomplete** | Finding 4 |

## Findings

| # | What's wrong | Needs |
|---|---|---|
| 1 | **The start of a recording.** What was heard is carried over only while Find by listening is still listening. It stops after two minutes, on Stop, and on a call. The Record buttons stay on screen, and a recording started then begins at the tap. It's also the last 30 seconds at most. | Text, in What's New, the TestFlight note and release-1.2.md. For example: "Tap it while the app is listening, and the recording starts with up to 30 seconds it has already heard." |
| 2 | **The lit lines.** In the trial one kirtan was lit 68% of the time and a noisy hall about 81 to 84%. The app has its own words for a recording that's under half lit. A phone without the 128 MB download lights nothing until it has it. | Text, in What's New, the TestFlight note, the description and release-1.2.md: "most lines". Help and the Add a family voice sheet say "each line" since 1.0 and can wait |
| 3 | **Family voices moved.** Someone with family voices from 1.1 will look in Settings, and no text says where they went. | Text, in What's New: "Your family voices are there too, no longer in Settings." |
| 4 | **The phone locked.** The code is right for it (the audio background mode, an open recording session, and a file that can be written while the phone is locked), and another app in front was tried. The locked phone wasn't. The test plan and the spec list it as still to check; release-1.2.md doesn't. A call also pauses a recording before Finish. | A try on a phone, or release-1.2.md saying it's unchecked. Text in the review notes: "until they tap Finish or a call pauses it" |
| 5 | **After Save, without the download,** a reviewer who records from an ang gets a screen asking for 128 MB, which the notes don't mention. | Text, in the review notes |
| 6 | **About, Privacy.** "Your recordings stay on your phone" is followed by "the app uses the internet for three things only: recordings". The second means the reciters', and reads as the user's own. Before 1.2 the first said "family voices". It also leaves out the iCloud backup that My recordings names, and the Punjabi and Hindi say "only on your phone". | Text, in three languages: "the reciters' recordings", and "on your phone and in its backup" |
| 7 | **Privacy page.** What's recorded also goes into the iCloud backup, as the page says higher up. And the page promises to change first. | Text: "What you record stays on your phone and in its backup, unless you share it." Publish it before 1.2 is released |
| 8 | **"Any page" in Help.** Record this shabad is on angs and Dasam Granth pages. A bani's screen, today's Hukamnama and a recording's own screen don't have it. | Text: "on any ang". Small |
| 9 | **"One file", "128 MB".** It's four files, 128,976,650 bytes, so 129 MB. | Text, or leave it. Small, and the same since 1.0 |

No finding needs a code change for a promise to hold.
