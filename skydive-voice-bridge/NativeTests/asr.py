"""Local first-pass ASR check. From the project root, prepare once with

.venv/bin/python -m pip install --target .build/asr/packages --no-deps mlx-whisper==0.4.3 tiktoken==0.14.0 more-itertools==11.2.1 numba==0.68.1 llvmlite==0.50.0
mkdir -p .build/asr/model
for f in config.json weights.npz; do
  curl -fsSL -o ".build/asr/model/$f" "https://huggingface.co/mlx-community/whisper-small-mlx/resolve/45f3915923c7a79a5a5b5a7d909d39aeb0e5630e/$f"
done

Then run .venv/bin/python -B NativeTests/asr.py offline.
"""
import csv
import hashlib
import json
import os
import re
import sys

from scipy.signal import resample_poly

from compare import HERE, RESULTS, read_audio

ASR = RESULTS.parent / "asr"
os.environ.update(HF_HUB_OFFLINE="1", HF_HUB_DISABLE_TELEMETRY="1")
sys.path.insert(0, str(ASR / "packages"))
import mlx_whisper


def words(text):
    normalized = text.lower().replace("twenty-five", "25").replace("twenty five", "25")
    return re.findall(r"\w+", normalized.replace("двадцать пять", "25"))


if __name__ == "__main__":
    model = ASR / "model"
    for filename, digest in [
        ("config.json", "e8f58e638208af66d5d5d67801259dc7a12d199e971967a9f9d33a8e3635668e"),
        ("weights.npz", "55b6674c9b339702d486e2b1573839a66f8ec8f821ed2886993ef717a86b09f5"),
    ]:
        with (model / filename).open("rb") as f:
            if hashlib.file_digest(f, "sha256").hexdigest() != digest:
                raise ValueError(f"Unexpected {filename}")
    with (HERE / "phrases.tsv").open(encoding="utf-8") as f:
        phrases = list(csv.reader(f, delimiter="\t"))
    rows = []
    for key, language, reference in sorted(phrases, key=lambda row: row[0] != "04"):
        row = dict(id=key, reference=reference)
        for engine in ("python", "swift"):
            audio, _ = read_audio(RESULTS / engine / f"{key}.wav")
            result = mlx_whisper.transcribe(
                resample_poly(audio, 2, 3).astype("float32"),
                path_or_hf_repo=str(model), temperature=0.0,
                language={"Russian": "ru", "English": "en"}[language],
            )
            text = result["text"].strip()
            row[engine] = dict(text=text, match=words(text) == words(reference))
        rows.append(row)
        print(row, flush=True)
    (RESULTS / "asr.json").write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n")
