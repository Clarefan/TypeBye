# SPDX-License-Identifier: Apache-2.0
"""Local, private length-prefixed pipes only. Input: mono Float32 at 48 kHz."""
import os, sys, struct, json
from pathlib import Path
base = Path(__file__).resolve().parent
sys.path.insert(0,str(base/'packages'))
os.environ.update(HF_HUB_OFFLINE='1',TRANSFORMERS_OFFLINE='1',HF_HUB_DISABLE_TELEMETRY='1')
import numpy as np
from mlx_qwen3_asr import Session

VOCAB = "Codex Claude API Python JSON Swift GitHub Mac TypeBye React TypeScript bug README"
# Band-limit before 3:1 decimation. No conversion through audio files or subprocesses.
x = np.arange(-48,49,dtype=np.float64)
kernel = np.sinc(.306*x) * np.hamming(len(x))
kernel = (kernel/kernel.sum()).astype(np.float32)

LANGUAGES = (None, "Chinese", "English", "Japanese")

def decode(pcm, language):
    if pcm.size < 12000 or not np.isfinite(pcm).all():
        return ''
    v = np.convolve(pcm,kernel,mode='same')[::3].copy()
    power = np.sqrt(np.mean(v[:len(v)//320*320].reshape(-1,320)**2,axis=1))
    if (power > 0.0015).sum() < 5:
        return ''
    v *= min(12.,.85/max(.001,float(np.max(np.abs(v)))))
    result = model.transcribe(v,language=language,context=VOCAB,max_new_tokens=min(3072,64+int(len(v)/16000*14)))
    text = result.text.strip()
    if text.casefold() == VOCAB.casefold(): return ''
    return text

def reply(status,text=''):
    encoded = json.dumps({'status':status,'text':text},ensure_ascii=False).encode('utf8')
    sys.stdout.buffer.write(struct.pack('<I',len(encoded))+encoded)
    sys.stdout.buffer.flush()

if __name__ == '__main__':
    if not (base/'model/model.safetensors').is_file():
        raise SystemExit(2)
    model = Session(str(base/'model'))
    model.transcribe(np.zeros(16000,dtype=np.float32),language=None,context=VOCAB,max_new_tokens=4)
    reply('ready')
    while True:
        header=sys.stdin.buffer.read(5)
        if len(header)!=5: break
        count,code=struct.unpack('<IB',header)
        if code >= len(LANGUAGES): break
        if not (0<count<=48000*120*4 and count%4==0): break
        payload=sys.stdin.buffer.read(count)
        if len(payload)!=count: break
        try:
            reply('done',decode(np.frombuffer(payload,dtype='<f4'), LANGUAGES[code]))
        except Exception:
            reply('error')
        finally:
            del payload
