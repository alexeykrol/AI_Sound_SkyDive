# Voice Bridge speech benchmarks

## v0.2.0 release checks

We selected the 8-bit MLX conversion of Qwen3-TTS-12Hz-0.6B-CustomVoice for its small local footprint, shared English and Russian worker, preset voices and streaming generation. A [pinned revision](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit/tree/049ef77fe8816b536193c0c25f9a214d17921282) keeps the test setup reproducible. We tested whether this model met those needs. No other neural model or quantization was benchmarked head to head. The system voices offer a simpler installation.

On the M4 Max described below we created a fresh Python 3.13 environment, installed the locked dependencies and reused a local copy of the pinned model. Both runs used Serena with one warm-up. Each run covered the same ten short Russian and ten short English inputs, including a repeated greeting in each language. [All 40 rows](release-0.2.0.csv) follow the order in [benchmark.py](../benchmark.py). The model configuration warning described below recurred. All requests produced nonempty finite audio data.

| Streaming interval | Language | First PCM median | First PCM P95 | Median generation time | Median real-time factor |
| --- | --- | ---: | ---: | ---: | ---: |
| 0.32 s (release) | Russian | 92 ms | 319 ms | 626 ms | 0.226 |
| 0.32 s (release) | English | 115 ms | 449 ms | 476 ms | 0.241 |
| 0.40 s (baseline rerun) | Russian | 113 ms | 484 ms | 613 ms | 0.222 |
| 0.40 s (baseline rerun) | English | 97 ms | 409 ms | 396 ms | 0.227 |

At 0.32 s the model took 3.54 s to load. The combined median real-time factor of 0.232 means generation took about 0.23 seconds per second of audio. First PCM measures when the first chunk becomes available to Python. Playback, leading silence, voice recognition and Skydive processing are excluded. With ten observations per language, nearest-rank P95 is the slowest observation. Timing varies across runs. The onset and continuity experiments below informed the 0.32 s choice.

The four-voice comparison used synthetic Russian speech. Serena and Aiden were close on estimated onset. The samples let listeners compare delivery. We have no blinded preference scores, pronunciation error rates or basis for claiming one voice sounds most natural.

### Reproduce the release checks

From `skydive-voice-bridge/` after [installation](../../INSTALL.md), run

```sh
.venv/bin/python benchmark.py --interval 0.40
.venv/bin/python benchmark.py --interval 0.32
.venv/bin/python -m unittest test_output
bash test-engines.sh
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --clipboard-test
```

The local install passed signature verification and refused to overwrite an existing bundle. Ten audio unit tests passed. Silent checks covered saved preferences, layout, switching engines, bilingual requests and cancellation with restart. The clipboard test used a private pasteboard and locally dispatched shortcut events. It verified rejection of unmarked, empty, oversized and repeated items, preservation of the draft and foreground app, and three accepted submissions across macOS → Qwen → macOS. It did not exercise a physical keypress, read the user’s clipboard, or confirm audible playback.

## Earlier measurements, December 16, 2026

The test system was a Mac Studio M4 Max with 64 GiB of memory, macOS 26.7.1, Python 3.13.2 and mlx-audio 0.6.12. The model was MLX Qwen3-TTS 0.6B CustomVoice 8bit, with the revision pinned in `fetch-model.py`. Both weight files passed SHA-256 verification. Transformers warned about the configuration type, but the model and tokenizer loaded. Synthesis ran with `HF_HUB_OFFLINE` enabled. There was no separate test with the network disconnected.

`benchmark.py` used Serena for 10 short Russian and 10 short English utterances. Timing began at the generator call and included materializing the PCM array. Loading took 2.64 s in this run. An earlier sample run on first launch took 16.62 s to load and another 3.05 s to produce the first PCM. The benchmark excluded one warm-up and used a 0.4 s streaming interval. No conversations were recorded.

| Language | Median time to first PCM | P95 | Median time to completion | Median real-time factor | System `say` to completed file |
|---|---:|---:|---:|---:|---:|
| RU | 92 ms | 191 ms | 535 ms | 0.194 | 502 ms |
| EN | 107 ms | 317 ms | 435 ms | 0.219 | 592 ms |
| Combined | 95 ms | 191 ms | 478 ms | 0.208 | 566 ms |

The last column includes launching the process and writing the file with Milena or Samantha. Comparing it with time to first PCM cannot establish playback latency. The tests did not measure time from a spoken question to first sound, acoustic latency or quality as judged by a native speaker. All 20 utterances produced nonempty PCM arrays with finite values. In silent mode, one `worker.py` process handled both Russian and English requests without opening an output device. The samples in `samples/` contain only a synthetic phrase. See `benchmark.py` for the test order and prompts.

## Integration

In the first silent Swift → Python → PCM test, both requests completed. The worker measured 84 ms and 79 ms to first PCM. After menu and cancellation support was added, generation stopped at the first chunk of the first request. The process then reloaded the model and completed the second request. This did not test physical audio output or time to silence. Serena was the provisional voice pending a listening assessment. [Per-utterance data](timings.csv).

## Switching engines

In the Compare build, `test-engines.sh` verified persistence across three launches with isolated preferences (macOS → Qwen with Ryan → macOS with Ryan retained). The same phrase was repeated in silent mode. Milena produced two AIFF files of 101814 bytes each. Qwen Vivian produced the first PCM 99 ms after generation began and completed the request. Separate RU/EN, cancellation and restart tests passed. These tests did not assess sound quality or gaps during headphone playback.

## Output latency and continuity

The December 16 test used three synthetic Russian phrases with Serena and a warm model. Skydive input was unchanged. No new models were downloaded. Run the following from the project directory.

