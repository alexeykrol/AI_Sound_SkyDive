import unittest
from threading import Event
import numpy as np
from output_stream import play, trim_lead, prepare_head

class Sink:
    def __init__(self,write):
        self.write=write
    def __enter__(self): return self
    def __exit__(self,*args): pass

class Playback(unittest.TestCase):
    def test_split_quiet_attack(self):
        for rate in (16000,24000,48000):
            hop=rate//100
            for block in (8,16,24,32,40):
                # 210 ms silence, 50 ms quiet consonant below the gate, vowel, pause.
                a=np.repeat(np.r_[np.zeros(21),np.full(5,.001),np.ones(12),np.zeros(16),np.ones(4)],hop)
                parts=iter((rate,a[i:i+hop*block]) for i in range(0,len(a),hop*block))
                sr,first=next(parts)
                head=prepare_head(sr,first,parts)
                b=np.concatenate([head]+[v for _,v in parts])
                self.assertGreaterEqual(len(head),8*hop)
                np.testing.assert_array_equal(b,a[20*hop:])
    def test_adaptive_guard(self):
        head = np.repeat(np.r_[np.zeros(27),np.ones(5)],240)
        self.assertEqual(len(prepare_head(24000,head,iter(()),guard_ms="adaptive")),9*240)
        for index in (17,22):
            a=head.copy()
            a[index*240]=0.001
            np.testing.assert_array_equal(prepare_head(24000,a,iter(()),guard_ms="adaptive"),a[16*240:])
    def test_long_intro_and_soft_onset(self):
        # Quiet room noise, soft consonant, vowel, internal silence, second vowel.
        a=np.repeat(np.r_[np.full(47,.0003),np.full(9,.002),np.ones(8),np.zeros(50),np.ones(4)],240)
        for size in (1920,3840,7680):
            blocks=iter((24000,a[i:i+size]) for i in range(0,len(a),size))
            sr,first=next(blocks)
            head=prepare_head(sr,first,blocks,guard_ms="adaptive")
            result=np.concatenate([head]+[x for _,x in blocks])
            np.testing.assert_array_equal(result,a[41*240:])
    def test_no_wait_on_soft_signal(self):
        source=iter([(24000,np.ones(7680))])
        head=np.full(7680,.002)
        self.assertIs(prepare_head(24000,head,source,guard_ms="adaptive"),head)
        self.assertEqual(len(list(source)),1)
    def test_adaptive_timeout(self):
        source=iter([(24000,np.zeros(7680))]*5)
        head=prepare_head(24000,next(source)[1],source,guard_ms="adaptive")
        self.assertEqual(head.size,3*7680)
        self.assertEqual(len(list(source)),2)
    def test_silent_and_short(self):
        for n in (100,1920,7680,19200):
            a=np.zeros(n)
            parts=iter((24000,a[i:i+1920]) for i in range(1920,n,1920))
            head=prepare_head(24000,a[:1920],parts)
            self.assertEqual(len(head),min(n,7680))
        with self.assertRaises(ValueError):
            prepare_head(24000,np.zeros(1920),iter([(16000,np.ones(1280))]))
    def test_attack(self):
        for rate in (16000,24000,48000):
            a=np.r_[np.zeros(rate//5),np.ones(rate//5)].astype('f')
            b=trim_lead(a,rate)
            self.assertEqual(len(b),26*rate//100)
            np.testing.assert_array_equal(b,a[-len(b):])
            for samples in [np.zeros(rate),np.ones(rate),a[:rate//10],a[::-1]]:
                np.testing.assert_array_equal(trim_lead(samples,rate),samples)
    def test_overlap_and_order(self):
        generated=Event()
        writes=[]
        def source():
            yield 24000,np.ones(9600)
            generated.set()
            for i in range(2,15):yield 24000,np.full(9600,i)
        def write(data):
            self.assertTrue(generated.wait(1))
            writes.append(data[0])
            return data[0]==4
        self.assertEqual(play(source(),lambda rate:Sink(write),lambda:None),1)
        self.assertEqual(writes,list(range(1,15)))
    def test_sink_failure_unblocks_producer(self):
        def fail(_):raise OSError()
        with self.assertRaises(OSError):
            play(((24000,np.ones(8)) for _ in range(20)),lambda r:Sink(fail),lambda:None)
    def test_model_failure_unblocks_sink(self):
        def fail():
            yield 24000,np.ones(8)
            raise RuntimeError()
        with self.assertRaises(RuntimeError):
            play(fail(),lambda r:Sink(lambda a:False),lambda:None)
if __name__=='__main__':unittest.main()
