import argparse
import time, subprocess, statistics, math
parser = argparse.ArgumentParser(description="Measure local Qwen generation and macOS file synthesis.")
parser.add_argument("--interval", type=float, choices=(0.32, 0.4), default=0.4,
                    help="Use 0.32 for Voice Bridge 0.2.0 and 0.3.0 or 0.40 for the original baseline.")
interval = parser.parse_args().interval
start=time.monotonic()
from synth import *
m=load()
print('load',time.monotonic()-start,flush=True)
list(chunks(m,'Проверка.','serena','Russian',interval))
tests=['Привет, Алекс!', 'Я открыла настройки звука.', 'На сегодня осталось три задачи.', 'Хорошо, давай продолжим.', 'Встреча начнётся в десять утра.', 'Это первая строка. А вот и вторая.', 'Проверим, как звучат вопросы?', 'Сохранить документ в папке проекта?', 'Посмотри на значок в правом верхнем углу.', 'Привет, Алекс!', 'Hello, Alex!', 'I found the settings.', 'We can continue now.', 'What would you like to do next?', 'The file is ready.', 'There are three new messages.', 'Open the next page.', 'Thank you for your help.', 'This is the first sentence. Here is another.', 'Hello, Alex!']
stats=[]
for i,text in enumerate(tests):
    ru=i<10
    t=time.monotonic()
    subprocess.run(['say','-v','Milena' if ru else 'Samantha','-o',str(ROOT/'.build'/'bench.aiff'),'-f','-'],input=text.encode(),check=True)
    system=time.monotonic()-t
    t=time.monotonic()
    size=0
    for j,(sr,a) in enumerate(chunks(m,text,'serena','Russian' if ru else 'English',interval)):
        if j==0:first=time.monotonic()-t
        assert np.isfinite(a).all()
        size+=len(a)
    total=time.monotonic()-t
    assert size>0
    row=(first,total,size/sr,total*sr/size,system)
    stats.append(row)
    print(i,*[round(v,4) for v in row],flush=True)
for group in (stats[:10],stats[10:],stats):
    print('median',*(round(statistics.median(c),4) for c in zip(*group)),'p95',sorted(r[0] for r in group)[math.ceil(.95*len(group))-1])
