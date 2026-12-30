// Start-up, the frame loop, camera, rendering and the flow between menu, fights, drafts and results.
import './style.css';
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { G, V3, TAU, ctx, clamp, lerp, damp, ease, rand, angDiff, flatDist, flatDir, yawOf, fromYaw, keepInside, run, after, updateEffects, clearEffects } from './core.js';
import { FX, uTime } from './fx.js';
import { World } from './world.js';
import { Player, POSES } from './player.js';
import { SPELLS, SPELL, resetCombos, freeLance } from './spells.js';
import { style, updateShots, clearShots, shots, RANKS } from './combat.js';
import { LADDER, Dummy, MOODS, INLAY } from './bosses.js';
import { take } from './relics.js';
import { GameAudio } from './audio.js';
import { Input } from './input.js';
import { UI } from './ui.js';
import { pal, save, store, applyTheme } from './theme.js';

const $ = (s) => document.querySelector(s), canvas = $('#view');
const progress = (k, t) => { $('#load .bar i').style.transform = `scaleX(${k})`; if (t) $('#load p').textContent = t; return new Promise((r) => setTimeout(r, 0)); };

// The last step: tone mapping, a little lens fringe, vignette and the slow-motion tint, in one pass.
const FINISH = { uniforms: { tDiffuse: { value: null }, toneMappingExposure: { value: 1.2 }, uWarp: { value: 0 }, uSlow: { value: 0 }, uT: { value: 0 } }, vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: /* glsl */`uniform sampler2D tDiffuse;uniform float uWarp,uSlow,uT;varying vec2 vUv;
  #include <tonemapping_pars_fragment>
  void main(){vec2 c=vUv-.5;float r=dot(c,c);vec2 o=c*r*(.012+uWarp*.075);vec3 k=vec3(texture2D(tDiffuse,vUv-o).r,texture2D(tDiffuse,vUv).g,texture2D(tDiffuse,vUv+o).b);
    k*=1.-smoothstep(.12,.62,r)*(.62+uSlow*.25);float l=dot(k,vec3(.3,.6,.1));k=mix(k,mix(vec3(l),k,.72)*vec3(.82,.98,1.16),uSlow);float m=max(k.r,max(k.g,k.b));if(m>.8)k*=(.8+log(1.+(m-.8))*.5)/m;k=ACESFilmicToneMapping(k);
    k+=(fract(sin(dot(gl_FragCoord.xy+fract(uT)*91.,vec2(12.98,78.23)))*43758.5)-.5)*.018;gl_FragColor=sRGBTransferOETF(vec4(k,1.));}` };

let renderer, scene, camera, composer, bloom, finish, quality = 2, sizeKey = '';
const LEVELS = [{ name: 'low', scale: 0.55, refl: 0, bloom: 0.4, shadow: 1024, rain: 350, dens: 0.55 }, { name: 'medium', scale: 0.8, refl: 0.34, bloom: 0.5, shadow: 1024, rain: 600, dens: 0.8 }, { name: 'high', scale: 1, refl: 0.5, bloom: 1, shadow: 1536, rain: 900, dens: 1 }];
function resize() {
  const w = innerWidth, h = innerHeight, q = LEVELS[quality], pr = Math.min(window.devicePixelRatio, 2) * q.scale, key = [w, h, quality].join(); if (key === sizeKey || !w || !h) return; sizeKey = key;
  renderer.setPixelRatio(pr); renderer.setSize(w, h, false); composer.setPixelRatio(pr); composer.setSize(w, h); bloom.setSize(w * pr * q.bloom, h * pr * q.bloom); camera.aspect = w / h; G.portrait = h > w; G.world.setReflection(q.refl > 0, w * pr * q.refl, h * pr * q.refl); G.world.rainGeo.instanceCount = q.rain; G.fx.density = q.dens; if (G.world.uPx) G.world.uPx.value = pr;
  if (G.world.moon.shadow.mapSize.x !== q.shadow) { G.world.moon.shadow.mapSize.set(q.shadow, q.shadow); G.world.moon.shadow.map?.dispose(); G.world.moon.shadow.map = null; }
}
G.setQuality = () => { const i = LEVELS.findIndex((l) => l.name === save.opt.quality); quality = i >= 0 ? i : G.input?.touch ? 1 : 2; perf.n = 0; perf.sum = 0; resize(); };
const perf = { n: 0, sum: 0, cool: 0 };
/** On automatic graphics, steps quality down if frames run long and back up only when there is lots of room. */
function autoQuality(ms) { if (save.opt.quality !== 'auto' || document.hidden || ms > 200) return; perf.sum += ms; if (++perf.n < 90) return; const avg = perf.sum / perf.n; perf.n = perf.sum = 0; if (avg > 21.5 && quality > 0) { quality--; perf.cool = 1e9; resize(); } else if (avg < 12 && quality < 2 && --perf.cool < -4) { quality++; perf.cool = 6; resize(); } }

