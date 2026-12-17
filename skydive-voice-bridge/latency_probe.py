"""Offline probe. Uses only local weights and synthetic speech. No audio device."""
from time import monotonic as now
from statistics import median
import sys, re, json
from pathlib import Path
from synth import ROOT, chunks, load
import numpy as np
import mlx.core as mx
from output_stream import trim_lead

def onset(a,sr):
    # First 10ms frame above -40 dBFS, not a microphone measurement.
    n=sr//100
    x=a[:len(a)//n*n].reshape(-1,n)
    idx=np.flatnonzero(np.mean(x*x,axis=1)>1e-4)
    if not idx.size:raise ValueError("no active frames")
    return idx[0]*10

def simulate(parts, lead, queued):
    # write() with a finite audio device buffer. This is a scenario, not a hardware trace.
    clock=end=gap=0.
    for i,(cost,length) in enumerate(parts):
        clock+=cost
        if i:gap+=max(0,clock-end)
        end=max(clock,end)+length
        if not queued:clock=max(clock,end-lead)
    return round(gap*1000)

def run():
    model=load()
    list(chunks(model,'Добрый день.','serena','Russian'))
    tests=['Привет, Алекс! Я могу говорить с тобой по-русски. Как тебе мой новый голос?',
           'Открой окно настроек и выбери устройство вывода. Я продолжу, когда ты будешь готов.',
           'Подожди секунду, я ещё не закончил. Вернёмся к предыдущему вопросу.']
    for j,text in enumerate(tests):
        mx.random.seed(42+j)
        parts=[];audio=[]
        t=now()
        for sr,chunk in chunks(model,text,'serena','Russian'):
            t2=now();parts.append((t2-t,len(chunk)/sr));audio.append(chunk);t=t2
        a=np.concatenate(audio)
        print(json.dumps(dict(case=j+1,frames=len(parts),first_ms=round(parts[0][0]*1000),
          leading_ms=int(onset(a,sr)),trimmed_ms=int(onset(trim_lead(audio[0],sr),sr)),duration_s=round(len(a)/sr,2),max_next_ms=round(max(p[0] for p in parts[1:])*1000),
          serial_gap_ms={str(buf):simulate(parts,buf/1000,False) for buf in [20,50,100]},
          parallel_gap_ms=simulate(parts,0,True))),flush=True)

def listen(path):
    from mlx_audio.stt.utils import load_model
    t=now()
    model=load_model(str(path))
    print('asr_load_ms',round((now()-t)*1000))
    files=sorted((ROOT/'samples').glob('*.wav'))
    expected='Привет, Алекс! Я могу говорить с тобой по-русски. Как тебе мой новый голос?'
    words=lambda s:re.findall(r'\w+',s.casefold())
    for f in files[:1]+files:
        t=now(); r=model.generate(str(f))
        elapsed=now()-t
        print(f.stem,round(elapsed*1000),words(r.text)==words(expected),flush=True)
if __name__=='__main__':
    if len(sys.argv)>1: listen(Path(sys.argv[1]))
    else: run()
