from time import monotonic as now
start=now()
from synth import *
import wave
model=load()
print('loaded',now()-start,flush=True)
for v in ['vivian','serena','ryan','aiden']:
    t=now()
    with wave.open(str(ROOT/'.build'/f'{v}.wav'),'wb') as w:
        for i,(sr,a) in enumerate(chunks(model,'Привет, Алекс! Я могу говорить с тобой по-русски. Как тебе мой новый голос?',v,'Russian')):
            if not i:
                print(v,'first',now()-t,sr,flush=True)
                w.setparams((1,2,sr,0,'NONE',''))
            w.writeframes((a*30000).astype('<i2').tobytes())
        print('duration',w.getnframes()/sr,'total',now()-t,flush=True)
