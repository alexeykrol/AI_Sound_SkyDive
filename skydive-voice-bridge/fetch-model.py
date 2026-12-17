from pathlib import Path
import json,subprocess,hashlib,concurrent.futures
name='mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit'
rev='049ef77fe8816b536193c0c25f9a214d17921282'
model=Path(__file__).parent/'.build'/rev
def download(f):
    path=f['rfilename']
    if not path.endswith(('.json','.safetensors','.txt')):return
    dest=model/path
    assert dest.resolve().is_relative_to(model.resolve())
    dest.parent.mkdir(parents=True,exist_ok=True)
    def valid(p):
        if not p.exists() or p.stat().st_size!=f['size']:return False
        if 'lfs' in f:
            with p.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()==f['lfs']['sha256']
        return hashlib.sha1(b'blob '+str(f['size']).encode()+b'\0'+p.read_bytes()).hexdigest()==f['blobId']
    if valid(dest):return
    tmp=dest.with_suffix('.part')
    subprocess.run(['curl','-fsSL','--max-time','600','-o',str(tmp),f'https://huggingface.co/{name}/resolve/{rev}/{path}'],check=True)
    if not valid(tmp):raise ValueError(path)
    tmp.replace(dest)
    print(path,f['size'],flush=True)
if __name__=='__main__':
    info=json.loads(subprocess.check_output(['curl','-fsSL',f'https://huggingface.co/api/models/{name}/revision/{rev}?blobs=true']))
    with concurrent.futures.ThreadPoolExecutor(4) as pool:list(pool.map(download,info['siblings']))
