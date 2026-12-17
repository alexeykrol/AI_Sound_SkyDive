"""Create a self-contained local listening page from paired first-pass samples."""
import base64
import csv
import html
import io
import json
import numpy as np
from scipy.io import wavfile
from compare import HERE, RESULTS, read_audio

page = ['''<!doctype html><meta charset="utf-8"><title>Voice Bridge · A/B</title>
<style>body{font:17px system-ui;max-width:800px;margin:40px auto;background:#101825;color:#eef4ff}
article{padding:16px 24px;margin:18px 0;background:#1c293e;border-radius:16px}
section{display:flex;gap:20px;flex-wrap:wrap}audio{display:block;margin:10px 0}small{color:#98dacf}
</style><h1>Voice Bridge · A/B</h1><p>Serena · Qwen3-TTS 0.6B 8-bit · 24 kHz · Seed 42</p>''']
metrics = []
with (HERE/"phrases.tsv").open(encoding="utf-8") as f:
    for key, lang, phrase in csv.reader(f, delimiter="\t"):
        page.append(f'<article><small>{key} · {lang}</small><h3>{html.escape(phrase)}</h3><section>')
        pair = []
        for engine, title in [('python','Python · v0.3.0'),('swift','Swift · Native')]:
            audio, _ = read_audio(RESULTS/engine/(key+'.wav'))
            pair.append(audio)
            buf = io.BytesIO()
            wavfile.write(buf, 24000, np.rint(audio*32768).clip(-32768,32767).astype('int16'))
            data = base64.b64encode(buf.getvalue()).decode()
            page.append(f'<label>{title}<audio controls preload="none" src="data:audio/wav;base64,{data}"></audio></label>')
        page.append('</section></article>')
        a,b = pair
        metrics.append(dict(id=key, python_samples=len(a), swift_samples=len(b),
                            correlation=float(np.corrcoef(a,b)[0,1]) if len(a)==len(b) else None))
(RESULTS/'listen.html').write_text('\n'.join(page), encoding='utf-8')
(RESULTS/'paired.json').write_text(json.dumps(metrics,indent=2)+'\n')
