"""Offline check of known prime fixtures. No note contents required."""
from pathlib import Path
from statistics import median
from collections import defaultdict
from datetime import datetime
import sys

if len(sys.argv) < 2 or not all(arg.isdecimal() for arg in sys.argv[1:]):
    sys.exit("usage: notes-summary.py NOTES_PID [COMPARISON_PID ...]")
pid = sys.argv[1]
base = None
folder = Path(".build")
primes = [x for x in range(2,501) if all(x%d for d in range(2,x))]
series = defaultdict(list)
for line in (folder/"notes-events.log").read_text().splitlines():
    if line.startswith("event "):
        _,ms,p,k,count = line.split()
        series[p,k].append(int(ms))
    elif line.startswith("ready "):
        base = datetime.strptime(line[6:31], "%Y-%m-%d %H:%M:%S %z").timestamp() - int(line.split()[-1])/1000

if base is None:
    sys.exit("Missing pulse ready timestamp")

def read(name):
    runs = []
    for line in (folder/name).read_text().splitlines():
        if " prefix " not in line: continue
        date,clock,zone,ms,_,idx,num = line.split()
        i = int(idx)
        if not 1 <= i <= len(primes) or primes[i-1] != int(num):
            raise ValueError("Invalid fixture index or value")
        if not runs or i < max(runs[-1]): runs.append({})
        runs[-1].setdefault(i,(int(ms),datetime.strptime(f"{date} {clock} {zone}", "%Y-%m-%d %H:%M:%S %z").timestamp()))
    return runs

def summarize(points):
    indices = sorted(points)
    print("indices",min(indices),max(indices),"last",primes[max(indices)-1],"observations",len(indices))
    for pause in (False,True):
        vals = [points[n][0]-points[n-1][0] for n in indices if n-1 in points and ((n-1)%10==0)==pause]
        if vals: print("pause" if pause else "regular",len(vals),min(vals),median(vals),max(vals))
    # Coarse wall time aligns separate processes, then calibrate using Notes.
    origin = median(wall-ms/1000 for ms,wall in points.values())
    expected = [ms+(origin-base)*1000 for ms,wall in points.values()]
    ts = series[pid,'AXValueChanged']
    if not ts:
        sys.exit("No AXValueChanged samples for Notes. Check the PID and pulse --all-visible flag.")
    offsets = [min(ts,key=lambda t:abs(t-x))-x for x in expected]
    offset = median(offsets)
    targets = [x+offset for x in expected]
    for (p,k),samples in series.items():
        if p not in sys.argv[1:] or k!='AXValueChanged': continue
        times = [t for t in samples if targets[0]-350<=t<=targets[-1]+350]
        if not times: continue
        starts = [t for i,t in enumerate(times) if not i or t-times[i-1]>400]
        matched = sum(any(abs(t-x)<350 for t in starts) for x in targets)
        print(p,k,'bursts',len(starts),'aligned',matched,'max gap',max([b-a for a,b in zip(times,times[1:])] or [0]))

for run in read('notes-series.log'):
    print("Polling")
    summarize(run)
live = {}
for name in ['notes-live.log','extended.log']:
    runs = read(name)
    if not runs: continue
    points = runs[-1]
    common = sorted(live.keys() & points.keys())
    if live and not common: raise ValueError("no overlap")
    shift = median(live[n][0]-points[n][0] for n in common) if common else 0
    for n,(ms,wall) in points.items(): live.setdefault(n,(ms+shift,wall))
if live:
    print("Event callbacks")
    summarize(live)
