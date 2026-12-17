import os
os.environ.update(HF_HUB_OFFLINE="1",HF_HUB_DISABLE_TELEMETRY="1",TOKENIZERS_PARALLELISM="false")
from pathlib import Path
import numpy as np
from mlx_audio.tts.utils import load_model
ROOT=Path(__file__).resolve().parent
def load():
    return load_model(str(ROOT/'.build'/'049ef77fe8816b536193c0c25f9a214d17921282'))
def chunks(model,text,voice,lang,interval=0.4):
    for r in model.generate(text=text,voice=voice,lang_code=lang,stream=True,streaming_interval=interval,temperature=0.4,max_tokens=min(1500,60+len(text)*3)):
        a=np.asarray(r.audio,dtype=np.float32).reshape(-1)
        if a.size: yield r.sample_rate,np.clip(a,-1,1)
