"""Exercise the real worker queue at playback speed with a simulated device. No speaker."""
from time import monotonic,sleep
import mlx.core as mx
import numpy as np
from synth import load,chunks
from output_stream import play
from latency_probe import onset

class TimedSink:
    def __init__(self, rate):
        self.rate=rate
        self.end=None
        self.gaps=[]
    def __enter__(self):return self
    def __exit__(self,*args):
        sleep(max(0,(self.end or 0)-monotonic()))
    def write(self, pcm):
        t=monotonic()
        if self.end is None:
            self.end=t
            self.start=t
            self.lead=int(onset(pcm,self.rate))
        gap=max(0,t-self.end)
        self.gaps.append(gap)
        self.end=max(t,self.end)+len(pcm)/self.rate
        sleep(max(0,self.end-monotonic()-0.05))
        return gap>0

if __name__=='__main__':
    m=load()
    list(chunks(m,'Добрый день.','serena','Russian'))
    for j,text in enumerate(['Привет, Алекс! Я могу говорить с тобой по-русски. Как тебе мой новый голос?',
        'Открой окно настроек и выбери устройство вывода. Я продолжу, когда ты будешь готов.',
        'Подожди секунду, я ещё не закончил. Вернёмся к предыдущему вопросу.']):
        mx.random.seed(42+j)
        sink=TimedSink(24000)
        t=monotonic()
        n=play(chunks(m,text,'serena','Russian'),lambda sr:sink,lambda:None)
        print(j+1,len(sink.gaps),round((sink.start-t)*1000),sink.lead,n,round(sum(sink.gaps)*1000),flush=True)
