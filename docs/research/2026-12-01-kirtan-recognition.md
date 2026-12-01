# Kirtan recognition: how others do it (Dec 1, 2026, idea #689)

Nikhil asked how other apps run a speech model on a phone, and whether Hugging Face helps. Our own trial (scripts/trials/2026-12-01-kirtan/README.md) found that Apple's on-device recognizer can't hear sung kirtan, and that whisper can. This is what a web search and a read of the main pages found on Dec 1. The numbers are each project's own claims unless noted.

## We're not the first

A small group of Sikh developers is working on this right now. Several have trained speech models on Gurbani and kirtan audio.

- **Kirtan Saathi** (github.com/sethigoldy/Kirtan-saathi). An offline desktop app for Windows, macOS and Linux, released on the Microsoft Store. The code is MIT.
  - Speech: a kirtan-trained IndicConformer model (karansea/indicconformer-stt-pa-ctc-shabad-preview, MIT), int8 ONNX, a 184 MB download, CPU only.
  - Matching: character trigrams plus consonant-skeleton 4-grams over every line. A repeat-tolerant alignment over 10-second windows finds the shabad. Then an HMM tracks the line in 5-second windows.
  - Results: 88.9% on the benchmark below, with no frames on a wrong shabad. Its thresholds were tuned on those same four recordings. 190 ms per 5-second window on a 2-core cloud CPU.
- **"Live Gurbani Tracking"** (arXiv 2607.13457, Karanbir Singh, July 2026). A paper and a reference system.
  - It defines a benchmark: four hand-annotated kirtan recordings, each started at three points. Benchmark code MIT, annotations CC BY 4.0.
  - The reference system scores 57.9%, with 10 of 12 correct shabad locks. It decodes a 10-second window in about 490 ms on one Apple Silicon core.
  - It has an iOS app in TestFlight beta, fully on-device, using INT8 ONNX or Core ML. The app shows the top few shabads for the listener to confirm rather than deciding alone.
  - The reference system's license is CC BY-NC-SA 4.0.
- **Shabad Live** (github.com/iiswaranii/shabad-live), a phase 1 test.
  - By default it uses the phone's own recognizer. For singing, it runs a kirtan-trained whisper on a server; in the browser that was too slow.
  - Its numbers come from synthetic recognizer output. Real kirtan is "unmeasured".
- **Gurbani Sync** (gurbanisync.com). A website that uses the browser's own recognizer: Google's in Chrome, Apple's in Safari. It says kirtan is harder than paath. That matches our trial.
- **Suniai** (suniai.app). A "coming soon" page for iOS and Android with no details.

## The kirtan-trained models

| Model | Base | Trained on | Kirtan error | Paath error | License | Size |
|---|---|---|---|---|---|---|
| surindersinghssj/indicconformer-pa-v3-kirtan | AI4Bharat IndicConformer, 120M parameters | about 480 h: 300 h kirtan, 186 h paath | 59 to 64% of words wrong | 17 to 24% | Apache-2.0 | ONNX int8 among 620 MB to 1.7 GB of exports; training still in progress |
| surindersinghssj/surt-small-v3 | whisper-small | about 660 h: 420 h kirtan, 220 h paath | 55% | 16% | Apache 2.0 | 967 MB, no phone formats yet |
| karansea/indicconformer-stt-pa-ctc-shabad-preview | IndicConformer, CTC | not read | not read | not read | MIT | 184 MB int8 (per Kirtan Saathi) |

A model can get more than half the words wrong and still find the shabad. The rare words it does hear, in order, are enough to match. That's how Kirtan Saathi reaches 88.9%.

## How apps ship a model this size

- **Download on first use.** WhisperKit, the common way to run whisper on iPhone, fetches its model at first run, several hundred MB. Its guide suggests a small model first and the large one later over Wi-Fi.
- **Apple hosts the download.** Since iOS 26, Apple-hosted Background Assets let an app's asset packs, such as model weights, download from Apple's servers apart from the app itself. There's a 200 GB limit per app. Packs are tested in TestFlight before release. This replaces On-Demand Resources, which Apple has deprecated. One developer forum thread reports failed downloads on iOS 26.4 to 26.6.
- **Straight from Hugging Face.** Hugging Face's swift-transformers can download a model from the Hub with progress, resuming and offline caching.
- **Core ML.** A model converted to Core ML runs on Apple's own engine, so the app needs no outside code to run it. The paper's iOS app uses Core ML or ONNX.

## Hugging Face

It's where these models live, free to download. Its hosted inference service would send the listener's audio to a server. The on-device route needs neither that nor an account.

## What this changes for us

- Test the kirtan-trained models on our trial clips, beside whisper.
- Borrow Kirtan Saathi's matching. It's MIT and already measured on kirtan.
- Converting the chosen model to Core ML would let the app run it on Apple's own engine.
- The same models hear paath well (16 to 24% of words wrong). They could also time a family member's recording (#667) where Apple's recognizer struggles.

## Sources

- https://github.com/sethigoldy/Kirtan-saathi
- https://arxiv.org/html/2607.13457v1
- https://huggingface.co/surindersinghssj/indicconformer-pa-v3-kirtan
- https://huggingface.co/surindersinghssj/surt-small-v3
- https://github.com/iiswaranii/shabad-live
- https://github.com/desijattgrewal/gurbani-sync
- https://www.suniai.app/
- https://argmaxinc-whisperkit.mintlify.app/installation
- https://developer.apple.com/help/app-store-connect/manage-asset-packs/overview-of-apple-hosted-asset-packs
- https://developer.apple.com/forums/tags/background-assets
- https://huggingface.co/blog/swift-transformers
