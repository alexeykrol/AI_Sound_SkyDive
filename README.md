<div align="center">
  <img src="docs/assets/voice-bridge.png" width="112" alt="">
  <h1>Voice Bridge for Skydive</h1>
  <p><strong>Hear English and Russian replies on your Mac.</strong><br>
  Use macOS voices or run Qwen3-TTS locally on Apple silicon.</p>
  <p>
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/v0.1.0"><img alt="Version 0.1.0 · Pre-release" src="https://img.shields.io/badge/v0.1.0-Pre--release-6554DB?style=for-the-badge&amp;logo=github&amp;labelColor=252147"></a>
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/archive/refs/tags/v0.1.0.zip"><img alt="Download source ZIP" src="https://img.shields.io/badge/Download-Source_ZIP-62E8C0?style=for-the-badge&amp;labelColor=252147"></a>
  </p>
  <p>
    <a href="#quick-start">Quick start</a> ·
    <a href="#voice-samples">Voice samples</a> ·
    <a href="#use-it-with-skydive">Skydive setup</a> ·
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/releases">All releases</a> ·
    <a href="#contributors">Contributors</a>
  </p>
</div>

Press <kbd>⌃</kbd> + <kbd>⌥</kbd> + <kbd>⌘</kbd> + <kbd>V</kbd> to bring up a speech panel from any app. Type a reply or ask Skydive to enter one. Press **Return** to hear it. Voice Bridge then tries to return focus to the app you were using.

**How replies reach the speaker.** The panel must have focus. It speaks the text submitted to it and cannot identify the sender. Skydive’s floating annotations are not read automatically. The [discovery report](skydive-voice-bridge/docs/discovery.md) explains how we tested this distinction.

## Quick start

[Download the source ZIP](https://github.com/alexeykrol/AI_Sound_SkyDive/archive/refs/tags/v0.1.0.zip), extract it, and open Terminal in the extracted folder. This preview ships as source code. You build the app on your Mac.

The project was tested on an Apple Silicon Mac running macOS 26.7.1. The native build needs the Xcode Command Line Tools. For system speech, check that the Samantha (English) and Milena (Russian) voices are installed.

From the repository root, run

```sh
cd skydive-voice-bridge
bash build-voice.sh
open ".build/Voice Bridge.app"
```

1. Select **macOS** at the top of the panel. A fresh install defaults to Qwen with Serena, so a model error is possible before switching.
2. Wait for **Ready**. Enter a short sentence in **Text to speak** and press **Return**.
3. Close the window with the red button. Press **⌃⌥⌘V** to bring it back, or use the waveform icon in the menu bar.

Closing the window keeps the app running. Use **⌘Q** to quit. Start it manually after signing in. The shortcut works only while the app is running.

## Add local neural speech

Qwen uses a persistent Python worker and a pinned [Qwen3-TTS 0.6B model](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit/tree/049ef77fe8816b536193c0c25f9a214d17921282). Allow about 2 GB for the model download, plus space for the Python environment. Quit Voice Bridge before setup.

Run these commands from `skydive-voice-bridge/` with native arm64 Python 3.13.

```sh
python3.13 -m venv .venv
.venv/bin/python -m pip install pip==26.3.1
.venv/bin/python -m pip install -r requirements.lock
.venv/bin/python fetch-model.py
bash build-voice.sh
open ".build/Voice Bridge.app"
```

Select **Qwen** and wait for the model to warm up. Compare the same sentence with **Replay** after switching voices. The app remembers your engine and voice. Switching to macOS keeps an already loaded model warm until you quit. If Qwen fails, select macOS manually.

## Voice samples

[Serena](skydive-voice-bridge/samples/serena.wav) · [Vivian](skydive-voice-bridge/samples/vivian.wav) · [Ryan](skydive-voice-bridge/samples/ryan.wav) · [Aiden](skydive-voice-bridge/samples/aiden.wav) — Russian speech samples

## Use it with Skydive

Copy the [routing instructions](skydive-voice-bridge/docs/skydive-voice-instructions.txt) into **ChatGPT → Settings → Skydive → Custom instructions**. The file itself does not change your settings. Ask Skydive for a short spoken reply and check that the expected text appears in Voice Bridge before relying on the shortcut.

Use headphones when Skydive’s microphone is active. Sound from speakers may be interpreted as another command. The Qwen worker loads local weights with Hugging Face offline mode enabled. Skydive has its own screen access, connectivity, and usage requirements. Custom instructions do not change screen sharing permissions.

| Action | Behavior |
| --- | --- |
| Open with ⌃⌥⌘V | Focuses the panel. After accepting a reply, Voice Bridge asks the previous app to regain focus. The exact field may vary. |
| Press Return | Submits one message, up to 3,000 UTF-8 bytes. A busy engine does not queue more messages. Check the draft before retrying. |
| Press Shift + Return | Adds a paragraph. |
| Press Esc in the panel or use Stop Speaking in the menu | Stops playback. Cancelling Qwen restarts its worker and warm-up. |
| Clear a draft | Reveals the previous accepted reply, held in memory. Replay is available with an empty draft. |

## How it works

The Swift app chooses English or Russian for each submission. It sends text to macOS speech or passes a JSON message through a local pipe to the Python worker. The worker streams audio to the default output device. The panel does not need a screen capture loop. Separate research probes in `Sources/` are excluded from the app build.

- [Original specification](skydive-voice-bridge-spec.md) documents the initial automatic capture proposal.
- [Discovery and integration tests](skydive-voice-bridge/docs/discovery.md) cover the move to an explicit text field.
- [Benchmarks](skydive-voice-bridge/docs/benchmark.md) distinguish first audio data, estimated speech onset, and device buffering.

## Verify a build

Run from `skydive-voice-bridge/` after setting up Qwen. Quit any running copy first. These checks use silent output. The shortcut check needs an interactive Terminal window in the foreground.

```sh
.venv/bin/python -m unittest test_output
bash test-engines.sh
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --hotkey-test
```

To reproduce the bilingual timing study, run `.venv/bin/python benchmark.py`. It prints measurements to the terminal. The [benchmark notes](skydive-voice-bridge/docs/benchmark.md) explain why time to the first audio buffer can be shorter than the delay you hear.

## Installation and removal

You can copy the built app to Applications. The build embeds the absolute project path for the worker. Keep the project, `.venv`, and model in place. Rebuild after moving the project and run only one copy at a time.

To uninstall, quit the app, remove the installed copy and any routing instructions you added, then remove the project’s `.build` and `.venv` directories if you no longer need their contents.

## Contributors

| Contributor | Role | Contribution |
| --- | --- | --- |
| **[Alexey Krol](https://github.com/alexeykrol)** | Creator and maintainer | Defined the product, designed the signal experiments, and evaluated speech and focus behavior on a Mac Studio. |
| **[OpenAI Codex](https://openai.com/codex/)** | AI engineering contributor | Implemented the Swift app, Python speech worker, diagnostic probes, automated checks, and documentation. |
| **[OpenAI Skydive](https://openai.com/index/meet-skydive/)** | AI research and testing contributor | Generated controlled text sequences in Apple Notes and entered replies into the speech panel during live conversation tests. |

Alexey Krol maintains this independent project. Codex and Skydive are AI tools used in its development. OpenAI does not maintain this repository.

[Contributing guide](CONTRIBUTING.md) · [Report an issue](https://github.com/alexeykrol/AI_Sound_SkyDive/issues/new) · [Release history](CHANGELOG.md)
