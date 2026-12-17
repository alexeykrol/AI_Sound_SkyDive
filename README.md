<div align="center">
  <img src="docs/assets/voice-bridge.png" width="112" alt="">
  <h1>Voice Bridge for Skydive</h1>
  <p><strong>Hear English and Russian replies on your Mac.</strong><br>
  Use macOS voices or run Qwen3-TTS locally on Apple silicon.</p>
  <p>
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/native-v0.2.0/Voice-Bridge-Native-arm64.dmg"><img src="docs/assets/download-mac.svg" width="274" alt="Download for Mac · DMG  ·  Native 0.2.0  ·  94.55 MB"></a>
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/v0.3.0/Voice-Bridge-0.3.0-source.zip"><img src="docs/assets/download-source.svg" width="274" alt="Developer source · ZIP  ·  v0.3.0  ·  881 KB"></a>
  </p>
  <p>
    <a href="#choose-your-version">Choose your version</a> ·
    <a href="#quick-start">v0.3.0 quick start</a> ·
    <a href="INSTALL.md">Installation</a> ·
    <a href="#why-qwen3-tts">Model &amp; tests</a> ·
    <a href="#voice-samples">Voice samples</a> ·
    <a href="#use-it-with-skydive">Skydive setup</a> ·
    <a href="https://github.com/alexeykrol/AI_Sound_SkyDive/releases">All releases</a> ·
    <a href="#contributors">Contributors</a>
  </p>
</div>

## About this experiment

I built Voice Bridge as a personal, noncommercial experiment. I wanted to see if I could get Skydive to speak its replies in real time on my Mac.

**Both editions are Mac-only.** I don’t maintain a Windows version. If you’d like to port Voice Bridge to Windows, you’re welcome to take it on.

## Choose your version

