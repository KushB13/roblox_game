// The Warden: model, cloth cape, procedural animation, movement, dash, whip combo and parry.
import * as THREE from 'three';
import { G, V3, TAU, ARENA_R, clamp, lerp, damp, rand, ease, angDiff, flatDist, flatDir, yawOf, fromYaw, keepInside, run, drop, after } from './core.js';
import { Rig, box, cyl, ball, lathe, limb, plate, shellCap, torus, octa, metal, cloth, glowing, merge, place, rimLight } from './rig.js';
import { Ribbon, sigilMat, energyMat, planeGeo, uTime } from './fx.js';
import { pal, CAPES, save } from './theme.js';
import { style, showDamage } from './combat.js';

/** Builds the Warden's body. The final boss reuses it with other colours and bigger armour. */
export function buildWarden(mats, { corrupted = false } = {}) {
  const r = new Rig(mats), suit = '#ffffff', dark = '#8f96a8';
  r.joint('body', 'root'); r.joint('hips', 'body', 0, 1.0, 0); r.joint('spine', 'hips', 0, 0.1, 0); r.joint('chest', 'spine', 0, 0.2, 0);
  r.joint('neck', 'chest', 0, 0.3, 0); r.joint('head', 'neck', 0, 0.09, 0.01);
  for (const [k, x] of [['L', 1], ['R', -1]]) {
    r.joint(`arm${k}`, 'chest', 0.225 * x, 0.225, 0); r.joint(`fore${k}`, `arm${k}`, 0, -0.29, 0); r.joint(`hand${k}`, `fore${k}`, 0, -0.27, 0);
    r.joint(`leg${k}`, 'hips', 0.1 * x, -0.03, 0); r.joint(`shin${k}`, `leg${k}`, 0, -0.45, 0); r.joint(`foot${k}`, `shin${k}`, 0, -0.44, 0);
    r.joint(`tail${k}`, 'hips', 0.13 * x, 0.02, -0.03);
  }
  r.joint('tabard', 'hips', 0, 0.02, 0.1);
  // body
  r.add('hips', 'suit', lathe([[0, -0.13], [0.1, -0.11], [0.165, -0.02], [0.15, 0.07], [0.125, 0.14], [0, 0.15]], 14, 1, 0.78), { color: suit });
  r.add('spine', 'suit', lathe([[0, -0.03], [0.128, 0], [0.12, 0.08], [0.135, 0.18], [0.15, 0.25], [0, 0.26]], 14, 1, 0.74), { color: dark });
  r.add('chest', 'suit', lathe([[0, -0.03], [0.14, 0], [0.185, 0.1], [0.2, 0.19], [0.16, 0.27], [0.07, 0.32], [0, 0.33]], 16, 1, 0.68), { color: suit });
  r.add('neck', 'suit', cyl(0.05, 0.062, 0.14, 10), { p: [0, 0.03, 0], color: dark });
  // breastplate: two swept leaves and a lit core
  r.both('chest', 'metal', plate([[0.012, 0.0], [0.13, 0.07], [0.19, 0.22], [0.12, 0.27], [0.03, 0.2]], 0.03, 0.012), { p: [0, 0.0, 0.118], r: [-0.12, 0.42, 0], color: '#c9d1e2' });
  r.both('chest', 'brass', plate([[0.0, 0.0], [0.02, -0.01], [0.21, 0.23], [0.19, 0.25]], 0.015, 0.005), { p: [0.004, -0.005, 0.135], r: [-0.12, 0.42, 0], color: '#ffffff' });
  r.add('chest', 'glow', octa(0.034), { p: [0, 0.19, 0.142], s: [1, 1.7, 0.6] });
  r.add('chest', 'metal', plate([[-0.07, 0.27], [0.07, 0.27], [0.03, 0.05], [0, 0.0], [-0.03, 0.05]], 0.03, 0.01), { p: [0, 0.0, -0.135], color: '#9aa4b8' });
  // high split collar
  r.both('chest', 'metal', shellCap(0.13, 1.5, 1.1, 1, 1.5, 1), { p: [0.02, 0.22, -0.02], r: [Math.PI, 2.2, 0], color: '#aeb7ca' });
  // belt, tabard and coat tails
  r.add('hips', 'brass', torus(0.142, 0.016, 26, 6), { p: [0, 0.085, 0], r: [Math.PI / 2, 0, 0], s: [1, 0.78, 1] });
  r.add('hips', 'brass', octa(0.045), { p: [0, 0.085, 0.118], s: [1, 1.2, 0.5] });
  r.add('tabard', 'cape', plate([[-0.075, 0.05], [0.075, 0.05], [0.09, -0.4], [0, -0.56], [-0.09, -0.4]], 0.012, 0.004), { p: [0, 0, 0.02], color: '#ffffff' });
  r.add('tabard', 'brass', plate([[-0.09, -0.4], [0, -0.56], [0.09, -0.4], [0.09, -0.425], [0, -0.585], [-0.09, -0.425]], 0.016, 0.003), { p: [0, 0, 0.02] });
  r.both('tail', 'suit', plate([[-0.06, 0.06], [0.09, 0.05], [0.17, -0.5], [0.05, -0.72], [-0.1, -0.55]], 0.014, 0.006), { p: [0.03, 0, 0], r: [0.08, 1.05, 0.02], color: dark });
  r.both('tail', 'brass', plate([[0.17, -0.5], [0.05, -0.72], [-0.1, -0.55], [-0.1, -0.575], [0.05, -0.75], [0.175, -0.52]], 0.018, 0.003), { p: [0.03, 0, 0], r: [0.08, 1.05, 0.02] });
  // arms
  r.both('arm', 'suit', limb(0.062, 0.046, 0.29, 0.1), { color: suit }); r.both('fore', 'suit', limb(0.047, 0.034, 0.27, 0.14), { color: dark });
  const big = corrupted ? 1.35 : 1;
  r.both('arm', 'metal', shellCap(0.115 * big, Math.PI * 1.25, 1.35, 1, 0.8, 1.05), { p: [0.03, 0.03, 0], r: [0, 0, -0.5], color: '#d3daea' });
  r.both('arm', 'metal', shellCap(0.098 * big, Math.PI * 1.25, 1.5, 1, 0.8, 1.05), { p: [0.045, -0.035, 0], r: [0, 0, -0.35], color: '#9aa4b8' });
  r.both('arm', 'brass', torus(0.106 * big, 0.007, 20, 5, 3.6), { p: [0.03, 0.02, 0], r: [Math.PI / 2, 0.45, -0.2] });
  if (corrupted) for (const i of [0, 1, 2]) r.both('arm', 'metal', new THREE.ConeGeometry(0.03, 0.26 - i * 0.05, 5), { p: [0.08 + i * 0.035, 0.12 - i * 0.05, -0.02], r: [0, 0, -0.5 - i * 0.35], color: '#79809a', faceted: true });
  r.both('fore', 'metal', lathe([[0.03, -0.25], [0.05, -0.245], [0.055, -0.15], [0.064, -0.05], [0.05, -0.03]], 10), { color: '#c4cce0' });
  r.both('fore', 'glow', torus(0.058, 0.006, 20, 5), { p: [0, -0.1, 0], r: [Math.PI / 2, 0, 0] }); r.both('fore', 'glow', torus(0.054, 0.005, 20, 5), { p: [0, -0.2, 0], r: [Math.PI / 2, 0, 0] });
  r.both('hand', 'suit', box(0.062, 0.075, 0.03), { p: [0, -0.045, 0], color: dark });
  for (const i of [0, 1, 2, 3]) r.both('hand', 'suit', limb(0.0095, 0.007, 0.075, 0, 5), { p: [-0.024 + i * 0.016, -0.08, 0], r: [-0.22 - i * 0.05, 0, (i - 1.5) * 0.09], color: dark });
  r.both('hand', 'suit', limb(0.011, 0.008, 0.055, 0, 5), { p: [-0.03, -0.035, 0.012], r: [-0.5, 0, -0.7], color: dark });
  // legs
  r.both('leg', 'suit', limb(0.088, 0.058, 0.45, 0.06), { color: suit }); r.both('shin', 'suit', limb(0.056, 0.036, 0.44, 0.16), { color: dark });
  r.both('shin', 'metal', plate([[-0.05, 0.05], [0, 0.11], [0.05, 0.05], [0.035, -0.32], [0, -0.38], [-0.035, -0.32]], 0.02, 0.012), { p: [0, 0, 0.055], r: [0.06, 0, 0], color: '#bcc5d8' });
  r.both('shin', 'brass', torus(0.052, 0.007, 18, 5), { p: [0, -0.36, 0], r: [Math.PI / 2, 0, 0] });
  r.both('foot', 'suit', lathe([[0, -0.03], [0.035, -0.028], [0.042, 0.0], [0.036, 0.045], [0, 0.05]], 10, 1, 2.5), { p: [0, -0.035, 0.05], color: dark });
  // head: porcelain mask with one vertical line of light, under a deep hood
  r.add('head', 'mask', lathe([[0, -0.105], [0.028, -0.098], [0.062, -0.055], [0.08, 0.01], [0.082, 0.07], [0.06, 0.125], [0, 0.145]], 16, 0.95, 1.08), { p: [0, 0.06, 0.02], color: '#ffffff' });
  r.add('head', 'glow', box(0.0075, 0.15, 0.01), { p: [0, 0.075, 0.108], r: [-0.04, 0, 0] });
  r.both('head', 'dark', plate([[0.008, 0], [0.052, 0.016], [0.05, 0.026], [0.01, 0.014]], 0.006, 0.002), { p: [0.008, 0.072, 0.099], r: [0, 0.42, 0], color: '#0a0d14' });
  const hood = new THREE.SphereGeometry(0.128, 18, 12, Math.PI * 0.80, Math.PI * 1.4, 0, 2.15); r.add('head', 'cape', hood, { p: [0, 0.075, -0.01], s: [1, 1.14, 1.12], color: '#ffffff' });
  r.add('head', 'cape', new THREE.ConeGeometry(0.085, 0.16, 10), { p: [0, 0.16, -0.1], r: [-2.0, 0, 0], color: '#cccccc' });
  r.add('head', 'brass', torus(0.127, 0.007, 26, 5, 4.4), { p: [0, 0.075, 0.03], r: [0, 0, -0.64], s: [0.95, 1.14, 1] });
  if (corrupted) for (const i of [-2, -1, 0, 1, 2]) r.add('head', 'metal', new THREE.ConeGeometry(0.016, 0.2 - Math.abs(i) * 0.035, 5), { p: [i * 0.045, 0.25 - Math.abs(i) * 0.018, -0.01], r: [-0.25, 0, -i * 0.2], color: '#8890a8', faceted: true });
  return r.bake();
}