// ---------- time ----------
const time = { stop: 0, slow: 0, slowDur: 1, scale: 1, player: 1, now: 1 };
G.hitstop = (t) => { time.stop = Math.max(time.stop, t); };
G.slow = (scale, dur, player = null) => { if (time.slow > 0 && time.scale < scale && time.slow > dur) return; time.scale = scale; time.slow = time.slowDur = dur; time.player = player ?? scale; };
G.shake = (a) => G.fx.shake(a);

// ---------- actions from buttons and keys ----------
let cds = {}; G.cdMax = {};
function cast(i) {
  const p = G.player, s = SPELL[save.slots[i]]; if (!s || p.dead || p.locked || G.cine || !G.boss || (!G.boss.active && G.mode === 'fight')) return false; if ((cds[s.id] ?? 0) > 0) return false; if (p.mana < s.mana) { G.audio.play('no'); G.ui.pop('Not enough mana', 'cyan'); return false; }
  p.mana -= s.mana; cds[s.id] = G.cdMax[s.id] = G.mode === 'dojo' ? 0.25 : s.cd * (p.relics.hourglass ? 0.7 : 1); p.face(); if (p.faceT > 0 && G.boss && !G.boss.dead) p.yaw = yawOf(flatDir(p.pos, G.boss.pos)); ctx.own = true; try { s.cast(p); } finally { ctx.own = false; } if (G.stats) G.stats.casts++; return true;
}
G.castSpell = (id) => { const k = save.slots[0]; save.slots[0] = id; const ok = cast(0); save.slots[0] = k; return ok; };
function act(a) {
  if (a === 'menu') return toMenu(); if (a === 'start') return startRun(); if (a === 'dojo') return startDojo(); if (a === 'wardrobe') return openWardrobe();
  if (a === 'pause') { if (G.mode === 'menu') return; if (G.ui.open === 'book') return act('book'); if (G.ui.open === 'pause') { G.ui.close(); G.paused = false; } else if (!G.ui.open && !G.cine) { G.paused = true; G.ui.pause(); } return; }
  if (a === 'book') { if (G.mode === 'menu') return; if (G.ui.open === 'book') { G.ui.close(); G.booking = false; } else if (!G.ui.open && !G.cine) { G.paused = false; G.booking = true; G.ui.book(); } return; }
  if (G.mode === 'menu' || G.ui.open || G.paused || G.cine) return; const p = G.player; ctx.own = true;
  try { if (a === 'strike') p.strike(); else if (a === 'dash') p.dash(p.wish ?? new V3()); else if (a === 'parry') p.parry(); else if (a === 'finisher') finisher(); } finally { ctx.own = false; }
  if (a[0] === 's' && a.length === 2) cast(+a[1]);
}
G.act = act;

