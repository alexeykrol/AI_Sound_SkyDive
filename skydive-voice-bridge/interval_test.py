"""Compare MLX chunk duration, including initial silence, with no hardware playback."""
from latency_probe import onset
from output_stream import trim_lead
from synth import chunks, load
from statistics import median
from time import monotonic
import mlx.core as mx
import numpy as np
import csv

tests=['Привет, Алекс! Я могу говорить с тобой по-русски. Как тебе мой новый голос?',
       'Открой окно настроек и выбери устройство вывода. Я продолжу, когда ты будешь готов.',
       'Подожди секунду, я ещё не закончил. Вернёмся к предыдущему вопросу.',
       'Сейчас я проверю звук.', 'Что ты думаешь об этом?']
intervals=[0.,.16,.24,.32,.4]

def measure(model, j, interval):
    mx.random.seed(42+j)
    blocks=[]
    start=monotonic()
    for sr,a in chunks(model,tests[j],'serena','Russian',interval):
        blocks.append(((monotonic()-start)*1000,a))
    end=gap=0.
    for t,a in blocks:
        if end:gap+=max(0,t-end)
        end=max(t,end)+1000*len(a)/sr
    raw=blocks[0][1]
    head=trim_lead(raw,sr)
    leading=onset(np.concatenate([head]+[a for _,a in blocks[1:]]),sr)
    first=blocks[0][0]
    return [j+1,interval,round(1000*len(raw)/sr),round(first),leading,round(first+leading),
            round(blocks[-1][0]),round(gap)]

if __name__=='__main__':
    model=load()
    for i in intervals:list(chunks(model,'Да.', 'serena','Russian', i))
    with open('docs/intervals.csv','w',newline='') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow('case,interval_s,block_ms,first_pcm_ms,leading_ms,estimated_onset_ms,total_ms,raw_gap_ms'.split(','))
        rows=[]
        for j in range(len(tests)):
            for i in intervals[j:]+intervals[:j]:
                r=measure(model,j,i)
                rows.append(r)
                w.writerow(r)
                f.flush()
        for i in intervals:
            print(i,[median(c) for c in list(zip(*(r for r in rows if r[1]==i)))[2:]])
