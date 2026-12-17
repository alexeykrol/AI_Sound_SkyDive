"""Local JSON lines. Only statuses and request numbers go to stdout."""
import sys, json, time
from output_stream import play
out=sys.stdout
sys.stdout=sys.stderr
from synth import load,chunks
import sounddevice as sd

def send(*parts):
    print(*parts,file=out,flush=True)

INTERVAL = 0.32

def run():
    dry='--silent' in sys.argv
    model=load()
    list(chunks(model,'Проверка.','serena','Russian',interval=INTERVAL))
    send('ready')
    for line in sys.stdin:
        job=json.loads(line)
        num=job['id']
        try:
            text=job['text'].strip()
            assert text and len(text.encode())<=3000
            class Silent:
                def __enter__(self): return self
                def __exit__(self,*args): pass
                def write(self,pcm): return False

            def output(rate):
                if dry:
                    return Silent()
                return sd.OutputStream(samplerate=rate,channels=1,dtype='float32',latency=0.016)

            t=time.monotonic()
            def first():
                send('pcm',num,round(1000*(time.monotonic()-t)))
            underruns=play(chunks(model,text,job['voice'],job['language'],interval=INTERVAL),output,first)
            if underruns:
                send('underruns',num,underruns)
            send('done',num)
        except Exception as err:
            send('error',num,type(err).__name__)
if __name__=='__main__':run()