// ---------- flow ----------
let stage = 0, runData = null, flow = [];
/** Runs fn after real seconds, unaffected by slow motion, and is dropped if the mode changes. */
const later = (t, fn) => flow.push({ t, fn });
function clearField() { flow = []; G.ui.wipe(); if (G.player) G.player.locked = false; clearEffects(); clearShots(); resetCombos(); G.decoys = []; G.mines = []; G.boss?.remove(); G.boss = null; G.cine = null; G.paused = G.booking = false; time.slow = time.stop = 0; document.body.classList.remove('cine'); cds = {}; G.finisherReady = false; finCd = 0; }
function setMood(i) { mood.set(MOODS[i] ?? '#1d6f8f'); inlay.set(INLAY[i] ?? '#2fb7c9'); }
const mood = new THREE.Color('#1d6f8f'), inlay = new THREE.Color('#2fb7c9');
function toMenu() { clearField(); G.mode = 'menu'; G.stats = null; G.player.reset(true); G.player.pos.set(0, 0, 4); G.player.yaw = 0.35; G.player.cape.reset(); G.world.resetProps(); setMood(0); G.ui.showHud(false); G.ui.menu(); G.audio.setSong(5); G.audio.setIntensity(0); cam.menuT = 0; }
function openWardrobe() { if (G.mode !== 'menu') toMenu(); cam.ward = true; G.ui.wardrobe(); }
function startRun() { clearField(); G.mode = 'fight'; G.hardness = 1; G.ui.close(); G.player.reset(true); G.ui.refreshRelics(); runData = { bosses: 0, ranks: [], time: 0, parries: 0, combos: 0 }; save.runs++; store(); stage = G.startStage ?? 0; G.ui.showHud(true); nextBoss(); }
function nextBoss() {
  clearField(); const p = G.player, hp = p.hp; if (stage > 0) { p.reset(); p.hp = Math.min(p.maxHp, hp + p.maxHp * 0.45); } G.world.resetProps(); style.reset(); G.hardness = 0.9 + stage * 0.07; setMood(stage); G.audio.setSong(stage); G.audio.setIntensity(1); G.stats = { taken: 0, dealt: 0, combos: 0, casts: 0 };
  const b = (G.boss = new LADDER[stage]()); b.hp = b.maxHp; b.yaw = 0; b.pos.set(0, 0, -8); G.ui.bossBar(b); G.camYaw = Math.PI; G.camPitch = 0.2; cam.intro = 2.5; G.ui.intro(b); later(2.35, () => $('#intro').classList.remove('on')); G.audio.play('intro'); G.fx.flash(b.center, b.glow, 9, 0.6, { star: 1 }); G.fx.ring(b.pos, b.glow, { r1: 14, life: 1 }); G.fx.burst(b.center, b.glow, 70, 11); G.fx.light(b.center, b.glow, 90, 0.9); later(2.5, () => { b.active = true; b.wait = save.seenHelp ? 0.9 : 3; if (!save.seenHelp) G.ui.tips(true); if (!save.seenHelp) later(5, () => { G.ui.tips(false); save.seenHelp = true; store(); }); });
}
G.onBossDown = () => { runData.bosses++; runData.ranks.push(style.grade); runData.combos += G.stats.combos; G.player.iframes = 99; G.finisherReady = false; G.ui.tips(false); G.ui.banner('Boss defeated'); later(3.6, () => { G.player.iframes = 0; if (stage >= LADDER.length - 1) { endRun(true); return; } G.slow(0.1, 1e9); G.ui.wipe(); G.ui.draft((id) => { take(id); G.ui.refreshRelics(); stage++; time.slow = 0; nextBoss(); }); }); };
G.onPlayerDown = () => { if (G.mode !== 'fight') return; const by = G.boss?.name ?? 'the storm'; G.audio.setIntensity(0); later(2.6, () => endRun(false, by)); };
function endRun(won, by = '') {
  if (!won) runData.ranks.push(style.grade * 0.5); const rank = Math.round(runData.ranks.reduce((a, b) => a + b, 0) / Math.max(1, runData.ranks.length)), name = RANKS[rank][0]; const shards = [0, 40, 100, 180, 280, 430][runData.bosses] + (runData.bosses ? [0, 10, 25, 45, 70, 120][rank] : 0); save.shards += shards; if (won) save.wins++; if (runData.bosses > save.best.bosses || (runData.bosses === save.best.bosses && rank > RANKS.findIndex((r) => r[0] === save.best.rank))) save.best = { bosses: runData.bosses, rank: name, time: runData.time }; store(); G.audio.setIntensity(0); if (won) G.audio.play('win'); G.slow(0.15, 1e9); G.ui.showHud(false); G.ui.wipe();
  G.ui.results({ ...runData, won, by, rank, name, shards }, () => startRun(), (d) => (d === 'wardrobe' ? openWardrobe() : toMenu()));
}
function startDojo() { clearField(); G.mode = 'dojo'; G.hardness = 1; G.ui.close(); G.player.reset(true); G.ui.refreshRelics(); G.world.resetProps(); style.reset(); setMood(0); G.audio.setSong(0); G.audio.setIntensity(1); G.stats = { taken: 0, dealt: 0, combos: 0, casts: 0 }; const b = (G.boss = new Dummy()); b.active = true; G.player.pos.set(0, 0, 6.5); G.player.cape.reset(); G.camYaw = Math.PI; G.camPitch = 0.22; G.ui.showHud(true); G.ui.bossBar(b); }
G.preview = (tab) => { const p = G.player; ctx.own = true; if (tab === 'themes') { p.shieldShow = 1.6; p.act(POSES.parry, 1.5); G.fx.burst(p.center, pal.main, 40, 6); G.fx.burst(p.center, pal.violet, 24, 5); G.fx.burst(p.center, pal.cyan, 24, 5); } else { p.cape.gust = 1.2; p.act(POSES.lift, 0.9); } ctx.own = false; };

