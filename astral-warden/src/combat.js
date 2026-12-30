// Shared combat rules: style rank, enemy projectiles, danger zones, shockwaves and slow fields.
import * as THREE from 'three';
import { G, V3, TAU, clamp, rand, flatDist, flatDir, segDist, fromYaw, yawOf, run, drop, ARENA_R } from './core.js';
import { energyMat, zoneMat, planeGeo } from './fx.js';
import { pal } from './theme.js';
import { octa, plate } from './rig.js';

export const RANKS = [['D', 0], ['C', 15], ['B', 35], ['A', 58], ['S', 82], ['SSS', 116]];
const MAX = 140;

/** The style meter. Varied attacks fill it, repeats barely move it, getting hurt drains it. */
export const style = {
  v: 0, best: 0, recent: [], idle: 0, sum: 0, time: 0,
  reset() { this.v = 0; this.best = 0; this.recent = []; this.idle = this.sum = this.time = 0; },
  /** The fight's final mark: halfway between the best rank reached and the average rank held. */
  get grade() { return (this.best + (this.time ? this.sum / this.time : 0)) / 2; },
  get rank() { let i = 0; while (i < RANKS.length - 1 && this.v >= RANKS[i + 1][1]) i++; return i; },
  get name() { return RANKS[this.rank][0]; },
  get bestName() { return RANKS[this.best][0]; },
  /** 0..1 progress inside the current rank. */
  get fill() { const i = this.rank, a = RANKS[i][1], b = RANKS[i + 1]?.[1] ?? MAX; return clamp((this.v - a) / (b - a)); },
  hit(kind, amount, tick = false) {
    let k = 1.25; if (!tick) { if (this.recent[0] === kind) k = kind === 'melee' ? 0.7 : 0.3; else if (this.recent.includes(kind)) k = 0.75; this.recent.unshift(kind); this.recent.length = Math.min(4, this.recent.length); }
    const was = this.rank; this.v = Math.min(MAX, this.v + amount * k * (1 - this.rank * 0.12) * (G.player.relics.showman ? 2 : 1)); this.idle = 0; this.best = Math.max(this.best, this.rank); if (this.rank > was) { G.ui.rankUp(this.name); G.audio.play('rank', null, this.rank); }
  },
  hurt(d) { this.v = Math.max(0, this.v - 14 - d * 0.9); this.recent = []; },
  update(dt) { this.idle += dt; if (G.boss?.active && !G.boss.dead) { this.sum += this.rank * dt; this.time += dt; } this.v = Math.max(0, this.v - dt * (this.idle > 2 ? 4 + this.rank * 1.6 : 0.6 * this.rank)); },
};

export function showDamage(pos, value, kind = 'hit') { G.ui?.damage(pos, value, kind); }

// ---------- slow fields (Chrono Bubble) ----------
export const fields = [];
export const fieldScale = (p) => { let k = 1; for (const f of fields) if (p.distanceTo(f.pos) < f.r) k = Math.min(k, f.k); return k; };

// ---------- projectiles fired by bosses ----------
export const shots = [];
const GEO = { orb: new THREE.IcosahedronGeometry(1, 2), spear: octa(1).scale(0.22, 0.22, 2.4), shard: octa(1).scale(0.45, 0.16, 1.3), blade: plate([[0, 1.2], [0.4, 0.1], [0.12, -0.9], [-0.12, -0.9], [-0.4, 0.1]], 0.06, 0.02).rotateX(Math.PI / 2) };
for (const g of Object.values(GEO)) g.shared = true;

