// Every sound is synthesised here with the Web Audio API: effects plus music that builds with the fight.
import { G, clamp, rand } from './core.js';
import { save } from './theme.js';

const N = (n) => 440 * 2 ** ((n - 69) / 12);
// one key and chord loop per boss (semitones above the root), menu last
const SONGS = [
  { root: 45, chords: [[0, 3, 7, 10], [8, 12, 15, 19], [3, 7, 10, 14], [10, 14, 17, 21]], bpm: 108 },
  { root: 38, chords: [[0, 3, 7, 12], [0, 3, 8, 12], [5, 8, 12, 15], [7, 11, 14, 17]], bpm: 100 },
  { root: 37, chords: [[0, 3, 7, 11], [1, 5, 8, 12], [0, 3, 7, 11], [8, 11, 15, 18]], bpm: 104 },
  { root: 41, chords: [[0, 3, 7, 14], [8, 12, 15, 22], [5, 8, 12, 19], [10, 14, 17, 24]], bpm: 122 },
  { root: 40, chords: [[0, 3, 7, 10], [1, 5, 8, 13], [8, 12, 15, 20], [7, 11, 14, 17]], bpm: 126 },
  { root: 45, chords: [[0, 7, 10, 14], [8, 15, 19, 22], [5, 12, 15, 19], [7, 14, 17, 22]], bpm: 76 },
];

/** Extra level for effects that would otherwise sit under the music. */
const LIFT = { ui: 2.6, no: 2.6, equip: 1.8, buy: 1.5, hit: 4, heavy: 2.2, impact: 2, saw: 2.6, shard: 2.2, deflect: 2, guard: 2.2, tell: 2.4, warn: 1.6, stun: 2, dash: 2, blink: 1.6, swing: 1.6, rank: 2, orb: 1.7, hammer: 1.9, perfect: 1.7, hurt: 3, chrono: 1.5, lift: 1.5, mine: 1.6, dome: 1.5, portal: 1.4, slash: 1.5, lance: 1.4, thunder: 1.4 };

