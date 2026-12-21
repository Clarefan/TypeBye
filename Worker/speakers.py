# SPDX-License-Identifier: Apache-2.0
"""Local only. Read 48 kHz mono float PCM on stdin, return anonymous time spans."""
import sys, json, os
from pathlib import Path
root=Path(__file__).resolve().parent
sys.path.insert(0, str(root/'packages'))
os.environ.update(HF_HUB_OFFLINE='1',TRANSFORMERS_OFFLINE='1',HF_HUB_DISABLE_TELEMETRY='1')
import numpy as np
import sherpa_onnx as sh

def read_pcm():
    x=np.arange(-48,49,dtype=np.float64)
    h=np.sinc(.306*x)*np.hamming(len(x))
    h=(h/h.sum()).astype(np.float32)
    parts=[]
    while True:
        data=sys.stdin.buffer.read(48000*4*10)
        if not data: break
        segment=np.frombuffer(data,dtype='<f4')
        if not np.isfinite(segment).all(): raise ValueError("invalid pcm")
        if len(segment)>=len(h):
            parts.append(np.convolve(segment,h,mode='same')[::3].copy())
    if not parts:return np.empty(0,dtype='f')
    pcm=np.concatenate(parts)
    pcm *= min(12.,.9/max(.001,float(np.max(np.abs(pcm)))))
    return pcm

def classify(pcm,n,threshold=.5):
    if len(pcm)<8000 or float(np.max(np.abs(pcm)))<.002:return []
    config=sh.OfflineSpeakerDiarizationConfig(
        segmentation=sh.OfflineSpeakerSegmentationModelConfig(
            pyannote=sh.OfflineSpeakerSegmentationPyannoteModelConfig(
                model=str(root/'diarization/model.onnx'), window_shift_ratio=0.1),
            num_threads=3,provider='cpu'),
        embedding=sh.SpeakerEmbeddingExtractorConfig(
            model=str(root/'diarization/embedding.onnx'),num_threads=3,provider='cpu'),
        clustering=sh.FastClusteringConfig(num_clusters=n,threshold=threshold),
        min_duration_on=.25, min_duration_off=.35)
    if not config.validate():raise RuntimeError('invalid model')
    engine=sh.OfflineSpeakerDiarization(config)
    assert engine.sample_rate==16000
    result=engine.process(pcm).sort_by_start_time()
    ids={}
    spans=[]
    for r in result:
        who=ids.setdefault(int(r.speaker),len(ids))
        spans.append(dict(start=round(max(0.,float(r.start)),3),end=round(min(len(pcm)/16000,float(r.end)),3),speaker=who))
    return spans

if __name__=='__main__':
    count=int(sys.argv[1]) if len(sys.argv)>1 else -1
    assert count==-1 or 2<=count<=12
    audio=read_pcm()
    print(json.dumps(classify(audio,count),separators=(',',':')))