/** Fires a projectile. It hurts the player until deflected; then it hurts the boss. */
export function shoot({ pos, vel, r = 0.32, dmg = 10, color = pal.red, look = 'orb', homing = 0, life = 5, delay = 0, trail = 1, grav = 0 }) {
  if (shots.length > 60) return null;
  const m = new THREE.Mesh(GEO[look], energyMat(color, { core: 0.9, edge: 1.4, boost: 1.9 })); m.scale.setScalar(look === 'orb' ? r : r * 1.6); m.position.copy(pos); m.renderOrder = 5; G.scene.add(m);
  const s = { m, pos: m.position, vel: vel.clone(), r, dmg, color, look, homing, life, delay, trail, grav, t: 0, hostile: true, tk: 0 }; if (vel.lengthSq() > 0.001) m.lookAt(_a.copy(pos).add(vel)); shots.push(s); return s;
}
export function deflect(s, boost = 1.6) {
  if (!s.hostile) return; s.hostile = false; s.delay = 0; const v = Math.max(26, s.vel.length() * 1.5); G.player.aim(s.pos, _a); s.vel.copy(_a).multiplyScalar(v); s.homing = 5; s.dmg *= boost; s.life = 3; s.t = 0; s.m.material.uniforms.uC.value.copy(pal.main).multiplyScalar(2.2); s.color = pal.main;
  G.fx.flash(s.pos, pal.main, 1.6, 0.18, { star: 0.8 }); G.fx.burst(s.pos, pal.main, 12, 7); G.audio.play('deflect', s.pos); style.hit('deflect', 2.5, true);
}
function endShot(s, burst = true) { s.dead = true; if (burst) { G.fx.burst(s.pos, s.color, 14, 6); G.fx.flash(s.pos, s.color, 1.2, 0.16); } drop(s.m); }
export function clearShots() { for (const s of shots.splice(0)) drop(s.m); fields.length = 0; }

export function updateShots(dt) {
  const p = G.player, pc = _c.copy(p.center);
  for (const s of shots) {
    if (s.dead) continue; const k = s.hostile ? fieldScale(s.pos) : 1, d = dt * k; s.t += d;
    if (s.delay > 0) { s.delay -= d; if (s.aimAt) s.m.lookAt(s.aimAt()); if (s.delay <= 0) s.onLaunch?.(s); continue; }
    if (s.homing) { const to = s.hostile ? _b.copy(G.lure?.(s.pos) ?? pc) : p.target(_b); if (s.hostile || (G.boss && !G.boss.dead)) { const v = s.vel.length(); to.sub(s.pos).normalize(); s.vel.normalize().lerp(to, clamp(s.homing * d)).normalize().multiplyScalar(v); } }
    s.vel.y -= s.grav * d; s.pos.addScaledVector(s.vel, d); if (s.vel.lengthSq() > 0.01) s.m.lookAt(_a.copy(s.pos).add(s.vel)); if (s.look !== 'orb') s.m.rotateZ(s.t * 9);
    s.tk += d; if (s.trail && s.tk > 0.028) { s.tk = 0; G.fx.spark(s.pos, rand(-0.6, 0.6), rand(-0.6, 0.6), rand(-0.6, 0.6), s.color, 0.07 * s.trail, 0.35, { grav: 0 }); }
    if (s.hostile) {
      const near = s.pos.distanceTo(pc), reach = s.r + (p.iframes > 0 && p.dashAge < 0.3 ? 1.0 : 0.5);
      if (near < reach || Math.hypot(s.pos.x - pc.x, s.pos.z - pc.z) < reach * 0.8 && Math.abs(s.pos.y - pc.y) < 0.95) {
        const res = p.hit(s.dmg, { from: s.pos, shot: true }); if (res === 'reflect') deflect(s, 2); else if (res !== 'dodge' && res !== 'miss') endShot(s);
      }
      for (const d2 of G.decoys ?? []) if (!s.dead && d2.pos.distanceTo(s.pos) < 1.2 + s.r) { d2.pop(); endShot(s); }
    } else { const b = G.boss; if (b && !b.dead && s.pos.distanceTo(b.center) < b.radius + s.r + 0.5) { b.hurt(s.dmg * 2.4, { kind: 'deflect', pos: s.pos.clone() }); endShot(s); } }
    if (s.dead) continue; const o = G.world.hitAt(s.pos, s.r * 0.6); if (o) { G.world.hurtProp(o, 16); endShot(s); continue; }
    if (s.pos.y < 0.08 || s.t > s.life || Math.hypot(s.pos.x, s.pos.z) > ARENA_R + 6) endShot(s, s.pos.y < 0.3);
  }
  for (let i = shots.length - 1; i >= 0; i--) if (shots[i].dead) shots.splice(i, 1);
}

