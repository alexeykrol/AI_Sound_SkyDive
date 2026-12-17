"""Generate a fixed test phrase and replace it with zeros at the device boundary."""
import time
import sounddevice as sd
import numpy as np
import mlx.core as mx
from synth import load,chunks
from output_stream import play

text='Привет, Алекс! Говорит Серена. Проверим, как звучит мой голос. Слышишь ли ты каждое слово, или речь всё ещё прерывается?'
class Zeros(sd.OutputStream):
    def write(self,pcm):
        result=super().write(np.zeros_like(pcm))
        return result
if __name__=='__main__':
    m=load()
    list(chunks(m,'Проверка.','serena','Russian',.32))
    for latency in (0.08,'low',0.016,0.025):
        mx.random.seed(42)
        def output(sr):
            stream=Zeros(samplerate=sr,channels=1,dtype='float32',latency=latency)
            print('device',latency,stream.latency,flush=True)
            return stream
        t=time.monotonic()
        misses=play(chunks(m,text,'serena','Russian',.32),output,lambda:None)
        print('underflows',misses,'elapsed',time.monotonic()-t,flush=True)
