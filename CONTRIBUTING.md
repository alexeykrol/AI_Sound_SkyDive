# Contributing to Voice Bridge

Start with the [build instructions](README.md#quick-start). The macOS engine is enough to check the panel and keyboard workflow. Changes to neural speech need the [Qwen environment](README.md#add-local-neural-speech).

## Report a problem

[Open an issue](https://github.com/alexeykrol/AI_Sound_SkyDive/issues/new) with the version, macOS release, Mac chip, engine, voice, and output device. Include a short invented phrase, the steps you followed, and what you heard or saw.

For a missing reply, check whether the text reached the panel, whether the message number advanced, and whether playback started. Those observations help separate focus problems from speech failures.

Keep real conversations, screenshots of private apps, credentials, and personal paths out of public reports.

## Submit a change

1. Create a branch from `main` and keep the change focused.
2. Run the [relevant checks](README.md#verify-a-build). For a UI change, try opening the panel, submitting a reply, and returning to the previous app. For audio changes, test both languages and cancellation.
3. Describe what you tested, what remains unverified, and any new permissions or network access. Keep weights, virtual environments, builds, and diagnostic logs out of the patch.

For latency claims, specify whether you measured the first generated buffer, the start of playback, or audible speech. The [benchmark notes](skydive-voice-bridge/docs/benchmark.md) explain how these differ.
