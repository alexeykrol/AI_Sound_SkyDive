# Capturing Skydive responses

December 16, 2026, Mac local time. Phase 0 remains open.

The test system ran macOS 26.7.1 (25G241) on arm64, Apple M4 Max, 64 GiB, with Swift 6.1, Command Line Tools and Python 3.15.3. ChatGPT 26.1212.42035 was installed alongside ChatGPT Classic. Two copies of Skydive 26.1214.1002552 (`com.openai.sky.dive`) were found, one inside ChatGPT and one in `~/.codex/skydive`. The running SkydiveHelper (`com.openai.sky.dive.agent`) belonged to the second copy.

## Initial observations

- The main Skydive process was absent at first. Accessibility (AX) was available. The helper's `AXWindows` query succeeded and returned zero windows. The system accepted subscriptions to `AXWindowCreated`, `AXUIElementDestroyed`, `AXValueChanged`, `AXLayoutChanged` and `AXCreated`. Event delivery during response display was still untested.
- A control run with the main ChatGPT process ID (PID) was rejected before the probe read the tree. This verified the process restriction only. Response classification remained untested.
- No text tests had run. The source of the response was unconfirmed, so it was too early to choose between AX and optical character recognition (OCR).

## Running from the project directory

```sh
mkdir -p .build
swiftc Sources/ax-probe.swift -o .build/ax-probe
.build/ax-probe "$(pgrep -x Skydive)" 30
```

Exactly one Skydive process must be active. The second argument specifies seconds. Omit it for a single check. The probe reads roles and lengths of nonempty attributes, skips input fields, prints no arbitrary text and saves no snapshots to disk. Polling every 250 ms supplements the event counter.

## Criteria for advancing

Require at least 9 exact extractions from 10 responses and zero false positives from input or unrelated windows. Test two languages, two independent identical responses, note updates and note closure. Matching a test string alone cannot establish its source.

For `AXStaticText`, the probe also flags exact matches to predefined arithmetic results. The index identifies the result, so repeated answers share an index across turns. First ask for a note containing only the result of 37 + 46. Then test 81 − 24, 8 × 9, 100 − 9, 8 × 8, 19 × 2, 80 − 4, 60 − 7, 90 − 1 and 37 + 46 again. Speak some prompts in English. Testing response language also requires separate Russian and English phrases.

## First test with Skydive running

The main app ran from `~/.codex/skydive`. At rest it had three visible windows, two on layer 104 and one full-screen window on layer 102. ChatGPT ran in a separate process. Ownership of the note itself remained unknown.

The user confirmed that 83 appeared on a repeat request. AX showed transitions between three and four windows and delivered notifications, but no exact match appeared in `AXStaticText`. Other attributes, other processes or short-lived text remained possible. A single OCR check after the first request missed 83. On the repeat, there was no confirmation that OCR processed a frame containing the answer. A streaming probe of layer 102 received an initial frame with no recognized text and was stopped. None of these results establishes that the text was inaccessible.

The next experiment aimed to identify the owner of the display. Build with `swiftc Sources/window-trace.swift -o .build/window-trace`. The probe compares visible window metadata for 120 seconds without reading content. Changes inside a window may leave its geometry unchanged and go undetected. Timing alone cannot establish text ownership.

## Matching display and dismissal without screenshots

For repeat tests, `window-trace` now takes the Skydive PID and filters events by owner. Build the auxiliary probes `routes` (window metadata) and `events` (AX notifications and known markers) separately in the same way. Both take the same PID.

- When the note closed at 19:19:53–54 PST, a 22 × 22 window owned by Skydive appeared and disappeared on layer 103. Its purpose remains unknown. A full-screen window from the same process on layer 106 disappeared later at 19:20:14.
- The Russian test prompt “Маяк” (“Beacon”) triggered a series of `AXValueChanged` and `AXTitleChanged` events. The user confirmed a visible result. At 19:20:46 only two layer 104 windows and a full-screen layer 102 window were visible. AX showed no children for the latter. The probe could not extract “Маяк” directly. Layer 106 cannot be treated as a necessary sign of note display.
- Window ownership does not reveal drawing command parameters. There was still no evidence of a separate note process or an accessible text event. Do not trigger speech synthesis from these signals.

