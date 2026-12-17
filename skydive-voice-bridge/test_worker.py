"""Offline checks for the worker protocol and model adapter."""
from io import BytesIO
import json
import os
import hashlib
from tempfile import TemporaryDirectory
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch, Mock

import numpy as np

import synth
from worker import MAX_LINE, Silent, serve


def packet(**changes):
    job = dict(id=1, text='hello', voice='serena', language='English')
    job.update(changes)
    return json.dumps(job).encode() + b'\n'


class Protocol(unittest.TestCase):
    def run_jobs(self, data, generate):
        events = []
        serve(BytesIO(data), lambda *args: events.append(args), generate, lambda rate: Silent())
        return events

    def test_invalid_frames_are_isolated(self):
        bad = [b'\xff\n', b'{\n', b'[]\n', b'{}\n', packet(id=True),
               packet(id='1\ndone 2'), packet(id=2**63), packet(id=0),
               b' ' * (2 * MAX_LINE) + packet()]
        generate = Mock(return_value=[(24000, np.ones(480))])
        events = self.run_jobs(b''.join(bad) + packet(), generate)
        self.assertEqual([e[:2] for e in events],
                         [('error', 0)] * len(bad) + [('pcm', 1), ('done', 1)])
        generate.assert_called_once_with('hello', 'serena', 'English')

    def test_job_validation_and_utf8_limit(self):
        bad = [packet(text=' '), packet(text=2), packet(text='Я' * 1501),
               packet(text='\ud800'), packet(language=None), packet(voice='invalid')]
        generate = Mock(return_value=[(24000, np.ones(480))])
        events = self.run_jobs(b''.join(bad) + packet(id=2, text='Я' * 1500), generate)
        self.assertEqual([e[:2] for e in events],
                         [('error', 1)] * len(bad) + [('pcm', 2), ('done', 2)])
        generate.assert_called_once()

    def test_failed_generation_does_not_disclose_content(self):
        generate = Mock(side_effect=[RuntimeError('secret'), [(24000, np.ones(480))]])
        events = self.run_jobs(packet() + packet(id=2), generate)
        self.assertEqual(events[0], ('error', 1, 'RuntimeError'))
        self.assertEqual(events[-1], ('done', 2))


class Adapter(unittest.TestCase):
    def test_model_integrity(self):
        with TemporaryDirectory() as tmp, patch.object(synth, "ROOT", Path(tmp)):
            root = Path(tmp)
            model = root / "weights"
            model.mkdir()
            cfg = model / "config.json"
            cfg.write_bytes(b"{}")
            entry = dict(size=2, sha256=hashlib.sha256(b"{}").hexdigest())
            (root / "model-manifest.json").write_text(json.dumps(
                dict(revision="weights", files={"config.json":entry})))
            self.assertEqual(synth.verified_model(root), model)
            cfg.write_bytes(b"[]")
            with self.assertRaises(ValueError): synth.verified_model(root)
            cfg.write_bytes(b"{}")
            extra = model / "extra.json"
            extra.touch()
            with self.assertRaises(ValueError): synth.verified_model(root)
            extra.unlink()
            cfg.unlink()
            cfg.symlink_to(root / "model-manifest.json")
            with self.assertRaises(ValueError): synth.verified_model(root)

    @patch.object(synth, 'verified_model', side_effect=lambda root: root / '049ef77fe8816b536193c0c25f9a214d17921282')
    def test_model_paths(self, verified):
        loader = Mock()
        revision = '049ef77fe8816b536193c0c25f9a214d17921282'
        with patch.dict('sys.modules', {'mlx_audio.tts.utils': SimpleNamespace(load_model=loader)}):
            with patch.dict(os.environ, {'VOICE_BRIDGE_MODEL_ROOT': '/tmp/model root'}):
                synth.load()
                loader.assert_called_with('/tmp/model root/' + revision)
                del os.environ['VOICE_BRIDGE_MODEL_ROOT']
                synth.load()
                loader.assert_called_with(str(synth.ROOT / '.build' / revision))

    def test_invalid_audio(self):
        for audio, rate in [([np.nan], 24000), ([np.inf], 24000), ([0.1], 0)]:
            model = Mock()
            model.generate.return_value = [SimpleNamespace(audio=audio, sample_rate=rate)]
            with self.assertRaises(ValueError):
                list(synth.chunks(model, 'hello', 'ryan', 'English'))


if __name__ == '__main__':
    unittest.main()
