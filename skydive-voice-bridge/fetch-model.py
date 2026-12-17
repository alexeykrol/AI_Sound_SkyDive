"""Fetch the pinned model. Review model-manifest.json alongside revision changes."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess

ROOT = Path(__file__).resolve().parent
REPOSITORY = "mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit"
REVISION = "049ef77fe8816b536193c0c25f9a214d17921282"


def load_manifest():
    manifest = json.loads((ROOT / "model-manifest.json").read_text())
    if manifest["repository"] != REPOSITORY or manifest["revision"] != REVISION:
        raise ValueError("Model manifest does not match pinned revision")
    files = manifest["files"]
    if not files:
        raise ValueError("Empty model manifest")
    for path, entry in files.items():
        validate_path(path)
        if (type(entry["size"]) is not int or entry["size"] <= 0
                or not re.fullmatch("[0-9a-f]{64}", entry["sha256"])):
            raise ValueError(f"Invalid metadata for {path}")
    return files


def validate_path(path):
    if not path.endswith((".json", ".safetensors", ".txt")) or any(
        not re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.-]*", part)
        for part in path.split("/")
    ):
        raise ValueError(f"Invalid model path {path!r}")


@contextmanager
def directory(root, parts):
    # Keep each lookup relative to an open directory, including the final rename.
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
    fd = os.open(root, flags)
    try:
        for part in parts:
            try:
                os.mkdir(part, mode=0o700, dir_fd=fd)
            except FileExistsError:
                pass
            child = os.open(part, flags, dir_fd=fd)
            os.close(fd)
            fd = child
        yield fd
    finally:
        os.close(fd)


def valid(stream, entry):
    info = os.fstat(stream.fileno())
    if not stat.S_ISREG(info.st_mode) or info.st_size != entry["size"]:
        return False
    stream.seek(0)
    return hashlib.file_digest(stream, "sha256").hexdigest() == entry["sha256"]


def download(item, root=ROOT):
    path, entry = item
    validate_path(path)
    *parents, filename = path.split("/")
    with directory(root, [".build", REVISION, *parents]) as folder:
        try:
            fd = os.open(filename, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=folder)
        except FileNotFoundError:
            pass
        else:
            with os.fdopen(fd, "rb") as cached:
                if valid(cached, entry):
                    return

        temp = f".{filename}.{secrets.token_hex(16)}.part"
        fd = os.open(temp, os.O_RDWR | os.O_CREAT | os.O_EXCL, 0o600, dir_fd=folder)
        try:
            with os.fdopen(fd, "w+b", buffering=0) as stream:
                subprocess.run([
                    "/usr/bin/curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https",
                    # Redirect responses can be larger than tiny model metadata.
                    # The final body must still match the exact size and digest.
                    "--max-time", "600", "--max-filesize", str(max(65536,entry["size"])),
                    f"https://huggingface.co/{REPOSITORY}/resolve/{REVISION}/{path}",
                ], stdout=stream, check=True)
                if not valid(stream, entry):
                    raise ValueError(f"Size or SHA-256 mismatch for {path}")
                os.replace(temp, filename, src_dir_fd=folder, dst_dir_fd=folder)
        finally:
            try:
                os.unlink(temp, dir_fd=folder)
            except FileNotFoundError:
                pass
        print(path, entry["size"], flush=True)


if __name__ == "__main__":
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(download, load_manifest().items()))