// ---------- finisher ----------
let finCd = 0;
function finisher() {
  const b = G.boss, p = G.player; if (!G.finisherReady || !b || b.dead || p.dead || p.locked) return; const total = b.immortal ? 700 : b.maxHp * 0.085 + 190; G.finisherReady = false; finCd = 16; style.v = Math.min(style.v, 70); b.cancel(); b.stunT = 3.2; p.locked = true; p.iframes = 4; p.dashAge = 9; clearShots(); document.body.classList.add('cine'); G.audio.play('combo'); G.ui.whiteout(0.25);
  G.cine = { t: 0, dur: 2.5, n: 0, yaw: G.camYaw, at: b.center.clone(), home: flatDir(b.pos, p.pos).clone(), total }; G.fx.flash(p.center, pal.main, 6, 0.5, { star: 1 }); p.act(POSES.cross, 0.5, { slow: 0 });
}
const HITS = [0.5, 0.66, 0.8, 0.92, 1.03, 1.13, 1.22, 1.3];
function cineStep(real) {
  const c = G.cine, b = G.boss, p = G.player; if (!c) return; c.t += real; const alive = b && !b.dead; if (alive) c.at.copy(b.center); c.at.y = Math.min(c.at.y, 2.6); ctx.own = true; const R = (b?.radius ?? 1) + 1.9;
  if (c.n < HITS.length && c.t > HITS[c.n]) { const i = c.n++, a = yawOf(c.home) + i * 2.4 + 0.6, d = fromYaw(a), q = new THREE.Quaternion().setFromEuler(new THREE.Euler(rand(-1, 1), a + rand(-0.6, 0.6), rand(-1.4, 1.4))); p.ghost(i % 2 ? pal.main : pal.cyan, 0.5); p.pos.x = c.at.x + d.x * R; p.pos.z = c.at.z + d.z * R; keepInside(p.pos); p.lift = p.y = Math.max(0, c.at.y - 1.3) * 0.8; p.yaw = a + Math.PI; p.action = { pose: i % 2 ? POSES.w1b : POSES.w2b, dur: 0.3, t: 0, slow: 0, k: 60, spin: 0 }; G.fx.slash(c.at, q, i % 2 ? pal.main : pal.light, { radius: R * 1.5, arc: 2.7, life: 0.2, width: 0.22, boost: 1.25 }); G.fx.burst(c.at, i % 2 ? pal.main : pal.cyan, 16, 9, { size: 0.05 }); G.fx.flash(c.at, pal.main, 1.1, 0.1, { star: 1, boost: 0.9 }); G.audio.play('slash', null, 0.85 + i * 0.07); G.shake(0.22); if (alive) b.hurt(c.total * 0.055, { kind: 'finisher', pos: c.at.clone().add(new V3(rand(-1, 1), rand(-0.6, 1), 0)) }); }
  if (!c.wind && c.t > 1.42) { c.wind = true; p.pos.x = c.at.x + c.home.x * (R + 2.6); p.pos.z = c.at.z + c.home.z * (R + 2.6); keepInside(p.pos); p.lift = p.y = 2.4; p.yaw = yawOf(c.home) + Math.PI; p.action = { pose: POSES.w3a, dur: 0.6, t: 0, slow: 0, k: 24, spin: 0 }; G.audio.play('charge', null, 2.6); }
  if (c.wind && !c.boom) { G.fx.gather(p.hand('R'), pal.main, 2, 3); if (c.t > 1.95) { c.boom = true; p.action = { pose: POSES.w3b, dur: 0.6, t: 0, slow: 0, k: 60, spin: 0 }; p.pos.x = c.at.x - c.home.x * (R + 1.2); p.pos.z = c.at.z - c.home.z * (R + 1.2); keepInside(p.pos); p.lift = p.y = 0; const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(0, yawOf(c.home), 0.5)); G.fx.slash(c.at, q, pal.light, { radius: R * 1.55, arc: 3, life: 0.4, width: 0.3, boost: 1.5 }); G.fx.explode(c.at, pal.main, 6, { hot: pal.light, debris: 36 }); G.ui.whiteout(0.75); G.audio.play('nova'); G.shake(1); G.hitstop(0.12); G.world.blast(c.at, 7, 60, 16); if (alive) b.hurt(c.total * 0.56, { kind: 'finisher', pos: c.at.clone() }); } }
  ctx.own = false; if (c.t >= c.dur) { G.cine = null; p.locked = false; p.lift = 0; p.iframes = 0.8; document.body.classList.remove('cine'); G.camYaw = yawOf(flatDir(p.pos, c.at)); if (alive && !b.dead) b.stunT = 0.5; }
}

