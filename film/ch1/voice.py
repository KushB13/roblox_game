"""Record chapter 1's narration: Kokoro (free, runs locally), voice am_michael, speed 0.9.
Setup: pip install kokoro-onnx soundfile, plus kokoro-v1.0.onnx and voices-v1.0.bin
from the kokoro-onnx releases page on GitHub.
Run: python film/ch1/voice.py <model folder> film/build/ch1/vo"""
import sys, json, numpy as np, soundfile as sf
from kokoro_onnx import Kokoro
m, out = sys.argv[1], sys.argv[2]
k = Kokoro(m + '/kokoro-v1.0.onnx', m + '/voices-v1.0.bin')
L = {
 '01': ["In nine seconds, these three are going to hit the ground."],
 '02': ["There is exactly one spot down there that won't flatten them."],
 '03': ["That's it. The yellow speck.", "I put it there.", "We'll get to that."],
 '04': ["This is Pip.", "There was a sign by this hole. It said, no.", "Pip took that as an opinion."],
 '05': ["Dot read the sign, then dropped a pebble in, to see how deep it was.", "That's the pebble.", "It's still going."],
 '06': ["And Bucket was just holding the scarf.", "He found that helmet this morning.", "He's very proud of it."],
 '07': ["Five seconds."],
 '08': ["You'd be amazed how much of this could be solved by a bucket of water."],
 '09': ["Two."],
 '10': ["Nine seconds. One hay bale.", "Not a scratch on them."],
 '11': ["They thought that was it.", "People always do."],
 '12': ["That was layer one. There are six.", "Five of them can be survived.", "I made sure of that."],
 '13': ["Nobody ever asks about the sixth."],
}
def trim(a, sr):
    e = np.where(np.abs(a) > .012)[0]; return a[max(0, e[0]-int(.04*sr)):e[-1]+int(.12*sr)]
d = {}
for key, parts in L.items():
    seg = []
    for i, p in enumerate(parts):
        a, sr = k.create(p, voice='am_michael', speed=.9, lang='en-us'); a = trim(a, sr)
        if i: seg.append(np.zeros(int(sr*.42), a.dtype))
        seg.append(a)
    a = np.concatenate(seg); sf.write(f'{out}/{key}.wav', a, sr); d[key] = round(len(a)/sr, 2)
print(json.dumps(d), 'total', round(sum(d.values()), 1))
