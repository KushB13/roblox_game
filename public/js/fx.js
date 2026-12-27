// Pooled GPU particles, shock rings, lightning and boost ribbons.
import * as T from '../vendor/three.module.js';
const MAX = 2600;
class Pool {
  constructor(scene, additive) {
    this.n = 0; this.p = new Float32Array(MAX * 3); this.c = new Float32Array(MAX * 4); this.s = new Float32Array(MAX); this.k = new Float32Array(MAX);
    this.d = Array.from({ length: MAX }, () => ({ life: 0 }));
    const g = this.g = new T.BufferGeometry();
    for (const [n, a, i] of [['position', this.p, 3], ['col', this.c, 4], ['size', this.s, 1], ['kind', this.k, 1]]) g.setAttribute(n, new T.BufferAttribute(a, i).setUsage(T.DynamicDrawUsage));
    this.m = new T.ShaderMaterial({
      transparent: true, depthWrite: false, blending: additive ? T.AdditiveBlending : T.NormalBlending, uniforms: { h: { value: 800 } },
      vertexShader: 'attribute vec4 col;attribute float size,kind;varying vec4 v;varying float k;uniform float h;void main(){v=col;k=kind;vec4 p=modelViewMatrix*vec4(position,1.);gl_Position=projectionMatrix*p;gl_PointSize=size*h/-p.z;}',
      fragmentShader: 'varying vec4 v;varying float k;void main(){vec2 q=gl_PointCoord*2.-1.;float r=length(q),a;if(k<.5)a=pow(max(0.,1.-r),1.5);else if(k<1.5)a=smoothstep(1.,.86,r)*(.18+smoothstep(.68,.95,r));else if(k<2.5)a=step(max(abs(q.x),abs(q.y)*1.7),.9);else a=max(0.,1.-r)*smoothstep(.16,.0,min(abs(q.x),abs(q.y)))*1.6;if(a<.01)discard;gl_FragColor=vec4(v.rgb,v.a*min(a,1.));}',
    });
    this.o = new T.Points(g, this.m); this.o.frustumCulled = false; this.o.renderOrder = additive ? 6 : 5; scene.add(this.o);
  }
  add(o) { if (this.n < MAX) Object.assign(this.d[this.n++], { z: 0, vx: 0, vy: 0, vz: 0, g: 0, drag: 0, grow: 0, a: 1, kind: 0, spin: 0 }, o, { max: o.life }); }
  update(dt) {
    const c = new T.Color();
    for (let i = 0; i < this.n; i++) {
      const q = this.d[i]; q.life -= dt;
      if (q.life <= 0) { this.n--; this.d[i] = this.d[this.n]; this.d[this.n] = q; i--; continue; }
      const k = Math.exp(-q.drag * dt); q.vx *= k; q.vy = q.vy * k - q.g * dt; q.vz *= k;
      q.x += q.vx * dt; q.y += q.vy * dt; q.z += q.vz * dt;
      if (q.y < .3 && q.g > 0) { q.y = .3; q.vy *= -.4; q.vx *= .7; }
      q.size = Math.max(.01, q.size + q.grow * dt);
      const f = q.life / q.max; c.set(q.col); if (q.to) c.lerp(q.to, 1 - f);
      this.p.set([q.x, q.y, q.z], i * 3); this.c.set([c.r, c.g, c.b, q.a * Math.min(1, f * 2.2)], i * 4); this.s[i] = q.size; this.k[i] = q.kind;
    }
    this.g.setDrawRange(0, this.n); for (const n in this.g.attributes) this.g.attributes[n].needsUpdate = true;
  }
}
const R = (a, b) => a + Math.random() * (b - a);
const SMOKE = new T.Color('#5d7076');

export class FX {
  constructor(scene) { this.scene = scene; this.glow = new Pool(scene, true); this.soft = new Pool(scene, false); this.rings = []; this.shake = 0; this.later = []; }
  clear() { this.glow.n = this.soft.n = 0; this.later.length = 0; }
  resize(h, fov) { this.glow.m.uniforms.h.value = this.soft.m.uniforms.h.value = h / Math.tan(fov * Math.PI / 360) / 2; }
  ring(x, y, col, r = 10, life = .4, z = 0) {
    const m = new T.Mesh(new T.RingGeometry(.86, 1, 48), new T.MeshBasicMaterial({ color: col, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }));
    m.position.set(x, y, z); this.scene.add(m); this.rings.push({ m, r, life, max: life });
  }
  burst(x, y, n, o) { for (let i = 0; i < n; i++) { const a = R(0, 6.283), s = R(.25, 1) * o.speed; (o.soft ? this.soft : this.glow).add({ x, y, z: R(-1, 1), vx: Math.cos(a) * s + (o.vx || 0), vy: Math.sin(a) * s + (o.vy || 0), vz: R(-.5, .5) * s, life: R(.5, 1) * o.life, size: R(.6, 1) * o.size, col: o.cols ? o.cols[i % o.cols.length] : o.col, to: o.to, g: o.g || 0, drag: o.drag ?? 2, kind: o.kind || 0, grow: o.grow || 0, a: o.a ?? 1 }); } }

