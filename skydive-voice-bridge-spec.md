# Skydive Voice Bridge — original engineering brief for Codex

**Version** 1.0 · December 16, 2026

**Target** macOS 26+ on a Mac Studio with M4 Max, Apple silicon (arm64), and 64 GB of unified memory.

> This document describes the original proposal. Integration with the installed copy of Skydive was unverified when the brief was written. For implementation details and test results, see the [project README](README.md), [discovery report](skydive-voice-bridge/docs/discovery.md), and [benchmarks](skydive-voice-bridge/docs/benchmark.md).

## 1. Assignment for the coding agent

Build a small local macOS background app that automatically reads OpenAI Skydive's text responses aloud in Russian and English. Users should never need to copy text. Leave the original app unchanged.

Work iteratively. First prove that you can reliably isolate **Skydive's own response text** from user input, system messages, and text from other apps. Defer the full UI and any large model downloads. Test the entire path with the macOS speech synthesizer before integrating MLX TTS.

Before starting, read AGENTS.md and inspect the local environment, macOS version, installed app, available tools, and existing repository. If there is no repository, propose creating a separate skydive-voice-bridge project in the user's working directory. Leave unrelated projects alone. Clearly label any assumptions about Skydive's UI structure.

At the end of each phase, report what you verified on the actual machine, the results, artifact locations, and any blockers. If you need a system permission, ask the user to perform only the specific step required. Advance only when the phase meets its acceptance criteria or the user approves a change of plan.

## 2. Target user experience

1. The user launches the original Skydive app and enables voice input.
2. The user says, “Find where I can change the settings in this app.”
3. Skydive performs an action, displays a text response, or both.
4. Voice Bridge automatically detects the new text, extracts phrases ready for speech, and sends them to a local synthesizer.
5. The user hears the response through the selected audio device in the appropriate language. Switching languages requires no reconfiguration.
6. When the user stops playback or starts a new conversation, the queue discards stale messages.
7. Voice Bridge stops reading when Skydive quits and reconnects when it relaunches.

Voice Bridge extends Skydive's voice interface. Skydive retains responsibility for speech recognition, request handling, reasoning, and computer control. The MVP requires no additional LLM.

## 3. Constraints and principles

- Use only documented system APIs and user-accessible settings. Never modify, patch, or inject code into ChatGPT or Skydive.
- Never intercept internal network traffic, session tokens, private IPC, process buffers, keys, or credentials. Respect screen capture protections, system permissions, and service restrictions.
- When the brief was prepared, the official documentation search found no public API for receiving Skydive responses. Verify the actual overlay structure, AX event availability, message lifetime, and update behavior.
- Limit Voice Bridge to reading a verified source of Skydive's own responses and playing audio locally. Give it no authority to send Skydive commands, press buttons in other apps, or generate clicks.
- Never read aloud text from unrelated windows, arbitrary screen elements, user input, notifications, password fields, or sensitive data from other apps. Skip fragments of uncertain origin and report the status. Provide instant mute in case Skydive's own response contains confidential information.
- Never send captured text, screenshots, or audio to external services. Synthesis must work offline after installation and the initial model download. This requirement applies to Voice Bridge only. Skydive itself uses the cloud.
- Keep no permanent conversation records or screenshots. By default, diagnostics must contain only metrics and technical status information. Allow an AX diagnostic dump only with explicit user opt-in, for the target process alone, with a sensitive-data warning and a short retention period.
- Do not request microphone access at launch. The primary approach should require only Accessibility. Reserve Screen Recording permission for OCR.
- Avoid leaving Skydive listening unattended. Background listening consumes ChatGPT/Codex usage allowances, which Voice Bridge cannot manage.
- Require no paid TTS API, cloud server, or subscription.

## 4. Proposed architecture

```mermaid
flowchart TD
    MIC[User microphone] --> SKY[OpenAI Skydive]
    SKY --> UI[Text response / overlay]
    UI --> AX[AX capture — preferred]
    UI --> OCR[ScreenCaptureKit + Vision — fallback]
    AX --> N[Normalization and segmentation]
    OCR --> N
    N --> F[Source filtering and deduplication]
    F --> Q[Cancellable phrase queue]
    Q --> TTS[SpeechEngine]
    TTS --> SYS[macOS system TTS]
    TTS --> MLX[Local Qwen3-TTS / MLX]
    SYS --> AUDIO[Playback]
    MLX --> AUDIO
    C[Menu bar: Start / Pause / Stop] --> Q
    C --> TTS
```

