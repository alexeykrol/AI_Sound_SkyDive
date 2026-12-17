"""Look for two 1 Hz bursts separated by a pause, excluding steady clocks."""
import sys
from collections import defaultdict
from bisect import bisect_left
series = defaultdict(list)
for line in open(sys.argv[1]):
    row = line.split()
    if not row: continue
    if row[0] == 'event':
        _,ms,pid,event,n = row
        series[pid,event].append(int(ms)/1000)
    elif row[0] in ('prime','ready','done'): print(line.strip())
for (pid,event),ts in sorted(series.items()):
    bursts = [t for i,t in enumerate(ts) if i==0 or t-ts[i-1] > .4]
    def nearby(t):
        i=bisect_left(ts,t-.28)
        return i<len(ts) and ts[i]<=t+.28
    best=(0,0)
    for t in bursts:
        for delay in (7,8):
            if any(nearby(t+j) for j in (5,6)):continue
            score=sum(nearby(t+j) + nearby(t+delay+j) for j in range(5))
            best=max(best,(score,t))
    print(pid,event,'bins',len(ts),'pattern',best,'starts',*[round(t,1) for t in bursts[-18:]])