// ---------- camera ----------
const cam = { pos: new V3(0, 3, 14), look: new V3(), fov: 60, menuT: 0, intro: 0, ward: false, dist: 6.4 }; G.camYaw = Math.PI; G.camPitch = 0.2; const _t = new V3(), _p = new V3(), _q = new V3();
function updateCamera(real) {
  const p = G.player, b = G.boss, I = G.input; let k = 14, fov = G.portrait ? 72 : 60; if (G.ui.open !== 'ward') cam.ward = false;
  if (G.mode === 'menu') { cam.menuT += real; const t = cam.menuT; if (cam.ward) { const s = G.portrait ? 1 : 0, sh = innerHeight < 480; _p.set(p.pos.x - (s ? 0.35 : 1.0) + Math.sin(t * 0.25) * 0.3, s ? 0.95 : 1.4, p.pos.z + (s ? 4.6 : 4.1)); _t.set(p.pos.x + (s ? 0 : sh ? 1.15 : 0.95), s ? 0.15 : 1.05, p.pos.z); p.yaw = 0.35 + Math.sin(t * 0.45) * 2.4; fov = s ? 62 : 48; } else { const a = Math.sin(t * 0.07) * 0.5 + 0.18; _p.set(p.pos.x + Math.sin(a) * 6.2, G.portrait ? 1.5 : 1.15 + Math.sin(t * 0.2) * 0.2, p.pos.z + Math.cos(a) * 6.2); const side = G.portrait ? 0 : innerHeight < 480 ? 0.1 : 1.9; _t.set(p.pos.x - Math.cos(a) * side, G.portrait ? 1.3 : 1.75, p.pos.z + Math.sin(a) * side); p.yaw = damp(p.yaw, 0.35, 2, real); fov = G.portrait ? 64 : 50; } k = 3; }
  else if (G.cine) { const c = G.cine, u = clamp(c.t / c.dur), a = yawOf(c.home) + 0.9 + ease.io(u) * 2.6, d = lerp(8.2, 4.6, ease.io(clamp(c.t / 1.4))) + (c.boom ? 4.4 * ease.out(clamp((c.t - 1.95) / 0.4)) : 0) + (b?.radius ?? 1); _p.set(c.at.x + Math.sin(a) * d, 1.0 + 1.7 * (1 - u) + (c.boom ? 0.9 : 0), c.at.z + Math.cos(a) * d); _t.copy(c.at); fov = lerp(62, 40, ease.io(clamp(c.t / 1.6))) + (c.boom ? 22 : 0); k = 11; }
  else if (cam.intro > 0 && b) { cam.intro -= real; const u = 1 - cam.intro / 2.5, a = 0.75 - u * 0.9; _p.set(b.pos.x + Math.sin(a) * (5 + b.tall * 0.8), 0.9 + u * 0.9, b.pos.z + Math.cos(a) * (5 + b.tall * 0.8)); _t.set(b.pos.x, b.center.y * 0.95, b.pos.z); fov = 54; k = u < 0.05 ? 99 : 5; }
  else {
    if (!G.ui.open) { G.camYaw -= I.lookX; G.camPitch = clamp(G.camPitch + I.lookY, -0.25, 1.15); } const has = b && !b.dead;
    if (has && save.opt.assist && I.lookT > 0.7) { const want = yawOf(flatDir(p.pos, b.pos, _q)), d = flatDist(p.pos, b.pos), da = angDiff(G.camYaw, want); if (d > 1.6) G.camYaw += da * (1 - Math.exp(-(Math.abs(da) > 0.6 ? 3.6 : 2.2) * real)); const wantP = clamp(0.24 - (b.center.y - 2) * 0.07 + (d < 5 ? 0.07 : 0), 0.05, 0.4); G.camPitch = damp(G.camPitch, wantP, 1.4, real); }
    const far = (G.portrait ? 7.6 : 6.3) + (has ? clamp((b.tall - 3) * 0.7, 0, 2) : 0) + p.y * 0.35; cam.dist = damp(cam.dist, far, 3, real); const cp = Math.cos(G.camPitch); fromYaw(G.camYaw, _q); _t.copy(p.pos); _t.y += 1.5; _t.x -= _q.z * -0.0 + Math.cos(G.camYaw) * (G.portrait ? 0.15 : 0.75); _t.z += Math.sin(G.camYaw) * (G.portrait ? 0.15 : 0.75); if (has) { const m = clamp(1 - flatDist(p.pos, b.pos) / 30) * 0.16; _t.y = lerp(_t.y, b.center.y, m); }
    _p.copy(_t).addScaledVector(_q, -cam.dist * cp); _p.y = Math.max(0.35, _t.y + Math.sin(G.camPitch) * cam.dist); const r = Math.hypot(_p.x, _p.z); if (r > 27) { _p.x *= 27 / r; _p.z *= 27 / r; } _t.addScaledVector(_q, 3); if (time.slow > 0 && time.now < 0.5) fov -= 6; if (p.dashT > 0) fov += 7;
  }
  I.lookX = I.lookY = 0; const f = 1 - Math.exp(-k * real); cam.pos.lerp(_p, f); cam.look.lerp(_t, 1 - Math.exp(-(k + 4) * real)); cam.fov = damp(cam.fov, fov, 9, real); camera.position.copy(cam.pos); camera.lookAt(cam.look); const s = G.fx.trauma ** 2 * save.opt.shake * (G.paused ? 0 : 1), t = G.real * 34; camera.position.x += Math.sin(t * 1.1) * s * 0.42; camera.position.y += Math.sin(t * 1.37 + 2) * s * 0.36; camera.rotateZ(Math.sin(t * 0.93 + 4) * s * 0.05); if (Math.abs(camera.fov - cam.fov) > 0.01 || camera.userData.a !== camera.aspect) { camera.fov = cam.fov; camera.userData.a = camera.aspect; } camera.updateProjectionMatrix(); camera.updateMatrixWorld();
}