Use small interfaces so components can be replaced independently when Skydive changes or a different TTS engine is selected. Enable only one capture mode per session. Never feed speech from AX and OCR simultaneously.

| Component | Proposed implementation | Responsibility |
|---|---|---|
| AppMonitor | Swift, NSWorkspace / NSRunningApplication | Identify the target process and PID, detect launch and exit |
| TextSource / AXCapture | ApplicationServices, AXUIElement, AXObserver | Read text and observe UI changes |
| TextSource / OCRCapture | ScreenCaptureKit, Vision VNRecognizeTextRequest | Provide fallback capture when AX is unavailable |
| MessageTracker | Swift state machine | Distinguish responses, revisions, fragments, and completion |
| SpeechQueue | Swift actor or equivalent | Serialize playback, cancel speech, and clear the queue |
| SystemSpeechEngine | macOS system TTS, initially say | Support the first working prototype |
| MLXSpeechEngine | Python 3.12 arm64, mlx-audio / Qwen3-TTS | Synthesize neural speech locally |
| AudioOutput | AVAudioEngine or a local player in the worker | Stream audio with cancellation |
| MenuBarApp | SwiftUI / macOS MenuBarExtra | Provide controls and status |

A simpler stack is acceptable if it works in testing. The first implementation can be a CLI without SwiftUI.

## 5. Phase 0 — mandatory feasibility study

Demonstrate reliable capture of response text in isolation from the rest of the UI.

### 5.1. Inspect the installed app

On the target Mac, perform the following checks.

- Record the macOS version, architecture, Xcode/Command Line Tools versions, and Python version.
- Discover Skydive's actual bundle identifier, executable process, PID, and any separate overlay processes or windows. Derive the names from the installation.
- Run a short conversation in Russian and English using only non-sensitive content.
- Document the forms of output, including text windows, pop-up notes, text near the pointer, multiline responses, errors, and status messages. Determine which contain the assistant's actual response.
- Check whether text appears all at once or incrementally, changes on refresh, disappears with the overlay, and has a stable element identifier.

### 5.2. Option A — Accessibility API (preferred)

1. Open Xcode → Open Developer Tool → Accessibility Inspector. Select the actual Skydive process and inspect its element hierarchy.
2. Build a small, auditable Swift CLI called `ax-probe`. Restrict it to the selected PID. Use `AXUIElementCreateApplication` and read only AXRole, AXTitle, AXValue, AXDescription, AXChildren, and any additional attributes strictly needed.
3. Register an `AXObserver` and determine experimentally which notifications arrive for value, element, and hierarchy changes. If required notifications are missing, test bounded adaptive polling of identified elements, starting at 3–5 checks per second.
4. Print timestamped new fragments only from verified Skydive responses. Derive rules for distinguishing responses from input fields, actions, and other messages using observed roles, element context, window ownership, and other relevant properties.
5. If needed, ask the user to grant access manually in System Settings → Privacy & Security → Accessibility. Never modify or bypass the TCC database.

**Choose AX if it works.** Prefer it for accuracy and privacy. Build OCR only if necessary.

### 5.3. Option B — OCR when direct access fails

1. Use `SCShareableContent` and ScreenCaptureKit to check whether Skydive exposes a dedicated window source. Verify that captured frames actually include the text overlay.
2. Prefer capturing that window alone. If a separate stream is impossible, allow only a bounded overlay region explicitly selected by the user and known to the app, with verifiable evidence that Skydive is present.
3. Process frames locally with Apple Vision and `VNRecognizeTextRequest`. Check supported revisions and recognition languages. Test Russian, English, and mixed text separately. Choose the recognition accuracy mode based on measurements.
4. Process only changed frames. Start at 3–5 FPS and adjust based on measurements. Never save frames to disk.
5. Account for overlay movement, multiple displays, Retina scaling, window resizing, and Spaces. The MVP may support a single fixed position if that limitation is documented explicitly.
6. Filter out UI labels, user input, and unrelated content. Remain silent if text ownership, type, or boundaries cannot be verified. Respect all screen capture restrictions.
7. Never capture arbitrary screen content when Skydive is hidden.

If both options fail, document the evidence and stop developing automatic capture. As a limited manual fallback, test asking Skydive via Custom instructions to prefix only notes intended for speech with `VOICE:`. Neither compliance nor text accessibility is guaranteed. The prefix is an additional hint. Always verify that Skydive owns the message and clearly label this mode as manual.

### 5.4. Phase 0 report

Create `docs/discovery.md` documenting versions, the chosen method, observed attributes with private data removed, sample test messages, AX/OCR results, and limitations. Record at least ten consecutive short responses covering both languages, identical repeated responses, user input, and overlay dismissal.

