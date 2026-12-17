"""Local JSON lines. Only statuses and request numbers go to stdout."""
import json
import sys
import time

INTERVAL = 0.32
# A 3000-byte text can expand to 18000 bytes of JSON Unicode escapes.
MAX_LINE = 32768
VOICES = ('serena', 'vivian', 'ryan', 'aiden')
LANGUAGES = ('Russian', 'English')


class Silent:
    def __enter__(self): return self
    def __exit__(self, *args): pass
    def write(self, pcm): return False


def serve(stdin, send, generate, output):
    from output_stream import play

    while line := stdin.readline(MAX_LINE + 1):
        # Zero is reserved for packets without a trusted request number.
        num = 0
        try:
            if len(line) > MAX_LINE:
                while line and not line.endswith(b'\n'):
                    line = stdin.readline(MAX_LINE + 1)
                raise ValueError
            job = json.loads(line.decode('utf-8'))
            if not isinstance(job, dict):
                raise ValueError
            request = job.get('id')
            if type(request) is not int or not 0 < request <= sys.maxsize:
                raise ValueError
            num = request
            text = job.get('text')
            if not isinstance(text, str) or not text.strip() or len(text.encode()) > 3000:
                raise ValueError
            if job.get('voice') not in VOICES or job.get('language') not in LANGUAGES:
                raise ValueError

            start = time.monotonic()

            def first():
                send('pcm', num, round(1000 * (time.monotonic() - start)))

            source = generate(text.strip(), job['voice'], job['language'])
            underruns = play(source, output, first)
            if underruns:
                send('underruns', num, underruns)
            send('done', num)
        except Exception as err:
            send('error', num, type(err).__name__)


def run():
    out = sys.stdout
    sys.stdout = sys.stderr
    from synth import load, chunks

    def send(*parts):
        print(*parts, file=out, flush=True)

    dry = '--silent' in sys.argv
    if not dry:
        import sounddevice as sd

    def output(rate):
        if dry:
            return Silent()
        return sd.OutputStream(samplerate=rate, channels=1, dtype='float32', latency=0.016)

    model = load()

    def generate(text, voice, language):
        return chunks(model, text, voice, language, interval=INTERVAL)

    list(generate('Проверка.', 'serena', 'Russian'))
    send('ready')
    serve(sys.stdin.buffer, send, generate, output)


if __name__ == '__main__':
    run()
