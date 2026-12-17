"""Summarize paired offline runs. Timing and signal checks do not measure intelligibility."""
import csv
import json
from pathlib import Path
from statistics import median
import sys

import numpy as np
from scipy.io import wavfile

HERE = Path(__file__).resolve().parent
RESULTS = HERE.parent / ".build/results"


def read_audio(path):
    rate, audio = wavfile.read(path)
    if rate != 24000 or audio.ndim != 1 or not len(audio) or not np.isfinite(audio).all():
        raise ValueError(f"Expected finite mono 24 kHz audio in {path}")
    if audio.dtype.kind == "i":
        scale = float(-np.iinfo(audio.dtype).min)
        rails = (audio == -scale) | (audio == scale - 1)
        audio = audio.astype(float) / scale
    elif audio.dtype.kind == "f":
        rails = np.abs(audio) >= 1
    else:
        raise ValueError(f"Unsupported WAV type in {path}")
    peak = float(np.max(np.abs(audio)))
    if peak == 0:
        raise ValueError(f"Silent recording in {path}")
    return audio, dict(duration_s=len(audio)/rate, peak=peak,
                       rms=float(np.sqrt(np.mean(audio.astype(float)**2))),
                       rail_samples=int(rails.sum()))


def analyze(engine):
    directory = RESULTS / engine
    timings = json.loads((directory / "metrics.json").read_text())
    indexed = {(row["pass"], row["id"]): row for row in timings}
    with (HERE / "phrases.tsv").open(encoding="utf-8") as f:
        phrases = list(csv.reader(f, delimiter="\t"))
    expected = {(run, key) for run in (1, 2) for key, _, _ in phrases}
    if set(indexed) != expected or len(timings) != len(expected):
        raise ValueError(f"Expected two complete passes in {directory}")
    rows = []
    for run, key in sorted(expected):
        row = indexed[run, key]
        if not (0 < row["first_s"] <= row["total_s"] and row["chunks"] > 0):
            raise ValueError(f"Invalid timings for {engine} {run} {key}")
        first = directory / f"{key}.wav"
        path = first if run == 1 else directory / f"{key}-2.wav"
        samples, signal = read_audio(path)
        same = None if run == 1 else np.array_equal(samples, read_audio(first)[0])
        rows.append(dict(engine=engine, **row) | signal |
                    dict(rtf=row["total_s"]/signal["duration_s"], identical_to_first=same))
    for run in (1, 2):
        group = [r for r in rows if r["pass"] == run]
        medians = {k: round(median(r[k] for r in group), 5)
                   for k in ("first_s", "total_s", "duration_s", "rtf")}
        print(engine, run, "medians", medians, "max peak", round(max(r["peak"] for r in group), 5),
              "rail samples", sum(r["rail_samples"] for r in group))
    print(engine, "identical rerenders", sum(r["identical_to_first"] is True for r in rows))
    return rows


if __name__ == "__main__":
    engines = sys.argv[1:] or ["python", "swift"]
    results = [row for name in engines for row in analyze(name)]
    (RESULTS / "comparison.json").write_text(json.dumps(results, indent=2, allow_nan=False) + "\n")