**Acceptance criteria** — Extract at least nine of ten deliberately generated responses exactly. Misclassify zero fragments from user input or unrelated windows. If these criteria cannot be met, report the specific blocker to the user and stop before TTS integration.

## 6. Phase 1 — minimal voice bridge

Connect the text source that passed Phase 0 to macOS system TTS. Run these checks in Terminal.

```bash
say "Hello, this is the Skydive Voice Bridge."
say -v '?' | grep ru_RU
# Choose an installed Russian voice by name.
# If Milena is available, run the following command.
say -v Milena "Проверка локального синтеза речи."
```

When invoking `say` from the app, pass text as a separate argument via Process or through stdin. Never interpolate text into a shell command. The final native engine may use AVSpeechSynthesizer if it works reliably on this macOS version. Select an installed system voice by language. If needed, suggest downloading a matching voice in System Settings.

### Text processing

Adapt this proposed input format after discovery.

```
TextObservation {
  sourceSessionID
  sourceElementID       // Use the source ID if available, otherwise derive one locally
  revision
  text
  observedAt
  isFinal               // Nullable when completion is unknown
  sourceType            // ax | ocr
}
```

- Normalize spaces and line breaks while preserving meaning, numbers, technical terms, language, and punctuation.
- As an element updates, speak only newly stable portions. Never restart the full response on every change.
- For growing text, group complete sentences or meaningful phrases before synthesis. Avoid per-token requests. If there is no end marker, use a configurable stabilization delay, initially 300–700 ms. Skip visibly incomplete words until they are complete.
- If Skydive rewrites an unspoken phrase, replace it in the queue. Speech already heard cannot be retracted. Never replay it automatically.
- Remove only confirmed duplicates of the same revision or message. Speak identical responses from two separate turns twice. Never deduplicate an entire conversation by text hash.
- Omit control markup, progress indicators, and UI buttons. Remain silent for drawings or pointers without text.
- Speak the original text in the MVP. Never invent content or paraphrase a response.
- Maintain a short, bounded queue. On explicit cancellation, session change, or detection of a new conversation, stop stale audio and clear phrases from the old turn. Updates within one response must remain part of the same conversation.
- Detect language locally, for example with NaturalLanguage/NLLanguageRecognizer. Account for mixed-language phrases and fall back to the user's preferred language when uncertain. A single English term in a short Russian response should not trigger a language switch.

**Acceptance criteria** — Demonstrate automatic spoken dialogue without manual copying in both Russian and English, including at least one multiline response. Verify zero duplicates, manual mute, and immediate cancellation.

## 7. Phase 2 — local neural speech synthesis

### 7.1. Proposed default model

Use the MLX conversion of [Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit).

The selection criteria are multilingual support including Russian and English, streaming synthesis, relatively small size, and local execution on Apple silicon. Measure speed and Russian pronunciation on the Mac Studio. Russian language support alone does not guarantee native-sounding pronunciation from the built-in voices.

If the 0.6B model sounds unsatisfactory, compare it with `Qwen3-TTS-12Hz-1.7B-CustomVoice` in 8-bit or bf16 after checking checkpoint availability. The larger model offers additional style controls and may improve quality, though latency could increase. Base the choice on measurements. If both perform poorly, retain system TTS and propose a separate comparison of other local engines.

### 7.2. Reproducible MLX test

Use native arm64 Python in a dedicated virtual environment. Pin compatible package versions after testing and download models from a verified repository. If Python 3.12 is available, start with this test.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -U pip mlx-audio

mlx_audio.tts.generate \
  --model mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit \
  --text "Привет. Я могу озвучивать ответы Skydive." \
  --voice Vivian \
  --lang_code Russian \
  --stream