## Timed sequence experiment

```sh
swiftc Sources/pulse.swift -o .build/pulse
(umask 077; .build/pulse > .build/pulse.log)
python3 Sources/pulse-summary.py .build/pulse.log
```

The session was capped at 240 seconds. Sources included Accessibility notifications from visible window owners, Skydive, its helper and ChatGPT, plus changes to the window list and geometry. The observer cannot receive arbitrary drawing commands. It used no images, microphone, process memory reads or network messages. For third-party processes it logged only PIDs, event codes and counts. For Skydive it accepted only exact test-prime matches in announcements or attributes of noneditable elements. Changes were grouped into roughly 100 ms bins using monotonic time since launch.

The plan called for five numbers one second apart, a three-second pause and five more numbers. Even before the test, the system ControlCenter sent `AXTitleChanged` and `AXValueChanged` roughly once a second. The `pattern` score counts the most matching time points out of 10 with a 280 ms tolerance and a pause check. It cannot measure extraction accuracy. Window tracking misses pixel changes when geometry stays fixed.

### First run

**The recording may not cover the full sequence.** The user observed sequential display with a pause. In a screenshot supplied later, Skydive reported that input had interrupted the initial displays and that it repeated the full sequence after a reply in Codex. The screenshot could not establish when the repeat ran or whether it finished. The observer was ready at 19:23:16 PST and the last event occurred around 19:25:10. Recording stopped before the 240 s limit. The trace cannot establish whether events reflected the intended pause during a complete display.

Notifications and geometry changes covered seven PIDs. The Skydive subscription received `AXValueChanged` events from 48.069 to 101.022 s after launch. The largest gap between occupied bins was 237 ms. Across all Skydive subscription categories, the mean rate from 49 to 87 s was 140.05 events/s. The ControlCenter subscription showed similar activity. There were zero accepted number matches. No PID and event type pair matched more than 5 of 10 time points under this heuristic. Event rate changes within the stream and display through a UI absent from AX remain possible. No precise external timestamps marked individual number changes. This run does not count as 10 independent responses.

After the experiment, `pulse.swift` gained a further AX source PID check before comparing numbers. A follow-up run should also group events by element owner, role and a stable within-session identifier to separate animation from content.

## Apple Notes control, December 16, 2026

Signal recording started at 19:30:53 PST and observation of the active Notes editor began at 19:31:07. No images were used. The first probe, `notes.swift`, periodically checked the active Notes text field. The local log contained only status information and confirmed test sequence positions. Each `AXValue` read inspected the entire field in memory. **Use this probe only in an isolated test note.** In `notes-events.swift`, an `AXValueChanged` notification triggers a read restricted by size, owner and selected element. Two instances of the event probe overlapped briefly. The analyzer `notes-summary.py` separates repeats and aligns logs by time. Timing helps diagnose delivery but cannot identify who entered the text.

- The first sequence reached 113 (30 numbers). There was no separate marker for 2 because checking begins with the pair 2, 3. All 29 observations at positions 2 through 30 had corresponding groups of Notes changes.
- The repeat started at 19:32:30. Notifications yielded positions 2–33 without gaps. Each check compared the complete accumulated number sequence with the reference. The median of 28 ordinary intervals was 1.0005 s. Three longer intervals ranged from 3.981 to 4.006 s. Polling also detected all 32 positions. During this period the longest gap between bins containing `AXValueChanged` in the Skydive subscription was just 121 ms.
- After 137, positions 61 and 62 (283 and 293) appeared in the editor. The preceding 27 expected numbers were missing at that point. The strict prefix check stopped accepting the sequence even though two edit events were recorded. The cause remains unknown.
- The control confirms that the Notes field value was accessible after an edit. Events signal when to read the field. They cannot establish access to Skydive's own pop-up note text or identify its author.

