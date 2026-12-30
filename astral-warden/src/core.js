// Shared game state, maths helpers and the small script runner that drives boss attacks.
import * as THREE from 'three';

export const V3 = THREE.Vector3;
export const TAU = Math.PI * 2;
export const ARENA_R = 21.5; // how far from the centre fighters can walk

/** The one shared game object. main.js fills it in at start-up. */
export const G = {
  scene: null, camera: null, renderer: null,
  world: null, fx: null, player: null, boss: null, audio: null, ui: null, input: null,
  mode: 'menu', // menu | fight | dojo
  paused: false,
  time: 0, // world time, slows down with slow motion
  real: 0, // real time
  effects: [],
};

export const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export const lerp = (a, b, t) => a + (b - a) * t;
export const damp = (a, b, k, dt) => lerp(a, b, 1 - Math.exp(-k * dt));
export const rand = (a = 1, b) => (b === undefined ? Math.random() * a : a + Math.random() * (b - a));
export const pick = (list) => list[(Math.random() * list.length) | 0];
export const shuffle = (list) => {
  const a = list.slice();
  for (let i = a.length - 1; i > 0; i--) { const j = (Math.random() * (i + 1)) | 0; [a[i], a[j]] = [a[j], a[i]]; }
  return a;
};
export const ease = {
  out: (t) => 1 - (1 - t) ** 3,
  in: (t) => t ** 3,
  io: (t) => (t < 0.5 ? 4 * t ** 3 : 1 - ((-2 * t + 2) ** 3) / 2),
  back: (t) => 1 + 2.70158 * (t - 1) ** 3 + 1.70158 * (t - 1) ** 2,
};
export const v3 = (x = 0, y = 0, z = 0) => new V3(x, y, z);
export const angDiff = (a, b) => { let d = (b - a) % TAU; if (d > Math.PI) d -= TAU; if (d < -Math.PI) d += TAU; return d; };
export const flatDist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
export const flatDir = (from, to, out = new V3()) => {
  out.set(to.x - from.x, 0, to.z - from.z);
  return out.lengthSq() < 1e-6 ? out.set(0, 0, 1) : out.normalize();
};
export const yawOf = (d) => Math.atan2(d.x, d.z);
export const fromYaw = (y, out = new V3()) => out.set(Math.sin(y), 0, Math.cos(y));

/** Distance on the ground from point p to the segment a-b. */
export function segDist(p, a, b) {
  const dx = b.x - a.x, dz = b.z - a.z;
  const t = clamp(((p.x - a.x) * dx + (p.z - a.z) * dz) / (dx * dx + dz * dz || 1));
  return Math.hypot(p.x - a.x - dx * t, p.z - a.z - dz * t);
}

/** Keep a point inside the round fighting area. */
export function keepInside(p, r = ARENA_R) {
  const d = Math.hypot(p.x, p.z);
  if (d > r) { p.x *= r / d; p.z *= r / d; return true; }
  return false;
}

/**
 * Adds a running effect. `update(dt, t)` is called every frame with world time;
 * return false to end it early. `end()` always runs once at the end.
 */
export const ctx = { own: false }; // true while the player's own actions run, so their effects keep the player's speed in slow motion
export function run(effect) {
  effect.t = 0;
  effect.own ??= ctx.own;
  effect.life ??= Infinity;
  G.effects.push(effect);
  return effect;
}

export function updateEffects(worldDt, playerDt = worldDt) {
  const list = G.effects;
  for (let i = 0; i < list.length; i++) {
    const e = list[i];
    if (e.dead) continue;
    const dt = e.own ? playerDt : worldDt; ctx.own = e.own;
    e.t += dt;
    if (e.update && e.update(dt, e.t) === false) e.dead = true;
    if (e.t >= e.life) e.dead = true;
  }
  for (let i = list.length - 1; i >= 0; i--) {
    if (list[i].dead) { const e = list[i]; list.splice(i, 1); ctx.own = e.own; e.end?.(); }
  }
  ctx.own = false;
}

export function clearEffects() {
  for (const e of G.effects.splice(0)) e.end?.(true);
}

/** Calls fn after `t` seconds of world time. */
export const after = (t, fn) => run({ life: t, end: (cut) => { if (!cut) fn(); } });

/**
 * Runs a generator as a timeline. `yield 0.4` waits 0.4 s, `yield fn` keeps
 * calling fn(dt) every frame until it returns true.
 */
export class Script {
  constructor(gen) { this.gen = gen; this.wait = 0; this.fn = null; this.done = false; }
  step(dt) {
    if (this.done) return;
    if (this.fn) {
      if (!this.fn(dt)) return;
      this.fn = null;
    } else if (this.wait > 0) {
      this.wait -= dt;
      if (this.wait > 0) return;
    }
    for (let guard = 0; guard < 50; guard++) {
      const r = this.gen.next();
      if (r.done) { this.done = true; return; }
      if (typeof r.value === 'function') { this.fn = r.value; return; }
      if (r.value > 0) { this.wait += r.value; if (this.wait > 0) return; }
    }
  }
}

/** For scripts: call fn(progress 0..1, dt) for `dur` seconds. */
export function tween(dur, fn) {
  let t = 0;
  return (dt) => { t += dt; fn(clamp(t / dur), dt); return t >= dur; };
}

/** Removes a mesh and frees what only it owned. */
export function drop(obj, freeGeometry = false) {
  if (!obj) return;
  obj.parent?.remove(obj);
  obj.traverse?.((o) => {
    if (o.material && !o.material.shared) (Array.isArray(o.material) ? o.material : [o.material]).forEach((m) => m.dispose());
    if (freeGeometry && o.geometry && !o.geometry.shared) o.geometry.dispose();
  });
}
