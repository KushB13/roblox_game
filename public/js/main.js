// Client: renderer, camera, HUD, goal replays and the glue between sessions and menus.
import * as T from '../vendor/three.module.js';
import { A, T as TU, wrap } from '../shared/sim.js';
import { GameRoom } from '../shared/gameroom.js';
import { CHATS, cleanLoadout, levelOf } from '../shared/catalog.js';
import { buildArena, buildBall, BLUE, ORANGE } from './arena.js';
import { buildCar, teamColor } from './cars.js';
import { FX, Ribbon } from './fx.js';
import * as audio from './audio.js';
import * as input from './input.js';
import { LocalSession, RemoteSession, makeNet } from './net.js';
import { makeUI } from './ui.js';

const $ = (q) => document.querySelector(q);
const COL = [BLUE, ORANGE];
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

// Saved profile
const KEY = 'volt-derby-1';
export const save = { name: 'Player', load: {}, xp: 0, stats: { played: 0, won: 0, goals: 0, assists: 0, saves: 0 }, skill: 'pro', sfx: .7, music: .35, shake: !calm };
try { const d = JSON.parse(localStorage.getItem(KEY)); if (d) Object.assign(save, d, { stats: { ...save.stats, ...d.stats } }); } catch { /* private mode: play without saving */ }
save.load = cleanLoadout(save.load);
const store = () => { try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* same */ } audio.vol.sfx = save.sfx; audio.vol.music = save.music; audio.setVol(); };
store();

// Scene
const gl = new T.WebGLRenderer({ canvas: $('#gl'), antialias: true, powerPreference: 'high-performance' });
gl.shadowMap.enabled = true; gl.shadowMap.type = T.PCFShadowMap; gl.toneMapping = T.ACESFilmicToneMapping; gl.toneMappingExposure = 1.12;
const scene = new T.Scene(); scene.fog = new T.Fog('#3f8188', 190, 460);
const cam = new T.PerspectiveCamera(30, 1, 1, 900), fx = new FX(scene);
let arena, ball, mark, showcase;
function size() { const w = innerWidth, h = innerHeight; gl.setPixelRatio(Math.min(devicePixelRatio, 2)); gl.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); fx.resize(h * gl.getPixelRatio(), cam.fov); }
addEventListener('resize', size);

// Match state
let goalAt = 0, ses = null, net = null, cars = [], prev = null, cur = null, acc = 0, paused = false, buf = [], rep = null, lastPhase = '', lastCount = 0, seatKey = '', callT = 0, shown = 0, time = 0;
const view = { x: 0, y: 26, w: 150 };

function clearCars() { for (const c of cars) { scene.remove(c.o); c.o.userData.dispose(); c.rib.dispose(); c.tag.remove(); } cars = []; seatKey = ''; }
function syncCars() {
  const seats = ses.meta?.seats || [], key = JSON.stringify(seats.map((s) => [s.name, s.load, s.id, s.team]));
  if (key === seatKey) return;
  clearCars(); seatKey = key;
  cars = seats.map((s, i) => {
    const o = buildCar(s.load, s.team); scene.add(o);
    const tag = document.createElement('span'); tag.textContent = i === ses.me ? 'You' : s.name; tag.style.setProperty('--c', s.team ? '#d95f0c' : '#1f63e0'); if (i === ses.me) tag.className = 'me';
    $('#tags').append(tag);
    return { o, tag, rib: new Ribbon(scene, teamColor(cleanLoadout(s.load), s.team)), seat: s, yaw: null, roll: 0, over: false, speed: 0 };
  });
}
function show(name) { showcase && (scene.remove(showcase), showcase.userData.dispose(), showcase = null); if (name) { showcase = buildCar(save.load, name === 'orange' ? 1 : 0); showcase.position.set(0, 1.6, 0); scene.add(showcase); } }

