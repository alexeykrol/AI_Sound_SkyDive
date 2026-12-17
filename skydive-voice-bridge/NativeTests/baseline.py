"""Offline comparison with the shipping Python generator. No audio output device."""
import csv
import json
from pathlib import Path
import sys
from time import perf_counter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT))
import synth
import mlx.core as mx
import numpy as np
from scipy.io import wavfile

OUT = ROOT / ".build/results/python"


def generate(model, language, text):
    mx.random.seed(42)
    audio = []
    start = perf_counter()
    for rate, chunk in synth.chunks(model, text, "serena", language, 0.32):
        if not audio:
            first = perf_counter() - start
            sr = rate
        elif rate != sr:
            raise ValueError("Sample rate changed")
        audio.append(chunk)
    total = perf_counter() - start
    if not audio:
        raise ValueError("Empty output")
    samples = np.concatenate(audio)
    duration = len(samples) / sr
    return sr, samples, dict(first_s=first, total_s=total, chunks=len(audio),
                             duration_s=duration, rtf=total/duration,
                             peak=float(np.max(np.abs(samples))),
                             rail_samples=int(np.sum(np.abs(samples) >= 1)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    model = synth.load()
    generate(model, "Russian", "Проверка.")
    with (HERE / "phrases.tsv").open(encoding="utf-8") as f:
        phrases = list(csv.reader(f, delimiter="\t"))
    rows = []
    for run in (1, 2):
        for key, language, text in phrases:
            sr, samples, metrics = generate(model, language, text)
            print(run, key, metrics, flush=True)
            rows.append({"id": key, "pass": run, **metrics})
            name = key if run == 1 else key + "-2"
            wavfile.write(OUT / f"{name}.wav", sr, samples)
    (OUT / "metrics.json").write_text(json.dumps(rows, indent=2) + "\n")
