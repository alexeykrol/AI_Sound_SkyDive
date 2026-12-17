import os
os.environ.update(HF_HUB_OFFLINE="1",HF_HUB_DISABLE_TELEMETRY="1",TOKENIZERS_PARALLELISM="false")
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent
def verified_model(root):
    import hashlib
    import json
    manifest = json.loads((ROOT / "model-manifest.json").read_text())
    model = root / manifest["revision"]
    if root.is_symlink() or model.is_symlink() or not model.is_dir():
        raise ValueError("Missing or linked model directory")
    paths = list(model.rglob("*"))
    if any(p.is_symlink() for p in paths):
        raise ValueError("Linked model entry")
    actual = {p.relative_to(model).as_posix() for p in paths if not p.is_dir() and p.name != ".DS_Store"}
    if actual != set(manifest["files"]):
        raise ValueError("Unexpected model file list")
    for name, expected in manifest["files"].items():
        path = model / name
        if not path.is_file() or path.stat().st_size != expected["size"]:
            raise ValueError("Invalid model file")
        with path.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != expected["sha256"]:
                raise ValueError("Invalid model digest")
    return model


def load():
    from mlx_audio.tts.utils import load_model
    model_root = Path(os.environ.get('VOICE_BRIDGE_MODEL_ROOT') or ROOT/'.build')
    return load_model(str(verified_model(model_root)))
def chunks(model,text,voice,lang,interval=0.4):
    for r in model.generate(text=text,voice=voice,lang_code=lang,stream=True,streaming_interval=interval,temperature=0.4,max_tokens=min(1500,60+len(text)*3)):
        a=np.asarray(r.audio,dtype=np.float32).reshape(-1)
        if not a.size:
            continue
        if not np.isfinite(a).all():
            raise ValueError('non-finite audio')
        if not isinstance(r.sample_rate, (int, np.integer)) or r.sample_rate <= 0:
            raise ValueError('invalid sample rate')
        yield int(r.sample_rate),np.clip(a,-1,1)