function begin(s) {
  ses = s; paused = false; prev = cur = rep = null; buf = []; lastPhase = ''; shown = 0; acc = 0; fx.clear(); show(null); input.state.active = true;
  $('#hud').hidden = false; $('.feed').replaceChildren(); hideCall(); ui.close();
}
function quit(msg) {
  net?.leave(); net = null; ses = null; input.state.active = false; clearCars(); fx.clear(); ball.visible = mark.visible = false; $('#hud').hidden = true; hideCall(); audio.drive(false, 0);
  show('blue'); ui.home(); if (msg) ui.toast(msg);
}
function solo(mode, kind = 'solo') {
  const r = new GameRoom({ mode, kind, skill: save.skill }); r.join('me', hello()); r.start(); begin(new LocalSession(r, 'me'));
}
const hello = () => ({ name: save.name, load: save.load });
async function online(how, arg) {
  net?.leave(); ses = null;
  let host = null, remote = null;
  const refresh = () => { if (ses?.view.state === 'lobby' && net) { $('#hud').hidden = true; input.state.active = false; ui.lobby(ses, how === 'quick'); } };
  const on = {
    hosting: (g, id) => { host = new LocalSession(g, id); ses = host; refresh(); },
    meta: (m) => { if (host) { refresh(); return; } if (!remote) { remote = new RemoteSession(net); ses = remote; } remote.id = net.id; remote.onMeta(m); refresh(); },
    snap: (s) => { if (remote) { const w = remote.view.wait; remote.onSnap(s); if (w !== remote.view.wait) refresh(); } },
    error: (m) => { net?.leave(); net = null; ui.online(m); },
    closed: (m) => quit(m),
  };
  const mine = net = makeNet(on);
  ui.busy('Connecting');
  try { await net.connect(); if (net !== mine) return mine.leave(); await net[how](arg, hello()); } catch (e) { if (net === mine) { net.leave(); net = null; ses = null; ui.online(e?.message || 'Could not connect. Try again.'); } }
}

// Callouts, feed, results
function call(big, small = '', col = '#fff', t = 1.6) { const e = $('.call'); e.classList.remove('on'); void e.offsetWidth; e.children[0].textContent = big; e.children[1].textContent = small; e.style.setProperty('--c', col); e.classList.add('on'); callT = t; }
function hideCall() { $('.call').classList.remove('on'); }
function feed(text, k) { const p = document.createElement('p'); p.textContent = text; p.dataset.k = k; $('.feed').append(p); if ($('.feed').children.length > 5) $('.feed').firstChild.remove(); setTimeout(() => p.remove(), 5200); }
function onEvent(e) {
  if (e.t === 'chat') feed(`${e.n}: ${CHATS[e.c]}`, e.k);
  if (e.t === 'wreck') feed(`${e.a} wrecked ${e.b}`, e.k);
  if (e.t === 'save') { feed(`${e.n} made a save`, e.k); audio.play('save'); }
  if (e.t === 'ot') call('Overtime', 'Next goal wins', '#ffd84a', 2.4);
  if (e.t === 'goal') {
    call('Goal!', `${e.n ? e.n + ' scored' : 'Own goal'}${e.a ? `, assisted by ${e.a}` : ''}. ${e.v} km/h`, COL[e.k], 2.4);
    audio.play('goal'); arena.cheer(1); goalFx(e); const f = buf[buf.length - 1]; if (f) f.goal = e; navigator.vibrate?.(80);
  }
  if (e.t === 'end') results();
}
const goalFx = (e) => { goalAt = Math.sign(e.x) * 62; const l = ses?.meta?.seats[e.c]?.load; fx.goal(l?.burst || 'firework', Math.sign(e.x) * (A.W - 1), Math.max(10, e.y), COL[e.k]); };
function results() {
  const s = ses, m = s.meta, v = s.view, me = m.seats[s.me], won = me && v.score[me.team] > v.score[1 - me.team];
  audio.play(won ? 'win' : 'lose'); arena.cheer(won ? 1 : .4);
  const top = Math.max(...m.seats.map((q) => q.st.p)), mvp = m.seats.find((q) => q.st.p === top && (q.team === 0) === (v.score[0] > v.score[1])) || m.seats.find((q) => q.st.p === top);
  let gain = 0, up = 0;
  if (me) {
    const lv = levelOf(save.xp); gain = 40 + me.st.p + (won ? 80 : 0) + (mvp === me ? 40 : 0); save.xp += gain; up = levelOf(save.xp) > lv ? levelOf(save.xp) : 0;
    save.stats.played++; if (won) save.stats.won++; save.stats.goals += me.st.g; save.stats.assists += me.st.a; save.stats.saves += me.st.v; store();
  }
  ui.results({ won, meta: m, score: v.score, me: s.me, mvp, gain, up, solo: m.kind === 'solo' });
}

