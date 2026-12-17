# Voice Bridge Native for Apple silicon

Native 0.2.0 builds on Voice Bridge v0.3.0 (c15be61). Tested on an M4 Max with 64 GB of memory. The original AppKit panel talks to a Swift process through the existing JSON lines protocol. It uses Swift BPE, MLX Swift, native MLX C++ and Metal, and AVAudioEngine. Speech synthesis runs locally without Python, pip or a speech API.

## Install from the DMG

[Download the signed disk image](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/native-v0.2.0/Voice-Bridge-Native-arm64.dmg) and [follow the Mac installation steps](../../INSTALL.md#install-the-native-dmg). The 0.2.0 DMG requires Apple silicon and macOS 26.2 or later. Both the disk image and the app passed Gatekeeper checks as Notarized Developer ID. Native uses a separate bundle identifier and preferences, with global shortcuts disabled.

On first interactive launch, Native downloads the pinned Qwen files and checks their SHA-256 digests against [the model manifest](../model-manifest.json). The progress display lets you cancel and retry. You can use installed macOS voices offline while Qwen is unavailable. After verification, Qwen also works offline. The model directory for this revision is

```text
~/Library/Application Support/Voice Bridge Native/Models/049ef77fe8816b536193c0c25f9a214d17921282
```

## Measurements

These figures describe the original Native 0.1.0 prototype. Version 0.2.0 adds automatic setup and signing. Worker timing excludes first-run downloads and the extra cache check in the panel.

These figures describe the comparison builds before automatic model download was added. All sizes use decimal units. The source archive was reproduced from c15be61 and matches SHA-256 d507ff259ff804283e34f087adc62c741a720220f2cf8937e3836d053b87aa8e. No Python DMG exists in this comparison.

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

## Build from source

From the root of this source checkout, use an Apple silicon Mac with macOS 26.2 or later, Swift 6.1, Command Line Tools, Git and CPython 3.13 with a recent pip. Internet access is required to fetch build dependencies. Python is used during the build to extract pinned native binaries and generate Swift sources. The experiment pins mlx-swift, mlx-c, mlx-audio-swift and swift-numerics. The patch supplies default window and global-scale arguments for MLX 0.32.5. Review the extraction ranges and notices before updating upstream revisions.

```sh
cd skydive-voice-bridge
Native/build.sh
Native/package.sh
```

The [build script](build.sh) defaults to `python3.13`. Set `PYTHON` to an absolute interpreter path to override it. The app is written to `.build/Voice Bridge Native.app`. The optional [packaging script](package.sh) creates and verifies `.build/Voice-Bridge-Native-arm64.dmg` and prints its SHA-256 digest. The DMG excludes model weights and test assets.

The scripts default to ad hoc signing for local development. To sign a distribution build, set `VB_SIGN_IDENTITY` to your own Developer ID Application identity before running **both** scripts. This enables hardened runtime and timestamping. Submit the resulting disk image to the Apple notary service separately and staple the accepted ticket before distributing it. The scripts do not upload anything to Apple for notarization.

## Reproduce the comparison

For the Python reference and benchmarks, follow the [v0.3.0 Qwen environment steps](../../INSTALL.md#4-optional-qwen-setup) in this checkout, skipping the final app launch. Those steps place the model under `.build/<revision>`. For silent tests, `VB_NATIVE_MODEL_ROOT` points to the **parent** of that revision folder and overrides the normal model location. Run the commands below from `skydive-voice-bridge/`.

```sh
app=".build/Voice Bridge Native.app/Contents/MacOS"
VB_NATIVE_MODEL_ROOT="$PWD/.build" "$app/VoiceBridgeNative" --silent-test
VB_NATIVE_MODEL_ROOT="$PWD/.build" "$app/VoiceBridgeNative" --silent-test --clipboard-test
.venv/bin/python -B NativeTests/baseline.py
"$app/NativeVoice" model-manifest.json .build --benchmark NativeTests/phrases.tsv .build/results/swift
.venv/bin/python -B NativeTests/compare.py
.venv/bin/python -B NativeTests/startup.py
.venv/bin/python -B NativeTests/listen.py
```

Open `.build/results/listen.html` for local A/B playback. Optional [ASR setup](../NativeTests/asr.py) downloads separate test-only weights.

## Test automatic setup

Use a disposable parent directory. The following silent launch downloads about 1.97 GB from Hugging Face, verifies every file, starts the worker and tests synthesis. A second launch uses the verified cache. These tests use a separate preferences suite and leave existing apps untouched.

```sh
parent=$(mktemp -d "$PWD/.build/setup.XXXXXXXX")
app=".build/Voice Bridge Native.app/Contents/MacOS/VoiceBridgeNative"
VB_TEST_SETUP_PARENT="$parent" "$app" --silent-test
VB_TEST_SETUP_PARENT="$parent" "$app" --silent-test
swiftc -O Native/ModelStore.swift NativeTests/Download.swift -o .build/store-tests
.build/store-tests "$parent" "$parent/Voice Bridge Native/Models/049ef77fe8816b536193c0c25f9a214d17921282"
```

The store test rejects a symbolic link, cancels a transfer, repairs a deliberately damaged copy of config.json and checks that the valid weights retain their original file identity. It needs a network connection for the small replacement file. The explicit test parent only applies with `--silent-test`. Leave `VB_NATIVE_MODEL_ROOT` unset for this test.