// ---------- danger zones: a floor marker that fills up, then fires ----------
/** shape: 'circle' {r}, 'lane' {len, w, yaw}, 'cone' {r, half, yaw}, 'ring' {r, inner}. `fire()` runs when it is full. */
export function zone({ shape = 'circle', pos, r = 3, len = 10, w = 1, yaw = 0, half = 0.6, inner = 0.6, time = 0.9, color = pal.red, fire, hold = 0.14, track }) {
  const kind = { circle: 0, lane: 1, ring: 2, cone: 3 }[shape], m = new THREE.Mesh(planeGeo, zoneMat(color, kind)); m.renderOrder = 3; const u = m.material.uniforms; u.uIn.value = shape === 'cone' ? half : inner; u.uAsp.value = len / 2;
  const put = () => { m.rotation.set(-Math.PI / 2, 0, 0); if (kind === 0 || kind === 2) { m.scale.setScalar(r); m.position.set(pos.x, 0.05, pos.z); } else if (kind === 1) { m.rotation.set(-Math.PI / 2, 0, yaw + Math.PI); m.scale.set(w, len / 2, 1); m.position.set(pos.x + Math.sin(yaw) * len * 0.5, 0.05, pos.z + Math.cos(yaw) * len * 0.5); } else { m.rotation.set(-Math.PI / 2, 0, yaw + Math.PI); m.scale.setScalar(r); m.position.set(pos.x, 0.05, pos.z); } };
  put(); G.scene.add(m); let fired = false;
  const z = run({ life: time + hold, update: (dt, t) => { if (track && t < time * 0.7) { const n = track(); if (n.pos) pos = n.pos; if (n.yaw !== undefined) yaw = n.yaw; put(); } u.uP.value = clamp(t / time); u.uA.value = clamp(t * 8) * (fired ? 2.4 * (1 - (t - time) / hold) : 0.8 + 0.4 * clamp(t / time)); if (!fired && t >= time) { fired = true; fire?.({ pos, yaw }); } }, end: () => drop(m) });
  return z;
}
export const inCircle = (pos, r) => flatDist(G.player.pos, pos) < r + 0.3;
export const inLane = (a, b, w) => segDist(G.player.pos, a, b) < w + 0.3;
export function inCone(pos, yaw, r, half) { const d = flatDist(G.player.pos, pos); if (d > r + 0.3) return false; if (d < 1.2) return true; const a = yawOf(flatDir(pos, G.player.pos, _a)); return Math.abs(Math.atan2(Math.sin(a - yaw), Math.cos(a - yaw))) < half + 0.12; }

/** Ring that rolls outwards along the floor. Dash through it or be in the air. */
export function shockwave(pos, { r1 = 22, speed = 13, dmg = 14, color = pal.red, gold = false, width = 0.9 } = {}) {
  const m = new THREE.Mesh(planeGeo, zoneMat(color, 2, 2)), c = pos.clone(); m.rotation.x = -Math.PI / 2; m.position.set(c.x, 0.07, c.z); m.renderOrder = 4; G.scene.add(m); const wall = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 48, 1, true).translate(0, 0.5, 0), energyMat(color, { core: 0.25, edge: 0.8, boost: 1.6 })); wall.material.side = THREE.DoubleSide; wall.position.set(c.x, 0, c.z); G.scene.add(wall); let r = 0.5, hit = false, tk = 0;
  return run({ life: r1 / speed + 0.2, update: (dt) => {
    r += speed * dt * fieldScale(_a.set(c.x + r, 0, c.z)); const u = m.material.uniforms, f = clamp((r1 - r) / 3); m.scale.setScalar(r + 0.2); u.uIn.value = clamp(1 - width * 1.6 / r, 0, 0.98); u.uP.value = 1; u.uA.value = f * 1.5; wall.scale.set(r, 0.55 * f + 0.05, r); wall.material.uniforms.uA.value = f;
    tk += dt; if (tk > 0.05) { tk = 0; for (let i = 0; i < 4; i++) { const a = rand(TAU); G.fx.spark(_a.set(c.x + Math.sin(a) * r, 0.2, c.z + Math.cos(a) * r), Math.sin(a) * 4, rand(1, 4), Math.cos(a) * 4, color, 0.06, 0.4); } for (const o of G.world.props.slice()) if (Math.abs(flatDist(o.g.position, c) - r) < o.r + 0.5) G.world.hurtProp(o, 14); }
    const d = flatDist(G.player.pos, c); if (!hit && Math.abs(d - r) < width * 0.5 + 0.2) { const res = G.player.hit(dmg, { from: c, gold, ground: true }); if (res !== 'miss' && res !== 'dodge') hit = true; }
    return r < r1;
  }, end: () => { drop(m); drop(wall, true); } });
}
const _a = new V3(), _b = new V3(), _c = new V3();