// Sim effects → particles and sound
const last = {};
const snd = (n, p, gap = .05) => { if ((last[n] || -1) + gap > time) return; last[n] = time; audio.play(n, p); };
function effect(e) {
  const c = cars[e.c], col = c ? COL[c.seat.team] : '#fff', mine = e.c === ses.me;
  switch (e.t) {
    case 'hit': fx.hit(e.x, e.y, e.p, e.sweet, col); snd('hit', e.p); if (e.sweet) { snd('sweet'); if (mine) feed('Power hit', c.seat.team); } if (e.p > 90) arena.cheer(.25); break;
    case 'jump': fx.dust(e.x, e.y - 1, 7, 9); if (mine) snd('jump'); break;
    case 'double': fx.ring(e.x, e.y - 1, '#dffcff', 5, .28); if (mine) snd('double'); break;
    case 'flip': fx.ring(e.x, e.y, col, 5, .28); if (mine) snd('flip'); break;
    case 'land': fx.dust(e.x, e.y - 1, 5, 8); if (mine) snd('land'); break;
    case 'bounce': snd('bounce', e.p); if (e.p > 45) fx.dust(e.x, e.y, 6, 12); break;
    case 'bump': snd('bump'); fx.hit(e.x, e.y, 25, 0, '#fff'); break;
    case 'scrape': fx.burst(e.x, e.y, 5, { speed: 18, life: .3, size: .8, col: '#ffd84a' }); break;
    case 'wreck': fx.wreck(e.x, e.y, COL[c?.seat.team ?? 0]); snd('wreck'); break;
    case 'spawn': fx.ring(e.x, e.y + 1, col, 9, .5); break;
    case 'reset': fx.ring(e.x, e.y, '#ffd84a', 7, .4); if (mine) { feed('Flip reset', c.seat.team); snd('sweet'); } break;
  }
}

function capture() {
  const s = ses.sim, e = ses.err, f = (o, i) => [o.x + (e ? e[i][0] : 0), o.y + (e ? e[i][1] : 0), o.a];
  return { c: s.cars.map((c, i) => [...f(c, i), c.f, c.g, c.bo, c.dead, c.vx, c.vy, c.nx, c.ny]), b: [...f(s.ball, s.cars.length), s.ball.out, s.ball.vx, s.ball.vy] };
}
function tick() {
  const act = ses.view.state === 'match' && input.state.active, i = act ? input.read() : { x: 0, y: 0, j: 0, b: 0, r: 0 };
  ses.tick(i);
  const { ev, fx: ef } = ses.drain(), v = ses.view;
  if (v.state !== 'match' || !ses.sim) { ev.forEach((e) => e.t === 'chat' && ui.toast(`${e.n}: ${CHATS[e.c]}`)); return; }
  if (v.phase === 'replay' && i.j && !tick.j) ses.act('skip'); tick.j = i.j;
  syncCars();
  if (v.phase !== 'replay') {
    prev = cur; cur = capture();
    if (v.phase === 'play' || v.phase === 'goal') { buf.push({ ...cur, fx: ef }); if (buf.length > 460) buf.shift(); }
  }
  if (v.phase !== 'replay') ef.forEach(effect);
  ev.forEach(onEvent);
}
function phaseChange(v) {
  if (v.phase === lastPhase) return;
  if (v.phase === 'count') { buf = []; prev = null; lastCount = 9; fx.clear(); }
  if (v.phase === 'play' && lastPhase === 'count') { call('Go!', '', '#ffd84a', .7); audio.play('go'); }
  if (v.phase === 'replay') { const g = buf.findIndex((f) => f.goal), end = Math.min(buf.length - 1, (g < 0 ? buf.length : g) + 45); rep = { i: Math.max(0, end - 285), end, last: -1 }; fx.clear(); } else rep = null;
  lastPhase = v.phase;
}

