// All sound is synthesised: no audio files.
let ac, master, sfx, mus, noise, eng, engG, jet, jetG, crowdG, step = 0, next = 0;
export const vol = { sfx: .7, music: .35 };
export function wake() {
  if (ac) { if (ac.state === 'suspended') ac.resume(); return; }
  try { ac = new (window.AudioContext || window.webkitAudioContext)(); } catch { return; }
  master = ac.createDynamicsCompressor(); master.connect(ac.destination);
  sfx = ac.createGain(); mus = ac.createGain(); sfx.connect(master); mus.connect(master); setVol();
  noise = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate); const d = noise.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  const loop = (type, f, q) => { const s = ac.createBufferSource(); s.buffer = noise; s.loop = true; const b = ac.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const g = ac.createGain(); g.gain.value = 0; s.connect(b).connect(g).connect(sfx); s.start(); return [b, g]; };
  [jet, jetG] = loop('bandpass', 700, .8); [, crowdG] = loop('bandpass', 850, .5);
  eng = ac.createOscillator(); eng.type = 'sawtooth'; const lp = ac.createBiquadFilter(); lp.frequency.value = 420; engG = ac.createGain(); engG.gain.value = 0; eng.connect(lp).connect(engG).connect(sfx); eng.start();
}
export function setVol() { if (ac) { sfx.gain.value = vol.sfx; mus.gain.value = vol.music * .5; } }
const tone = (f, t, d, o = {}) => {
  const s = ac.createOscillator(), g = ac.createGain(); s.type = o.type || 'triangle'; s.frequency.setValueAtTime(f, t); if (o.to) s.frequency.exponentialRampToValueAtTime(o.to, t + d);
  g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(o.v ?? .3, t + (o.at ?? .006)); g.gain.exponentialRampToValueAtTime(.001, t + d); s.connect(g).connect(o.bus || sfx); s.start(t); s.stop(t + d + .02);
};
const puff = (t, d, f, v, to, type = 'lowpass', bus = sfx) => { const s = ac.createBufferSource(); s.buffer = noise; const b = ac.createBiquadFilter(); b.type = type; b.frequency.setValueAtTime(f, t); if (to) b.frequency.exponentialRampToValueAtTime(to, t + d); const g = ac.createGain(); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.001, t + d); s.connect(b).connect(g).connect(bus); s.start(t, Math.random()); s.stop(t + d); };
export function play(n, p = 1) {
  if (!ac || ac.state !== 'running') return;
  const t = ac.currentTime;
  switch (n) {
    case 'hit': { const k = Math.min(1, p / 90); tone(150 + k * 70, t, .22, { to: 48, v: .3 + k * .5, type: 'sine' }); puff(t, .09, 2600, .15 + k * .35); break; }
    case 'sweet': tone(880, t, .4, { v: .16 }); tone(1320, t + .03, .4, { v: .12 }); break;
    case 'jump': puff(t, .14, 900, .22, 240); tone(180, t, .12, { to: 330, v: .12, type: 'sine' }); break;
    case 'double': tone(260, t, .16, { to: 560, v: .16, type: 'sine' }); puff(t, .12, 1500, .16); break;
    case 'flip': puff(t, .26, 500, .3, 2600, 'bandpass'); break;
    case 'bounce': tone(120, t, .14, { to: 62, v: Math.min(.35, p / 160), type: 'sine' }); break;
    case 'bump': puff(t, .12, 1100, .35); tone(95, t, .12, { v: .25, type: 'square' }); break;
    case 'land': puff(t, .07, 500, .14); break;
    case 'wreck': puff(t, .9, 3000, .8, 70); tone(120, t, .7, { to: 28, v: .6, type: 'sawtooth' }); break;
    case 'beep': tone(523, t, .16, { v: .22, type: 'square' }); break;
    case 'go': tone(1046, t, .5, { v: .22, type: 'square' }); break;
    case 'ui': tone(660, t, .07, { v: .1 }); break;
    case 'pick': tone(520, t, .08, { v: .12 }); tone(780, t + .05, .1, { v: .12 }); break;
    case 'goal': puff(t, 1.3, 4500, .7, 90); for (const [i, f] of [220, 277, 330, 440].entries()) tone(f, t + i * .02, 1.5, { v: .15, type: 'sawtooth', at: .05 }); [660, 880, 1108].forEach((f, i) => tone(f, t + .25 + i * .12, .5, { v: .14 })); crowdG.gain.cancelScheduledValues(t); crowdG.gain.setTargetAtTime(.5, t, .15); crowdG.gain.setTargetAtTime(.045, t + 1.6, 1.1); break;
    case 'save': [494, 740].forEach((f, i) => tone(f, t + i * .09, .3, { v: .16 })); break;
    case 'win': [392, 494, 587, 784].forEach((f, i) => tone(f, t + i * .14, .6, { v: .2 })); break;
    case 'lose': [392, 349, 294].forEach((f, i) => tone(f, t + i * .2, .5, { v: .16 })); break;
  }
}
export function drive(on, speed, boost, air) {
  if (!ac) return;
  const t = ac.currentTime;
  eng.frequency.setTargetAtTime(48 + speed * 1.5 + (air ? 24 : 0), t, .05); engG.gain.setTargetAtTime(on ? .05 + speed * .0007 : 0, t, .08);
  jetG.gain.setTargetAtTime(on && boost ? .3 : 0, t, .04); jet.frequency.setTargetAtTime(600 + speed * 9, t, .1);
  if (!on) crowdG.gain.setTargetAtTime(0, t, .4); else if (crowdG.gain.value < .03) crowdG.gain.setTargetAtTime(.045, t, .5);
}
// An original four-bar loop, scheduled a little ahead of the clock
const BASS = [38, 38, 41, 38, 43, 43, 41, 36], LEAD = [62, 65, 69, 65, 67, 70, 74, 70, 65, 69, 72, 69, 60, 64, 67, 72], hz = (m) => 440 * 2 ** ((m - 69) / 12);
export function music() {
  if (!ac || ac.state !== 'running' || vol.music <= 0) return;
  if (next < ac.currentTime) next = ac.currentTime + .05;
  while (next < ac.currentTime + .2) {
    const s = step % 64, b = BASS[s >> 3];
    if (s % 4 === 0) tone(140, next, .16, { to: 42, v: .5, type: 'sine', bus: mus });
    if (s % 8 === 4) puff(next, .13, 1900, .22, 0, 'highpass', mus);
    if (s % 2) puff(next, .035, 7000, .1, 0, 'highpass', mus);
    if ([0, 3, 6].includes(s % 8)) tone(hz(b), next, .2, { v: .26, type: 'sawtooth', bus: mus });
    if ((s * 5) % 8 < 3) tone(hz(LEAD[(s >> 1) % 16 ^ (step >> 6 & 1)]), next, .24, { v: .08, type: 'square', bus: mus });
    next += .117; step++;
  }
}
