"""Bounded single-utterance playback. Keep MLX on its original thread."""
from concurrent.futures import ThreadPoolExecutor
from queue import Queue, Full
import numpy as np


def trim_lead(pcm, rate):
    """Trim only the first buffer. Preserve a 60 ms attack and at least 160 ms of PCM."""
    hop = max(1, rate // 100)
    frames = pcm[:len(pcm)//hop*hop].reshape(-1, hop)
    active = np.flatnonzero(np.mean(frames*frames, axis=1) >= 1e-5)
    if not active.size:
        return pcm
    cut = min((int(active[0])-6)*hop, rate//4, len(pcm)-16*hop)
    return pcm[max(0, cut):]


def play(source, open_stream, on_first):
    buffers = Queue(maxsize=6)

    def consume(rate, first):
        underruns = 0
        with open_stream(rate) as stream:
            block = first
            while block is not None:
                underruns += bool(stream.write(block))
                block = buffers.get()
        return underruns

    def put(block):
        while True:
            if future.done():
                future.result()
                raise RuntimeError('audio sink closed')
            try:
                buffers.put(block, timeout=0.05)
                return
            except Full:
                continue

    source = iter(source)
    rate, first = next(source)
    on_first()
    first = prepare_head(rate, first, source, guard_ms="adaptive")
    with ThreadPoolExecutor(max_workers=1) as pool:
        future = pool.submit(consume, rate, first)
        try:
            for sr, block in source:
                if sr != rate:
                    raise ValueError('sample rate changed')
                put(block)
        finally:
            if not future.done():
                put(None)
        return future.result()


def prepare_head(rate, first, source, *, guard_ms=60):
    """Consume only the initial prefix, stopping on activity or a bounded timeout.

    Preserve quiet attacks, at least 80 ms of playback and every later sample.
    If no activity is found, leave the prefix intact.
    """
    hop = max(1, rate // 100)
    head = first
    adaptive = guard_ms == "adaptive"
    limit = 96 if adaptive else 32
    while True:
        frames = head[:len(head)//hop*hop].reshape(-1, hop)
        active = np.flatnonzero(np.mean(frames*frames, axis=1) >= 1e-5)
        if active.size:
            start = int(active[0])
            if adaptive:
                # For long quiet intros, treat even faint onsets as speech.
                if start >= 32:
                    sensitive = ((np.mean(frames*frames,axis=1) >= 2.5e-6) |
                                 (np.max(np.abs(frames),axis=1) >= .005))
                    earliest = int(np.flatnonzero(sensitive)[0])
                    cut = min((earliest-6)*hop, 80*hop, len(head)-8*hop)
                    return head[max(0,cut):]
                # Never extend the old cut through a potentially audible attack.
                old = max(0, min((start-6)*hop, rate//4, len(head)-16*hop))
                new = max(0, min((start-4)*hop, rate//4, len(head)-8*hop))
                cut = old if np.any(np.abs(head[old:new]) >= 0.0005) else new
                return head[cut:]
            cut = min((start-guard_ms//10)*hop, rate//4, len(head)-8*hop)
            return head[max(0,cut):]
        # Do not delay an already audible or noisy first block for more context.
        if adaptive and len(head) == 32*hop and (
                np.any(np.mean(frames*frames, axis=1) >= 2.5e-6)
                or np.any(np.abs(frames) >= .005)):
            return head
        if len(head) >= limit*hop:
            return head
        item = next(source, None)
        if item is None:
            return head
        sr, block = item
        if sr != rate:
            raise ValueError('sample rate changed')
        head = np.concatenate((head,block))
