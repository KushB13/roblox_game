"""Synthesizes every sound effect in Starwright from scratch (needs numpy and scipy).

Run:  python Art/build_sounds.py
"""
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "Art" / "Export" / "Sounds"
R = np.random.default_rng(7)


def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return R.uniform(-1, 1, int(d * SR))
def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x)
def env(d, a, k): t = T(d); return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) * k)
def sweep(d, f0, f1, curve=1.0): t = T(d); f = f0 * (f1 / f0) ** ((t / d) ** curve); return np.sin(2 * np.pi * np.cumsum(f) / SR)


def bell(d, f, k=5, partials=((1, 1), (2.76, .5), (5.4, .28), (8.93, .14))):
    t = T(d)
    return sum(a * np.sin(2 * np.pi * f * p * t + p) * np.exp(-t * k * (1 + .35 * i)) for i, (p, a) in enumerate(partials) if f * p < 18000)


def swept_noise(d, f0, f1, q=.35):
    """Band-passed noise whose centre glides: cross-fades a small bank of fixed filters."""
    x, t, n = noise(d), T(d) / d, 14
    out = np.zeros_like(x)
    for i in range(n):
        c = i / (n - 1)
        f = f0 * (f1 / f0) ** c
        out += filt(x, "bandpass", [f * (1 - q), min(f * (1 + q), 20000)]) * np.clip(1 - np.abs(t - c) * (n - 1) / 1.5, 0, 1)
    return out


def at(total, *layers):
    out = np.zeros(int(total * SR))
    for when, x in layers:
        i = int(when * SR)
        m = min(len(x), len(out) - i)
        out[i:i + m] += x[:m]
    return out


def room(x, d=.9, wet=.22, bright=5000):
    ir = filt(noise(d) * np.exp(-T(d) * 5.5 / d), "lowpass", bright)
    ir /= np.sqrt((ir ** 2).sum())
    return np.concatenate([x, np.zeros(int(d * SR))]) + wet * np.pad(fftconvolve(x, ir), (0, 1))[:len(x) + int(d * SR)]


def blade_swing(f): return swept_noise(.26, f, f * 4.5) * env(.26, .07, 15) * 2.2 + .22 * bell(.26, 1900 * f / 700, 14)
def boom(d, f0, f1, k): return sweep(d, f0, f1, .5) * env(d, .004, k)


