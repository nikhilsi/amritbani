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
