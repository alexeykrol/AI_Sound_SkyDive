"""Paired timing estimates from real PCM blocks, no physical audio device."""
import csv
from statistics import median
from time import monotonic
import mlx.core as mx
import numpy as np
from interval_test import tests, intervals
from latency_probe import onset
from output_stream import prepare_head,trim_lead
from synth import load,chunks

def assess(blocks,rate,guard):
    cursor=0
    def rest():
        nonlocal cursor
        for cursor in range(1,len(blocks)):
            yield rate, blocks[cursor][1]
    first=blocks[0][1]
    if guard:
        head=prepare_head(rate,first,rest(),guard_ms=guard)
    else:
        head=trim_lead(first,rate)
    ready=blocks[cursor][0]
    original=np.concatenate([b for t,b in blocks])
    result=np.concatenate([head]+[b for t,b in blocks[cursor+1:]])
    assert np.array_equal(original[-len(result):],result)
    cut=len(original)-len(result)
    gap=0
    end=ready+1000*len(head)/rate
    for t,b in blocks[cursor+1:]:
        gap+=max(0,t-end)
        end=max(t,end)+1000*len(b)/rate
    lead=onset(result,rate)
    return [round(ready),int(lead),round(ready+lead),round(gap,1),round(1000*cut/rate)]

if __name__=='__main__':
    model=load()
    for i in intervals:list(chunks(model,'Да.', 'serena','Russian',i))
    rows=[]
    with open('docs/head-test.csv','w',newline='') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow('case interval_s guard_ms ready_ms leading_ms estimate_ms gap_ms cut_ms'.split())
        for j,text in enumerate(tests):
            for i in intervals[j:]+intervals[:j]:
                mx.random.seed(42+j)
                t=monotonic()
                blocks=[]
                for sr,a in chunks(model,text,'serena','Russian',i):
                    blocks.append(((monotonic()-t)*1000,a))
                for guard in [0,60,40]:
                    row=[j+1,i,guard,*assess(blocks,sr,guard)]
                    rows.append(row)
                    w.writerow(row)
                f.flush()
    for i in intervals:
        for guard in (0,60,40):
            group=[r for r in rows if r[1:3]==[i,guard]]
            print(i,guard,median(r[5] for r in group),max(r[5] for r in group),sum(r[6] for r in group))