  hit(x, y, p, sweet, col) {
    const k = Math.min(1, p / 90);
    this.burst(x, y, 8 + k * 26, { speed: 20 + k * 45, life: .4, size: 1.1 + k, cols: sweet ? ['#fff', '#ffe14a', col] : ['#fff', col], drag: 4 });
    if (p > 35) this.ring(x, y, sweet ? '#ffe14a' : '#eaffff', 5 + k * 8, .3);
    this.shake = Math.max(this.shake, k * (sweet ? 1.3 : .7));
  }
  dust(x, y, n = 8, s = 10) { this.burst(x, y, n, { soft: 1, speed: s, life: .5, size: 1.7, col: '#cfe0dc', grow: 3, a: .4, drag: 3 }); }
  wreck(x, y, col) {
    this.burst(x, y, 50, { speed: 48, life: .8, size: 2.2, cols: ['#fff3c4', '#ffb340', '#ff5a1f'], drag: 3 });
    this.burst(x, y, 22, { soft: 1, speed: 18, life: 1.4, size: 4, col: '#3a474b', grow: 4, a: .7 });
    this.burst(x, y, 24, { soft: 1, speed: 40, life: 1.4, size: .9, col, kind: 2, g: 50, drag: .4 });
    this.ring(x, y, '#ffd08a', 15, .4); this.shake = 1.6;
  }
  boost(kind, x, y, dx, dy, vx, vy, team, t) {              // called per frame per boosting car
    const o = { x: x + R(-.25, .25), y: y + R(-.25, .25), z: R(-.4, .4), vx: vx * .35 - dx * R(24, 38) + R(-3, 3), vy: vy * .35 - dy * R(24, 38) + R(-3, 3) };
    const G = (q) => this.glow.add({ ...o, ...q }), S = (q) => this.soft.add({ ...o, ...q });
    if (kind === 'flame') { G({ col: '#fff0a8', to: new T.Color('#ff3c00'), life: .28, size: 2.1, grow: -3 }); S({ col: '#a9b8ba', to: SMOKE, life: .75, size: 1.3, grow: 3.4, a: .3, vx: o.vx * .4, vy: o.vy * .4 }); }
    if (kind === 'ion') { G({ col: '#eaffff', to: new T.Color(team ? '#ff7a1a' : '#1a5cff'), life: .34, size: 1.8, grow: -2 }); G({ col: '#8df5ff', life: .5, size: .7, vx: o.vx * .3 + R(-8, 8), vy: o.vy * .3 + R(-8, 8) }); }
    if (kind === 'bubble') S({ col: ['#d8fbff', '#9fe8ff', '#ffd9f2'][Math.random() * 3 | 0], kind: 1, life: R(.6, 1.3), size: R(.7, 2), drag: 3, g: -7, a: .9 });
    if (kind === 'petal') S({ col: ['#ffb7d1', '#ff8fb8', '#fff0f5'][Math.random() * 3 | 0], kind: 2, life: R(.7, 1.4), size: R(.6, 1.1), drag: 2.5, g: 8 });
    if (kind === 'spark') { G({ col: '#fff6b0', to: new T.Color('#ff8a00'), kind: 3, life: R(.3, .7), size: R(1.2, 2.4), g: 40, vx: o.vx + R(-14, 14), vy: o.vy + R(-14, 14) }); }
    if (kind === 'rainbow') G({ col: new T.Color().setHSL((t * 1.6) % 1, 1, .6), life: .6, size: 2, grow: -1.5, vx: o.vx * .25, vy: o.vy * .25 });
  }
  goal(kind, x, y, col) {
    this.shake = 2.2;
    const later = (t, f) => this.later.push({ t, f });
    this.ring(x, y, col, 42, .8); this.burst(x, y, 60, { speed: 70, life: 1, size: 3.4, cols: ['#fff', col], drag: 2 });
    if (kind === 'firework') for (let i = 0; i < 7; i++) later(.15 + i * .17, () => { const fx = x * .75 + R(-22, 22), fy = R(18, 46), c = [col, '#fff', '#ffd84a', '#7dffcf'][i % 4]; this.burst(fx, fy, 60, { speed: 40, life: 1, size: 1.6, cols: [c, '#fff'], drag: 2.2, g: 12 }); this.ring(fx, fy, c, 12, .4); });
    if (kind === 'splash') for (let i = 0; i < 9; i++) later(i * .06, () => this.burst(x - Math.sign(x) * i * 5, 5, 26, { soft: 1, speed: 26, vy: 46 - i * 3, life: 1.3, size: 2.6, cols: ['#dffcff', '#6fd8f2', col], g: 75, drag: .5, a: .9 }));
    if (kind === 'confetti') for (let i = 0; i < 6; i++) later(i * .12, () => this.burst(x * .7 + R(-18, 18), 44, 55, { soft: 1, speed: 26, life: 2.6, size: 1.1, cols: [col, '#fff', '#ffd84a', '#ff4f8b', '#4ff0b4'], kind: 2, g: 13, drag: 1.6 }));
    if (kind === 'storm') for (let i = 0; i < 8; i++) later(i * .1, () => { this.ring(x, y, i % 2 ? '#fff' : col, 10 + i * 7, .5); const a = R(0, 6.283); for (let r = 0; r < 46; r += 1.4) this.glow.add({ x: x + Math.cos(a) * r + R(-1.6, 1.6), y: y + Math.sin(a) * r + R(-1.6, 1.6), life: .35, size: 2.4, col: i % 2 ? '#dff6ff' : col }); });
    if (kind === 'blackhole') { for (let i = 0; i < 150; i++) { const a = R(0, 6.283), r = R(12, 44); this.glow.add({ x: x + Math.cos(a) * r, y: y + Math.sin(a) * r, vx: -Math.cos(a) * r * 1.4 - Math.sin(a) * 22, vy: -Math.sin(a) * r * 1.4 + Math.cos(a) * 22, life: .7, size: 1.8, col: i % 2 ? '#c69bff' : col }); } later(.7, () => { this.ring(x, y, '#fff', 60, .6); this.burst(x, y, 120, { speed: 95, life: .9, size: 2.4, cols: ['#fff', '#b27bff', col] }); this.shake = 2.4; }); }
  }
  update(dt) {
    for (let i = this.later.length; i--;) { const l = this.later[i]; l.t -= dt; if (l.t <= 0) { this.later.splice(i, 1); l.f(); } }
    this.glow.update(dt); this.soft.update(dt); this.shake *= Math.exp(-6 * dt);
    for (let i = this.rings.length; i--;) { const r = this.rings[i]; r.life -= dt; const f = 1 - r.life / r.max; if (r.life <= 0) { this.scene.remove(r.m); r.m.geometry.dispose(); r.m.material.dispose(); this.rings.splice(i, 1); continue; } const k = r.r * (1 - (1 - f) ** 3); r.m.scale.set(k, k, 1); r.m.material.opacity = 1 - f; }
  }
}
/** A fading ribbon that follows one car. */
export class Ribbon {
  constructor(scene, col, w = .55) {
    this.N = 22; this.pts = []; this.w = w;
    this.g = new T.BufferGeometry(); this.p = new Float32Array(this.N * 6); this.c = new Float32Array(this.N * 8);
    this.g.setAttribute('position', new T.BufferAttribute(this.p, 3)); this.g.setAttribute('color', new T.BufferAttribute(this.c, 4));
    const ix = []; for (let i = 0; i < this.N - 1; i++) ix.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2); this.g.setIndex(ix);
    this.m = new T.Mesh(this.g, new T.MeshBasicMaterial({ vertexColors: true, transparent: true, depthWrite: false, blending: T.AdditiveBlending, side: T.DoubleSide }));
    this.m.frustumCulled = false; this.m.renderOrder = 4; this.col = new T.Color(col); this.scene = scene; scene.add(this.m);
  }
  update(x, y, on, dt) {
    this.acc = (this.acc || 0) + dt;
    if (this.acc < 1 / 90) return; this.acc = 0;
    if (this.pts.length && Math.hypot(this.pts[0].x - x, this.pts[0].y - y) > 14) this.pts.length = 0;
    this.pts.unshift({ x, y, a: on ? 1 : 0 }); this.pts.length = Math.min(this.pts.length, this.N);
    for (let i = 0; i < this.N; i++) {
      const q = this.pts[Math.min(i, this.pts.length - 1)], n = this.pts[Math.min(i + 1, this.pts.length - 1)], dx = q.x - n.x, dy = q.y - n.y, h = Math.hypot(dx, dy) || 1, f = 1 - i / this.N, w = this.w * f;
      this.p.set([q.x - dy / h * w, q.y + dx / h * w, -.2, q.x + dy / h * w, q.y - dx / h * w, -.2], i * 6);
      const a = q.a * f * .8; this.c.set([this.col.r, this.col.g, this.col.b, a, this.col.r, this.col.g, this.col.b, a], i * 8);
    }
    this.g.attributes.position.needsUpdate = this.g.attributes.color.needsUpdate = true;
  }
  dispose() { this.scene.remove(this.m); this.g.dispose(); this.m.material.dispose(); }
}