| Edition | Get started | Qwen setup |
| --- | --- | --- |
| **For Mac users · Voice Bridge Native 0.2.0** | [Drag the app from the DMG to Applications](INSTALL.md#install-the-native-dmg). Requires Apple silicon and macOS 26.2 or later. | Automatic on first launch, about 1.97 GB. No Python or Terminal needed. |
| **For developers · Voice Bridge v0.3.0** | [Install the original source release](INSTALL.md#install-voice-bridge-030). Includes global shortcuts and the Swift panel. | Optional Python worker with pinned dependencies and a separate model fetcher. |

Both editions have source code in this branch. The native app has its own version numbering, preferences and model cache. Its global shortcuts are disabled so it can run alongside the original. The [Native DMG](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/native-v0.2.0) is signed with Developer ID and notarized by Apple.

Native verifies model files before use. Choose **Cancel** for installed macOS voices or select **Qwen** later to retry. Once setup finishes, both engines work offline.

[Build Native from source](skydive-voice-bridge/Native/README.md#build-from-source) · [Compare the Swift and Python workers](skydive-voice-bridge/Native/README.md#measurements)

The following sections cover the [developer edition v0.3.0](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/v0.3.0).

## New in v0.3.0

**Keep the speech panel where you need it.** In the waveform menu, open **Panel Position** to pick a display and corner or follow the pointer. The panel stays on top by default and collapses when another app takes focus. The outline shows when the input field is ready for typing. The compact preview can show the draft or last reply across Spaces. Hide it before screen sharing.

**Upgrade for the security fixes.** Voice Bridge now bundles its Python worker, checks model integrity before loading and skips clipboard items that predate launch. The installer pins Python wheel hashes. Existing users should rebuild the app and set up a fresh Python environment for Qwen.

[Panel controls](skydive-voice-bridge/docs/panel.md) · [Security review](SECURITY.md) · [Upgrade instructions](INSTALL.md#upgrading)

## Two ways to speak

| Shortcut | What happens |
| --- | --- |
| **⌃⌥⌘V** · Control + Option + Command + V | Opens a focused panel. Enter a reply and press Return. Voice Bridge then tries to return focus to the previous app. |
| **⌃⌥⌘S** · Control + Option + Command + S | Speaks a clipboard item beginning with `VOICE:` without opening the panel, replacing a draft or changing the foreground app. |

Try copying `VOICE: Welcome to Voice Bridge.` and pressing **⌃⌥⌘S**. The prefix is silent. The app records the clipboard change count on launch, reads its text only on request and ignores a second request for the same accepted clipboard version during that session. Copy the text again to repeat it.

**Check what you copy.** Any app can supply a marked message. Voice Bridge cannot identify the sender or automatically read Skydive’s floating annotations. Copy the message after launching Voice Bridge. Concealed and transient clipboard items are skipped. The [discovery report](skydive-voice-bridge/docs/discovery.md) explains the experiments behind this design.

## Quick start

[Download the v0.3.0 source installer](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/v0.3.0/Voice-Bridge-0.3.0-source.zip) · [Requirements, setup and troubleshooting](INSTALL.md)

Use an Apple silicon Mac with Xcode Command Line Tools. We tested macOS 26.7.1. For built-in speech, install Samantha for English and Milena for Russian. Extract the ZIP into a permanent location and open Terminal in the folder containing `install.sh`.

```sh
bash install.sh
open "$HOME/Applications/Voice Bridge.app"
```

Select **macOS** for your first test if you have not installed Qwen. A fresh profile defaults to Qwen with Serena. Once the panel says **Ready**, type a sentence and press Return. Closing the window keeps the app running. Use **⌘Q** to quit.

## Add local neural speech

Follow the [Qwen installation steps](INSTALL.md#4-optional-qwen-setup). You need native Python 3.13 and space for the model and its dependencies. After setup, select Qwen and wait for the model to warm up. Compare voices with **Replay**. Switching to macOS leaves the model warm until you quit.

## Why Qwen3-TTS

We chose [Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit/tree/049ef77fe8816b536193c0c25f9a214d17921282) through **MLX Audio 0.6.12**. One local worker can speak both languages, stream audio while it generates the rest of a reply, and switch between four preset voices. The model occupies about 1.8 GiB on disk. Speech synthesis needs no API key or paid speech service.

In the v0.2.0 test on an M4 Max, a warmed-up Serena worker produced the following results with the shipping 0.32 s streaming interval.

| Input | Median time to first audio buffer | Median generation time per second of speech |
| --- | ---: | ---: |
| 10 Russian phrases | 92 ms | 226 ms |
| 10 English phrases | 115 ms | 241 ms |

These measurements start when synthesis begins. They exclude Skydive processing, leading silence and speaker latency. The 20 short phrases tested here do not predict cold-start performance or long-form narration.

**Why Serena?** It was one of the two quickest voices in our eight-phrase Russian test. Estimated median onset was 127.5 ms for Serena and 126.5 ms for Aiden. That difference is too small to rank them. We kept Serena as the default and included samples so you can judge pronunciation and tone yourself. We did not run a blind listening study or compare the larger 1.7B model.

[Read the test methods and results](skydive-voice-bridge/docs/benchmark.md) · [Inspect the v0.2.0 measurements](skydive-voice-bridge/docs/release-0.2.0.csv)

## Voice samples

[Serena](skydive-voice-bridge/samples/serena.wav) · [Vivian](skydive-voice-bridge/samples/vivian.wav) · [Ryan](skydive-voice-bridge/samples/ryan.wav) · [Aiden](skydive-voice-bridge/samples/aiden.wav) — Russian speech samples

## Use it with Skydive

For the focused panel, copy the [routing instructions](skydive-voice-bridge/docs/skydive-voice-instructions.txt) into **ChatGPT → Settings → Skydive → Custom instructions**. The file itself does not change your settings. The clipboard shortcut is a separate manual option. Automatic clipboard routing by Skydive has not been verified. Ask Skydive for a short spoken reply and check that the expected text appears in Voice Bridge before relying on the shortcut.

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
.venv/bin/python -m unittest discover
bash test-install.sh
bash test-engines.sh
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --clipboard-test
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --hotkey-test
```

To reproduce the bilingual timing study, run `.venv/bin/python benchmark.py --interval 0.32`. It prints measurements to the terminal. The [benchmark notes](skydive-voice-bridge/docs/benchmark.md) explain why time to the first audio buffer can be shorter than the delay you hear.

## Updates and removal

See [Upgrading](INSTALL.md#upgrading) and [Removal](INSTALL.md#removal). Keep the extracted project folder in place for the Qwen worker.

## Contributors

| Contributor | Role | Contribution |
| --- | --- | --- |
| **[Alexey Krol](https://github.com/alexeykrol)** | Creator and maintainer | Defined the product, designed the signal experiments, and evaluated speech and focus behavior on a Mac Studio. |
| **[OpenAI Codex](https://openai.com/codex/)** | AI engineering contributor | Implemented the Swift app, Python speech worker, diagnostic probes, automated checks, and documentation. |
| **[OpenAI Skydive](https://openai.com/index/meet-skydive/)** | AI research and testing contributor | Generated controlled text sequences in Apple Notes and entered replies into the speech panel during live conversation tests. |

Alexey Krol maintains this independent project. Codex and Skydive are AI tools used in its development. OpenAI does not maintain this repository.

[Contributing guide](CONTRIBUTING.md) · [Report an issue](https://github.com/alexeykrol/AI_Sound_SkyDive/issues/new) · [Release history](CHANGELOG.md)