export class GameAudio {
  constructor() { this.last = {}; this.level = 0; this.want = 0; this.song = SONGS[5]; this.step = 0; }
  /** Browsers only allow sound after a tap or key press. */
  unlock() {
    if (this.ac) { if (this.ac.state !== 'running' && this.ac.state !== 'closed') this.ac.resume().catch(() => {}); return; }
    const AC = window.AudioContext ?? window.webkitAudioContext; if (!AC) return;
    const ac = (this.ac = new AC({ latencyHint: 'interactive' })); ac.resume?.().catch(() => {});
    const comp = ac.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5; comp.attack.value = 0.004; comp.release.value = 0.18; const out = ac.createGain(); out.gain.value = 2.1; const lim = ac.createDynamicsCompressor(); lim.threshold.value = -4; lim.knee.value = 2; lim.ratio.value = 20; lim.attack.value = 0.001; lim.release.value = 0.09; comp.connect(out).connect(lim).connect(ac.destination);
    this.sfx = ac.createGain(); this.mus = ac.createGain(); this.lp = ac.createBiquadFilter(); this.lp.type = 'lowpass'; this.lp.frequency.value = 18000; this.mus.connect(this.lp).connect(comp); this.sfx.connect(comp);
    const len = ac.sampleRate * 2.4, ir = ac.createBuffer(2, len, ac.sampleRate); for (let c = 0; c < 2; c++) { const d = ir.getChannelData(c); for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len) ** 3.2; }
    this.rev = ac.createConvolver(); this.rev.buffer = ir; const rg = ac.createGain(); rg.gain.value = 0.34; this.rev.connect(rg).connect(comp);
    this.echo = ac.createDelay(1); this.echo.delayTime.value = 0.33; const fb = ac.createGain(); fb.gain.value = 0.36; this.echo.connect(fb).connect(this.echo); this.echo.connect(this.mus);
    const nb = (this.nb = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate)).getChannelData(0); for (let i = 0; i < nb.length; i++) nb[i] = Math.random() * 2 - 1;
    this.volumes(); this.next = ac.currentTime + 0.1; this.rain();
  }
  volumes() { if (!this.ac) return; const t = this.ac.currentTime; this.sfx.gain.setTargetAtTime(save.opt.sound * 0.9, t, 0.05); this.mus.gain.setTargetAtTime(save.opt.music * 0.44, t, 0.05); }
  mute(on) { if (this.ac) (on ? this.ac.suspend() : this.ac.resume()).catch(() => {}); }
  rain() { const { ac } = this, s = ac.createBufferSource(); s.buffer = this.nb; s.loop = true; const f = ac.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 1700; f.Q.value = 0.35; const g = ac.createGain(); g.gain.value = 0.028; s.connect(f).connect(g).connect(this.sfx); s.start(); }

  // ---------- building blocks ----------
  out(pos, wet = 0.25) { const { ac } = this, g = ac.createGain(); let pan = 0, vol = 1; if (pos && G.camera) { const e = G.camera.matrixWorldInverse.elements, x = e[0] * pos.x + e[4] * (pos.y ?? 1) + e[8] * pos.z + e[12], z = e[2] * pos.x + e[6] * (pos.y ?? 1) + e[10] * pos.z + e[14], d = Math.hypot(x, z); pan = clamp(x / (d + 4), -0.7, 0.7); vol = 1 / (1 + Math.max(0, d - 8) * 0.045); } g.gain.value = vol * (this.lift ?? 1); if (ac.createStereoPanner) { const p = ac.createStereoPanner(); p.pan.value = pan; g.connect(p).connect(this.sfx); } else g.connect(this.sfx); if (wet) { const w = ac.createGain(); w.gain.value = wet; g.connect(w).connect(this.rev); } return g; }
  tone(o, t, d, f0, f1, vol = 0.2, type = 'sine', att = 0.004) { const { ac } = this, s = ac.createOscillator(), g = ac.createGain(); s.type = type; s.frequency.setValueAtTime(Math.max(20, f0), t); if (f1 !== f0) s.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + d); g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(vol, t + att); g.gain.exponentialRampToValueAtTime(0.0001, t + d); s.connect(g).connect(o); s.start(t); s.stop(t + d + 0.02); return s; }
  noise(o, t, d, f0, f1, vol = 0.2, type = 'bandpass', q = 0.8, att = 0.004) { const { ac } = this, s = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain(); s.buffer = this.nb; s.loop = true; f.type = type; f.Q.value = q; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + d); g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(vol, t + att); g.gain.exponentialRampToValueAtTime(0.0001, t + d); s.connect(f).connect(g).connect(o); s.start(t, rand(1.5)); s.stop(t + d + 0.02); }
  /** Struck metal: inharmonic partials that ring at different lengths. */
  ring(o, t, f, vol = 0.12, d = 0.9, parts = [1, 2.76, 5.4, 8.93, 13.3]) { parts.forEach((p, i) => this.tone(o, t, d / (1 + i * 0.55), f * p, f * p * 0.997, vol / (1 + i * 0.7), 'sine', 0.001)); }

  /** Plays an effect by name. `pos` places it in the scene, `k` shifts its pitch. */
  play(name, pos, k = 1) {
    if (!this.ac || this.ac.state !== 'running') return; const t = this.ac.currentTime; if (t - (this.last[name] ?? -1) < 0.035) return; this.last[name] = t; const f = SFX[name]; if (!f) { console.warn('no sound', name); return; } this.lift = LIFT[name] ?? 1; f(this, t, pos, k * rand(0.96, 1.04));
  }

  // ---------- music ----------
  setSong(i) { this.song = SONGS[i] ?? SONGS[5]; this.step = 0; }
  setIntensity(n) { this.want = n; }
  update(slow) {
    if (!this.ac || this.ac.state !== 'running') return; const { ac } = this, t = ac.currentTime; this.lp.frequency.setTargetAtTime(slow < 0.5 ? 520 : 18000, t, slow < 0.5 ? 0.05 : 0.25);
    if (this.next < t - 0.5) this.next = t + 0.05; const sx = 60 / this.song.bpm / 4; while (this.next < t + 0.14) { if (this.step % 16 === 0) this.level = this.want; this.bar(this.next, sx); this.next += sx; this.step++; }
  }
  bar(t, sx) {
    const { song: S, level: L } = this, i = this.step % 16, bar = (this.step / 16) | 0, ch = S.chords[bar % 4], r = S.root, m = this.mus;
    if (i === 0) for (const [j, n] of ch.entries()) this.pad(t, N(r + 12 + n), sx * 16.5, 0.034 + L * 0.004, j);
    if (L === 0) { if ([0, 3, 6, 10, 12].includes(i)) this.bell(t, N(r + 24 + ch[(i + bar) % 4]), 0.05); if (i === 0) this.tone(m, t, sx * 14, N(r - 12 + ch[0]), N(r - 12 + ch[0]), 0.16, 'sine', 0.2); return; }
    // bass
    const bp = L >= 2 ? [1, 0, 1, 1, 0, 1, 1, 0, 1, 0, 1, 1, 0, 1, 1, 1] : [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0]; if (bp[i]) this.bass(t, N(r - 12 + ch[0] + (i === 14 || i === 6 ? 7 : i === 11 ? 12 : 0)), sx * 1.6, 0.15 + L * 0.02, L);
    // drums
    const kick = L >= 2 ? i % 4 === 0 || (i === 14 && bar % 2) : i === 0 || i === 6 || i === 10; if (kick) { this.tone(m, t, 0.24, 150, 42, 0.5, 'sine', 0.002); this.noise(m, t, 0.02, 3000, 1000, 0.1, 'highpass'); }
    if (i === 4 || i === 12) { this.noise(m, t, 0.2, 1900, 1100, L >= 2 ? 0.24 : 0.13, 'bandpass', 0.6); this.tone(m, t, 0.1, 230, 150, 0.14, 'triangle'); } if (L >= 3 && (i === 7 || i === 15)) this.noise(m, t, 0.09, 2300, 1500, 0.12); if (i % (L >= 3 ? 1 : 2) === 0 || (L >= 2 && i % 4 === 3)) this.noise(m, t, i % 4 === 2 ? 0.09 : 0.03, 9000, 8000, i % 4 === 2 ? 0.05 : 0.03, 'highpass');
    if (bar % 4 === 3 && i >= 12 && L >= 2) this.tone(m, t, 0.16, 190 - (i - 12) * 24, 80, 0.24, 'sine');
    // arpeggio and, from phase 2, a lead line
    const ar = [0, 2, 1, 3, 2, 1, 3, 2][i % 8]; if (L >= 2 || i % 2 === 0) this.pluck(t, N(r + 24 + ch[ar] + (i > 7 && L >= 2 ? 12 : 0)), sx * 1.8, 0.03 + L * 0.008); if (L >= 2) { const mel = [[0, 3], [6, 2], [8, 3], [12, 1]].find(([s]) => s === i); if (mel && bar % 2 === (L >= 3 ? bar % 2 : 0)) this.lead(t, N(r + 24 + ch[mel[1]]), sx * 3.4, 0.045 + (L - 2) * 0.014); }
  }
  pad(t, f, d, v, j) { const { ac } = this, g = ac.createGain(), l = ac.createBiquadFilter(); l.type = 'lowpass'; l.frequency.setValueAtTime(300, t); l.frequency.linearRampToValueAtTime(900 + this.level * 500, t + d * 0.5); l.frequency.linearRampToValueAtTime(300, t + d); g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(v, t + d * 0.3); g.gain.linearRampToValueAtTime(0.0001, t + d); for (const c of [-7, 6]) { const o = ac.createOscillator(); o.type = 'sawtooth'; o.frequency.value = f; o.detune.value = c + j; o.connect(l); o.start(t); o.stop(t + d + 0.05); } l.connect(g); g.connect(this.mus); const w = ac.createGain(); w.gain.value = save.opt.music * 0.5; g.connect(w).connect(this.rev); }
  bell(t, f, v) { this.tone(this.echo, t, 1.6, f, f, v, 'sine', 0.003); this.tone(this.mus, t, 1.1, f * 2.01, f * 2.01, v * 0.3, 'sine', 0.003); this.tone(this.mus, t, 1.6, f, f, v, 'triangle', 0.003); }
  bass(t, f, d, v, L) { const { ac } = this, o = ac.createOscillator(), l = ac.createBiquadFilter(), g = ac.createGain(); o.type = 'sawtooth'; o.frequency.value = f; l.type = 'lowpass'; l.Q.value = 5; l.frequency.setValueAtTime(220 + L * 330, t); l.frequency.exponentialRampToValueAtTime(110, t + d); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(0.0001, t + d); o.connect(l).connect(g).connect(this.mus); o.start(t); o.stop(t + d + 0.02); this.tone(this.mus, t, d, f, f, v * 0.9, 'sine'); }
  pluck(t, f, d, v) { this.tone(this.mus, t, d, f, f, v, 'square', 0.002); this.tone(this.echo, t, d, f, f, v * 0.55, 'triangle', 0.002); }
  lead(t, f, d, v) { const s = this.tone(this.mus, t, d, f, f, v, 'sawtooth', 0.03); s.detune.setValueAtTime(-40, t); s.detune.linearRampToValueAtTime(0, t + 0.08); this.tone(this.echo, t, d, f * 1.003, f * 1.003, v * 0.6, 'sawtooth', 0.03); }
}