// ---------- frame ----------
/** Advances the whole game by `real` seconds. Kept apart from drawing so tests can run it fast. */
export function step(real) {
  G.real += real; for (const f of flow.slice()) { if (G.paused || G.booking) break; f.t -= real; if (f.t <= 0) { flow.splice(flow.indexOf(f), 1); f.fn(); } }
  let s = 1, ps = 1; if (time.stop > 0) { time.stop -= real; s = ps = 0.02; } else if (time.slow > 0) { time.slow -= real; const e = clamp(time.slow / Math.min(0.3, time.slowDur)); s = lerp(1, time.scale, e); ps = lerp(1, time.player, e); } if (G.cine) { s = Math.min(s, 0.45); ps = s; } if (G.booking) { s *= 0.1; ps *= 0.1; } if (G.paused) s = ps = 0; time.now = s; const dt = real * s, pdt = real * ps; G.time += dt;
  cineStep(G.paused ? 0 : real); const p = G.player, b = G.boss; ctx.own = true; p.update(pdt, G.ui.open ? null : G.input.read()); ctx.own = false; if (b && !b.gone) b.update(dt); updateEffects(dt, pdt); updateShots(dt); for (const k in cds) if (cds[k] > 0) cds[k] = Math.max(0, cds[k] - pdt);
  if (!G.paused) style.update(dt); if (runData && G.mode === 'fight' && b?.active && !G.paused) runData.time += real; finCd = Math.max(0, finCd - (G.mode === 'dojo' ? pdt * 4 : pdt)); G.finisherReady = !!(b && b.active && !b.dead && b.inv <= 0 && !p.dead && !G.cine && finCd <= 0 && G.mode !== 'menu' && (style.rank >= 4 || b.stunT > 0.15));
  G.fx.update(dt, real); G.world.update(dt, camera); G.world.uMood.value.lerp(mood, 1 - Math.exp(-1.5 * real)); G.world.fu.uInlay.value.lerp(inlay, 1 - Math.exp(-1.5 * real)); updateCamera(real); if (!$('#hud').hidden) G.ui.frame(real, cds);
}
function draw() { finish.uniforms.uWarp.value = G.fx.trauma ** 2 * 0.5 + (time.now < 0.5 ? 0.25 : 0); finish.uniforms.uSlow.value = damp(finish.uniforms.uSlow.value, time.slow > 0 && time.now < 0.5 && time.slow < 1e6 ? 1 : 0, 8, 1 / 60); finish.uniforms.uT.value = G.real;
  // below high quality the reflection and the shadows take turns, one per frame
  const turn = quality < 2 && !G.manual ? ++frames % 2 : -1; if (turn !== 1) G.world.renderReflection(camera); renderer.shadowMap.autoUpdate = turn !== 0; composer.render(); }
