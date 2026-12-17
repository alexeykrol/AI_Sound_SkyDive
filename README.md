# Voice Bridge for Skydive

Voice Bridge is an independent macOS prototype that reads English and Russian text aloud. Press **Control + Option + Command + V** to open a small speech panel, enter a reply, and press **Return**. You can type the text yourself or ask Skydive to enter it for you.

**The panel must have focus.** Voice Bridge speaks whatever is submitted to its field. It cannot verify who typed it or automatically read Skydive’s floating annotations. The [discovery report](skydive-voice-bridge/docs/discovery.md) explains what happened when we tested those annotations and compared them with Apple Notes.

## Try it with macOS voices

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
