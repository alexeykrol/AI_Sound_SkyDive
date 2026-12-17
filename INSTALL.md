# Install Voice Bridge

Choose the instructions for the file or checkout you have.

- **[Download the Native DMG](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/native-v0.2.0/Voice-Bridge-Native-arm64.dmg)** · [Install the Mac app](#install-the-native-dmg) without Terminal, Python or developer tools.
- **Native source checkout** · [Build the app and disk image](skydive-voice-bridge/Native/README.md#build-from-source) from this branch.
- **[Download the v0.3.0 source ZIP](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/v0.3.0/Voice-Bridge-0.3.0-source.zip)** · [Install the original release](#install-voice-bridge-030) with global shortcuts and optional Python speech.

## Install the Native DMG

Use an Apple silicon Mac running macOS 26.2 or later. Allow 3 GB of free space and an internet connection for the first Qwen setup. The Native 0.2.0 disk image (94.55 MB) is signed with Developer ID and notarized by Apple. The notarization ticket is attached to the image. The public v0.3.0 source ZIP does not include this DMG.

1. Open `Voice-Bridge-Native-arm64.dmg`, drag **Voice Bridge Native** to **Applications**, then eject the disk image.
2. Open **Voice Bridge Native** from Applications. Your existing **Voice Bridge** app and its preferences are separate. Native leaves both global shortcuts disabled.
3. On first interactive launch, the app shows progress as it downloads Qwen (about 1.8 GiB) and verifies the files against the bundled SHA-256 manifest. You can cancel and retry. Choose **Cancel** to switch to **macOS** immediately. Select **Qwen** to resume setup. Completed files are reused and unfinished files restart. Samantha and Milena must already be installed for English and Russian respectively.
4. When the panel reads **Ready**, type a sentence and press Return. Use the waveform menu to reopen the panel and **⌘Q** to quit.

The app keeps verified weights under `~/Library/Application Support/Voice Bridge Native/Models/<revision>`. Once setup finishes, Qwen speech works offline. For a failed download, check network access and free disk space, then retry. To remove Native, quit it and remove **Voice Bridge Native.app**. Remove its Models folder only if you no longer need the weights.

The SHA-256 digest of the notarized 0.2.0 DMG is `14df0b231cf865012fada0d8325c8d61b307c98058005e8d365380a7e9476ad8`.

## Install Voice Bridge 0.3.0

The remaining sections apply to the original release. The v0.3.0 ZIP contains the source, an installation script and four short speech samples. It does not contain a prebuilt binary, Python environment or neural model.

## Requirements

| Component | What you need |
| --- | --- |
| Mac | Apple silicon, running a native arm64 Terminal. The project targets macOS 26. Testing used macOS 26.7.1 on a Mac Studio M4 Max with 64 GiB of unified memory. Minimum RAM and older macOS versions have not been tested. |
| Build | Xcode Command Line Tools including Swift, plus the standard macOS utilities. The tested compiler was Swift 6.1. |
| System speech | Samantha for English and Milena for Russian. No Python or model download is needed for this path. |
| Optional neural speech | Native Python 3.13, internet access during setup and at least 3 GB free for dependencies and weights. Allow extra space for caches. The test environment used about 630 MiB for Python packages and 1.8 GiB for the model. |
| Audio | A working default output device. Use headphones if a voice assistant is listening to avoid feeding speech back into its microphone. |
| Optional Skydive integration | A working Skydive installation that can enter text in other apps. Voice Bridge also works on its own. |

## 1. Prepare the Mac

In Terminal, check the tools and voices.

```sh
uname -m
xcrun --find swiftc
say -v '?' | grep -E '^(Samantha|Milena) '
```

Expect `arm64`, a compiler path and the voices you intend to use. If the developer tools are missing, run `xcode-select --install` and finish the macOS installer. To add a missing system voice, search System Settings for **System voice** and download it before testing.

## 2. Build and install

1. [Download the v0.3.0 source installer](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/download/v0.3.0/Voice-Bridge-0.3.0-source.zip) and extract it. To verify the download, save the release’s SHA256SUMS.txt alongside the ZIP and run `shasum -a 256 -c SHA256SUMS.txt` in that directory before extracting.
2. Keep the extracted folder in a permanent, user-owned location. The app records its path and directory identity to locate Python and model weights. The worker scripts are bundled when you build. Only use a folder you trust.
3. In Terminal, type `cd ` with a trailing space, drag the extracted folder into Terminal, and press Return. You should be in the folder containing `install.sh`.
4. Run the following commands.

```sh
bash install.sh
open "$HOME/Applications/Voice Bridge.app"
```

The installer builds locally, applies an ad hoc signature, verifies the bundle and copies it to your personal Applications folder. It needs no administrator privileges. It stops if an app already exists there. See [Upgrading](#upgrading) before replacing a previous build.

A fresh profile selects Qwen and Serena. **Select macOS** if the model is absent. A “Qwen unavailable” message before this switch is expected on a system-only installation.

## 3. Check speech

When the panel says **Ready**, type a sentence and press Return. Use **Stop Speaking** in the waveform menu to interrupt it. Click the red close button to hide the panel. The app remains available until you quit. The [floating panel](skydive-voice-bridge/docs/panel.md) can show the last answer even when another app has focus. Hide the panel before sharing your screen.

- **Control + Option + Command + V** opens the panel for direct text entry.
- **Control + Option + Command + S** reads a single marked clipboard item. Copy the entire line below, including the prefix, then press the shortcut while the panel is hidden.

```text
VOICE: This is a test of background speech.
```

You should hear just the sentence. Inspect the waveform menu for the accepted message number or an explanation. Copying alone never starts speech. The shortcut checks the clipboard on demand and leaves it intact. The same accepted clipboard version is ignored until copied again within that app session. Items already on the clipboard at launch and items marked as concealed or transient are skipped. Check the clipboard before using the shortcut. Any app can supply the prefix.

## 4. Optional Qwen setup

Quit Voice Bridge with Command + Q. From the same extracted folder run

```sh
cd skydive-voice-bridge
python3.13 -c 'import platform; assert platform.machine() == "arm64"'
python3.13 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: --require-hashes -r bootstrap.lock
.venv/bin/python -m pip install --only-binary=:all: --require-hashes -r requirements.lock
.venv/bin/python -m pip check
.venv/bin/python fetch-model.py
open "$HOME/Applications/Voice Bridge.app"
```

The pip version matters. The bundled pip 25.0 failed to parse package metadata during our clean setup. Use a new environment. The locks contain hashes for native CPython 3.13 wheels. The fetcher and worker verify model files against the bundled SHA-256 manifest. Re-running it skips verified files. Select **Qwen**, wait for **Ready**, then try **Replay** with different voices. A cold start can take several seconds. No speech API key is required.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| No sound | Check the default output device and volume. Try the panel with macOS selected and confirm the required voice is installed. |
| Shortcut unavailable | Check the waveform menu for a conflict. Quit other copies and check whether another app owns the shortcut. |
| Clipboard message rejected | Use one plain-text item starting exactly with uppercase `VOICE:`. The trimmed message must contain 1–3,000 UTF-8 bytes. A busy engine does not queue a second request. |
| Qwen fails to start | Keep the original project directory, .venv, .venv/bin and .build owned by you and closed to group and public writes. Rebuild after replacing the project folder. Re-run the fetcher to restore changed model files. Use macOS while diagnosing. |
| Skydive shows text without speech | An on-screen annotation does not reach the app. Test manual entry first, then check the [routing instructions](skydive-voice-bridge/docs/skydive-voice-instructions.txt). |

## Upgrading

Save any unsent draft before quitting. Check the installed version in Finder with **Get Info**. Quit all copies. Move the old app aside as a backup, including any copy in the system Applications folder. Keep the old project folder for rollback. Install from a fresh extracted folder and repeat the optional setup if you use Qwen. After moving the project, rebuild to update the embedded path. To roll back, quit the new app and restore the old app with its original folder.

## Removal

Quit the app. Remove your installed copy and any custom Skydive instructions you added. Delete the extracted project folder only if you no longer need its contents, including the hidden `.venv` and `.build` directories. Voice Bridge does not enable login startup.