let frames = 0;
let last = 0; function frame(now) { requestAnimationFrame(frame); const ms = now - last; last = now; if (G.manual) return; autoQuality(ms); step(clamp(ms / 1000, 0.001, 0.05)); G.audio.update(G.paused ? 0.2 : time.now); draw(); }

async function boot() {
  applyTheme(save.theme); await progress(0.1);
  renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false }); renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.12; renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap; renderer.info.autoReset = false;
  scene = new THREE.Scene(); camera = new THREE.PerspectiveCamera(60, 1, 0.1, 420); camera.layers.enable(1); Object.assign(G, { scene, camera, renderer, audio: new GameAudio() });
  await progress(0.25, 'Raising the rooftop'); G.fx = new FX(scene); G.world = new World(scene, renderer); await progress(0.5, 'Sewing the cape'); G.player = new Player(scene); G.player.onEcho = freeLance; const parryWin = G.player.parryWin.bind(G.player); G.player.parryWin = (f) => { if (runData) runData.parries++; parryWin(f); };
  G.lure = (from) => { const d = G.decoys; if (!d?.length) return null; return d.reduce((a, c) => (c.pos.distanceToSquared(from) < a.pos.distanceToSquared(from) ? c : a)).pos; };
  G.input = new Input(canvas, act); G.ui = new UI(act); composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: G.input.touch ? 2 : 4 })); composer.addPass(new RenderPass(scene, camera)); bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.46, 0.5, 0.9); bloom.materialHighPassFilter.fragmentShader = bloom.materialHighPassFilter.fragmentShader.replace('gl_FragColor = mix(', 'texel.rgb *= 2.6 / max(2.6, max(texel.r, max(texel.g, texel.b)));\n gl_FragColor = mix('); composer.addPass(bloom); finish = new ShaderPass(FINISH); finish.material.toneMapped = false; composer.addPass(finish); G.setQuality();
  await progress(0.65, 'Lighting the city'); const cool = G.fx.warmup(); const warm = LADDER.map((B) => { const b = new B(); b.pos.y = -60; return b; }); step(0.016); try { await Promise.race([renderer.compileAsync(scene, camera), new Promise((r) => setTimeout(r, 6000))]); } catch { /* shaders will compile on first use instead */ } await progress(0.9, 'Calling the rain'); draw(); cool(); warm.forEach((b) => b.remove()); addEventListener('resize', resize); document.addEventListener('visibilitychange', () => { G.audio.mute(document.hidden); if (document.hidden && G.mode === 'fight' && !G.ui.open && !G.cine) act('pause'); });
  toMenu(); cam.pos.set(3, 2.4, 12); cam.look.set(0, 1.4, 4); await progress(1); setTimeout(() => $('#load').classList.add('off'), 150); G.ready = true; requestAnimationFrame((t) => { last = t; requestAnimationFrame(frame); });
  canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); $('#load').classList.remove('off'); $('#load p').textContent = 'The graphics stopped. Reload the page to continue.'; });
}
Object.assign(G, { step, draw, style, shots, save, SPELLS, SPELL, startRun, toMenu, startDojo, nextBoss, cds: () => cds, info: () => renderer.info });
Object.defineProperty(G, 'stage', { get: () => stage, set: (v) => { stage = v; } });
window.AW = G; // handy in the browser console, and used by the tests
boot().catch((e) => { console.error(e); $('#load p').textContent = 'This browser could not start 3D graphics. Try an up-to-date Chrome, Safari or Firefox.'; });