const P = { // poses: joint -> [x, y, z] rotation. Negative x lifts an arm or leg forward.
  idle: { spine: [0.03, 0, 0], armL: [0.08, 0, 0.32], armR: [0.08, 0, -0.32], foreL: [-0.42, 0, 0], foreR: [-0.42, 0, 0], legL: [-0.28, 0, 0.05], shinL: [0.62, 0, 0], footL: [0.5, 0, 0], legR: [0.05, 0, -0.05], shinR: [0.22, 0, 0], footR: [0.55, 0, 0] },
  dash: { hips: [0.55, 0, 0], spine: [0.25, 0, 0], neck: [-0.55, 0, 0], armL: [0.95, 0, 0.55], armR: [0.95, 0, -0.55], foreL: [-0.25, 0, 0], foreR: [-0.25, 0, 0], legL: [0.55, 0, 0], legR: [-0.35, 0, 0], shinL: [0.5, 0, 0], shinR: [1.1, 0, 0], footL: [0.6, 0, 0], footR: [0.6, 0, 0] },
  parry: { hips: [0, 0.55, 0], spine: [0.1, 0.1, 0], neck: [0, -0.55, 0], armL: [-1.45, 0.2, 0.25], foreL: [-0.75, 0, 0.3], armR: [0.55, 0, -0.55], foreR: [-1.2, 0, 0], legL: [-0.5, 0, 0.15], shinL: [0.75, 0, 0], legR: [0.45, 0, -0.15], shinR: [0.4, 0, 0], footL: [0.1, 0, 0], footR: [0.3, 0, 0] },
  thrust: { hips: [0, 0.35, 0], spine: [0.1, 0.35, 0], neck: [0, -0.6, 0], armR: [-1.62, 0, -0.05], foreR: [-0.08, 0, 0], handR: [-1.0, 0, 0], armL: [0.6, 0, 0.55], foreL: [-1.0, 0, 0], legL: [0.4, 0, 0.1], shinL: [0.35, 0, 0], legR: [-0.45, 0, -0.1], shinR: [0.65, 0, 0] },
  both: { spine: [0.14, 0, 0], armL: [-1.5, 0.12, 0.15], armR: [-1.5, -0.12, -0.15], foreL: [-0.22, 0, 0], foreR: [-0.22, 0, 0], handL: [-0.9, 0, 0], handR: [-0.9, 0, 0], legL: [0.3, 0, 0.12], shinL: [0.4, 0, 0], legR: [-0.45, 0, -0.12], shinR: [0.7, 0, 0] },
  raise: { spine: [-0.2, 0, 0], neck: [-0.35, 0, 0], armL: [-2.75, 0, 0.35], armR: [-2.75, 0, -0.35], foreL: [-0.3, 0, 0], foreR: [-0.3, 0, 0], legL: [-0.35, 0, 0], shinL: [0.8, 0, 0], legR: [0.12, 0, 0], shinR: [0.3, 0, 0], footL: [0.6, 0, 0], footR: [0.7, 0, 0] },
  sweep: { hips: [0, -0.5, 0], spine: [0.1, -0.6, 0.05], neck: [0, 0.8, 0], armR: [-1.4, 0.9, -0.1], foreR: [-0.2, 0, 0], armL: [0.6, 0, 0.8], foreL: [-0.7, 0, 0], legL: [-0.4, 0, 0.1], shinL: [0.6, 0, 0], legR: [0.45, 0, -0.1], shinR: [0.4, 0, 0] },
  slam: { hips: [0.35, 0, 0], spine: [0.5, 0, 0], neck: [-0.4, 0, 0], armL: [-0.95, 0, 0.12], armR: [-0.95, 0, -0.12], foreL: [-0.15, 0, 0], foreR: [-0.15, 0, 0], legL: [-1.0, 0, 0.2], shinL: [1.5, 0, 0], legR: [0.2, 0, -0.2], shinR: [1.2, 0, 0] },
  cross: { spine: [0.08, 0, 0], armL: [-1.1, 0.75, 0.05], armR: [-1.1, -0.75, -0.05], foreL: [-1.25, 0, 0], foreR: [-1.25, 0, 0], legL: [-0.4, 0, 0.1], shinL: [0.8, 0, 0], legR: [0.1, 0, -0.1], shinR: [0.4, 0, 0] },
  lift: { spine: [-0.1, 0, 0], armL: [-0.15, 0, 1.15], armR: [-0.15, 0, -1.15], foreL: [-0.35, 0, 0.25], foreR: [-0.35, 0, -0.25], legL: [-0.55, 0, 0.05], shinL: [1.15, 0, 0], legR: [0.08, 0, -0.03], shinR: [0.25, 0, 0], footL: [0.7, 0, 0], footR: [0.8, 0, 0] },
  hurt: { hips: [-0.25, 0.2, 0], spine: [-0.35, 0, 0.1], neck: [0.35, 0, 0], armL: [-0.6, 0, 0.8], armR: [-0.5, 0, -0.9], foreL: [-0.6, 0, 0], foreR: [-0.7, 0, 0], legL: [-0.5, 0, 0], shinL: [0.5, 0, 0], legR: [-0.2, 0, 0], shinR: [0.7, 0, 0] },
  down: { hips: [1.35, 0, 0.15], spine: [0.35, 0, 0], neck: [0.3, 0, 0], armL: [-0.7, 0, 0.7], armR: [-0.5, 0, -0.6], foreL: [-0.6, 0, 0], foreR: [-0.9, 0, 0], legL: [0.2, 0, 0], shinL: [0.6, 0, 0], legR: [-0.1, 0, 0], shinR: [0.35, 0, 0] },
  // whip combo: wind-up then follow-through for each hit
  w1a: { hips: [0, -0.5, 0], spine: [0, -0.6, 0], neck: [0, 0.8, 0], armR: [-0.9, 0, -1.7], foreR: [-0.9, 0, 0], armL: [-0.7, 0, 0.3], foreL: [-0.9, 0, 0], legL: [-0.5, 0, 0], shinL: [0.6, 0, 0], legR: [0.4, 0, 0], shinR: [0.4, 0, 0] },
  w1b: { hips: [0.1, 0.55, 0], spine: [0.15, 0.7, 0], neck: [0, -0.9, 0], armR: [-1.45, 0, 0.55], foreR: [-0.15, 0, 0], armL: [0.7, 0, 0.6], foreL: [-0.6, 0, 0], legL: [0.45, 0, 0], shinL: [0.4, 0, 0], legR: [-0.6, 0, 0], shinR: [0.7, 0, 0] },
  w2a: { hips: [0, 0.6, 0], spine: [0, 0.75, 0], neck: [0, -0.95, 0], armR: [-1.5, 0, 0.9], foreR: [-1.1, 0, 0], armL: [0.4, 0, 0.7], foreL: [-0.8, 0, 0], legL: [0.4, 0, 0], shinL: [0.4, 0, 0], legR: [-0.5, 0, 0], shinR: [0.6, 0, 0] },
  w2b: { hips: [0.05, -0.65, 0], spine: [0.1, -0.7, 0], neck: [0, 0.95, 0], armR: [-1.2, 0, -1.35], foreR: [-0.1, 0, 0], armL: [-0.8, 0, 0.2], foreL: [-1.0, 0, 0], legL: [-0.6, 0, 0], shinL: [0.7, 0, 0], legR: [0.5, 0, 0], shinR: [0.4, 0, 0] },
  w3a: { hips: [-0.15, 0, 0], spine: [-0.4, 0, 0], neck: [0.2, 0, 0], armR: [-2.9, 0, -0.2], foreR: [-0.9, 0, 0], armL: [-2.6, 0, 0.3], foreL: [-0.8, 0, 0], legL: [-0.7, 0, 0], shinL: [1.3, 0, 0], legR: [-0.2, 0, 0], shinR: [0.9, 0, 0] },
  w3b: { hips: [0.4, 0, 0], spine: [0.55, 0, 0], neck: [-0.5, 0, 0], armR: [-0.95, 0, 0], foreR: [-0.05, 0, 0], armL: [-0.75, 0, 0.3], foreL: [-0.3, 0, 0], legL: [0.5, 0, 0], shinL: [0.6, 0, 0], legR: [-1.0, 0, 0], shinR: [1.1, 0, 0] },
};
export { P as POSES };

