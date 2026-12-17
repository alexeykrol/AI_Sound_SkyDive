"""Measure process launch to ready, with warm disk caches and no playback."""
import json
import select
import os
from pathlib import Path
from statistics import median
from subprocess import Popen, PIPE, TimeoutExpired
from time import perf_counter

root = Path(__file__).resolve().parents[1]
commands = {
    "swift": [".build/Voice Bridge Native.app/Contents/MacOS/NativeVoice", "model-manifest.json", ".build", "--silent"],
    "python": [".venv/bin/python", "-B", "worker.py", "--silent"],
}
results = {key: [] for key in commands}
for order in (commands, reversed(commands), commands):
    for key in order:
        start = perf_counter()
        with Popen(commands[key], cwd=root, env=dict(os.environ,VOICE_BRIDGE_MODEL_ROOT=str(root/".build")), stdin=PIPE, stdout=PIPE) as proc:
            try:
                if not select.select([proc.stdout], [], [], 120)[0]:
                    proc.kill()
                    raise TimeoutError(key)
                output = proc.stdout.readline()
                elapsed = perf_counter()-start
                proc.communicate(b"", timeout=20)
            except TimeoutExpired:
                proc.kill()
                raise
            if proc.returncode or output.strip() != b"ready":
                raise RuntimeError(key)
            results[key].append(elapsed)
            print(key,elapsed,flush=True)
print({key:median(values) for key,values in results.items()})
(root/".build/results/startup.json").write_text(json.dumps(results,indent=2)+"\n")