## Free-form voice conversation in a separate window, December 16, 2026

The first conversation test excluded concurrent tasks. The prototype in `Sources/VoiceBridge.swift` takes the text in a visible field when Enter is pressed and sends it to the local macOS speech synthesizer. Build with `bash build-voice.sh` and launch with `open ".build/Voice Bridge.app"`. The test used external headphones.

By 19:59 PST the log showed seven successful `say` completions with Milena. The first two were a demo and a predefined phrase confirmed by the user. Five more successful completions followed. Skydive reported composing and entering its own replies to spoken questions. The user confirmed audible output. The log contains no utterance text and cannot establish authorship, the number of distinct questions or whether every phrase was audible.

The test demonstrated conversation through a separate field. Entry requires focus. Concurrent work in another window, automatic annotation reading and complete delivery remain untested. This experiment does not count toward the 9-of-10 threshold for the original capture method. By agreement, Terminal was reserved for engineering feedback and questions.

## Resuming voice conversation after a context reset

Skydive reported sending the first reply as an on-screen annotation before checking the saved preference. The Voice Bridge instance log shows successful completions 6–8 but contains no Skydive request IDs. The screen reply cannot be matched to a particular event. Selecting Qwen and Serena saves synthesis settings only. Voice Bridge never receives messages that Skydive leaves on screen.

The [proposed custom instruction](skydive-voice-instructions.txt) has been prepared. Its application remains unconfirmed. Review existing Custom instructions in [Skydive settings](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac) and reconcile the rule with them while retaining other preferences. Duplicating an equivalent rule will not help. In particular, check whether Skydive knows after a reset that the voice conversation is still active.

With user consent, test at the next natural context recovery. Record the last accepted phrase number. The first ordinary question in voice mode should produce one new number and one audible reply without prompting. An explicit text-only request should leave the number unchanged. If the number advances without sound, check output. If it stays unchanged, check for a draft, field readiness and the output method Skydive actually used. Do not reset an active task for this test.

## Persistent instructions and screen sharing, December 16, 2026

For Skydive 26.1214.1002552, inspection of the installed app directories, Application Support, group container, macOS preference keys and Codex configuration found no supported user Markdown file for Skydive or setting to disable video while keeping voice active. The review excluded private databases, task history and internal connections. The absence of a file in those locations does not reveal how sessions work internally.

[OpenAI Help](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac) describes ChatGPT → Settings → Skydive → Custom instructions → Edit. The [Skydive guide](https://learn.chatgpt.com/docs/features/skydive) also describes memory and combined audio and video input. The review found no guarantee that instructions reload after compaction. The [Codex guide](https://developers.openai.com/codex/guides/agents-md/) describes how Codex collects instructions at startup. It does not establish the same behavior for Skydive.

The [architecture overview](https://openai.com/index/meet-skydive/) describes continuous desktop streaming. Asking Skydive to consider the screen only on request guides behavior. It does not disable capture, guarantee privacy or establish cost savings. Voice Bridge itself currently requires interaction with a visible window. The [instruction text](skydive-voice-instructions.txt) was prepared for the user settings field. Automatic file loading and persistence in settings remain unconfirmed.


## Diagnostic boundaries after review

These are standalone research utilities. The app build excludes them. By default `pulse` limits event subscriptions and reported geometry to Skydive and its helper. Use `pulse --all-visible` only in a controlled session to include other visible apps in the metadata comparison. The system window list can contain unrelated window metadata. No third-party notification payloads are requested by this comparison. Keep logs private.

For the Notes control, use an isolated test note, focus its editor before starting and do not switch notes while observing. Both probes pin the editor and bound the text length. Notes can reuse an editor for different notes. Run `notes-summary.py NOTES_PID [COMPARISON_PID ...]` on the resulting logs. The OCR probes are separate, optional screen capture tools.