```

This example follows the published MLX Audio CLI. Check the installed version's `--help` output and README for changes. The first run requires a model download. Test another voice and English text as well. Listen to the samples and choose a pleasant, neutral voice. Verify offline synthesis after the download. Voice cloning must remain unnecessary.

### 7.3. Integration

- Keep one long-lived local Python worker with the model preloaded. Reuse it across phrases. Warm it up with a short silent test or measure cold-start latency separately.
- Send short requests from Swift through structured IPC, such as JSON Lines over stdin/stdout or a Unix socket. Frame binary audio safely, use a separate channel, or play it in the worker. Never expose a public network port. If using HTTP, bind to localhost only and restrict allowed origins.
- Stream synthesis and playback if the selected MLX API version yields PCM chunks. Verify the actual Python API and record the observed sample rate and sample format before configuring audio.
- Accept cancellation by request ID. Stop emitting or playing that request's chunks and discard stale chunks. If the underlying API cannot interrupt computation, ensure immediate silence and document the computation limitation in the report.
- Give one component ownership of the queue. Prevent multiple processes from speaking a response simultaneously. Run parallel inference only if measurements establish a need.
- Release resources if the worker crashes, the app exits, or MLX fails. If the user has enabled automatic fallback, resume with system TTS without repeating speech already heard. Otherwise, report the error and remain silent.
- Do not use a local LLM to edit responses at this stage.

**Acceptance criteria** — Test 20 responses with neural speech synthesis. Evaluate latency and quality separately and compare measurements with system TTS. The MVP must remain stable with system TTS if the model is too slow.

## 8. Phase 3 — macOS user interface

Provide a menu bar icon. Add a settings window only if needed.

### Required controls and settings

- Start, Pause, and Stop. Provide a separate user-configurable global shortcut for immediate silence. Avoid conflicts with Skydive shortcuts.
- Status indicators for Skydive unavailable, waiting for a response, speaking, paused, permission required, and TTS error.
- Engine selection between System TTS and Qwen3-TTS.
- An available voice and a default language setting with Auto, Russian, and English options.
- A test phrase, volume control, and speech rate where supported.
- Playback through the default system audio device. Optional device selection may follow Core Audio/AVAudioEngine testing.
- A separate launch-at-login option, off by default.
- Local diagnostics showing message and duplicate counts, timings, and errors without conversation text.

Keep keyboard focus with Skydive during operation and avoid obstructing its overlays. Treat the name as provisional. Give the utility a distinct visual identity. Never use Skydive branding as its logo or imply that it is an official OpenAI product.

### Acoustic feedback risk

Skydive listens through the microphone. It could interpret synthesized speech from speakers as user input, creating a feedback loop. Because Skydive can act on the computer, the loop could also trigger unintended actions.

- Test the first working scenario with headphones to prevent acoustic feedback.
- Provide immediate Stop/Mute. By default, never simulate clicks on Skydive's microphone control.
- Make no claims of full-duplex operation or voice interruption with Skydive's microphone active until echo prevention has been verified. During speaker tests, the user must supervise Skydive and mute its microphone manually or take turns speaking and listening.
- Automatic interruption when the user speaks is an optional later phase. It requires explicit microphone permission, voice activity detection (VAD), and separate verification. Keep it disabled unless the system reliably distinguishes user speech from its own audio.
- If feedback protection remains unresolved, document the supported headphone setup clearly in the README.

## 9. Metrics and testing

These are targets. Measure actual results on the target Mac using a monotonic clock. Account separately for cold start and model loading.

| Metric | MVP target |
|---|---|
| Text capture | At least 19 of 20 test responses. Break down results by Russian/English and UI type |
| User input or unrelated window content spoken in error | Zero instances in the test set |
| Duplicates within a response | Zero instances in the test set |
| Identical responses in independent turns | Speak both |
| UI to phrase ready | Median ≤500 ms after a stable segment appears |
| Phrase ready to first sound with a warm model | Median ≤1 s and P95 ≤2 s. Report observed values |
| Sustained generation for long responses | Prefer a real-time factor (RTF) <1, meaning generation outpaces playback, with no perceptible gaps |
| Stop to silence | ≤250 ms. Measure separately from computation stopping |
| Recovery after Skydive restarts | No manual reconfiguration or replay of stale messages |
| Overnight or background operation | No capture or speech of unrelated text. Wait without taking screenshots after Skydive quits |

Record four separate timestamps — `visibleStable` for stable AX/UI text, `phraseReady`, `firstPCM`, and `playbackStarted`. For OCR, estimate text appearance from captured frames and account for uncertainty of one capture interval. PCM availability does not establish audible onset. If acoustic onset was not measured, label the measurement as the start of audio delivery to the player.

### Test scenarios

1. Short Russian, short English, and mixed-language responses.
2. A long, incrementally growing response with multiple sentences and line breaks.
3. Repeated observations of unchanged text, a revision within one response, and two separate responses with identical content.
4. User input, a response, a UI label, and another window visible simultaneously. Speak only the response.
5. A drawing or pointer without text, a status message, then a text response.
6. Window movement, hiding, closure, and process restart. Restrict OCR to the supported area.
7. Stop, Pause, and queue changes during playback. Verify that stale responses stay silent after resuming.
8. Revoked Accessibility or Screen Recording permission. Verify that no workaround or incorrect speech occurs.
9. Worker crash or unavailability, a model that has yet to load, and loss of internet access after download.
10. Headphones first, then a supervised speaker test with explicit consent. Check for self-sustaining voice feedback.
11. At least ten minutes of use, including concurrent load from another app. Measure CPU, GPU, and memory usage both at idle and during synthesis.

Automate unit tests for filtering, MessageTracker, segmentation, and queue behavior using synthetic observations, including text revisions and cancellation. Run integration tests with the actual Skydive app on the target Mac before reporting any end-to-end pass. Record all metrics and test outcomes in `docs/benchmark.md`.

## 10. Suggested project structure

```
skydive-voice-bridge/
  README.md                  # Quick start, permissions, limitations, removal
  AGENTS.md                  # Project development instructions
  Package.swift              # If using a Swift package
  Sources/
    BridgeApp/               # Native app / menu bar
    BridgeCore/              # TextSource, MessageTracker, SpeechQueue
    AXProbe/                 # Diagnostic CLI
  Tests/
    BridgeCoreTests/
    fixtures/                # Synthetic or safe text only
  tts-worker/
    pyproject.toml
    worker.py
    tests/
  scripts/
    bootstrap.sh             # Reproducible setup without sudo
    run-dev.sh
  docs/
    discovery.md
    architecture.md
    benchmark.md
    decisions.md