const lerp = (a, b, k) => a + (b - a) * k, mix = (p, q, k) => Math.hypot(q[0] - p[0], q[1] - p[1]) > 9 ? q : [lerp(p[0], q[0], k), lerp(p[1], q[1], k), p[2] + wrap(q[2] - p[2]) * k, ...q.slice(3)];
const V = new T.Vector3(), O = new T.Object3D();
function drawCar(c, p, dt, i, still) {
  const [x, y, a, f, g, bo, dead, vx, vy] = p, o = c.o, u = o.userData, alive = dead <= 0;
  o.visible = alive;
  // The model faces +x with its roof up. Facing left is a half turn about the car's own up axis.
  c.yaw ??= f > 0 ? 0 : Math.PI; c.roll ??= 0;
  if (f !== c.f) { if (c.f !== undefined) { if (g) c.turn = 1; else c.turn = -1; c.anim = 1; } c.f = f; }
  c.anim = Math.max(0, (c.anim || 0) - dt * (c.turn < 0 ? 4.5 : 6));
  const k = c.anim * c.anim * (3 - 2 * c.anim) * Math.PI;
  o.position.set(x, y, 0); o.rotation.set(0, 0, 0);
  o.rotateZ(a); if (f < 0) o.rotateX(Math.PI);
  if (k) c.turn < 0 ? o.rotateX(k) : o.rotateY(k * f);
  o.rotateX(-.05);
  const sp = Math.cos(a) * vx + Math.sin(a) * vy; c.speed = Math.hypot(vx, vy);
  for (const w of u.wheels) w.rotateZ((w.position.z < 0 ? 1 : -1) * sp * dt / w.userData.r * (g ? 1 : .4));
  if (u.top.userData.spin) u.top.userData.spin.rotation.y += dt * (4 + c.speed * .4);
  const ux = -Math.sin(a) * f, uy = Math.cos(a) * f, jx = x + Math.cos(a) * (u.tail - .6) - ux * .25, jy = y + Math.sin(a) * (u.tail - .6) - uy * .25;
  const over = c.speed > TU.over;
  c.rib.update(jx, jy, alive && (bo || over), dt);
  if (alive && bo && !still) { c.fxT = (c.fxT || 0) + dt; while (c.fxT > 1 / 75) { c.fxT -= 1 / 75; fx.boost(u.load.boost, jx, jy, Math.cos(a), Math.sin(a), vx, vy, c.seat.team, time); } }
  if (alive && over && !c.over) fx.ring(x, y, '#fff', 7, .3); c.over = over;
  V.set(x, y + 4.6, 0).project(cam);
  c.tag.style.transform = `translate(${((V.x + 1) / 2 * innerWidth).toFixed(1)}px,${((1 - V.y) / 2 * innerHeight).toFixed(1)}px) translate(-50%,-100%)`; c.tag.style.opacity = alive ? 1 : 0;
  if (i === ses.me && !rep) audio.drive(true, c.speed, bo && alive, !g);
}
function drawBall(b, dt) {
  const [x, y, a, out] = b; ball.visible = mark.visible = !out;
  ball.position.set(x, y, 0); ball.userData.spin.rotation.z = a; ball.userData.halo.lookAt(cam.position);
  const ax = Math.abs(x), fy = ax > A.W ? A.LIP : ax > A.RAMPX ? A.RAMP - Math.sqrt(Math.max(0, A.RAMP ** 2 - (ax - A.RAMPX) ** 2)) : 0;
  mark.position.set(x, fy + .16, 0); const h = Math.min(1, (y - 4) / 34); mark.scale.setScalar(1 - h * .4); mark.material.opacity = .25 + h * .6;
}
function follow(f, dt) {
  const b = f.b, own = f.c[ses.me] || f.c[0], me = b[3] ? [goalAt, 18] : own, bx = b[3] ? goalAt : b[0], by = b[3] ? 18 : b[1];
  const asp = cam.aspect, need = Math.max(Math.abs(bx - me[0]) + 56, (Math.abs(by - me[1]) + 30) * asp, 52 * Math.min(asp, 1.9));
  const w = Math.min(need, 176), h = w / asp, lim = Math.max(0, 93 - w / 2);
  const k = rep ? 1 - Math.exp(-5 * dt) : 1 - Math.exp(-4.2 * dt);
  view.w += (w - view.w) * k; view.x += (Math.max(-lim, Math.min(lim, bx * .55 + me[0] * .45)) - view.x) * k;
  view.y += (Math.max(h / 2 - 9, Math.min(Math.max(h / 2 - 9, 62 - h / 2), (by + me[1]) / 2)) - view.y) * k;
  const d = view.w / asp / 2 / Math.tan(cam.fov * Math.PI / 360), s = save.shake ? fx.shake : 0;
  cam.position.set(view.x + (Math.random() - .5) * s, view.y + d * .13 + (Math.random() - .5) * s, d); cam.lookAt(view.x, view.y, 0);
}
function hud(v) {
  const c = ses.sim.cars[ses.me], b = $('.board'), free = ses.meta?.kind === 'free';
  b.children[0].textContent = v.score[0]; b.children[2].textContent = v.score[1];
  const t = Math.max(0, v.clock), low = !v.ot && t < 10; b.children[1].textContent = free ? 'Free' : v.ot ? `+${Math.floor(t / 60)}:${String(Math.floor(t % 60)).padStart(2, '0')}` : low ? t.toFixed(1) : `${Math.floor(Math.ceil(t) / 60)}:${String(Math.ceil(t) % 60).padStart(2, '0')}`;
  b.classList.toggle('low', low); b.children[3].textContent = rep ? 'Replay. Jump to skip' : v.ot ? 'Overtime' : free ? 'R brings the ball to you' : t === 0 && v.phase === 'play' ? 'Until the ball lands' : '';
  $('.gauge').hidden = !c || !!rep;
  if (c) { $('.g1').style.strokeDasharray = `${c.b.toFixed(1)} 200`; $('.g1').style.opacity = c.b < 1 ? 0 : 1; $('.gauge b').textContent = Math.round(c.b); const ok = c.g || (c.dj && (!c.jd || c.at < TU.dodgeWindow)); $('.jump').classList.toggle('no', !ok); }
  $('.net').textContent = ses.rtt ? `${Math.round(ses.rtt)} ms` : net ? 'Hosting' : '';
}

