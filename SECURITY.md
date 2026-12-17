# Voice Bridge security and code review

Reviewed December 16, 2026 on macOS 26.7.1, arm64. The baseline was [v0.2.0](https://github.com/alexeykrol/AI_Sound_SkyDive/releases/tag/v0.2.0) (`68f26fa`). Local validation also covered the floating-panel changes at `37b2009`. This is a source review and a set of local tests. The public archive and installed application retain their previous behavior until replaced.

## Findings and changes

Priority here reflects the likely impact on an individual Mac and the access needed. These are review findings, with no evidence that anyone exploited them.

| Priority | Finding in the reviewed code | Local correction and evidence |
| --- | --- | --- |
| High impact, requires local write access | The app launched an external worker by absolute path. Changing the scripts in the extracted folder changed what the app executed at its next launch. Child processes also inherited the launcher environment. | [Build](skydive-voice-bridge/build-voice.sh) now includes the worker and model manifest in the locally signed bundle. [Neural.swift](skydive-voice-bridge/Sources/Neural.swift) checks directory identity, owner and POSIX write permissions on the runtime root and key directories, provides a small environment and starts Python in isolated mode. A temporary install rejected a writable environment and a replacement directory without launching the test interpreter. |
| Medium | Download checks depended on Python assertions and remote metadata. Predictable temporary paths and unverified cache contents left gaps in file integrity checks. | [Fetcher](skydive-voice-bridge/fetch-model.py) uses pinned sizes and SHA-256, HTTPS redirects only, private exclusive temporary files, directory-relative writes and atomic replacement. [Model loader](skydive-voice-bridge/synth.py) checks the pinned file set before each model load. Tests cover damaged, unexpected and linked files, including optimized Python. |
| Medium | Package versions were pinned without artifact hashes. | Checked 49 wheel digests against PyPI metadata. [Runtime lock](skydive-voice-bridge/requirements.lock) and [bootstrap lock](skydive-voice-bridge/bootstrap.lock) support a fresh hash-checked, binary-only installation for the tested CPython 3.13 arm64 environment. |
| Medium, privacy | A shortcut could read marked clipboard content left over from before launch or marked as sensitive. | [Clipboard.swift](skydive-voice-bridge/Sources/Clipboard.swift) records the initial change count and skips known concealed/transient markers. Private-pasteboard tests cover stale, concealed, transient, multiple, empty, unmarked, repeated and oversized items, plus draft and focus preservation. |
| Medium, privacy | Optional research tools subscribed to unrelated application events by default or followed the focused Notes field. | [Diagnostic limits](skydive-voice-bridge/docs/discovery.md#diagnostic-boundaries-after-review) restrict subscriptions by default and pin the Notes editor. The tools are excluded from the app build. Compile checks only, with no new screen capture or inspection of live notes. |
| Medium, reliability | The worker could exit on malformed input or lose input checks under optimization. Initial load and work in progress lacked deadlines. | [Worker](skydive-voice-bridge/worker.py) validates bounded JSON lines, request number, text size, language and voice. Tests verify recovery and status-only errors. The adapter rejects invalid samples and rates. Swift limits buffered output and sets 120 s startup and 300 s request timers. |
| Low, local build | The build reused an output tree and the installer could merge files into an existing target. | A private staging folder, checked bundle identity, exclusive installation directory and signature verification protect ordinary rebuilds. [Installer tests](skydive-voice-bridge/test-install.sh) exercise symlink and overwrite refusals in a disposable folder. |

## Validation

- A clean CPython 3.13 environment installed the pinned wheels with hash checking. `pip check` passed. A separate `pip-audit` run found no listed vulnerabilities for 48 locked runtime packages plus pip, with no skipped records. This reflects the advisory data accessible on the review date.
- All 12 cached model files matched the manifest. Ten smaller files were also downloaded and verified from the pinned revision. The two weight files were checked locally. No full fresh weight download was performed.
- 21 Python tests passed in each of normal and optimized mode. Swift checks covered preference persistence, layout, macOS → Qwen → macOS, English and Russian synthesis, cancellation and recovery, and clipboard submission. The floating-panel variant passed the compact and placement tests with two displays.
- A pattern scan of reachable repository history found no matching common credential formats. It cannot detect every secret. The public commit sequence was checked separately from private development history.
- No live Skydive session, microphone, audible output, physical global shortcut, or network packet capture was used in this review. Clipboard tests dispatched local events on an isolated pasteboard. No evaluation of upstream package internals, full OS compromise or privileged attackers was performed.

### Repeat the local checks

Follow [installation](INSTALL.md) using a trusted checkout. Run from `skydive-voice-bridge/` with the model available.

```sh
.venv/bin/python -B -m unittest discover
.venv/bin/python -BO -m unittest discover
.venv/bin/python -m pip check
bash test-install.sh
bash build-voice.sh
bash test-engines.sh
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --clipboard-test
```

Use a separate environment with pip-audit to run `pip-audit --disable-pip --no-deps -r bootstrap.lock -r requirements.lock`. This queries public package advisories. The reviewed lock includes transitive dependencies. See the [pip secure installation guide](https://pip.pypa.io/en/stable/topics/secure-installs/) and [Python isolated mode](https://docs.python.org/3/using/cmdline.html#cmdoption-I).

## Remaining trust boundaries

- Keep the app, Python interpreter, virtual environment, parent directories and project under your control. The local ad hoc signature provides no publisher identity. Virtual environment packages still execute as your account. Directory checks do not cover every ACL, concurrent modification, or another process acting as you. Model verification happens at load time and adds startup work.
- `VOICE:` is a routing marker. Any app can supply it. A clipboard manager may copy an older entry again or omit sensitivity flags. Check the text before requesting speech. The floating panel can display a draft or previous reply across Spaces. Hide it before sharing a screen.
- System speech and Qwen receive the submitted text. The local app has no sender authentication or dedicated sandbox. Skydive permissions, screen sharing and external clipboard managers remain separate concerns. Use headphones when an assistant is listening.
- Rebuild after moving the runtime or changing worker code. A verified, trusted checkout is the starting point. Wheel hashes protect against changes to those artifacts after pinning. They do not prove the original package or model is safe.
