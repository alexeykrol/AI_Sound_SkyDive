# Voice Bridge Native for Apple silicon

Local experiment against v0.3.0 (c15be61), built on an M4 Max with 64 GB of memory. The original AppKit panel talks to a Swift process through the existing JSON lines protocol. It uses Swift BPE, MLX Swift, native MLX C++ and Metal, and AVAudioEngine. No Python interpreter, pip installation, network access or speech API is required at runtime.

## Try the local build

Requires an Apple silicon Mac with macOS 26.2 or later for these MLX binaries. Open the DMG and drag **Voice Bridge Native** to Applications. It has a separate name, identifier and preferences. Global shortcuts are disabled to avoid competing with the installed Voice Bridge.

Select **Qwen** and choose the verified local folder named `049ef77fe8816b536193c0c25f9a214d17921282` or its parent. To change folders, use **Choose Qwen Model…** in the menu bar. The app checks the SHA-256 digests from the bundled manifest. It does not fetch the weights. For a developer checkout with the existing Python environment, use the [original download instructions](../../INSTALL.md) in that checkout.

This is an ad-hoc signed test image. It has no Developer ID or notarization. It is unsuitable for public distribution. macOS may block a downloaded copy. Keep v0.3.0 installed.

## Measurements

All sizes use decimal units. The source archive was reproduced from c15be61 and matches SHA-256 d507ff259ff804283e34f087adc62c741a720220f2cf8937e3836d053b87aa8e. No Python DMG exists in this comparison.

| Metric | Python worker | Native Swift |
| --- | ---: | ---: |
| Compressed software downloads | 0.88 MB source + 146.86 MB locked wheels | 94.54 MB DMG |
| Local logical file sizes | 1.47 MB app + 622.02 MB virtual environment | 254.60 MB app |
| Qwen3-TTS 12 Hz 0.6B CustomVoice 8-bit | 1,973.57 MB | 1,973.57 MB |
| Downloads with model | 2,121.31 MB | 2,068.12 MB |
| Median process launch to ready | 2.72 s | 1.94 s |
| First generated PCM block | 71.94 ms | 75.06 ms |
| Total generation per phrase | 629.36 ms | 651.77 ms |
| Seconds of computation per second of audio | 0.201 | 0.213 |

Software download savings are 36%, or 2.5% with the model. The Python figures exclude installation of Python itself (71.18 MB local framework here) and developer tools. They count all wheel archives from both locks once without network overhead. The Swift bundle includes 224.81 MB of Metal shaders. These are different distribution methods. Disk figures sum regular file lengths, excluding symlinks and filesystem overhead.

Startup includes integrity checks, loading and warmup, with three fresh processes per engine and no disk cache purge. Swift varied from 1.61 to 3.44 s, Python from 2.46 to 3.11 s. Sample size is small. The first Swift start was slower. Timing results are descriptive.

## Quality and test limits

Both engines used the same pinned model, Serena, temperature 0.4, seed 42 before each phrase, a 0.32 s streaming interval and the same Russian warmup. We ran [six phrases](../NativeTests/phrases.tsv) twice per engine. Generation medians pool both passes. They exclude device buffering, writing files and warmup. Repeated renders were identical within each engine on all six phrases, with no clipped samples. First-pass waveforms were compared as mono 24 kHz audio, Python float32 and Swift PCM16.

- Five pairs had equal length and sample correlations above 0.99999997. The sea question lasted 2.16 s in Python and 2.32 s in Swift.
- Local Whisper Small produced identical transcripts across all six pairs. Five matched the words after normalization. Both English passenger clips were transcribed with “archival” in place of “25”. The test cannot distinguish a pronunciation issue from an ASR error.
- No human listening score or physical speaker test was collected. Long playback, device changes and other Macs remain untested. The mounted DMG passed signature verification, two silent synthesis requests, private clipboard tests, macOS/Qwen switching and invalid voice recovery.

[Raw metrics](../NativeTests/results/comparison.json) · [Waveform pairs](../NativeTests/results/paired.json) · [ASR](../NativeTests/results/asr.json) · [Startup](../NativeTests/results/startup.json)

## Reproduce from skydive-voice-bridge

Use Swift 6.1, Command Line Tools, Git and CPython 3.13 with a recent pip. Python is used during the build to extract pinned native binaries and generate Swift sources. The experiment pins mlx-swift, mlx-c, mlx-audio-swift and swift-numerics. The patch supplies default window and global-scale arguments for MLX 0.32.5. Review the extraction ranges and notices before updating upstream revisions.

```sh
PYTHON="$PWD/.venv/bin/python" Native/build.sh
Native/package.sh
app=".build/Voice Bridge Native.app/Contents/MacOS"
VB_NATIVE_MODEL_ROOT="$PWD/.build" "$app/VoiceBridgeNative" --silent-test
VB_NATIVE_MODEL_ROOT="$PWD/.build" "$app/VoiceBridgeNative" --silent-test --clipboard-test
.venv/bin/python -B NativeTests/baseline.py
"$app/NativeVoice" model-manifest.json .build --benchmark NativeTests/phrases.tsv .build/results/swift
.venv/bin/python -B NativeTests/compare.py
.venv/bin/python -B NativeTests/startup.py
.venv/bin/python -B NativeTests/listen.py
```

Benchmarking needs the Python reference environment and the model in .build. Open .build/results/listen.html for local A/B playback. Optional [ASR setup](../NativeTests/asr.py) downloads separate test-only weights. The DMG excludes all model weights and test assets.