let old = performance.now();
function advance(now) {
  const dt = Math.min(.1, (now - old) / 1000); old = now;
  if (ses && !paused) { acc += dt; while (acc >= 1 / 60) { acc -= 1 / 60; tick(); if (!ses) break; } }
  return paused ? 0 : dt;
}
function frame(now) {
  requestAnimationFrame(frame);
  const dt = advance(now); time += dt; audio.music(); arena.update(time, dt);
  if (callT > 0 && (callT -= dt) <= 0) hideCall();
  const v = ses?.view;
  if (ses && v.state === 'match' && cur) {
    if (shown !== v.match) { if (net) begin(ses); shown = v.match; if (!cur) return; }
    phaseChange(v);
    let f;
    if (rep && buf.length) {
      rep.i = Math.min(rep.end, rep.i + dt * 60 * .97);
      const n = Math.floor(rep.i); for (let k = Math.max(rep.last + 1, n - 4); k <= n; k++) { buf[k]?.fx.forEach(effect); if (buf[k]?.goal) { goalFx(buf[k].goal); audio.play('goal'); } } rep.last = n;
      const p = buf[n], q = buf[Math.min(n + 1, buf.length - 1)], k = rep.i - n; f = { c: p.c.map((c, i) => mix(c, q.c[i], k)), b: mix(p.b, q.b, k) };
    } else { const k = Math.min(1, acc * 60); f = prev ? { c: cur.c.map((c, i) => mix(prev.c[i], c, k)), b: mix(prev.b, cur.b, k) } : cur; }
    follow(f, dt); cam.updateMatrixWorld();
    f.c.forEach((p, i) => cars[i] && drawCar(cars[i], p, dt, i, rep && rep.i >= rep.end)); drawBall(f.b, dt);
    if (v.phase === 'count') { const n = Math.ceil(v.timer); if (n < lastCount && n <= 3 && n > 0) { lastCount = n; call(String(n), '', '#fff', .9); audio.play('beep'); } }
    hud(v);
  } else if (!ses || v.state === 'lobby') {
    if (ses && !showcase) { clearCars(); ball.visible = mark.visible = false; show('blue'); }
    const g = ui.garage, side = innerWidth > 820 ? (g ? -3.4 : 3.6) : 0, up = innerWidth > 820 ? 0 : g ? -3 : 0;
    const t = 26 / Math.min(1.5, Math.max(.75, cam.aspect)) * 1.25; view.x = 0; view.w = 150;
    cam.position.set(-side, 6 + up * .3, t); cam.lookAt(-side, 2.2 + up, 0);
    if (showcase) { showcase.rotation.y = calm ? .5 : time * .5 + .5; if (g?.tab === 'boost') { const a = showcase.rotation.y; for (let i = 0; i < 2; i++) fx.boost(save.load.boost, Math.cos(a) * -4.6, 1.3, Math.cos(a), 0, 0, 0, g.team, time); } }
  }
  fx.update(dt); if (!save.shake) fx.shake = 0;
  gl.render(scene, cam);
}