```sh
.venv/bin/python latency_probe.py
.venv/bin/python paced_test.py
.venv/bin/python test_output.py
bash test-engines.sh
```

`latency_probe.py` estimated signal onset from the first 10 ms window reaching −40 dBFS. Trimming used a more conservative −50 dBFS threshold, kept a 60 ms margin and applied only to the first chunk. A listening test is still needed to check quiet initial consonants.

| Phrase | Duration | Leading quiet before → after | Time to first simulated device write | Gap from empty queue |
|---|---:|---:|---:|---:|
| 1 | 5.52 s | 250 → 70 ms | 101 ms | 0 ms |
| 2 | 6.32 s | 210 → 60 ms | 134 ms | 0 ms |
| 3 | 5.04 s | 210 → 70 ms | 154 ms | 0 ms |

The last two columns come from a separate `paced_test.py` run. A separate thread received actual MLX chunks and simulated a 24 kHz device with a 50 ms buffer. All 43 chunks arrived on time. Estimated time to the first noticeable signal was 171, 194 and 224 ms, excluding device opening, text entry and Skydive request processing. For the previous sequential design, the same three phrases with an assumed 50 ms buffer yielded an estimated 314–418 ms of total gaps per phrase. The simulation could not establish the actual buffer size or the cause of the audible gaps.

Compare picks up the change the next time the Qwen worker starts. Restart any worker already loaded. Queue, error handling, cancellation, switching and preference persistence tests passed without acoustic output.

## Zero streaming interval

Run `.venv/bin/python interval_test.py`. The test used a warmed-up Serena model, five Russian phrases and five settings in varying order, with a fixed seed per phrase. In the installed mlx-audio 0.6.12, `_generate_with_instruct` uses `max(1, int(streaming_interval * 12.5))` tokens per chunk. Zero produces one token. This path does not wait for client requests to form a server batch.

| Interval (s) | Chunk (ms) | Median time to first PCM (ms) | Median estimated speech onset (ms) |
|---|---:|---:|---:|
| 0 | 80 | 30 | 260 |
| 0.16 | 160 | 47 | 260 |
| 0.24 | 240 | 63 | 201 |
| 0.32 | 320 | 69 | 139 |
| 0.40 | 400 | 81 | 151 |

For each utterance, estimated speech onset was the time to first PCM plus the remaining silence after `trim_lead` until the signal exceeded −40 dBFS. This version of the function processes only the first chunk and retains at least 160 ms when available. It cannot trim an 80 ms chunk at zero interval. Results apply to this algorithm and exclude audio device, window focus and Skydive delays. Gaps in raw chunks do not model all device delays. The 0.32 s interval beat 0.40 s in three of five cases. The provisional worker setting of 0.32 s still needs a listening test. Baseline comparisons retain the original 0.40 s interval. [25 measurements](intervals.csv).

## Trimming leading silence across chunks

Two separate experiments used the same local model. Latency here includes time from the generator call until the initial audio is ready, including any additional chunks needed to detect onset, plus the remaining silence before the first 10 ms window with RMS above −40 dBFS. Estimates exclude the audio device, UI, speech recognition and Skydive response time.

1. Reproduce the [interval comparison](head-test.csv) with `.venv/bin/python head_test.py`. Five Serena phrases and five intervals were tested with three processing methods applied to identical data. A zero in `guard_ms` marks the previous algorithm. At zero interval, median latency fell from 242 ms to 140 ms with a 60 ms margin and to 123 ms with a 40 ms margin. At 0.32 s with a 40 ms margin, the median was 121 ms and the maximum was 137 ms. At 0.24 s the median was slightly lower (118 ms), but the maximum reached 174 ms. The worker retained 0.32 s.
2. Reproduce the [four-voice test](head-voices.csv) with `.venv/bin/python verify_head.py`. Each voice had eight phrases. Paired comparisons used identical PCM and checked that the samples remaining after prefix removal matched byte for byte. The usual margin is 40 ms. A weak signal in the additional region restores the previous trim boundary. For a long quiet introduction, the algorithm examines up to three 320 ms chunks. If the first chunk has a weak signal without clear speech onset, it plays immediately in full. Internal pauses stay intact. Listening is still necessary to assess the first sounds.

| Voice | Previous median (ms) | New median (ms) |
|---|---:|---:|
| Serena | 152.5 | 127.5 |
| Vivian | 562 | 205.5 |
| Aiden | 147 | 126.5 |
| Ryan | 565.5 | 559.5 |

Low-level background sound often limited the improvement for Ryan. The difference between Serena and Aiden was too small to choose by speed in this sample. Subjective naturalness and actual headphone latency were not measured.

## External headphone test

After the three builds were merged, the working Voice Bridge app was tested with Qwen Serena. During the first listening test, the first chunk arrived in 75 ms and 13 writes reported an underflow. In `device_probe.py`, the same phrase is synthesized locally with a fixed seed. Zeros replace the audio when writing to the physical device. Each setting was tested once.

| Requested `sounddevice` latency (s) | Reported `stream.latency` | Writes with underflow |
|---|---:|---:|
| low | 16.7 ms | 12 |
| 0.016 | 58.7 ms | 0 |
| 0.025 | 110.3 ms | 0 |
| 0.08 | 421.3 ms | 0 |

The worker now requests 0.016 s output stream latency. A repeat playback in the app completed with no reported underflows. First PCM arrived in 77 ms. Driver latency does not measure acoustic delay. The number of writes reporting underflow cannot establish the number of audible gaps. No subjective comparison with other neural models was performed.
