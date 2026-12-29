# Trial: the kirtan model on Android (Dec 28, 2026, #675)

The question: Find by listening, Learn and family voices all use a Core ML copy of the kirtan model, which only Apple devices run. How does the same model run on Android, and does that need a new library?

## The libraries

Android has no built-in twin of Core ML, and nothing in Jetpack or AndroidX runs a model file. Its own low-level interface (NNAPI) is deprecated. So a library is needed. Two were tried, at the newest stable versions that day:

| | LiteRT 2.5.0 | ONNX Runtime 1.32.0 |
|---|---|---|
| Made by, license | Google, Apache 2.0 | Microsoft, MIT |
| Adds to the download, 64-bit phone | 2.6 MB | 13.7 MB |
| Lowest Android | 7 | 7 |
| 16 KB pages | ready | not checked |
| Model file | converted here, 171 MB | the original 8-bit file, 184 MB |
| One 30-second window, one processor core | 1.1 to 1.3 s | 2.4 s |
| The same, four cores | 0.7 to 1.9 s | 0.7 to 1.2 s |

The times are from emulators on this Mac, whose processor is much faster than a phone's.

## Does it hear the same?

On the public benchmark, the 662 checks of the Dec 1 trial (`bench.py`, `bench-litert.json`):

| Copy | Right shabad first | In the top three | Highest lead on a wrong answer |
|---|---|---|---|
| LiteRT, 8-bit weights | 539 (81%) | 549 (83%) | 0.139 |
| Core ML, the iPhone's (kirtan-v2) | 537 (81%) | 548 (83%) | 0.139 |

Three wrong answers led by more than 0.10, the bar for "Likely". The iPhone's copy has two.

## On Android

A throwaway app (`TrialActivity.kt`) ran both libraries on AmritBani's own emulators, Android 17 (2 GB of memory) and Android 8 (2 GB, 48 MB heap). Both worked on both, and wrote the same words from the same half minute of kirtan.

Memory is what to watch. It sits outside the app's 48 MB heap, but the phone still has to have it:

| Peak while running | Android 17 | Android 8 |
|---|---|---|
| LiteRT, weights kept in a file | 687 MB, about 370 MB of it the app's own | 638 to 750 MB, 370 to 393 MB its own |
| ONNX Runtime | 566 MB, about 250 MB its own afterward | 515 MB, about 405 MB its own afterward |

The rest is the model file read in place, which Android can drop and read again.

## On a phone

Nikhil's Pixel 8a (Android 17, Tensor G3, 8 GB), the same evening, LiteRT with its weights in a file. The throwaway app was removed after.

| Processor cores | One 30-second window |
|---|---|
| 4 | 2.2 to 2.6 s (one run of 3.6 s) |
| 2 | 3.2 to 3.7 s |
| 1 | 4.2 to 4.3 s |

It wrote the same words as on the Mac and the emulators. Loading takes under a second. It peaked at 710 MB, about 410 MB of it the app's own, the same as on the emulators.

So on this phone Find by listening can look every 5 seconds as the iPhone does, about 2.5 seconds behind. A 16-minute family recording is 39 windows, about a minute and a half before the lines are placed.

## Decided

LiteRT, with all three features in the first Android release (Nikhil, Dec 28, 2026: full parity, nothing split across releases). It's Google's own, a fifth of the size, and about twice as fast per core.

## Left for the build

- Speed on a cheap phone. The Pixel 8a is a middle one. Find by listening looks again 5 seconds after the last look ends, so a slow phone gets fewer updates, not wrong ones.
- Memory. Decide the least a phone needs for these three features, and hide them below that.
- File size. About 50 MB of the 171 is fixed numbers the flattening step wrote out in full precision. Making those 8-bit too, or working them out on the phone, should bring it near the iPhone's 129 MB.
- Recited paath. The benchmark is sung kirtan. Repeat the timing check of the Dec 1 trial (part 5) with this copy before family voices and Learn use it.

## Files

- `convert.py`: the original model to LiteRT, checked against the original (largest score difference 0.0002 before the weights go to 8-bit).
- `bench.py`, `bench-litert.json`: the benchmark, in parts that run at the same time.
- `TrialActivity.kt`: the code of the throwaway app.

## Recited paath, and a smaller file (Dec 28, later)

Two things were left from the list above: the timing check on recited paath, and the file's size. Both were done on the Mac, with the same LiteRT version as the app (2.5.0), on the processor. The timing check ran through CompiledModel, as the app does; the benchmark ran through LiteRT's older Interpreter, as before. Nothing here has run on a phone or an emulator yet.

### Recited paath

(`paath_timing.py`, `paath-timing.json`.) Part 5 of the Dec 1 trial was run with the original 8-bit ONNX file, not with the copy the iPhone downloads. So the iPhone's copy (kirtan-v2) was run too, on the same recordings: four voices, each reading Japji Sahib and Jaap Sahib, checked against Khalis's hand-made line starts.