```

Choose SwiftPM or an Xcode project after discovery. Maintain both only if justified. An Xcode project is acceptable for a full app bundle with a stable identifier, permissions, icon, and menu bar support. Explain the build and signing process. Require no global changes to system security settings.

## 11. Deliverables

- A standalone project with source code and tests.
- A working local MVP that automatically captures Skydive responses and reads them aloud.
- An installer, local build script, or reproducible step-by-step launch instructions for Mac.
- Documented AX/OCR capture verification and an up-to-date integration diagram.
- A selected and tested TTS model, pinned dependency versions, and system TTS fallback.
- A report with actual measurements, limitations, test results, and remaining work.
- A short user guide covering launch, minimum permissions, voice selection, stopping playback, quitting, and optional removal of the app, virtual environment, and model cache.

A TTS demonstration alone cannot establish readiness. Verify the full interaction in both languages on a real configuration. The user speaks to Skydive, Skydive acts or writes a response, and the user hears only that response. Capture must be automatic and the user must be able to stop playback.

## 12. Possible extensions after the MVP

- User-selected voice samples with permission to use them, Voice Design, or another TTS engine.
- Automatic interruption when the user speaks, once the feedback problem is resolved.
- Optional local pronunciation normalization for abbreviations and technical terms while preserving meaning.
- Support for other text-based AI agents through the shared TextSource interface.
- Migration from UI capture to a public Skydive interface if one becomes available.

Keep these features outside the required scope of the first release.

## 13. Primary English-language sources

The original brief lists the following sources as reviewed during preparation. Recheck current APIs and versions during implementation.

1. OpenAI — [Meet Skydive](https://openai.com/index/meet-skydive/)
2. OpenAI — [Using Skydive on your Mac](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac)
3. OpenAI — [Skydive feature documentation](https://learn.chatgpt.com/docs/features/skydive)
4. Apple — [Accessibility Inspector](https://developer.apple.com/documentation/accessibility/accessibility-inspector)
5. Apple — [AXUIElement / observer APIs](https://developer.apple.com/documentation/applicationservices/axuielement_h)
6. Apple — [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit)
7. Apple — [Recognizing Text in Images](https://developer.apple.com/documentation/vision/recognizing-text-in-images)
8. Apple — [macOS text speaking](https://support.apple.com/en-us/guide/mac-help/mh27448/mac)
9. Qwen — [Qwen3-TTS (official GitHub repository, Apache-2.0)](https://github.com/QwenLM/Qwen3-TTS)
10. MLX Audio — [primary Python engine](https://github.com/Neywa-Labs/mlx-audio)
11. MLX Community — [0.6B 8-bit model](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit)
12. Swift Qwen3-TTS — [evaluate this native alternative only if the Python worker complicates distribution](https://github.com/AtomGradient/swift-qwen3-tts)

## 14. First step for Codex

**Begin with Phase 0.** Identify the local process that creates Skydive's text overlays and determine whether the Accessibility API exposes response text. Build the CLI probe, request only essential permissions, run ten safe tests, present the results, and record the decision in `docs/discovery.md`. If AX is unavailable, investigate narrowly scoped OCR. Proceed to automatic playback with system TTS only after verifying the source.