/** name -> (audio, time, position, pitch) */
const SFX = {
  ui: (a, t) => { const o = a.out(null, 0.1); a.tone(o, t, 0.09, 880, 1320, 0.08, 'triangle'); },
  equip: (a, t) => { const o = a.out(null, 0.3); a.tone(o, t, 0.2, 660, 660, 0.09, 'triangle'); a.tone(o, t + 0.07, 0.3, 990, 990, 0.09, 'triangle'); },
  buy: (a, t) => { const o = a.out(null, 0.5); [0, 4, 7, 12, 16].forEach((n, i) => a.tone(o, t + i * 0.06, 0.6, N(76 + n), N(76 + n), 0.08, 'triangle')); },
  no: (a, t) => { const o = a.out(null, 0.1); a.tone(o, t, 0.14, 190, 140, 0.13, 'square'); },
  whip: (a, t, p, k) => { const o = a.out(p); a.noise(o, t, 0.2, 700 * k, 5200 * k, 0.3, 'bandpass', 1.4, 0.09); a.noise(o, t + 0.13, 0.07, 6500, 2400, 0.35, 'highpass'); a.tone(o, t, 0.25, 280 * k, 760 * k, 0.07, 'sawtooth'); },
  hit: (a, t, p, k) => { const o = a.out(p); a.noise(o, t, 0.11, 2600 * k, 500, 0.4); a.tone(o, t, 0.13, 240 * k, 80, 0.35); },
  heavy: (a, t, p, k) => { const o = a.out(p, 0.4); a.noise(o, t, 0.28, 1900 * k, 160, 0.6, 'lowpass'); a.tone(o, t, 0.32, 150 * k, 42, 0.6); a.noise(o, t, 0.05, 6000, 3000, 0.25, 'highpass'); },
  impact: (a, t, p, k) => { const o = a.out(p, 0.35); a.noise(o, t, 0.35, 1300 * k, 120, 0.45, 'lowpass'); a.tone(o, t, 0.28, 120 * k, 38, 0.45); },
  dash: (a, t, p) => { const o = a.out(p); a.noise(o, t, 0.28, 500, 4200, 0.32, 'bandpass', 1.1, 0.05); a.tone(o, t, 0.22, 900, 300, 0.05, 'sine'); },
  guard: (a, t, p) => { const o = a.out(p, 0.4); a.ring(o, t, 620, 0.06, 0.4); a.noise(o, t, 0.12, 3000, 1500, 0.14); },
  parry: (a, t, p) => { const o = a.out(p, 0.8); a.ring(o, t, 880, 0.22, 1.7); a.ring(o, t + 0.012, 1318, 0.14, 1.3); a.noise(o, t, 0.06, 7000, 5000, 0.5, 'highpass'); a.tone(o, t, 0.35, 170, 50, 0.6); },
  deflect: (a, t, p, k) => { const o = a.out(p, 0.4); a.ring(o, t, 1180 * k, 0.09, 0.5); a.noise(o, t, 0.04, 6000, 4000, 0.18, 'highpass'); },
  perfect: (a, t, p) => { const o = a.out(null, 0.8); a.tone(o, t, 0.9, 1500, 130, 0.13, 'sine'); a.noise(o, t, 0.8, 5000, 260, 0.2, 'bandpass', 2); [0, 7, 12].forEach((n, i) => a.tone(o, t + 0.05 * i, 1.1, N(76 + n), N(76 + n), 0.07, 'triangle')); },
  hurt: (a, t, p) => { const o = a.out(p, 0.2); a.tone(o, t, 0.24, 210, 65, 0.5, 'sawtooth'); a.noise(o, t, 0.16, 900, 200, 0.5, 'lowpass'); },
  down: (a, t) => { const o = a.out(null, 0.9); a.tone(o, t, 2.4, 220, 40, 0.4, 'sawtooth', 0.02); a.tone(o, t, 2.8, 110, 30, 0.5); a.noise(o, t, 1.6, 2400, 90, 0.4, 'lowpass'); },
  tell: (a, t, p) => { const o = a.out(null, 0.5); a.ring(o, t, 1760, 0.14, 0.55, [1, 2, 3.01]); a.tone(o, t, 0.12, 2600, 3500, 0.06); },
  warn: (a, t) => { const o = a.out(null, 0.3); for (const d of [0, 0.13]) { a.tone(o, t + d, 0.11, 330, 310, 0.13, 'square'); a.tone(o, t + d, 0.11, 349, 330, 0.09, 'square'); } },
  stun: (a, t, p) => { const o = a.out(p, 0.5); [0, 1, 2, 3].forEach((i) => a.tone(o, t + i * 0.09, 0.22, 1400 - i * 170, 1100 - i * 150, 0.07, 'triangle')); },
  swing: (a, t, p, k) => { const o = a.out(p); a.noise(o, t, 0.3, 300 * k, 1900 * k, 0.5, 'bandpass', 0.9, 0.08); },
  blink: (a, t, p) => { const o = a.out(p, 0.5); a.tone(o, t, 0.22, 200, 1900, 0.16, 'sine'); a.noise(o, t, 0.24, 1200, 7000, 0.24, 'bandpass', 1.5); a.tone(o, t + 0.12, 0.2, 1400, 240, 0.12, 'triangle'); },
  lance: (a, t, p, k) => { const o = a.out(p, 0.45); a.tone(o, t, 0.32, 2300 * k, 420 * k, 0.16, 'sawtooth'); a.noise(o, t, 0.3, 6500, 900, 0.34, 'bandpass', 1.2); a.tone(o, t, 0.16, 180, 70, 0.3); },
  laser: (a, t, p, k) => { const o = a.out(p, 0.4); a.tone(o, t, 0.4, 1500 * k, 190, 0.17, 'sawtooth'); a.noise(o, t, 0.4, 4500, 500, 0.36); a.tone(o, t, 0.36, 90, 45, 0.4); },
  shard: (a, t, p, k) => { const o = a.out(p, 0.4); for (let i = 0; i < 5; i++) a.tone(o, t + i * 0.012, 0.18, rand(2200, 4600) * k, rand(1500, 2600), 0.045, 'triangle'); a.noise(o, t, 0.16, 5200, 1800, 0.26); },
  glass: (a, t, p) => { const o = a.out(p, 0.5); for (let i = 0; i < 12; i++) a.tone(o, t + rand(0.16), rand(0.1, 0.42), rand(2400, 7600), rand(2200, 7000), 0.035, 'sine', 0.001); a.noise(o, t, 0.3, 7500, 3500, 0.36, 'highpass'); },
  crumble: (a, t, p) => { const o = a.out(p, 0.4); for (let i = 0; i < 6; i++) a.noise(o, t + i * 0.04 + rand(0.02), 0.18, rand(400, 1400), 120, 0.3, 'lowpass'); a.tone(o, t, 0.4, 85, 34, 0.5); },
  chain: (a, t, p) => { const o = a.out(p, 0.4); for (let i = 0; i < 8; i++) a.ring(o, t + i * 0.042, rand(700, 1300), 0.045, 0.22); a.tone(o, t + 0.26, 0.4, 120, 48, 0.55); a.noise(o, t, 0.4, 700, 2600, 0.14); },
  vortex: (a, t, p) => { const o = a.out(p, 0.7); a.tone(o, t, 3.6, 62, 44, 0.42, 'sawtooth', 0.4); a.tone(o, t, 3.6, 93, 58, 0.2, 'sine', 0.5); a.noise(o, t, 3.6, 180, 1100, 0.32, 'bandpass', 2.6, 0.8); },
  chrono: (a, t, p) => { const o = a.out(p, 0.6); for (let i = 0; i < 6; i++) { a.tone(o, t + i * 0.13, 0.035, 2500, 2300, 0.11, 'square'); a.tone(o, t + i * 0.13, 0.3, i % 2 ? 660 : 880, i % 2 ? 660 : 880, 0.05, 'triangle'); } a.tone(o, t, 1.1, 1200, 170, 0.12); },
  meteor: (a, t, p) => { const o = a.out(p, 0.6); a.tone(o, t, 1, 1500, 240, 0.1, 'sawtooth', 0.2); a.noise(o, t, 1.4, 5200, 400, 0.24, 'bandpass', 1, 0.3); },
  beam: (a, t, p) => { const o = a.out(p, 0.4); a.tone(o, t, 1.75, 110, 104, 0.26, 'sawtooth', 0.08); a.tone(o, t, 1.75, 221, 208, 0.16, 'square', 0.08); a.tone(o, t, 1.7, 880, 830, 0.06, 'sawtooth', 0.1); a.noise(o, t, 1.75, 1500, 2600, 0.4, 'bandpass', 0.7, 0.08); },
  saw: (a, t, p, k) => { const o = a.out(p); a.tone(o, t, 0.24, 760 * k, 1200 * k, 0.07, 'sawtooth'); a.noise(o, t, 0.24, 4200 * k, 6000, 0.24, 'bandpass', 4); },
  lift: (a, t, p) => { const o = a.out(p, 0.6); a.tone(o, t, 0.6, 220, 880, 0.12, 'sine', 0.05); a.noise(o, t, 0.6, 400, 3500, 0.24, 'bandpass', 1.3, 0.1); [0, 5, 12].forEach((n, i) => a.tone(o, t + i * 0.07, 0.6, N(69 + n), N(69 + n), 0.05, 'triangle')); },
  slam: (a, t, p) => { const o = a.out(p, 0.7); a.tone(o, t, 0.8, 110, 27, 0.95); a.noise(o, t, 0.7, 1400, 60, 0.85, 'lowpass'); a.noise(o, t, 0.08, 5000, 2000, 0.3, 'highpass'); },
  boom: (a, t, p) => { const o = a.out(p, 0.7); a.tone(o, t, 0.6, 140, 32, 0.8); a.noise(o, t, 0.75, 2300, 70, 0.75, 'lowpass'); },
  nova: (a, t, p) => { const o = a.out(null, 1); a.tone(o, t, 1.9, 95, 22, 1); a.noise(o, t, 2, 5200, 45, 0.95, 'lowpass'); a.noise(o, t, 0.35, 8000, 2000, 0.45, 'highpass'); [0, 7, 12, 19].forEach((n) => a.tone(o, t + 0.05, 2.2, N(57 + n), N(57 + n), 0.05, 'triangle', 0.02)); },
  charge: (a, t, p, k) => { const o = a.out(p, 0.6), d = 1.5 / k; a.tone(o, t, d, 110, 1500, 0.13, 'sawtooth', d * 0.7); a.tone(o, t, d, 165, 2250, 0.08, 'sine', d * 0.7); a.noise(o, t, d, 300, 6500, 0.28, 'bandpass', 2.5, d * 0.8); },
  dome: (a, t, p, k) => { const o = a.out(p, 0.7); [0, 7, 12, 16].forEach((n, i) => a.tone(o, t + i * 0.05, 1.1, N(57 + n) * k, N(57 + n) * k, 0.08, 'triangle', 0.02)); a.noise(o, t, 0.6, 800, 4600, 0.15, 'bandpass', 2, 0.1); },
  serpent: (a, t, p) => { const o = a.out(p, 0.6); const s = a.tone(o, t, 1.2, 150, 330, 0.22, 'sawtooth', 0.1); s.detune.setValueAtTime(0, t); for (let i = 1; i < 12; i++) s.detune.linearRampToValueAtTime(i % 2 ? 260 : -260, t + i * 0.1); a.noise(o, t, 1.1, 900, 2600, 0.3, 'bandpass', 3, 0.15); },
  mine: (a, t, p) => { const o = a.out(p, 0.4); a.tone(o, t, 0.12, 170, 80, 0.4); [0, 1, 2].forEach((i) => a.tone(o, t + 0.12 + i * 0.09, 0.07, 1100 + i * 220, 1100 + i * 220, 0.07, 'square')); },
  siphon: (a, t, p) => { const o = a.out(p, 0.7); for (let i = 0; i < 9; i++) a.tone(o, t + i * 0.28, 0.32, 260 + (i % 3) * 60, 520 + (i % 3) * 90, 0.09, 'sine', 0.12); a.tone(o, t, 2.6, 82, 98, 0.2, 'sawtooth', 0.3); },
  wave: (a, t, p) => { const o = a.out(p, 0.6); a.tone(o, t, 0.6, 330, 40, 0.65); a.noise(o, t, 0.6, 350, 4600, 0.5, 'bandpass', 0.7, 0.03); },
  hammer: (a, t, p) => { const o = a.out(p, 0.7); a.ring(o, t, 196, 0.11, 1.3); a.noise(o, t, 0.75, 240, 1500, 0.26, 'bandpass', 1, 0.45); },
  gong: (a, t, p) => { const o = a.out(p, 0.8); a.ring(o, t, 98, 0.26, 2.3, [1, 1.48, 2.1, 2.9, 4.2]); a.tone(o, t, 0.3, 100, 38, 0.6); },
  portal: (a, t, p) => { const o = a.out(p, 0.6); a.tone(o, t, 0.55, 130, 620, 0.17, 'sawtooth', 0.1); a.noise(o, t, 0.75, 700, 3800, 0.28, 'bandpass', 3.5, 0.2); a.tone(o, t + 0.45, 1.6, 146, 139, 0.15, 'square', 0.05); },
  rewind: (a, t, p) => { const o = a.out(null, 0.7); for (let i = 0; i < 9; i++) a.tone(o, t + i * 0.05, 0.08, 1700 - i * 150, 2100 - i * 150, 0.08, 'square', 0.05); a.noise(o, t, 0.55, 600, 6500, 0.28, 'bandpass', 2, 0.42); },
  orb: (a, t, p, k) => { const o = a.out(p, 0.6); [0, 3, 7, 10, 14].forEach((n, i) => a.tone(o, t + i * 0.06, 0.5, N(64 + n) * k, N(64 + n) * k, 0.07, 'sine')); },
  combo: (a, t) => { const o = a.out(null, 1); [0, 4, 7, 12].forEach((n, i) => { a.tone(o, t + i * 0.035, 1.3, N(60 + n), N(60 + n), 0.13, 'sawtooth'); a.tone(o, t + i * 0.035, 1.6, N(72 + n), N(72 + n), 0.07, 'triangle'); }); a.tone(o, t, 0.7, 90, 32, 0.7); },
  rank: (a, t, p, k) => { const o = a.out(null, 0.5), b = 67 + Math.round(clamp(k, 0, 5.4)) * 2; [0, 7].forEach((n, i) => a.tone(o, t + i * 0.07, 0.42, N(b + n), N(b + n), 0.08, 'triangle')); },
  phase: (a, t, p) => { const o = a.out(null, 1); a.tone(o, t, 2, 55, 82, 0.6, 'sawtooth', 0.3); a.tone(o, t, 2, 58, 87, 0.42, 'sawtooth', 0.3); a.noise(o, t, 1.9, 260, 3000, 0.4, 'bandpass', 1.4, 1.1); },
  intro: (a, t) => { const o = a.out(null, 1); a.ring(o, t, 65, 0.36, 3.2, [1, 1.5, 2.02, 3.1]); a.noise(o, t, 1.6, 90, 700, 0.35, 'lowpass', 0.7, 0.9); a.tone(o, t, 2.4, 41, 41, 0.6, 'sine', 0.2); },
  win: (a, t) => { const o = a.out(null, 1); [0, 7, 12, 16, 19, 24].forEach((n, i) => { a.tone(o, t + i * 0.11, 2.1, N(57 + n), N(57 + n), 0.11, 'triangle'); a.tone(o, t + i * 0.11, 1.5, N(57 + n), N(57 + n), 0.045, 'sawtooth'); }); },
  slash: (a, t, p, k) => { const o = a.out(null, 0.5); a.noise(o, t, 0.17, 2600 * k, 8000, 0.5, 'bandpass', 1.4); a.ring(o, t, 1500 * k, 0.07, 0.4); a.tone(o, t, 0.13, 200, 70, 0.4); },
  thunder: (a, t) => { const o = a.out(null, 0.9); a.noise(o, t + 0.35, 2.8, 420, 45, 0.42, 'lowpass', 0.7, 0.12); a.noise(o, t + 0.8, 1.9, 220, 40, 0.3, 'lowpass', 0.7, 0.2); },
};
