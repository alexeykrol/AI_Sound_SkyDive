"""Cross-voice check for the chosen 320 ms mode. No audio hardware."""
from head_test import assess,tests,load,chunks,mx,monotonic,csv,median
import numpy as np

if __name__ == '__main__':
    model=load()
    list(chunks(model,'Да.', 'serena','Russian',.32))
    with open('docs/head-voices.csv','w',newline='') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow('voice case old_ms adaptive_ms gap_ms cut_ms extra_cut_ms extra_peak'.split())
        for voice in ['serena','vivian','aiden','ryan']:
            rows=[]
            for j,text in enumerate(tests+['Шесть секунд.','Файл сохранён.','Слышишь меня?']):
                mx.random.seed(50+j)
                start=monotonic()
                blocks=[]
                for sr,pcm in chunks(model,text,voice,'Russian',.32):
                    blocks.append(((monotonic()-start)*1000,pcm))
                prev=assess(blocks,sr,0)
                new=assess(blocks,sr,'adaptive')
                diff=np.concatenate([b for t,b in blocks])[prev[4]*sr//1000:new[4]*sr//1000]
                row=[voice,j+1,prev[2],new[2],new[3],new[4],new[4]-prev[4],float(np.max(np.abs(diff),initial=0))]
                rows.append(row)
                w.writerow(row)
                f.flush()
            print(voice,median(r[2] for r in rows),median(r[3] for r in rows),max(r[-1] for r in rows),flush=True)