| Copy | Median error | Placed lines within 1 s | Lines passing the check | Of those, within 1 s |
|---|---|---|---|---|
| Android (LiteRT) | 0.23 s | 87.2% | 68.5% | 94.4% |
| iPhone (Core ML) | 0.24 s | 87.2% | 69.2% | 94.5% |
| ONNX (part 5, same as on Dec 1) | 0.24 s | 87.2% | 69.4% | 95.1% |

So the Android copy times recited paath about as well as the iPhone's.

The same words were then put through the app's own steps (FamilyVoiceTimer and PaathTiming, in their Python form), which decide which lines light. Two long recordings were added. The hour is the start of Master Darshan Singh Ji's reading of the Sri Guru Granth Sahib. Its answers are our pipeline's line starts, not hand-made ones.

| Recording | Android: lines lit | Of those, within 1 s | iPhone: lines lit | Of those, within 1 s |
|---|---|---|---|---|
| The eight together | 3,262 of 4,762 (69%) | 94.4% | 3,302 (69%) | 94.6% |
| Best of the eight, Giani Gurdev Singh's Japji Sahib | 378 of 385 (98%) | 96.8% | 382 (99%) | 96.3% |
| Worst of the eight, Bhai Rajinderpal Singh's Japji Sahib | 81 of 385 (21%) | 60.5% | 86 (22%) | 69.8% |
| An hour, Master Darshan Singh Ji | 1,000 of 1,052 (95%) | 96.8% | 954 (91%) | 96.0% |
| 87 minutes, Bhai Rajinderpal Singh's Sukhmani Sahib | 31 of 2,018 (2%) | 38.7% | 39 (2%) | 30.8% |

Length isn't the trouble; the voice is. In Bhai Rajinderpal Singh's Sukhmani Sahib the model heard 3,125 of about 10,400 words (3,234 on the iPhone's copy), where Apple's recognizer had heard 9,993. With so few words the long-recording steps lose their place, and most of the few lines they light are wrong. Both copies do this. A family member whose voice the model hears this poorly would get a recording that is mostly dark, with some lines lit at the wrong time. The words heard against the words expected would show it (30% here, 57% on his Japji Sahib, about 72% or more on the other recordings), so the app could say it couldn't time the recording instead.

Not checked: Learn's marking of a lesson, which listens to single lines, not whole recordings.

### The smaller file

The new file is **139.7 MB**, down from 171.0, and it gives the same answers as before: the same scores to the last digit on three test clips, the same result and the same lead on all 662 benchmark checks, and the same words at the same times on the nine recordings both were run on (the eight and Sukhmani Sahib).

What the 50 MB was: each of the model's 17 layers multiplies one shared table of positions by its own small set of weights. Neither depends on the audio, so the flattening step worked out all 17 products and stored them. `convert.py` now takes them back out and stores the table and the weights, and the phone does the multiplying. The position weights stay in full precision. The file uses the same kinds of operators as before.

Getting to 130 MB or below means rounding the position numbers. Four ways were tried, and each missed the bar of 3 clips:

| Copy | Size | Right shabad first | In the top three | Highest lead on a wrong answer | Wrong answers over 0.10 |
|---|---|---|---|---|---|
| The first copy | 171.0 MB | 539 | 549 | 0.139 | 3 |
| **Kept: tables worked out on the phone, position weights in full** | **139.7 MB** | **539** | **549** | **0.139** | **3** |
| The same, position weights 16-bit | 130.8 MB | 533 | 547 | 0.133 | 3 |
| The same, position weights 8-bit | 126.4 MB | 537 | 545 | 0.115 | 2 |
| Tables stored, 8-bit, with 8-bit math | 132.1 MB | 537 | 544 | 0.139 | 3 |
| Tables stored, 8-bit, with full-precision math | 132.1 MB | 537 | 545 | 0.139 | 3 |
| For comparison: the iPhone's | 129 MB | 537 | 548 | 0.139 | 2 |

The 16-bit copy rounds the least and still lost the most first places, so these small differences look like chance. The checks that changed are ones where the top two shabads were nearly tied (a lead of about 0.10 or less). The 126 MB copy missed by one clip and is about as good as the iPhone's, on recited paath too (69% of the eight's lines lit, 94.6% of those within a second). If 13 MB matters more than identical answers, it's the one to take: in `convert.py`, drop the rule for names that start with `position/`.

The first copy's tables were in full precision by accident. The rule meant to leave out only the filter bank matched the first part of a step's name, which every step shares, so it left out every matrix step. That's fixed.

What it costs, on the Mac, with the weights kept in a file as the app does:

| | First copy | New copy |
|---|---|---|
| One window, one core | 0.49 to 0.58 s | 0.52 to 0.62 s |
| One window, four cores | 0.25 to 0.32 s | 0.26 to 0.30 s |
| Peak of the program's own memory | 420 to 427 MB | 430 to 435 MB |
| The weights file LiteRT writes on first use | 115 MB | 133 MB |

So the download shrinks by 31 MB, but the space used on the phone only by about 13 MB.

The new file's SHA-256 is `261a2cadd2afa679034141e365d42028a2a624f99bb8b82c718d09f5dd4c8972`, and its size is 139,688,432 bytes. It was made by the last two steps of `convert.py` from the full-precision files its earlier steps had written that evening. Those earlier steps weren't run again.
