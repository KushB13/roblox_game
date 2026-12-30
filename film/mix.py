"""Mix a chapter's voice and effects, then join them to the picture.
Run: python3 film/mix.py ch1"""
import json, subprocess, sys
from pathlib import Path
import numpy as np

SR = 48000
here = Path(__file__).parent
chapter = sys.argv[1]
build = here / 'build' / chapter
cues = json.loads((here / chapter / 'cues.json').read_text())
total = int(cues['end'] * SR)

def load(path, start=0, length=None, pitch=1, filters=''):
    chain = [f'aresample={SR}'] + ([f'asetrate={int(SR * pitch)}', f'aresample={SR}'] if pitch != 1 else []) + ([filters] if filters else [])
    cut = ['-t', str(length)] if length else []
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(start), *cut, '-i', str(path), '-af', ','.join(chain), '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'], check=True, capture_output=True).stdout
    return np.frombuffer(raw, '<f4').reshape(-1, 2).astype(float)

def add(bus, clip, at):
    i = int(round(at * SR))
    clip = clip[: max(0, total - i)]
    bus[i:i + len(clip)] += clip

def echo(dry, amount=1):
    wet = np.concatenate([dry, np.zeros((SR, 2))])
    soft = np.apply_along_axis(lambda c: np.convolve(c, np.ones(9) / 9, 'same'), 0, dry)
    for delay, level, side in ((.19, .17, 0), (.31, .11, 1), (.52, .055, 0)):
        d = int(delay * SR)
        wet[d:d + len(dry), side] += soft[:, side] * level * 1.3 * amount
        wet[d:d + len(dry), 1 - side] += soft[:, 1 - side] * level * .7 * amount
    return wet

db = lambda v: 10 ** (v / 20)
rms = lambda a: np.sqrt((a[np.abs(a).max(1) > .01] ** 2).mean())
voice = np.zeros((total, 2)); talk = np.zeros(total)
for name, at in cues['vo'].items():
    dry = load(build / 'vo' / f'{name}.wav')
    dry *= db(-19) / rms(dry)
    # He is calling up from the bottom of the hole: a faint echo, until chapter 5.
    wet = echo(dry)
    add(voice, wet, at)
    i = int(at * SR); talk[max(0, i - int(.12 * SR)):i + len(dry) + int(.18 * SR)] = 1
n = int(.16 * SR); talk = np.convolve(talk, np.hanning(n) / np.hanning(n).sum(), 'same')

fx = np.zeros((total, 2))
for c in cues['sfx']:
    clip = load(build / 'sfx' / f"{c['file']}.mp3", c['from'], c['len'], c.get('pitch', 1)).copy()
    clip *= db(c['db']) / (np.abs(clip).max() if c.get('peak') else rms(clip))
    t = np.arange(len(clip)) / SR
    end = len(clip) / SR
    clip *= (np.clip(t / max(c.get('in', .003), .001), 0, 1) * np.clip((end - t) / max(c.get('out', .05), .001), 0, 1))[:, None]
    if c.get('echo'): clip = echo(clip, 2.2)
    if c.get('duck'):
        i = int(c['at'] * SR); g = talk[i:i + len(clip)]
        clip = clip[:len(g)] * db(-c['duck'] * g)[:, None]
    if c.get('dip'):  # make room for one loud moment
        at, length, depth = c['dip']; when = c['at'] + np.arange(len(clip)) / SR - at
        clip = clip * db(-depth * np.clip(np.minimum(when / .02, (length - when) / .3), 0, 1))[:, None]
    add(fx, clip, c['at'])

def save(name, a):
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'pcm_s24le', str(build / name)], input=a.astype('<f4').tobytes(), check=True)
save('voice.wav', voice); save('effects.wav', fx); save('mix.wav', voice + fx)

# One gain for the whole mix, with a limiter only for the whump.
info = subprocess.run(['ffmpeg', '-i', str(build / 'mix.wav'), '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
level = float(json.loads(info[info.rindex('{'):])['input_i'])
if '--sound' in sys.argv: sys.exit(print(f'sound only, {level:.1f} LUFS'))
out = build / f'the-dropper-{chapter}.mp4'
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', str(build / 'picture.mp4'), '-i', str(build / 'mix.wav'), '-map', '0:v', '-map', '1:a', '-c:v', 'libx264', '-preset', 'fast', '-crf', '24', '-pix_fmt', 'yuv420p',
                '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-af', f'volume={-16 - level:.2f}dB,alimiter=limit=0.8:level=0:attack=2:release=60', '-c:a', 'aac', '-b:a', '192k', '-ar', str(SR), '-movflags', '+faststart', str(out)], check=True)
print(out, f'(mix was {level:.1f} LUFS)')