/** Hanging cloth, simulated as a grid of linked points in world space. */
export class Cape {
  constructor(chest, { w = 9, h = 12, len = 1.28, top = 0.42, bottom = 1.15, corrupted = false } = {}) {
    Object.assign(this, { chest, w, h, len });
    const n = w * h; this.p = Array.from({ length: n }, () => new V3()); this.o = Array.from({ length: n }, () => new V3());
    this.pin = Array.from({ length: w }, (_, i) => { const u = (i / (w - 1)) * 2 - 1; return new V3(u * top * 0.62, 0.275 - u * u * 0.03, -0.075 - (1 - u * u) * 0.055); });
    this.restW = Array.from({ length: h }, (_, j) => lerp(top, bottom, (j / (h - 1)) ** 0.8) / (w - 1)); this.restH = len / (h - 1);
    const g = new THREE.BufferGeometry(), uv = new Float32Array(n * 2), idx = [];
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { uv.set([i / (w - 1), j / (h - 1)], (j * w + i) * 2); if (i < w - 1 && j < h - 1) { const a = j * w + i; idx.push(a, a + w, a + 1, a + 1, a + w, a + w + 1); } }
    this.pos = new Float32Array(n * 3); this.nor = new Float32Array(n * 3);
    g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage)); g.setAttribute('normal', new THREE.BufferAttribute(this.nor, 3).setUsage(THREE.DynamicDrawUsage)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); g.setIndex(idx);
    this.u = { uT: uTime, uBase: { value: new THREE.Color() }, uTrim: { value: new THREE.Color() }, uSt: { value: 0 } };
    const m = new THREE.MeshStandardMaterial({ side: THREE.DoubleSide, roughness: 0.75, metalness: 0.05 });
    m.onBeforeCompile = (s) => {
      Object.assign(s.uniforms, this.u);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vQ;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvQ=uv;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', /* glsl */`#include <common>
        varying vec2 vQ;uniform float uT,uSt;uniform vec3 uBase,uTrim;vec3 cGlow;
        float ch(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
        float cn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(ch(i),ch(i+vec2(1,0)),f.x),mix(ch(i+vec2(0,1)),ch(i+vec2(1,1)),f.x),f.y);}`)
        .replace('#include <color_fragment>', /* glsl */`#include <color_fragment>
        {vec2 q=vQ;vec3 c=uBase;cGlow=vec3(0.);float hem=smoothstep(.955,.965,q.y)*smoothstep(.99,.98,q.y);float side=smoothstep(.03,.02,min(q.x,1.-q.x));
        if(uSt<.5){c*=.75+.35*cn(q*vec2(60.,90.));float d=abs(fract(q.x*8.)-.5)+abs(q.y-.9)*9.;c=mix(c,uTrim,max(max(hem,side*.8),smoothstep(.34,.3,d)*.9));}
        else if(uSt<1.5){float n=cn(q*4.+uT*.06)+.5*cn(q*9.-uT*.05);c=mix(uBase*.45,uBase*2.4,n*.6);vec2 g=q*vec2(15.,22.)+vec2(0.,uT*.12);vec2 id=floor(g);float r=ch(id);vec2 o=fract(g)-.5-(vec2(ch(id+2.),ch(id+5.))-.5)*.6;float st=smoothstep(.13*r,.0,length(o))*step(.55,r);cGlow=uTrim*st*(1.2+sin(uT*2.+r*40.))*1.1;c=mix(c,uTrim,max(hem,side*.6));}
        else if(uSt<2.5){c*=.8;vec2 g=q*vec2(9.,13.);vec2 id=floor(g),f=fract(g)-.5;float r=ch(id);float ln=r<.42?abs(f.x):r<.62?abs(f.y):r<.8?abs(abs(f.x)+abs(f.y)-.5):9.;float w=smoothstep(.07,.03,ln);float pu=pow(.5+.5*sin(q.y*16.-uT*3.4+floor(g.x)*1.9),7.);cGlow=uTrim*(w*(.3+pu*2.1)+max(hem,side)*1.5+smoothstep(.13,.08,length(f))*step(.86,r)*1.6);}
        else if(uSt<3.5){float n=cn(q*vec2(9.,5.))*.6+cn(q*vec2(26.,9.))*.4;float cut=1.02-q.y*.62-max(0.,q.y-.45)*.55-side*.2;float k=cut-n;if(k<0.||(q.y>.25&&cn(q*vec2(17.,12.)+3.)>.83+.1*(1.-q.y)))discard;c*=.6+.7*cn(q*vec2(80.,16.));cGlow=uTrim*smoothstep(.09,.0,k)*(1.1+.9*sin(uT*3.+q.x*20.))*1.5;}
        else{float n=cn(q*vec2(70.,100.));c*=.55+.35*n;vec2 g=q*vec2(4.,5.);g.x+=.5*mod(floor(g.y),2.);vec2 f=fract(g)-.5;float r=length(f),a=atan(f.y,f.x);float sun=smoothstep(.02,.0,abs(r-.17))+smoothstep(.3,.0,abs(fract(a/6.28318*12.)-.5))*smoothstep(.2,.22,r)*smoothstep(.42,.3,r)+smoothstep(.09,.07,r);sun=max(sun,max(hem,side));c=mix(c,uTrim,sun*.85);cGlow=uTrim*sun*(.12+.35*pow(.5+.5*sin(uT*1.4-q.y*7.),4.));}
        diffuseColor.rgb=c;}`)
        .replace('#include <roughnessmap_fragment>', 'float roughnessFactor=uSt>3.5?.32:.78;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor=uSt>3.5?.75:.04;')
        .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance+=cGlow+diffuseColor.rgb*.06;');
    };
    this.mesh = new THREE.Mesh(g, m); this.mesh.frustumCulled = false; this.mesh.castShadow = true; this.acc = 0; this.t = rand(99);
    this.wind = new V3(); this.gust = 0; if (corrupted) this.setStyle({ base: '#14060a', trim: '#ff2a3a', style: 3 });
  }
  setStyle(c) { this.u.uBase.value.set(c.base); this.u.uTrim.value.set(c.trim); this.u.uSt.value = c.style; }
  reset() {
    this.core = null; this.chest.updateWorldMatrix(true, false); const { w, h } = this;
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const k = j * w + i, q = this.p[k].copy(this.pin[i]); q.x *= 1 + j * 0.05; q.z -= j * 0.02; this.chest.localToWorld(q); q.y -= j * this.restH * 0.98; this.o[k].copy(q); }
    this.write();
  }
  update(dt, core) {
    const c0 = (this.core ??= core.clone()); _z.subVectors(core, c0); c0.copy(core);
    if (_z.lengthSq() > 0.6) for (let k = 0; k < this.p.length; k++) { this.p[k].add(_z); this.o[k].add(_z); } // teleported: the cape comes along instead of stretching
    if (this.p[this.w * 3].distanceToSquared(core) > 9) this.reset();
    this.acc = Math.min(this.acc + dt, 0.05); const S = 1 / 60; let did = false;
    while (this.acc >= S) { this.acc -= S; this.step(S, core); did = true; }
    if (!did) for (let i = 0; i < this.w; i++) this.chest.localToWorld(this.p[i].copy(this.pin[i]));
    this.write();
  }
  step(dt, core) {
    const { w, h, p, o, t } = this; this.t += dt; this.chest.updateWorldMatrix(true, false);
    for (let i = 0; i < w; i++) { this.chest.localToWorld(p[i].copy(this.pin[i])); o[i].copy(p[i]); }
    _x.set(0, 0, -1).transformDirection(this.chest.matrixWorld);
    const bl = Math.hypot(_x.x, _x.z) || 1, bx = _x.x / bl, bz = _x.z / bl, g = 9.2 * dt * dt, f = 0.965;
    for (let k = w; k < w * h; k++) {
      const a = p[k], b = o[k], j = (k / w) | 0, i = k % w, wv = (Math.sin(t * 2.3 + i * 0.55 + j * 0.5) + Math.sin(t * 3.9 - i * 0.8 + j * 0.3) * 0.6) * (j / h);
      const vx = (a.x - b.x) * f, vy = (a.y - b.y) * f, vz = (a.z - b.z) * f; b.copy(a);
      a.x += vx + (this.wind.x + _x.x * (1.6 + wv * 3.4 + this.gust * 9)) * dt * dt; a.y += vy - g + (wv * 1.2 + this.gust * 7) * dt * dt; a.z += vz + (this.wind.z + _x.z * (1.6 + wv * 3.4 + this.gust * 9)) * dt * dt;
    }
    for (let it = 0; it < 4; it++) {
      for (let j = 1; j < h; j++) for (let i = 0; i < w; i++) {
        const k = j * w + i; link(p[k - w], p[k], this.restH, j === 1 ? 0 : 0.5); if (i > 0) link(p[k - 1], p[k], this.restW[j], 0.5);
      }
      for (let k = w; k < w * h; k++) { // keep the cloth off the body and the floor
        const a = p[k], back = (a.x - core.x) * bx + (a.z - core.z) * bz, need = 0.1 + ((k / w) | 0) * 0.004; if (back < need && a.y > core.y - 1.1) { const m = (need - back) * 0.6; a.x += bx * m; a.z += bz * m; } // always behind the body
        const dx = a.x - core.x, dz = a.z - core.z, d = Math.hypot(dx, dz), R = a.y > core.y - 0.1 ? 0.17 : 0.2; if (d < R && a.y > core.y - 1.05) { const s = (R - d) / (d || 1); a.x += dx * s; a.z += dz * s; }
        if (a.y < 0.05) a.y = 0.05;
      }
    }
  }
  write() {
    const { w, h, p, pos, nor } = this;
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const k = j * w + i, a = p[k]; pos.set([a.x, a.y, a.z], k * 3); _x.subVectors(p[j * w + Math.min(w - 1, i + 1)], p[j * w + Math.max(0, i - 1)]); _y.subVectors(p[Math.min(h - 1, j + 1) * w + i], p[Math.max(0, j - 1) * w + i]); _x.cross(_y).normalize().negate(); nor.set([_x.x, _x.y, _x.z], k * 3);
    }
    const at = this.mesh.geometry.attributes; at.position.needsUpdate = at.normal.needsUpdate = true;
  }
}
const _x = new V3(), _y = new V3(), _z = new V3(), _w = new V3(), _q = new THREE.Quaternion(), _e = new THREE.Euler();
function link(a, b, rest, share) { const dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z, d = Math.sqrt(dx * dx + dy * dy + dz * dz) || 1e-4, k = (d - rest) / d; a.x += dx * k * share; a.y += dy * k * share; a.z += dz * k * share; const s = share - 1; b.x += dx * k * s; b.y += dy * k * s; b.z += dz * k * s; }

export class Player {
  constructor(scene) {
    this.scene = scene;
    this.glowMat = new THREE.MeshBasicMaterial({ vertexColors: true });
    this.capeMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.8, side: THREE.DoubleSide });
    this.mats = { suit: cloth('#232a3d', { roughness: 0.62, metalness: 0.2 }), metal: metal('#8691ab', 0.3), brass: metal('#c89a4e', 0.28), mask: new THREE.MeshStandardMaterial({ color: '#dfe5ee', roughness: 0.24, metalness: 0.15, vertexColors: true, envMapIntensity: 1.2 }), dark: new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.4 }), glow: this.glowMat, cape: this.capeMat };
    for (const m of new Set(Object.values(this.mats))) if (m.isMeshStandardMaterial) rimLight(m, '#a8d4ff', 0.75, 2.4);
    this.rig = buildWarden(this.mats); this.root = this.rig.root; scene.add(this.root);
    this.cape = new Cape(this.rig.j.chest); scene.add(this.cape.mesh);
    this.pos = this.root.position; this.vel = new V3(); this.yaw = Math.PI; this.y = 0; this.lift = 0;
    // one-piece copy of the body for after-images and decoys
    this.rig.apply(P.parry, 1e6, 1); this.root.updateMatrixWorld(true);
    this.ghostGeo = merge(this.rig.meshes.map((m) => { const g = m.geometry.clone(); g.applyMatrix4(m.matrixWorld); return g; })); this.ghostGeo.shared = true;
    this.sigil = new THREE.Mesh(planeGeo, sigilMat(pal.main, { sides: 6 })); this.sigil.visible = false; this.sigil.renderOrder = 5; scene.add(this.sigil);
    this.halo = new THREE.Mesh(planeGeo, sigilMat(pal.main, { sides: 8, seed: 2, alpha: 0.4 })); this.halo.rotation.x = -Math.PI / 2; this.halo.renderOrder = 4; scene.add(this.halo);
    this.refreshLook(); this.reset(true);
  }
  refreshLook() {
    const c = CAPES.find((x) => x.id === save.cape) ?? CAPES[0]; this.cape.setStyle(c); this.capeMat.color.set(c.style === 4 ? '#b27d22' : c.base).multiplyScalar(c.style === 2 || c.style === 3 ? 1.6 : 1);
    this.glowMat.color.copy(pal.main).multiplyScalar(2.6); this.sigil.material.uniforms.uC.value.copy(pal.main).multiplyScalar(1.6); this.halo.material.uniforms.uC.value.copy(pal.main).multiplyScalar(1.2);
  }
  /** Fresh start. `full` also clears relics. */
  reset(full = false) {
    if (full) { this.relics = {}; this.maxHp = 100; this.maxMana = 100; }
    this.hp = this.maxHp; this.mana = this.maxMana; this.pos.set(0, 0, 8); this.vel.set(0, 0, 0); this.yaw = Math.PI; this.y = this.lift = 0;
    this.action = null; this.dashT = 0; this.dashCd = 0; this.charges = this.maxCharges; this.iframes = 0; this.parryT = 0; this.parryCd = 0; this.hurtT = 0; this.combo = 0; this.comboT = 0; this.dead = false; this.slowT = 0; this.faceT = 0; this.flash = 0;
    this.shields = {}; this.sky = 0; this.buff = 1; this.hist = []; this.histT = 0; this.queue = null; this.saved = false; this.root.visible = this.cape.mesh.visible = true; this.root.scale.setScalar(1);
    this.root.updateMatrixWorld(true); this.cape.reset();
  }
  get maxCharges() { return this.relics.shadow ? 2 : 1; }
  get center() { return _center.set(this.pos.x, this.pos.y + 1.15, this.pos.z); }
  hand(k = 'R', out = new V3()) { return this.rig.j[`hand${k}`].localToWorld(out.set(0, -0.09, 0.02)); }
  /** Where spells go: the boss's chest, or straight ahead. */
  target(out = new V3()) { const b = G.boss; if (b && !b.dead) return out.copy(b.center); return fromYaw(this.yaw, out).multiplyScalar(14).add(this.pos).setY(1.2); }
  aim(from, out = new V3()) { return this.target(out).sub(from).normalize(); }
  face() { const b = G.boss; if (b && !b.dead) this.faceT = 1.1; }

  // ---------- actions ----------
  /** Plays a gesture. `hit` runs at `at` seconds. */
  act(pose, dur = 0.4, { slow = 0.55, k = 26, spin = 0 } = {}) { this.action = { pose, dur, t: 0, slow, k, spin }; this.face(); }
  strike() {
    if (this.dead || this.dashT > 0 || this.locked) return;
    if (this.action?.whip && this.action.t < this.action.dur * 0.62) { this.queue = 'strike'; return; }
    if (this.action && !this.action.whip && this.action.t < this.action.dur * 0.5) { this.queue = 'strike'; return; }
    const n = this.comboT > 0 ? this.combo % 3 : 0; this.combo = n + 1; this.comboT = 1.0; this.queue = null;
    const dur = [0.34, 0.34, 0.5][n]; this.action = { whip: n + 1, dur, t: 0, slow: 0.45, k: 30, pose: P[`w${n + 1}a`] }; this.face();
    const b = G.boss; if (b && !b.dead) { const d = flatDist(this.pos, b.pos) - b.radius; if (d > 2.6 && d < 9) { flatDir(this.pos, b.pos, _x); this.vel.addScaledVector(_x, Math.min(15, d * 3.2)); } }
    G.audio.play('whip', this.pos, 1 + n * 0.12); this.whip(n, dur);
  }
  whip(n, dur) {
    const R = n === 2 ? 6.4 : 5.6, N = 22, rb = new Ribbon(N, n === 2 ? 0.17 : 0.13, pal.main, { boost: 2.1, taper: 0.7, flow: 14 }), rb2 = new Ribbon(N, 0.05, pal.light, { boost: 2, taper: 0.4, flow: 20 }), h = new V3(), hitAt = n === 2 ? 0.46 : 0.4; let hit = false;
    run({ life: dur, update: (_, t) => {
      const k = t / dur, reach = Math.sin(clamp(k * 1.25, 0, 1) * Math.PI) ** 0.7; this.hand('R', h);
      for (let i = 0; i < N; i++) {
        const s = i / (N - 1), q = clamp(k * 1.7 - s * 0.38); let x, y, z;
        if (n < 2) { const a = lerp(-2.0, 2.0, ease.io(q)) * (n ? 1 : -1) + this.yaw, r = s * R * reach; x = Math.sin(a) * r; z = Math.cos(a) * r; y = Math.sin(s * 7 - t * 26) * 0.18 * s + (n ? 0.4 : -0.15) * s; }
        else { const a = lerp(2.4, -0.42, ease.in(clamp(q * 1.15)) * 0.4 + ease.io(q) * 0.6), r = s * R * reach; x = Math.sin(this.yaw) * Math.cos(a) * r; z = Math.cos(this.yaw) * Math.cos(a) * r; y = Math.sin(a) * r; }
        rb.pts[i].set(h.x + x, Math.max(0.12, h.y + y), h.z + z); rb2.pts[i].copy(rb.pts[i]); rb2.pts[i].y += Math.sin(s * 22 + t * 40) * 0.07;
      }
      rb.build(); rb2.build(); G.fx.spark(rb.pts[N - 1], rand(-2, 2), rand(0, 2), rand(-2, 2), pal.main, 0.05, 0.4);
      if (!hit && k > hitAt) {
        hit = true; const b = G.boss; const front = b && !b.dead && Math.abs(angDiff(this.yaw, yawOf(flatDir(this.pos, b.pos, _x)))) < 1.3;
        fromYaw(this.yaw, _y).multiplyScalar(n === 2 ? 3.6 : 2.6).add(this.pos).setY(1); G.world.blast(_y, n === 2 ? 1.5 : 1.8, 26, 7);
        if (b && front && flatDist(this.pos, b.pos) < R + b.radius) {
          const p = b.center.clone().addScaledVector(flatDir(b.pos, this.pos, _z), b.radius * 0.8).setY(clamp(b.center.y, 0.8, 2.4)); b.hurt([15, 17, 34][n], { kind: 'melee', pos: p }); style.hit('melee', n === 2 ? 5 : 2.5); this.mana = Math.min(this.maxMana, this.mana + [6, 6, 12][n]);
          G.fx.impact(p, pal.main, n === 2 ? 1.3 : 0.5); G.audio.play(n === 2 ? 'heavy' : 'hit', p); if (n === 2) { G.hitstop(0.05); G.shake(0.32); } else G.shake(0.08);
          if (n === 2 && this.relics.echo) this.onEcho?.();
        }
        if (n === 2) { fromYaw(this.yaw, _y).multiplyScalar(R * 0.8).add(this.pos); G.fx.crack(_y, pal.main, 1.7, 1.2); }
      }
    }, end: () => { rb.release(0.12); rb2.release(0.12); } });
  }
  dash(dir) {
    if (this.dead || this.locked || this.dashT > 0 || this.charges < 1) return false;
    this.charges--; if (this.dashCd <= 0) this.dashCd = 0.85;
    this.dashDir = dir.lengthSq() > 0.02 ? dir.clone().normalize() : fromYaw(this.yaw).negate(); this.dashT = 0.2; this.dashAge = 0; this.iframes = this.relics.shadow ? 0.42 : 0.32; this.perfect = false; this.action = null; this.queue = null; this.parryT = 0;
    this.ghost(); G.audio.play('dash', this.pos); G.fx.burst(this.center, pal.main, 16, 5, { size: 0.05, life: 0.4, grav: 0 }); this.cape.gust = 0.6;
    if (this.relics.comet) { const p = this.pos.clone(); G.fx.explode(p.clone().setY(0.8), pal.ember, 2.6, { debris: 4 }); G.world.blast(p, 2.6, 25); const b = G.boss; if (b && !b.dead && flatDist(p, b.pos) < 2.8 + b.radius) b.hurt(38, { kind: 'relic', pos: b.center.clone() }); }
    return true;
  }
  ghost(color = pal.main, life = 0.4) {
    const m = new THREE.Mesh(this.ghostGeo, energyMat(color, { core: 0.12, edge: 1.3, boost: 1.4 })); m.position.copy(this.pos); m.rotation.y = this.yaw; this.scene.add(m);
    run({ life, update: (_, t) => { m.material.uniforms.uA.value = (1 - t / life) ** 1.5; }, end: () => drop(m) }); return m;
  }
  parry() {
    if (this.dead || this.locked || this.parryCd > 0 || this.dashT > 0) return false;
    this.parryT = 0.34; this.parryCd = 0.62; this.action = { pose: P.parry, dur: 0.42, t: 0, slow: 0.25, k: 40 }; this.queue = null; this.face(); this.shieldShow = 0.45; G.audio.play('guard', this.pos);
    const b = G.boss; if (b && !b.dead && b.goldT > 0) { b.parried(); this.parryWin(b.center); }
    return true;
  }
  /** A gold hit was caught. */
  parryWin(from) {
    this.parryT = 0; this.parryCd = 0.12; this.iframes = Math.max(this.iframes, 0.7); const p = this.center.clone().addScaledVector(flatDir(this.pos, from, _x), 0.7);
    G.fx.flash(p, pal.gold, 3, 0.3, { star: 1, boost: 1.7 }); G.fx.ring(p, pal.gold, { r1: 4, life: 0.5, quat: G.camera.quaternion, width: 0.22 }); G.fx.burst(p, pal.gold, 60, 13, { size: 0.06, life: 0.7 }); G.fx.light(p, pal.gold, 45, 0.35);
    G.audio.play('parry', p); G.hitstop(0.09); G.slow(0.28, 1.1); G.shake(0.4); G.ui.pop('Parry', 'gold'); style.hit('parry', 15); this.sigil.material.uniforms.uHit.value = 1; this.mana = Math.min(this.maxMana, this.mana + 22); if (this.relics.guard) this.heal(this.maxHp * 0.2);
  }
  heal(n) { const a = Math.min(n, this.maxHp - this.hp); if (a < 0.5) return; this.hp += a; showDamage(this.center.clone().setY(this.pos.y + 2.2), Math.round(a), 'heal'); }

  /**
   * An enemy attack reached the player. `gold` attacks can be parried, others can only be dodged or shielded.
   * Returns 'hit', 'dodge', 'parry', 'block', 'reflect' or 'miss'.
   */
  hit(dmg, { from = G.boss?.center ?? this.pos, gold = false, shot = false, ground = false } = {}) {
    if (this.dead || G.mode === 'menu' || this.locked) return 'miss';
    if (ground && this.pos.y > 1.1) return 'miss';
    if (this.iframes > 0) {
      if (this.dashAge < 0.3 && !this.perfect) { this.perfect = true; this.perfectDodge(); }
      return 'dodge';
    }
    if (this.shields.dome) { this.shields.dome(dmg, from); return 'block'; }
    if (this.shields.mirror) { this.shields.mirror(dmg, from); return 'block'; }
    if (this.shields.buckler && shot) { this.shields.buckler(from); return 'reflect'; }
    if (this.parryT > 0 && (gold || shot)) { if (gold && !shot) G.boss?.parried(); this.parryWin(from); return shot ? 'reflect' : 'parry'; }
    if (this.shields.buckler && gold) dmg *= 0.35;
    dmg *= G.hardness ?? 1; this.hp -= dmg; this.hurtT = 0.28; this.iframes = 0.55; this.flash = 1; this.action = null; this.queue = null;
    flatDir(from, this.pos, _x); this.vel.addScaledVector(_x, 7); style.hurt(dmg); G.stats && (G.stats.taken += dmg);
    G.fx.burst(this.center, pal.red, 22, 6); G.audio.play('hurt', this.pos); G.shake(0.3 + dmg * 0.012); G.hitstop(0.04); G.ui.hurt(); showDamage(this.center.clone().setY(this.pos.y + 2.1), Math.round(dmg), 'taken');
    if (this.hp <= 0) {
      if (this.relics.lastlight && !this.saved) { this.saved = true; this.hp = 1; this.iframes = 2; G.ui.pop('Last Light', 'gold'); G.fx.explode(this.center.clone(), pal.light, 5); G.boss?.interrupt?.(1.2); return 'hit'; }
      if (G.mode === 'dojo') { this.hp = this.maxHp; return 'hit'; }
      this.hp = 0; this.die();
    }
    return 'hit';
  }
  perfectDodge() { G.slow(0.22, 2, 0.8); G.audio.play('perfect', this.pos); G.ui.pop('Perfect Dodge', 'cyan'); style.hit('dodge', 12); this.mana = Math.min(this.maxMana, this.mana + 15); this.ghost(pal.cyan, 1.2); G.fx.ring(this.center, pal.cyan, { r1: 6, life: 0.7, quat: G.camera.quaternion }); this.charges = Math.min(this.maxCharges, this.charges + 1); }
  die() { this.dead = true; this.action = null; this.lift = 0; G.fx.explode(this.center.clone(), pal.main, 3.5, { debris: 4 }); G.audio.play('down'); G.slow(0.2, 1.4); G.onPlayerDown?.(); }

  // ---------- per frame ----------
  update(dt, input) {
    const wish = _w.set(0, 0, 0); this.flash = Math.max(0, this.flash - dt * 4);
    if (!this.dead && !this.locked && input) wish.set(-input.x, 0, input.y).applyAxisAngle(UP, G.camYaw);
    const mag = Math.min(1, wish.length()); this.wish = wish;
    for (const k of ['iframes', 'parryT', 'parryCd', 'hurtT', 'comboT', 'faceT', 'slowT', 'shieldShow']) this[k] = Math.max(0, (this[k] || 0) - dt);
    if (this.dashCd > 0) { this.dashCd -= dt; if (this.dashCd <= 0) { this.charges++; if (this.charges < this.maxCharges) this.dashCd = 0.85; else this.charges = this.maxCharges; } }
    this.dashAge = (this.dashAge ?? 9) + dt;
    if (!this.dead) this.mana = Math.min(this.maxMana, this.mana + dt * (this.relics.well ? 15 : 10)); if (G.mode === 'dojo') this.mana = this.maxMana;
    const a = this.action; if (a) { a.t += dt; if (a.t >= a.dur) this.action = null; }
    if (this.queue === 'strike' && (!this.action || (this.action.whip && this.action.t > this.action.dur * 0.62))) { this.queue = null; this.strike(); }

    if (this.dashT > 0) { this.dashT -= dt; this.vel.copy(this.dashDir).multiplyScalar(this.dashT > 0 ? 27 : 7); if (Math.random() < 0.5) this.ghost(pal.main, 0.22); }
    else {
      let sp = 7.4 * (this.action ? this.action.slow : 1) * (this.slowT > 0 ? 0.45 : 1); if (this.hurtT > 0) sp *= 0.3; const k = mag > 0.05 ? 11 : 8;
      this.vel.x = damp(this.vel.x, wish.x * sp, k, dt); this.vel.z = damp(this.vel.z, wish.z * sp, k, dt);
    }
    this.pos.x += this.vel.x * dt; this.pos.z += this.vel.z * dt; G.world.pushOut(this.pos, 0.4); const b = G.boss;
    if (b && !b.dead && this.dashT <= 0 && this.pos.y < b.tall) { const d = flatDist(this.pos, b.pos), m = b.radius + 0.4; if (d < m && d > 0.01) { this.pos.x += ((this.pos.x - b.pos.x) / d) * (m - d); this.pos.z += ((this.pos.z - b.pos.z) / d) * (m - d); } }
    keepInside(this.pos);
    if (this.sky > 0) this.sky -= dt; this.y = damp(this.y, this.dead ? 0 : (this.sky > 0 ? 2.5 : 0) + this.lift, this.sky > 0 ? 5 : 7, dt); this.pos.y = this.y;
    // facing: at the boss while fighting, otherwise where we are going
    let ty = this.yaw; if (this.faceT > 0 && b && !b.dead) ty = yawOf(flatDir(this.pos, b.pos, _x)); else if (mag > 0.1) ty = yawOf(wish); if (!this.dead && !this.locked) this.yaw += angDiff(this.yaw, ty) * (1 - Math.exp(-(this.action ? 20 : 12) * dt));
    this.histT += dt; if (this.histT > 0.05) { this.histT = 0; this.hist.push({ p: this.pos.clone(), hp: this.hp }); if (this.hist.length > 60) this.hist.shift(); }
    this.animate(dt, mag);
  }
  animate(dt, mag) {
    const t = uTime.value, r = this.rig, a = this.action; _x.copy(this.vel).applyAxisAngle(UP, -this.yaw); const fx = clamp(_x.x / 7.4, -1.4, 1.4), fz = clamp(_x.z / 7.4, -1.4, 1.4); let pose, k = 11;
    if (this.dead) { pose = P.down; k = 4; } else if (this.hurtT > 0.05) { pose = P.hurt; k = 26; } else if (this.dashT > 0) { pose = P.dash; k = 34; }
    else if (a) { pose = a.whip ? (a.t < a.dur * 0.26 ? P[`w${a.whip}a`] : P[`w${a.whip}b`]) : a.pose; k = a.k; } else if (this.sky > 0) pose = P.lift; else pose = P.idle;
    const B = Object.assign(_pose, EMPTY); for (const n in r.pose) { const s = pose[n]; const o = (B[n] ??= [0, 0, 0]); o[0] = s ? s[0] : 0; o[1] = s ? s[1] : 0; o[2] = s ? s[2] : 0; }
    if (!this.dead) {
      const free = a || this.dashT > 0 ? 0.45 : 1; B.hips[0] += fz * 0.32 * free; B.hips[2] -= fx * 0.24 * free; B.neck[0] -= fz * 0.24 * free;
      B.legL[0] += (fz * 0.5 + Math.sin(t * 2.1) * 0.05) * free; B.legR[0] += (fz * 0.62 + Math.sin(t * 2.1 + 1.5) * 0.05) * free; B.shinL[0] += Math.abs(fz) * 0.3 * free; B.legL[2] += fx * 0.2; B.legR[2] += fx * 0.2;
      if (!a && this.dashT <= 0) { B.armL[0] += fz * 0.4; B.armR[0] += fz * 0.4; B.armL[2] += Math.sin(t * 1.7) * 0.04; B.armR[2] -= Math.sin(t * 1.7 + 0.6) * 0.04; B.spine[1] += Math.sin(t * 0.9) * 0.04; }
      B.tailL[0] = B.tailR[0] = 0.12 + fz * 0.7 + Math.sin(t * 3) * 0.05; B.tailL[2] = 0.08; B.tailR[2] = -0.08; B.tabard[0] = -0.05 + Math.max(-0.5, fz * 0.75) * 0.9 + Math.min(0, B.legL[0] * 0.5) + Math.sin(t * 2.6) * 0.04;
    }
    r.apply(B, k, dt); const by = this.dead ? -0.72 : 0.13 + Math.sin(t * 2.2) * 0.045; r.j.body.position.y = damp(r.j.body.position.y, by, 6, dt); this.root.rotation.y = this.yaw + (a?.spin ? ease.io(clamp(a.t / a.dur)) * a.spin : 0);
    this.root.updateMatrixWorld(true); r.j.hips.getWorldPosition(_y); this.cape.gust = Math.max(0, this.cape.gust - dt * 2); this.cape.wind.set(1.2, 0, -0.8); this.cape.update(dt, _y);
    const e = this.flash; this.mats.suit.emissive.setRGB(e * 0.9, 0, e * 0.05); this.mats.mask.emissive.setRGB(e * 0.7, 0, 0);
    // parry shield and floor halo
    const s = this.sigil; s.visible = this.shieldShow > 0; if (s.visible) { const u = s.material.uniforms; this.hand('L', s.position); fromYaw(this.yaw, _x); s.position.addScaledVector(_x, 0.2); s.quaternion.setFromEuler(_e.set(0, this.yaw, 0)); const g = clamp((0.45 - this.shieldShow) * 14); s.scale.setScalar(0.95 * ease.back(g)); u.uA.value = clamp(this.shieldShow * 5) * 1.2; u.uHit.value = Math.max(0, u.uHit.value - dt * 2.5); }
    this.halo.position.set(this.pos.x, 0.045, this.pos.z); this.halo.scale.setScalar(0.75 + this.y * 0.22); this.halo.material.uniforms.uA.value = (this.dead ? 0 : 0.32) + (this.sky > 0 ? 0.6 : 0);
  }
}
const UP = new V3(0, 1, 0), _center = new V3(), _pose = {}, EMPTY = {};