def make():
    S = {}
    S["BladeSwing1"] = blade_swing(700)
    S["BladeSwing2"] = blade_swing(900)
    S["BladeSlam"] = room(at(1.0, (0, swept_noise(.32, 350, 1900) * env(.32, .2, 14) * 1.4), (.30, 1.3 * boom(.6, 150, 38, 7)), (.30, filt(noise(.3), "lowpass", 2600) * env(.3, .002, 16)), (.31, .35 * bell(.65, 620, 6))))
    S["BladeHit"] = room(at(.45, (0, bell(.4, 1480, 13) * .8), (0, bell(.4, 2210, 17) * .5), (0, filt(noise(.09), "highpass", 2500) * env(.09, .001, 60)), (0, .7 * boom(.16, 210, 70, 24))), .5, .15)
    t = T(.6)
    S["WardUp"] = room(sum(.4 * np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 7 * t)) * env(.6, .05, 6) for f in (392, 588, 784)) + swept_noise(.6, 1200, 5200) * env(.6, .1, 9) * .7, .6, .2)
    S["WardBlock"] = room(at(.4, (0, .8 * boom(.25, 300, 110, 16)), (0, bell(.4, 880, 12) * .6), (0, filt(noise(.12), "bandpass", [900, 3000]) * env(.12, .001, 34))), .5, .2)
    S["Parry"] = room(at(.9, (0, bell(.9, 1318, 5)), (.035, bell(.8, 1976, 5) * .8), (.07, bell(.8, 2637, 6) * .6), (0, filt(noise(.05), "highpass", 4000) * env(.05, .001, 90))), 1.0, .3)
    S["Lash"] = at(.55, (0, swept_noise(.30, 400, 5200) * env(.30, .22, 20) * 1.8), (.24, filt(noise(.05), "highpass", 1800) * env(.05, .0008, 110) * 2.2), (.24, .5 * boom(.2, 520, 120, 18)))
    # doorway: a low opening swell with glassy crackle
    grains = [(R.uniform(.05, 1.15), filt(noise(.02), "highpass", 3000) * env(.02, .0006, 260) * R.uniform(.25, .9)) for _ in range(60)]
    t = T(1.3)
    S["GateOpen"] = room(at(1.4, (0, sweep(1.3, 70, 210) * env(1.3, .45, 3.2) * .8), (0, np.sin(2 * np.pi * 311 * t + 3 * np.sin(2 * np.pi * 3.1 * t)) * env(1.3, .5, 3.5) * .3), (0, swept_noise(1.3, 500, 3500) * env(1.3, .4, 4) * .6), *grains), 1.0, .3)
    S["GateTravel"] = room(at(.6, (0, sweep(.5, 900, 130) * env(.5, .02, 8) * .6), (0, swept_noise(.5, 4000, 400) * env(.5, .03, 8) * 1.3)), .8, .35)
    S["Echoes"] = room(at(1.0, *[(i * .09, bell(.8, f, 5) * .5) for i, f in enumerate((523, 659, 988))], (0, swept_noise(.7, 700, 2400) * env(.7, .3, 6) * .8)), 1.1, .4)
    tick = lambda f: filt(noise(.03), "bandpass", [f * .7, f * 1.3]) * env(.03, .0005, 190) * 3 + .4 * bell(.12, f * .8, 42)[:int(.12 * SR)][:int(.03 * SR)]
    S["ClockTick"] = at(5.0, *[(i * .5, tick(2600 if i % 2 == 0 else 1900) * (1 if i % 2 == 0 else .7)) for i in range(10)], *[(i, .16 * bell(.9, 440, 4)) for i in range(5)])
    S["TimeFreeze"] = room(at(1.3, (0, sweep(1.1, 640, 58) * env(1.1, .01, 3.2) * .8), (0, bell(1.2, 740, 3.4) * .5), (.05, swept_noise(1.0, 5000, 260) * env(1.0, .02, 4) * .8)), 1.2, .35)
    x = at(1.2, *[(i * .085, bell(.35, 500 + i * 62, 9) * .5) for i in range(12)], (0, sweep(1.15, 120, 520) * env(1.15, .5, 2.5) * .5))
    S["TimeRewind"] = room(x[::-1].copy(), .5, .25)
    S["GravityWell"] = room(at(2.6, (0, sweep(2.6, 46, 74) * (.7 + .3 * np.sin(2 * np.pi * 5 * T(2.6) ** 1.35)) * np.minimum(1, T(2.6) / .5)), (0, swept_noise(2.6, 180, 1500) * np.minimum(1, T(2.6) / 1.6) * .6)), .4, .15)
    S["GravityBurst"] = room(at(1.1, (0, 1.4 * boom(1.0, 190, 30, 4.5)), (0, filt(noise(.7), "lowpass", 1800) * env(.7, .002, 7)), (0, bell(1.0, 330, 4) * .4)), 1.2, .3)
    S["PrismForm"] = room(at(.9, *[(i * .05, bell(.5, 1200 * 1.122 ** i, 9) * .35) for i in range(10)]), .7, .25)
    S["PrismShatter"] = room(at(1.2, (0, filt(noise(.14), "highpass", 2200) * env(.14, .001, 26) * 1.5), (0, .7 * boom(.2, 260, 80, 18)), *[(R.uniform(0, .55), bell(.35, R.uniform(2200, 6800), 16) * R.uniform(.12, .42)) for _ in range(46)]), .7, .22, 9000)
    S["SpearFall"] = at(.5, (0, sweep(.45, 2400, 700) * env(.45, .1, 7) * .35), (0, swept_noise(.45, 3800, 900) * env(.45, .22, 9) * 1.4))
    S["SpearHit"] = room(at(.7, (0, 1.1 * boom(.4, 230, 52, 10)), (0, bell(.7, 1046, 7) * .5), (0, filt(noise(.12), "lowpass", 4200) * env(.12, .001, 28))), .7, .22)
    S["SkyStep"] = room(at(1.3, *[(i * .11, at(.7, (0, bell(.7, f, 6) * .5), (0, .4 * boom(.15, 180, 80, 22)))) for i, f in enumerate((440, 554, 659, 831, 988))]), .8, .25)
    S["SpellUnlock"] = room(at(2.4, *[(i * .13, bell(1.9, f, 2.6) * .42) for i, f in enumerate((392, 494, 587, 784, 988, 1175))], (.75, sum(.13 * np.sin(2 * np.pi * f * T(1.6)) * env(1.6, .25, 2.2) for f in (392, 587, 784)))), 1.6, .4)
    S["QuestDone"] = room(at(1.9, *[(i * .17, sum(.3 * bell(1.4, f * h, 3.2) for h in (1, 1.5)) ) for i, f in enumerate((294, 370, 440, 587))]), 1.5, .35)
    S["Dash"] = swept_noise(.42, 420, 3000) * env(.42, .09, 9) * 1.7 + .2 * sweep(.42, 200, 620) * env(.42, .08, 9)
    S["Jump"] = swept_noise(.2, 380, 1200) * env(.2, .03, 20)
    S["Hurt"] = at(.35, (0, boom(.3, 190, 62, 14)), (0, filt(noise(.14), "lowpass", 1500) * env(.14, .001, 26)))
    t = T(.8)
    S["AcolyteHiss"] = room(filt(noise(.8), "bandpass", [700, 3400]) * env(.8, .22, 6) * (.55 + .45 * np.sin(2 * np.pi * 23 * t)), .6, .3)
    S["AcolyteDie"] = room(at(1.1, (0, sweep(1.0, 420, 60) * env(1.0, .03, 4) * .5), (0, swept_noise(1.0, 2600, 220) * env(1.0, .1, 4))), .9, .35)
    S["OrbThrow"] = at(.45, (0, sweep(.4, 210, 540) * env(.4, .04, 9) * .7), (0, swept_noise(.4, 500, 1900) * env(.4, .05, 10) * .8))
    drone = sum(np.sin(2 * np.pi * f * T(2.4) + 1.6 * np.sin(2 * np.pi * (f / 31) * T(2.4))) * a for f, a in ((41, 1), (61.5, .6), (82.5, .5), (123, .25)))
    S["ArchonRoar"] = room(filt(np.tanh(drone * 1.8) + noise(2.4) * .35, "lowpass", 1500) * env(2.4, .3, 1.6), 1.6, .4)
    S["ArchonSlam"] = room(at(1.3, (0, 1.6 * boom(1.1, 120, 26, 4)), (0, filt(noise(.8), "lowpass", 900) * env(.8, .002, 6) * 1.4), *[(R.uniform(.03, .6), filt(noise(.05), "bandpass", [300, 1600]) * env(.05, .001, 70) * .6) for _ in range(16)]), 1.3, .3)
    S["ArchonShell"] = room(at(1.6, (0, 1.3 * boom(.9, 160, 34, 5)), *[(R.uniform(0, .5), bell(.5, R.uniform(500, 2600), 9) * R.uniform(.15, .5)) for _ in range(30)]), 1.5, .35)
    n = int(2 * SR)
    t = T(2)  # beam loops: every partial completes whole cycles in 2 s
    S["RiftBeam"] = np.tanh(sum(np.sin(2 * np.pi * f * t) * a for f, a in ((55, 1), (110, .6), (165.5, .4), (331, .2)))) * (.8 + .2 * np.sin(2 * np.pi * 9 * t))
    # ambience: 16 s seamless loop of slow partials and wind
    d = 16
    t = T(d)
    amb = sum(a * np.sin(2 * np.pi * (round(f * d) / d) * t) * (.6 + .4 * np.sin(2 * np.pi * (k / d) * t + f)) for f, a, k in ((65.4, .5, 1), (98, .4, 2), (146.8, .25, 3), (196, .16, 2), (293.7, .1, 5), (440, .05, 3)))
    spec = np.fft.rfft(R.normal(size=int(d * SR)))
    fr = np.fft.rfftfreq(int(d * SR), 1 / SR)
    wind = np.fft.irfft(spec * np.exp(-((np.log(np.maximum(fr, 1)) - np.log(320)) / .55) ** 2))
    S["Ambience"] = amb * .5 + wind / np.abs(wind).max() * .35 * (.6 + .4 * np.sin(2 * np.pi * 2 / d * t))
    return S


LOUD = {"Ambience": .32, "ClockTick": .45, "Jump": .35, "Dash": .55, "BladeSwing1": .5, "BladeSwing2": .5, "RiftBeam": .5, "AcolyteHiss": .45}
if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    loops = {"RiftBeam", "Ambience"}
    for name, x in make().items():
        x = np.asarray(x, float)
        if name not in loops:
            x = filt(x, "highpass", 25)
            f = int(.012 * SR)
            x[-f:] *= np.linspace(1, 0, f)
        x = x / np.abs(x).max() * LOUD.get(name, .8)
        assert np.isfinite(x).all() and len(x) > 0
        wavfile.write(OUT / f"{name}.wav", SR, (x * 32767).astype(np.int16))
        print(f"{name:14s} {len(x) / SR:5.2f}s  peak {np.abs(x).max():.2f}  rms {np.sqrt((x ** 2).mean()):.3f}  start-end jump {abs(x[0] - x[-1]):.3f}")