// Browsers slow hidden tabs down. A worker clock keeps a hosted match running for the other players.
try {
  const w = new Worker(URL.createObjectURL(new Blob(['setInterval(()=>postMessage(0),16)'], { type: 'text/javascript' })));
  w.onmessage = () => { if (document.hidden && net && ses) { advance(performance.now()); net.pump?.(); } };
} catch { /* hosting then needs the tab in front */ }

const ui = makeUI({
  save, store, solo, online, quit, show, act: (a, v) => ses?.act(a, v),
  rematch: () => { ui.close(); ses.act('rematch'); begin(ses); }, resume: () => pause(false),
  previewBurst: () => fx.goal(save.load.burst, -4, 8, COL[ui.garage?.team || 0]), hasSession: () => !!ses,
});
function pause(on) { if (!ses || ses.view.state !== 'match') return; paused = on && !net; input.state.active = !on; if (on) { ui.pause(!!net, ses.meta.kind === 'free'); audio.drive(false, 0); } else ui.close(); }
input.state.press = (k) => {
  audio.wake();
  if (k === 'Escape' || k === 'KeyP') { if (ses && ses.view.state === 'match' && ses.view.phase !== 'over') pause(input.state.active); return; }
  if (!ses || ses.view.state !== 'match') return;
  if (k === 'KeyR') ses.act('reset');
  if (/^Digit[1-8]$/.test(k)) ses.act('chat', +k[5] - 1);
  if (k === 'Tab' && ses.view.phase !== 'over' && input.state.active) ui.scores(ses.meta, ses.view.score, ses.me);
  if (k === '-Tab') ui.hideScores();
};
addEventListener('pointerdown', () => audio.wake());
addEventListener('pointerdown', (e) => { if (e.pointerType === 'touch') document.body.classList.add('touchy'); });
if (matchMedia('(pointer: coarse)').matches) document.body.classList.add('touchy');
$('.menu').onclick = (e) => { e.currentTarget.blur(); pause(true); };
input.bindTouch($('.touch'));

async function boot() {
  try { await Promise.race([Promise.all([document.fonts.load('900 40px "Big Shoulders"'), document.fonts.load('600 16px "Barlow Semi Condensed"')]), new Promise((r) => setTimeout(r, 2500))]); } catch { /* fallback fonts */ }
  arena = buildArena(scene); ball = buildBall(); scene.add(ball);
  mark = new T.Mesh(new T.RingGeometry(2.5, 3.1, 40), new T.MeshBasicMaterial({ color: '#ffd84a', transparent: true, depthWrite: false })); mark.rotation.x = -Math.PI / 2; scene.add(mark);
  ball.visible = mark.visible = false; size(); show('blue'); ui.home(); requestAnimationFrame(frame);
}
boot();
globalThis.__vd = { get ses() { return ses; }, get cars() { return cars; }, get buf() { return buf; }, get rep() { return rep; }, save, fx, gl, input };
