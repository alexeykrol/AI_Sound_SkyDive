# Release history

## [v0.2.0](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/v0.2.0) · Background speech

- Copy one text item beginning with `VOICE:` and press **⌃⌥⌘S** to speak it while the panel stays hidden. The shortcut preserves the draft and clipboard. Check the menu for the submission status.
- Use [the local installer](INSTALL.md) to build and install the app in your personal Applications folder.
- Compare [bilingual synthesis measurements](skydive-voice-bridge/docs/release-0.2.0.csv) and reproduce the release streaming interval with `benchmark.py --interval 0.32`.

## [v0.1.0](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/v0.1.0) · Pre-release

First public source preview for macOS on Apple silicon.

- Summon a focused speech panel with **Control + Option + Command + V**. The menu bar icon remains available when the window is hidden.
- Speak English and Russian with macOS voices or a local Qwen3-TTS worker. Compare Serena, Vivian, Ryan, and Aiden with Replay.
- Read the last accepted reply, edit a multiline draft, and stop playback from the panel or menu bar.
- Explore the [discovery experiments](skydive-voice-bridge/docs/discovery.md), [speech benchmarks](skydive-voice-bridge/docs/benchmark.md), and [voice samples](README.md#voice-samples).

### Preview limits

Build from source on your Mac. The archive excludes model weights and Python dependencies. Skydive must enter text in the focused panel. Automatic capture of floating annotations and background submission are outside this release.
